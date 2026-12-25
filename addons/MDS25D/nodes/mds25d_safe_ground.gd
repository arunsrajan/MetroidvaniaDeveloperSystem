@icon("res://addons/MDS25D/icons/mds25d_safe_ground.svg")
class_name MDS25DSafeGround
extends Node
## Under an [MDSPlayer]: keeps the place hazards send the player back to clear of edges. The player
## notes any spot it stood on for a moment, also one with a single toe on a ledge, and would slip off
## it again as it is put back. This moves such a spot in from the edge until there is ground under
## the whole body and [member margin] beside it.

## Ground wanted on both sides of the body (px).
@export_range(0.0, 64.0, 1.0) var margin := 10.0
## How far a spot may be moved (px).
@export_range(8.0, 256.0, 1.0) var reach := 72.0

var _seen := Vector2.INF
@onready var player := get_parent() as MDSPlayer

func _ready() -> void:
	process_physics_priority = 100 # after the player has noted its spot

func _physics_process(_delta: float) -> void:
	if not player or player.safe_position == Vector2.INF or player.safe_position == _seen:
		return
	player.safe_position = steady(player.safe_position)
	_seen = player.safe_position

## The nearest spot to [param at] with ground under the whole body ([param at] itself if none is near).
func steady(at: Vector2) -> Vector2:
	if holds(at):
		return at
	var step := 6.0
	while step <= reach:
		for side: float in [-1.0, 1.0]:
			var there := at + Vector2(side * step, 0)
			if holds(there):
				return there
		step += 6.0
	return at

## Whether both sides of a body at [param at] have ground under them and it isn't in a wall there.
func holds(at: Vector2) -> bool:
	var half := player.body_size * 0.5
	var space := player.get_world_2d().direct_space_state
	for side: float in [-1.0, 1.0]:
		var from := at + Vector2(side * (half.x + margin), half.y - 14.0)
		var ray := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 30), player.collision_mask, [player.get_rid()])
		if space.intersect_ray(ray).is_empty():
			return false
		var across := PhysicsRayQueryParameters2D.create(Vector2(at.x, from.y), from, player.collision_mask, [player.get_rid()])
		if not space.intersect_ray(across).is_empty():
			return false
	return true
