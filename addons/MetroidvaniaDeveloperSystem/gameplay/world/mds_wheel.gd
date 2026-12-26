@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_wheel.svg")
class_name MDSWheel
extends Node2D
## Turns what is under it about itself, round and round: a water wheel, a mill, a paternoster of steps.
## Place it at the axle, and its children where they are when it stands as made. They go round with it;
## platforms ([MDSPlatform]) stay level, so they carry who stands on them up one side, over and down the
## other. Something at the axle itself (the wheel as it is seen) turns in place.
##
## With [member turns_when] it turns only while those conditions are met, a stream that runs on it for
## one, and comes to rest where it is. With an [MDSAnchorable] under it the player can hold it still.
##
## In MDS 2.5D a child with an [code]MDS25DObject[/code] that names a [code]part[/code] of the room's 3D
## scene turns that part.

## It has begun to turn.
signal started
## It stands still.
signal stopped
## It has turned by another one of [member steps].
signal stepped

## Seconds for one turn.
@export_range(0.5, 240.0, 0.1, "or_greater") var turn_time := 16.0
## Which way round: its left side goes up. Off: its right side.
@export var clockwise := true
## Seconds it takes to get up speed, and to come to rest.
@export_range(0.0, 20.0, 0.1) var run_up := 2.0
## Conditions to turn (empty: always).
@export var turns_when: PackedStringArray = []
## How many times in a turn it says so ([signal stepped], its creak): as many as it has buckets.
@export_range(1, 64) var steps := 8

## How far it has turned (degrees, 0 to 360).
var turned := 0.0
## How much of its speed it has (0 to 1).
var speed := 1.0
var _hung: Array = [] ## [node, where it is as made, how it is turned]
var _kit: MDSGameplay
var _wanted := true

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	process_physics_priority = -10 # before the player moves
	for c in get_children():
		if c is Node2D and not c is MDSAnchorable and not c is MDSSoundEmitter:
			_hung.append([c, (c as Node2D).position, (c as Node2D).rotation])
	if not turns_when.is_empty():
		_kit = MDSGameplay.find_from(self)
		_check()
		if _kit:
			_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _check())
			_kit.item_changed.connect(func(_id: String, _n: int) -> void: _check())
	speed = 1.0 if _wanted else 0.0

func _check() -> void:
	_wanted = _kit != null and _kit.are_met(turns_when)

func is_turning() -> bool:
	return speed > 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var was := speed
	speed = move_toward(speed, 1.0 if _wanted else 0.0, delta / maxf(run_up, 0.001))
	if speed <= 0.0:
		if was > 0.0:
			stopped.emit()
		return
	if was <= 0.0:
		started.emit()
	var part := 360.0 / steps
	var step := floorf(turned / part)
	turned += 360.0 * speed * delta / turn_time
	if floorf(turned / part) > step:
		stepped.emit()
	turned = fposmod(turned, 360.0)
	var turn := deg_to_rad(turned) * (1.0 if clockwise else -1.0)
	for q: Array in _hung:
		if not is_instance_valid(q[0]):
			continue
		var n := q[0] as Node2D
		n.position = (q[1] as Vector2).rotated(turn)
		if not n is MDSPlatform:
			n.rotation = float(q[2]) + turn

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var c := Color(0.95, 0.8, 0.45)
	draw_circle(Vector2.ZERO, 5.0, c)
	var rounds := {}
	for n in get_children():
		if n is Node2D and not n is MDSAnchorable and (n as Node2D).position.length() > 4.0:
			rounds[snappedf((n as Node2D).position.length(), 1.0)] = true
			draw_dashed_line(Vector2.ZERO, (n as Node2D).position, Color(c, 0.5), 1.0, 8.0)
	var s := 1.0 if clockwise else -1.0
	for r: float in rounds:
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(c, 0.6), 2.0)
		# Which way.
		draw_colored_polygon(PackedVector2Array([Vector2(12 * s, -r), Vector2(-6 * s, -r - 8), Vector2(-6 * s, -r + 8)]), c)
