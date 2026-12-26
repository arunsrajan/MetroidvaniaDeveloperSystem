@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_turntable.svg")
class_name MDSTurntable
extends Node2D
## Turns what is under it flat, about its upright, out of the play plane and back into it on the other
## side: the hand of a great dial, a crane's arm, a bridge on a pivot, a merry-go-round. Its platforms
## ([MDSPlatform]) carry who stands on them round behind the play plane, or before it, from one gallery to
## the other; there they wait ([member wait_time]) to be stepped on and off. On the way nobody in the play
## plane can step on them, and nothing there hurts who rides. Who jumps off out there is back in the play
## plane. Keep solid ground out of the way between the two sides: that still stops a rider.
##
## Place it at its axle, and its children on one side of it, where they are when it waits there. What is
## placed at the axle itself (the hand as it is seen) turns in place. With an [MDSAnchorable] under it the
## player can hold it still.
##
## In an area that is a ring ([method MDSWorld.get_area_ring]) it turns in a true circle where MDS 2.5D
## bends the area round, so that what it is there stays in one piece.
##
## In MDS 2.5D an [code]MDS25DObject[/code] under a child, that names a [code]part[/code] of the room's 3D
## scene, turns that part: make it as it is when it waits on the side the children are placed on.

## It has set off to [param side] (-1 left, 1 right): where its first platform goes.
signal set_off(side: int)
## It has come to that side, and waits.
signal arrived(side: int)

enum Way { BEHIND, BEFORE, ROUND }

## How it goes over to the other side. BEHIND: behind the play plane, and back the same way. BEFORE: in
## front of it, and back. ROUND: over behind it, and on round before it.
@export var way: Way = Way.BEHIND:
	set(v):
		way = v
		queue_redraw()
## Seconds from one side to the other.
@export_range(0.5, 120.0, 0.1, "or_greater") var turn_time := 7.0
## Seconds it waits on each side.
@export_range(0.0, 60.0, 0.1, "or_greater") var wait_time := 2.5
## How deep its axle is (px; - behind the play plane, + before it).
@export var axle_depth := 0.0:
	set(v):
		axle_depth = v
		queue_redraw()
## How far out of the play plane (px) its platforms can still be stepped on.
@export_range(8.0, 1000.0, 1.0, "or_greater") var reach := 72.0
## How far (px) it lifts itself as it sets off, and sets itself down again at the end: who rides stands on it
## then, and not on the edge of the gallery beside it too, which would keep them there.
@export_range(0.0, 64.0, 1.0, "or_greater") var lift := 8.0
## Conditions to turn (empty: always). Unmet, it goes on to the side it is on its way to, and waits.
@export var turns_when: PackedStringArray = []

## How far it has turned from where it was placed (rad; +: its front goes to the right).
var turned := 0.0
## Whether it is on its way now.
var moving := false
## How far off the middle of the ring is that its area goes round (px; 0: the area is flat).
var bend := 0.0
var _hung: Array = [] ## [node, where it is as made (x, depth from the axle), at the axle, its MDSInDepth, its height as made]
var _far := Vector2(-1, 0) ## where its first platform is, from the axle (x, depth)
var _over := false ## on the other side, or on its way there
var _left := 0.0
var _from := 0.0
var _to := 0.0
var _kit: MDSGameplay
var _wanted := true

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	process_physics_priority = -10 # before the player moves
	_kit = MDSGameplay.find_from(self)
	var game := _kit.get_game() if _kit else null
	if game and game.world:
		var id := game.world.find_room_by_scene(owner.scene_file_path) if owner else ""
		bend = game.world.get_area_ring(game.world.get_room_area(id if not id.is_empty() else game.current_room)).y / TAU
	for c in get_children():
		var n := c as Node2D
		if n and not n is MDSAnchorable and not n is MDSSoundEmitter:
			_hung.append([n, _from_axle(n.position.x), absf(n.position.x) < 1.0, MDSInDepth.new(n), n.position.y])
	_far = _farthest()
	_left = wait_time
	if not turns_when.is_empty():
		_check()
		if _kit:
			_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _check())
			_kit.item_changed.connect(func(_id: String, _n: int) -> void: _check())
	_place()

