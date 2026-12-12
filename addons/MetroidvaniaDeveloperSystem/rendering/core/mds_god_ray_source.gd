@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSGodRaySource
extends Node2D
## Place at a light (the sun, a lantern, a glowing seed): the [MDSPipeline] sends up to
## [constant MAX] of them (directional ones first, then the nearest the screen's middle) to the
## [MDSGodRayPass] each frame, each with its own color. A [b]directional[/b] source is a sun off
## the screen: its shafts all run along [member direction].

const GROUP := &"mds_god_ray_source"
## The most sources a frame.
const MAX := 4
## Floats per source sent to the GPU: position (screen uv) or direction, color rgb, strength,
## radius (screen uv; 0 any distance), directional (1/0).
const STRIDE := 8

## Scales the pass's intensity for this source's shafts.
@export_range(0.0, 4.0) var strength := 1.0
## Color of its shafts (multiplied with the pass's tint).
@export var color := Color.WHITE
## Only light within this distance (px) of the source makes shafts (a lantern among other
## lights). 0: any.
@export_range(0.0, 4000.0) var radius := 0.0
## A sun off the screen: shafts run along [member direction] instead of out from this point.
@export var directional := false
## Which way the light travels (directional sources): down and to the right by default.
@export var direction := Vector2(0.35, 1.0)

func _ready() -> void:
	add_to_group(GROUP)

## Where [param n] is on the screen, 0..1.
static func screen_uv(n: Node2D) -> Vector2:
	var screen := n.get_viewport().get_visible_rect().size
	return n.get_global_transform_with_canvas().origin / screen

## The sources of [param tree] for the GPU, [param canvas] the canvas transform and [param screen]
## the screen size: directional first, then by distance from the middle, at most [constant MAX].
## Returns {"data": PackedFloat32Array, "count": int}.
static func collect(tree: SceneTree, canvas: Transform2D, screen: Vector2) -> Dictionary:
	var found: Array = []
	var zoom := canvas.get_scale().x
	for n in tree.get_nodes_in_group(GROUP):
		var s := n as MDSGodRaySource
		if s == null or not s.is_visible_in_tree() or s.strength <= 0.0:
			continue
		var uv := (canvas * s.global_position) / screen
		var d := -1.0 if s.directional else uv.distance_squared_to(Vector2(0.5, 0.5))
		found.append([d, s.get_instance_id(), s, uv])
	found.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	if found.size() > MAX:
		found.resize(MAX)
	var data := PackedFloat32Array()
	for f: Array in found:
		var s: MDSGodRaySource = f[2]
		var at: Vector2 = f[3]
		if s.directional:
			var dir := s.direction.normalized() if s.direction != Vector2.ZERO else Vector2.DOWN
			at = Vector2(dir.x * screen.y / screen.x, dir.y).normalized() # in uv, where the shafts go
		data.append_array([at.x, at.y, s.color.r, s.color.g, s.color.b, s.strength,
			s.radius * zoom / screen.y, 1.0 if s.directional else 0.0])
	return {"data": data, "count": found.size()}

func _draw() -> void:
	if Engine.is_editor_hint():
		var c := Color(color.r, color.g, color.b, 0.8)
		draw_circle(Vector2.ZERO, 10.0, c)
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0)
			draw_line(d * 14.0, d * 26.0, c, 2.0)
		if directional:
			draw_line(Vector2.ZERO, direction.normalized() * 60.0, c, 3.0)
		if radius > 0.0:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, c, 1.0)
