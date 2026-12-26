@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_pendulum.svg")
class_name MDSPendulum
extends Node2D
## Swings what is under it about itself, as a pendulum: a great bell, an axe over a corridor, a lamp to
## ride on. Place it where they hang from, and its children ([MDSHazard], [MDSPlatform], any [Node2D])
## where they hang when it is still. They turn with the swing; platforms stay level, so they can be
## stood on. With an [MDSAnchorable] under it the player can hold it still.
##
## With [member swing] in DEPTH it swings out of the screen toward the camera and back in behind the play
## plane, for MDS 2.5D: it crosses the player's way only for a moment, twice in each swing, and only then
## (within [member reach]) can it be touched, stood on or held. A platform under it carries who stands on
## it out and in with it, and up, as a swing rises to both ends. Who leaves it is back in the play plane.
##
## With [member when_struck] it hangs still, and hurts nobody, until an attack sends it off: away from who
## struck it (in DEPTH: in first, then out). It comes to rest again after [member struck_time] seconds.
##
## With [member between_planes], in a room with planes ([MDSPlane]), it goes by in each plane that its swing
## comes through, whichever the player is in, and carries over who rides it: they get off in the plane that
## is nearest then.
##
## In MDS 2.5D a child with an [code]MDS25DObject[/code] that names a [code]part[/code] of the room's 3D
## scene swings that part.

## It is at the end of its swing and turns back: -1 left, 1 right (in DEPTH: -1 in, 1 out).
signal turned(side: int)
## It goes through the bottom of its swing, to -1 left, 1 right (in DEPTH: -1 in, 1 out).
signal passed(side: int)

## The player got off it in another plane of the room than they got on in.
signal carried_over(plane: int)
## An attack sent it off ([member when_struck]).
signal struck

enum Swing { SIDEWAYS, DEPTH }

## SIDEWAYS: left and right across the screen. DEPTH: out toward the camera and in, through the play
## plane.
@export var swing: Swing = Swing.SIDEWAYS:
	set(v):
		swing = v
		notify_property_list_changed()
		queue_redraw()
## DEPTH: how far out of the play plane (px, to either side) what hangs from it can still be touched.
@export_range(8.0, 1000.0, 1.0, "or_greater") var reach := 96.0
## DEPTH: it goes by in every plane of the room its swing comes through, and carries the player over.
@export var between_planes := false:
	set(v):
		between_planes = v
		notify_property_list_changed()
## How many px a metre is, for how deep the planes are ([member MDSPlane.depth]): as in the 2.5D view.
@export_range(1.0, 512.0, 1.0, "or_greater") var pixels_per_metre := 64.0
## How far it swings to each side (degrees).
@export_range(0.0, 170.0, 0.5) var angle := 45.0:
	set(v):
		angle = v
		queue_redraw()
## Seconds from one side and back.
@export_range(0.2, 60.0, 0.05, "or_greater") var period := 3.0
## Where in its swing it starts (0 to 1: 0 the bottom, going right; 0.25 the right end; 0.5 the bottom,
## going left; in DEPTH out for right and in for left), so that several in a row swing one after another.
@export_range(0.0, 1.0, 0.01) var phase := 0.0
## Conditions to swing (empty: always). Unmet, it comes to rest.
@export var swings_when: PackedStringArray = []
@export_group("Struck")
## It hangs still until it is struck.
@export var when_struck := false:
	set(v):
		when_struck = v
		notify_property_list_changed()
		queue_redraw()
## Seconds it swings after a blow, less and less toward the end.
@export_range(0.5, 120.0, 0.1, "or_greater") var struck_time := 14.0
## Where it can be struck: the middle of it from this node, while it hangs still (px).
@export var strike_at := Vector2(0, 224):
	set(v):
		strike_at = v
		queue_redraw()
## How big that is (px).
@export var strike_size := Vector2(96, 96):
	set(v):
		strike_size = v.max(Vector2(8, 8))
		queue_redraw()

