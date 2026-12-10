@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSGodRaySource
extends Node2D
## Place at a light (the sun, a lantern): sends its screen position to the running
## [MDSPipeline] each frame, for [MDSGodRayPass]. With several, the nearest to the screen's middle
## wins.

## Scales the pass's intensity while this source is the one used.
@export_range(0.0, 4.0) var strength := 1.0

func _ready() -> void:
	add_to_group(&"mds_god_ray_source")

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	var pipeline := MDSPipeline.get_active(get_tree())
	if pipeline == null or not pipeline.is_running():
		return
	var uv := screen_uv(self)
	# Several sources: the one nearest the middle sends.
	for other in get_tree().get_nodes_in_group(&"mds_god_ray_source"):
		if other != self and (other as Node2D).is_visible_in_tree():
			if screen_uv(other).distance_squared_to(Vector2(0.5, 0.5)) < uv.distance_squared_to(Vector2(0.5, 0.5)):
				return
	pipeline.set_global(&"god_ray_uv", uv)
	pipeline.set_global(&"god_ray_strength", strength)

## Where [param n] is on the screen, 0..1.
static func screen_uv(n: Node2D) -> Vector2:
	var screen := n.get_viewport().get_visible_rect().size
	return n.get_global_transform_with_canvas().origin / screen

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_circle(Vector2.ZERO, 10.0, Color(1.0, 0.9, 0.5, 0.8))
		for i in 8:
			var d := Vector2.from_angle(TAU * i / 8.0)
			draw_line(d * 14.0, d * 26.0, Color(1.0, 0.9, 0.5, 0.8), 2.0)