func _check() -> void:
	_wanted = _kit != null and _kit.are_met(turns_when)

## Where its first platform is from the axle: that one says where the sides are.
func _farthest() -> Vector2:
	for c in get_children():
		if c is MDSPlatform and absf((c as Node2D).position.x) >= 1.0:
			return _from_axle((c as Node2D).position.x)
	return Vector2(-1.0, -axle_depth)

## How far what is [param x] px beside the axle in the play plane is from it: to the side, and in depth.
func _from_axle(x: float) -> Vector2:
	if bend <= 0.0:
		return Vector2(x, -axle_depth)
	return Vector2(bend * sin(x / bend), bend * cos(x / bend) - bend - axle_depth)

## And back: x beside the axle, and how deep it is there.
func _to_room(at: Vector2) -> Vector2:
	var deep := at.y + axle_depth
	if bend <= 0.0:
		return Vector2(at.x, deep)
	return Vector2(bend * atan2(at.x, bend + deep), Vector2(at.x, bend + deep).length() - bend)

## How far it turns from the side it was placed on to the other, behind the play plane or [param before] it.
func _sweep(before: bool) -> float:
	var past := 2.0 * asin(clampf(_far.y / maxf(_far.length(), 1.0), -1.0, 1.0))
	return -signf(_far.x) * (PI - past) if before else signf(_far.x) * (PI + past)

## The side its first platform is on, or goes to (-1 left, 1 right).
func side() -> int:
	return int(-signf(_far.x) if _over else signf(_far.x))

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_left -= delta
	if moving:
		var done := clampf(1.0 - _left / turn_time, 0.0, 1.0)
		turned = lerpf(_from, _to, smoothstep(0.0, 1.0, done))
		if done >= 1.0:
			moving = false
			turned = _to if _over else 0.0
			_left = wait_time
			_place()
			arrived.emit(side())
			return
	elif _left <= 0.0 and _wanted:
		_over = not _over
		_from = turned
		if _over:
			_to = _sweep(way == Way.BEFORE)
		else:
			_to = signf(_far.x) * TAU if way == Way.ROUND else 0.0
		_left = turn_time
		moving = true
		set_off.emit(side())
	_place()

func _place() -> void:
	var c := cos(turned)
	var s := sin(turned)
	var up := lift * smoothstep(0.0, 0.04, minf(absf(turned - _from), absf(_to - turned))) if moving else 0.0
	for q: Array in _hung:
		if not is_instance_valid(q[0]):
			continue
		var n := q[0] as Node2D
		var at := q[1] as Vector2
		n.set_meta(MDSInDepth.TURN, turned)
		if q[2]:
			n.position.y = float(q[4]) - up
			n.set_meta(MDSInDepth.DEPTH, 0.0)
			continue
		var to := _to_room(Vector2(at.x * c + at.y * s, at.y * c - at.x * s))
		n.position = Vector2(to.x, float(q[4]) - up)
		(q[3] as MDSInDepth).put(to.y, 0.0, reach)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var c := Color(0.95, 0.8, 0.45)
	draw_circle(Vector2.ZERO, 5.0, c)
	_far = _farthest()
	var sweep := signf(_far.x) * TAU if way == Way.ROUND else _sweep(way == Way.BEFORE)
	for n in get_children():
		if not n is MDSPlatform or absf((n as Node2D).position.x) < 1.0:
			continue
		# Seen from above a little: behind is up.
		var at := Vector2((n as Node2D).position.x, -axle_depth)
		var line := PackedVector2Array()
		for i in 49:
			var t := sweep * i / 48.0
			line.append(Vector2(at.x * cos(t) + at.y * sin(t), (n as Node2D).position.y + (axle_depth + at.y * cos(t) - at.x * sin(t)) * 0.3))
		draw_polyline(line, Color(c, 0.6), 2.0)
		draw_dashed_line(Vector2.ZERO, line[0], c, 1.0, 8.0)
