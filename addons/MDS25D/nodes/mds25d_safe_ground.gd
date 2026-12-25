@icon("res://addons/MDS25D/icons/mds25d_safe_ground.svg")
class_name MDS25DSafeGround
extends Node
## Under an [MDSPlayer]: keeps the place hazards send the player back to clear of edges. The player
## notes any spot it stood on for a moment, also one with a single toe on a ledge, and would slip off
## it again as it is put back. This moves such a spot in from the edge until there is ground under
## the whole body and [member margin] beside it.
## [br][br]
## A room entered in midair (a fall through a shaft) would make that spot in the air the place to go
## back to, and the player would fall from there again and again. Then it is the last ground stood on
## where rooms stream (it is still there, in the room above), else the ground below.

## Ground wanted on both sides of the body (px).
@export_range(0.0, 64.0, 1.0) var margin := 10.0
## How far a spot may be moved (px).
@export_range(8.0, 256.0, 1.0) var reach := 72.0

## A move longer than this in one physics frame (px) is no fall: fast travel, a loaded game.
const LEAP := 240.0

var _seen := Vector2.INF
var _stood := Vector2.INF
var _was := Vector2.INF
@onready var player := get_parent() as MDSPlayer

func _ready() -> void:
	process_physics_priority = 100 # after the player has noted its spot

func _physics_process(_delta: float) -> void:
	if not player:
		return
	var here := player.global_position
	if _was != Vector2.INF and here.distance_to(_was) > LEAP:
		_stood = Vector2.INF
	_was = here
	if player.safe_position == Vector2.INF or player.safe_position == _seen:
		return
	if player.is_on_floor():
		player.safe_position = steady(player.safe_position)
		_stood = player.safe_position
	elif _stood != Vector2.INF and player.game and player.game.stream_rooms:
		player.safe_position = _stood
	else:
		player.safe_position = ground_below(player.safe_position)
	_seen = player.safe_position

## Where a body falling from [param at] comes to stand, moved in from an edge ([param at] itself when
## there is nothing below).
func ground_below(at: Vector2, depth := 4000.0) -> Vector2:
	var ray := PhysicsRayQueryParameters2D.create(at, at + Vector2(0, depth), player.collision_mask, [player.get_rid()])
	var hit := player.get_world_2d().direct_space_state.intersect_ray(ray)
	return steady((hit.position as Vector2) - Vector2(0, player.body_size.y * 0.5)) if hit else at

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