## Seconds it has swung.
var clock := 0.0
## Its angle now (degrees; to the right above 0, in DEPTH out toward the camera).
var now := 0.0
var _amount := 1.0 ## how much of its swing it has (0: at rest)
var _hung: Array = [] ## [node, where it hangs, how it is turned, its MDSInDepth (null: it swings sideways)]
var _kit: MDSGameplay
var _wanted := true
var _from := 0.0 ## [member phase], or where a blow started it
var _struck_left := 0.0
var _hurts: Array[MDSHazard] = []
var _rider: MDSPlayer ## the player, while they ride it between the planes
var _rode_at := 0.0 ## how deep what carries them was last (px)

## With less than this much of its swing a struck one hurts nobody.
const GENTLE := 0.3

func _validate_property(p: Dictionary) -> void:
	if p.name in ["reach", "between_planes"] and swing != Swing.DEPTH:
		p.usage = PROPERTY_USAGE_NO_EDITOR
	elif p.name == "pixels_per_metre" and not (between_planes and swing == Swing.DEPTH):
		p.usage = PROPERTY_USAGE_NO_EDITOR
	elif p.name in ["struck_time", "strike_at", "strike_size"] and not when_struck:
		p.usage = PROPERTY_USAGE_NO_EDITOR

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	process_physics_priority = -10 # before the player moves
	for c in get_children():
		if c is Node2D and not c is MDSAnchorable and not c is MDSSoundEmitter:
			_hung.append([c, (c as Node2D).position, (c as Node2D).rotation, MDSInDepth.new(c as Node2D) if swing == Swing.DEPTH else null])
	if not swings_when.is_empty():
		_kit = MDSGameplay.find_from(self)
		_wanted = _kit != null and _kit.are_met(swings_when)
		if _kit:
			_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _wanted = _kit.are_met(swings_when))
		_amount = 1.0 if _wanted else 0.0
	_from = phase
	if when_struck:
		_amount = 0.0
		for n in find_children("*", "Area2D", true, false):
			if n is MDSHazard:
				_hurts.append(n as MDSHazard)
		var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, strike_size)
		hb.name = "Struck"
		hb.position = strike_at
		add_child(hb)
	_swing()

## A blow sends it off, while it hangs still or nearly.
func mds_take_hit(info: MDSDamageInfo) -> int:
	if not when_struck or not _wanted or _amount > GENTLE or absf(_here()) > reach:
		return 0
	clock = 0.0
	# Away from who struck it.
	_from = 0.5 if swing == Swing.DEPTH or info != null and info.origin.x > global_position.x else 0.0
	_struck_left = struck_time
	_amount = 1.0
	struck.emit()
	return 1

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var was := clock / period + _from
	clock += delta
	if when_struck:
		_struck_left = maxf(0.0, _struck_left - delta) if _wanted else 0.0
		_amount = minf(1.0, _struck_left / (struck_time * 0.6))
	else:
		_amount = move_toward(_amount, 1.0 if _wanted else 0.0, delta / (period * 1.5))
	_swing()
	if _amount <= 0.0:
		return
	# A hair early, so that a frame that ends right on one of them doesn't miss it.
	var at := clock / period + _from + 0.00001
	was += 0.00001
	for q: Array in [[0.0, passed, 1], [0.25, turned, 1], [0.5, passed, -1], [0.75, turned, -1]]:
		if floorf(at - float(q[0])) > floorf(was - float(q[0])):
			(q[1] as Signal).emit(q[2])

## Its angle (degrees) [param ahead] seconds from now, as it swings now.
func angle_in(ahead: float) -> float:
	return angle * _amount * sin(TAU * ((clock + ahead) / period + _from))

func _swing() -> void:
	now = angle_in(0.0)
	if swing == Swing.DEPTH:
		_swing_out(deg_to_rad(now))
		return
	for h in _hurts:
		if is_instance_valid(h):
			h.set_away(_amount < GENTLE)
	var turn := -deg_to_rad(now)
	for q: Array in _hung:
		if not is_instance_valid(q[0]):
			continue
		var n := q[0] as Node2D
		n.position = (q[1] as Vector2).rotated(turn)
		if not n is MDSPlatform:
			n.rotation = float(q[2]) + turn

