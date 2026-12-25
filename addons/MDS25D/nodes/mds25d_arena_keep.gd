@icon("res://addons/MDS25D/icons/mds25d_arena_keep.svg")
class_name MDS25DArenaKeep
extends Node
## Under an [MDSBossArena] with open sky: its fight stays inside. A player who glides or jumps twice
## gets over a closed [MDSArenaDoor], and would then stand before it, shut out of a fight that goes on.
## While the fight lasts an unseen wall stands on every door ([member above]); and whoever is outside
## all the same (sent back by a hazard, say) finds the doors open after [member patience], and shut
## again once inside.

## How high the unseen walls reach over the doors (px).
@export_range(0.0, 8192.0, 16.0) var above := 2048.0
## Seconds outside until the doors open again.
@export_range(0.0, 10.0, 0.1) var patience := 0.8

## Whether the doors stand open for a player outside.
var waiting := false
var _walls: Array[StaticBody2D] = []
var _outside := 0.0
@onready var arena := get_parent() as MDSBossArena

func _ready() -> void:
	if arena:
		arena.fight_started.connect(func(_boss: MDSBoss) -> void: _raise())
		arena.fight_won.connect(func(_boss: MDSBoss) -> void: _drop())

func _physics_process(delta: float) -> void:
	if not arena or not arena.fighting:
		if waiting or not _walls.is_empty():
			_drop()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node2D
	if not player:
		return
	if waiting:
		if is_inside(player.global_position, 48.0):
			waiting = false
			_outside = 0.0
			for d in arena.doors:
				if is_instance_valid(d):
					d.close()
			_raise()
	elif is_inside(player.global_position):
		_outside = 0.0
	else:
		_outside += delta
		if _outside >= patience:
			_drop()
			waiting = true
			for d in arena.doors:
				if is_instance_valid(d):
					d.open()

## Whether [param at] is on the arena's side of every door, [param clear] px past it.
func is_inside(at: Vector2, clear := 0.0) -> bool:
	for d in arena.doors:
		if is_instance_valid(d):
			var side := signf(arena.global_position.x - d.global_position.x)
			if (at.x - d.global_position.x) * side < (d.size.x * 0.5 + clear if clear > 0.0 else 0.0):
				return false
	return true

func _raise() -> void:
	if not _walls.is_empty() or above <= 0.0:
		return
	for d in arena.doors:
		if not is_instance_valid(d):
			continue
		var wall := StaticBody2D.new()
		wall.name = "Keep"
		wall.collision_layer = MDSGameplaySetup.bit("world")
		wall.collision_mask = 0
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(d.size.x, above)
		shape.shape = box
		wall.add_child(shape)
		wall.position = Vector2(0, -d.size.y * 0.5 - above * 0.5)
		d.add_child.call_deferred(wall)
		_walls.append(wall)

func _drop() -> void:
	waiting = false
	_outside = 0.0
	for w in _walls:
		if is_instance_valid(w):
			w.queue_free()
	_walls.clear()
