@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_pendulum.svg")
class_name MDSPendulum
extends Node2D
## Swings what is under it about itself, as a pendulum: a great bell, an axe over a corridor, a lamp to
## ride on. Place it where they hang from, and its children ([MDSHazard], [MDSPlatform], any [Node2D])
## where they hang when it is still. They turn with the swing; platforms stay level, so they can be
## stood on. With an [MDSAnchorable] under it the player can hold it still.
##
## In MDS 2.5D a child with an [code]MDS25DObject[/code] that names a [code]part[/code] of the room's 3D
## scene swings that part.

## It is at the end of its swing and turns back: -1 left, 1 right.
signal turned(side: int)
## It goes through the bottom of its swing, to -1 left, 1 right.
signal passed(side: int)

## How far it swings to each side (degrees).
@export_range(0.0, 170.0, 0.5) var angle := 45.0:
	set(v):
		angle = v
		queue_redraw()
## Seconds from one side and back.
@export_range(0.2, 60.0, 0.05, "or_greater") var period := 3.0
## Where in its swing it starts (0 to 1: 0 the bottom, going right; 0.25 the right end; 0.5 the bottom,
## going left), so that several in a row swing one after another.
@export_range(0.0, 1.0, 0.01) var phase := 0.0
## Conditions to swing (empty: always). Unmet, it comes to rest.
@export var swings_when: PackedStringArray = []

## Seconds it has swung.
var clock := 0.0
## Its angle now (degrees; to the right above 0).
var now := 0.0
var _amount := 1.0 ## how much of its swing it has (0: at rest)
var _hung: Array = [] ## [node, where it hangs, how it is turned]
var _kit: MDSGameplay
var _wanted := true

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	process_physics_priority = -10 # before the player moves
	for c in get_children():
		if c is Node2D and not c is MDSAnchorable and not c is MDSSoundEmitter:
			_hung.append([c, (c as Node2D).position, (c as Node2D).rotation])
	if not swings_when.is_empty():
		_kit = MDSGameplay.find_from(self)
		_wanted = _kit != null and _kit.are_met(swings_when)
		if _kit:
			_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _wanted = _kit.are_met(swings_when))
		_amount = 1.0 if _wanted else 0.0
	_swing()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var was := fposmod(clock / period + phase, 1.0)
	clock += delta
	_amount = move_toward(_amount, 1.0 if _wanted else 0.0, delta / (period * 1.5))
	_swing()
	var at := fposmod(clock / period + phase, 1.0)
	if _amount <= 0.0:
		return
	for q: Array in [[0.0, passed, 1], [0.25, turned, 1], [0.5, passed, -1], [0.75, turned, -1]]:
		if fposmod(float(q[0]) - was, 1.0) <= fposmod(at - was, 1.0) and not is_equal_approx(was, q[0]):
			(q[1] as Signal).emit(q[2])

## Its angle (degrees) [param ahead] seconds from now, as it swings now.
func angle_in(ahead: float) -> float:
	return angle * _amount * sin(TAU * ((clock + ahead) / period + phase))

func _swing() -> void:
	now = angle_in(0.0)
	var turn := -deg_to_rad(now)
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
	for n in get_children():
		if n is Node2D and not n is MDSAnchorable and (n as Node2D).position.length() > 4.0:
			var at := (n as Node2D).position
			var a := at.angle()
			draw_arc(Vector2.ZERO, at.length(), a - deg_to_rad(angle), a + deg_to_rad(angle), 32, Color(c, 0.6), 2.0)
			draw_dashed_line(Vector2.ZERO, at, c, 2.0, 8.0)