## Swings what hangs from it out of the play plane by [param turn] rad: in the 2D world it only rises.
func _swing_out(turn: float) -> void:
	var out := true
	var here := _here()
	if between_planes:
		_carry_over()
	for q: Array in _hung:
		var by := q[3] as MDSInDepth
		if not by or not is_instance_valid(q[0]):
			continue
		var at := q[1] as Vector2
		(q[0] as Node2D).position = Vector2(at.x, at.y * cos(turn))
		by.put(at.y * sin(turn), -turn, reach, when_struck and _amount < GENTLE, here)
		out = out and by.out and not by.carries_player()
	set_meta(MDSInDepth.OUT, out)

func _room() -> Node:
	var p := get_tree().get_first_node_in_group(&"player") as MDSPlayer
	return p.game.room_node if p and p.game and is_instance_valid(p.game.room_node) else get_parent()

## How deep the plane is that the player is in (px), when it goes by there too.
func _here() -> float:
	return MDSPlane.depth_of(_room(), MDSPlane.current(MDSGameplay.find_from(self))) * pixels_per_metre if between_planes else 0.0

## Who gets off is in the plane nearest to where they were carried.
func _carry_over() -> void:
	var on: MDSPlayer = null
	for q: Array in _hung:
		if not is_instance_valid(q[0]):
			continue
		for n: Node in [q[0]] + (q[0] as Node).find_children("*", "AnimatableBody2D", true, false):
			if not n is MDSPlatform:
				continue
			for b in (n as MDSPlatform).riders:
				if is_instance_valid(b) and b is MDSPlayer:
					on = b as MDSPlayer
					_rode_at = MDSInDepth.depth_of(q[0] as Node)
	var was: MDSPlayer = _rider if is_instance_valid(_rider) else null
	_rider = on
	if on or not was or not was.can_process() or MDSInDepth.carrier_of(was) != 0:
		return
	var kit := MDSGameplay.find_from(self)
	var room := _room()
	var now := MDSPlane.current(kit)
	var best := now
	for i in MDSPlane.planes_of(room):
		if absf(MDSPlane.depth_of(room, i) * pixels_per_metre - _rode_at) < absf(MDSPlane.depth_of(room, best) * pixels_per_metre - _rode_at):
			best = i
	if best != now and kit and not MDSPlane.is_blocked(room, best, was):
		kit.set_flag(MDSPlane.FLAG, best)
		carried_over.emit(best)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var c := Color(0.95, 0.8, 0.45)
	draw_circle(Vector2.ZERO, 5.0, c)
	if when_struck:
		draw_rect(Rect2(strike_at - strike_size * 0.5, strike_size), Color(c, 0.7), false, 1.0)
	for n in get_children():
		if n is Node2D and not n is MDSAnchorable and (n as Node2D).position.length() > 4.0:
			var at := (n as Node2D).position
			if swing == Swing.DEPTH:
				# Seen from the side a little, the way out drawn to the right.
				var way := PackedVector2Array()
				for i in 33:
					var t := deg_to_rad(lerpf(-angle, angle, i / 32.0))
					way.append(Vector2(at.x + at.y * sin(t) * 0.4, at.y * cos(t)))
				draw_polyline(way, Color(c, 0.6), 2.0)
				draw_circle(way[32], 5.0, c)
				draw_dashed_line(Vector2(at.x, 0.0), at, c, 2.0, 8.0)
				continue
			var a := at.angle()
			draw_arc(Vector2.ZERO, at.length(), a - deg_to_rad(angle), a + deg_to_rad(angle), 32, Color(c, 0.6), 2.0)
			draw_dashed_line(Vector2.ZERO, at, c, 2.0, 8.0)
