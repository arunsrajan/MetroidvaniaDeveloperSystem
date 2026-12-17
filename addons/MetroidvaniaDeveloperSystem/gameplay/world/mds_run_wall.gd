@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_run_wall.svg")
class_name MDSRunWall
extends Node2D
## A stretch of back wall to run along, over a pit: with the [code]wall_run[/code] ability,
## jumping into it while pressing left or right runs along it
## ([member MDSMovementConfig.wall_run_side_speed]) for
## [member MDSMovementConfig.wall_run_side_time] seconds, holding up, and then the player drops
## off. Jump kicks off it, up and on in the way the run went. A marker of [member size], centred on
## the node: nothing is saved.

@export var size := Vector2(480, 120):
	set(v):
		size = v.max(Vector2(16, 16))
		queue_redraw()
@export var enabled := true:
	set(v):
		enabled = v
		queue_redraw()
@export var color := Color(0.62, 0.55, 0.45)

func _init() -> void:
	add_to_group(&"mds_run_wall")

## Its area, global.
func get_global_rect() -> Rect2:
	var s := size * global_scale.abs()
	return Rect2(global_position - s * 0.5, s)

## The run wall [param at] (global) is on, or null.
static func at_point(tree: SceneTree, at: Vector2) -> MDSRunWall:
	for n in tree.get_nodes_in_group(&"mds_run_wall"):
		var w := n as MDSRunWall
		if w and w.enabled and w.is_inside_tree() and w.get_global_rect().has_point(at):
			return w
	return null

## The run wall a body's [param rect] (global) overlaps, or null: a run along one lasts while
## any of the body is on it.
static func overlapping(tree: SceneTree, rect: Rect2) -> MDSRunWall:
	for n in tree.get_nodes_in_group(&"mds_run_wall"):
		var w := n as MDSRunWall
		if w and w.enabled and w.is_inside_tree() and w.get_global_rect().intersects(rect):
			return w
	return null

func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	var c := color if enabled else Color(color, 0.35)
	draw_rect(r, Color(c, 0.25))
	draw_rect(r, c, false, 2.0)
	# Footprints along it.
	var x := r.position.x + 20.0
	var k := 0
	while x < r.end.x - 10.0:
		draw_rect(Rect2(x, r.get_center().y + (6.0 if k % 2 == 0 else -6.0) - 3.0, 10, 6), Color(c, 0.8))
		x += 36.0
		k += 1
