@tool
class_name MDS25DLights
extends RefCounted
## MDS's 2D lights ([MDSLight]) lighting the 3D world: [MDS25DView] gives every MDSLight in a shown
## room (and on the player or an enemy) an [OmniLight3D] at its place, a little in front of the play
## plane, as far-reaching and as colored as the 2D light, flickering and pulsing with it, casting
## shadows when the 2D light does. The 2D light still does its own work (MDS-SRP's 2D lighting, and
## how lit a point is for gameplay).

## MDSLight -> OmniLight3D.
var lights: Dictionary = {}
## How far in front of the play plane the 3D lights stand (m), and how strong they are compared
## with the 2D lights.
var depth := 1.2
var energy_scale := 1.5
## Lights further than this from the camera fade out (m; 0: never).
var draw_distance := 0.0
## The most 3D lights casting shadows at once.
var max_shadows := 4

## Gives [param light] a 3D light under [param parent] (if it hasn't one).
func add(light: MDSLight, parent: Node3D) -> OmniLight3D:
	if lights.has(light) and is_instance_valid(lights[light]):
		return lights[light]
	var o := OmniLight3D.new()
	o.name = "Light_%s" % light.name
	o.light_color = light.color
	o.omni_attenuation = clampf(light.falloff, 0.25, 4.0)
	o.shadow_enabled = light.shadows and _shadow_count() < max_shadows
	o.shadow_bias = 0.08
	if draw_distance > 0.0:
		o.distance_fade_enabled = true
		o.distance_fade_begin = draw_distance * 0.8
		o.distance_fade_length = draw_distance * 0.2
	parent.add_child(o)
	lights[light] = o
	return o

func _shadow_count() -> int:
	var n := 0
	for o: OmniLight3D in lights.values():
		if is_instance_valid(o) and o.shadow_enabled:
			n += 1
	return n

## Gives every MDSLight under [param root] a 3D light.
func add_under(root: Node, parent: Node3D) -> int:
	var n := 0
	for c in root.find_children("*", "Node2D", true, false):
		if c is MDSLight and (c as MDSLight).visible:
			add(c, parent)
			n += 1
	return n

## Drops lights whose MDSLight is gone.
func prune() -> void:
	for l in lights.keys():
		if not is_instance_valid(l) or not (l as Node).is_inside_tree():
			var o: Variant = lights[l]
			if is_instance_valid(o):
				(o as Node).queue_free()
			lights.erase(l)

## Places, sizes and times every light ([param time]: seconds, for flicker and pulse).
func sync(view: MDS25DView, time: float) -> void:
	var ppm := view.pixels_per_metre
	for l in lights.keys():
		if not is_instance_valid(l):
			continue
		var light := l as MDSLight
		var o: OmniLight3D = lights[l]
		if not is_instance_valid(o):
			continue
		var s := light.global_transform.get_scale().abs()
		o.omni_range = light.radius * maxf(s.x, s.y) / ppm
		o.light_energy = light.energy_at(time) * energy_scale
		o.light_color = light.color
		o.position = view.to_world(light.global_position, depth + MDSInDepth.depth_of(light) / view.pixels_per_metre)
		o.visible = light.is_visible_in_tree()

func clear() -> void:
	for o in lights.values():
		if is_instance_valid(o):
			(o as Node).queue_free()
	lights.clear()
