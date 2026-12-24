@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_plane.svg")
class_name MDSPlane
extends Node2D
## What is in only one plane of a room. A room can be two (or more) rooms in one place: everything
## under this node, solid or not, is there only while the player is in its [member plane]. What is
## under no MDSPlane is in all of them. Plane 0 is the one in front, where the player usually is.
##
## With the [code]layer_shift[/code] ability the player steps from plane to plane where nothing solid
## is in the way ([method MDSPlayerPowers.shift_plane]): a wall in one plane is passed in the other, a
## ledge is one plane back. What is in another plane waits: its bodies are out of the world and its
## enemies stand still.
##
## The plane the player is in is the story flag [constant FLAG], so it is in the save, and
## [code]flag:plane=1[/code] is a condition for anything that takes conditions.
##
## In 2.5D the player and the enemies of a plane stand [member depth] metres from the play plane, and
## an MDS25DObject under this node whose [code]part[/code] names pieces of the room's 3D scene makes
## those pieces see-through while the player is behind them.

## The story flag that holds the player's plane (0, or no flag: the front one).
const FLAG := "plane"

@export_range(0, 7) var plane := 1
## Where the plane is in 2.5D: metres in front of (+) or behind (-) the play plane.
@export_range(-20.0, 20.0, 0.05) var depth := 0.0
## How much of its 2D drawing shows while the player is in another plane.
@export_range(0.0, 1.0, 0.01) var away_alpha := 0.25

## Whether the player is in it now.
var active := false
var _kit: MDSGameplay

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_kit = MDSGameplay.find_from(self)
	if _kit:
		_kit.flag_changed.connect(func(f: String, _v: Variant) -> void:
			if f == FLAG:
				_apply())
	active = current(_kit) == plane
	_show()

func _apply() -> void:
	var on := current(_kit) == plane
	if active != on:
		active = on
		_show()

func _show() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	modulate.a = 1.0 if active else away_alpha

## The plane the player of [param kit] is in.
static func current(kit: MDSGameplay) -> int:
	var v: Variant = kit.get_flag(FLAG, 0) if kit else 0
	return int(v) if v is int or v is float or v is bool else 0

## The MDSPlane nodes of [param room].
static func in_room(room: Node) -> Array[MDSPlane]:
	var out: Array[MDSPlane] = []
	if room:
		for n in room.find_children("*", "Node2D", true, false):
			if n is MDSPlane:
				out.append(n as MDSPlane)
	return out

## The planes of [param room]: 0, and one for each MDSPlane in it.
static func planes_of(room: Node) -> PackedInt32Array:
	var out := PackedInt32Array([0])
	for n in in_room(room):
		if not out.has(n.plane):
			out.append(n.plane)
	out.sort()
	return out

## The MDSPlane that [param n] is under, or null: it is in every plane.
static func of(n: Node) -> MDSPlane:
	var p := n.get_parent() if n else null
	while p and not p is MDSPlane:
		p = p.get_parent()
	return p as MDSPlane

## The plane [param n] is in: the player's, that of the MDSPlane it is under, or an enemy's own
## ([member MDSEnemy.own_plane]). -1: it is in every plane.
static func index_of(n: Node) -> int:
	if n is MDSPlayer:
		return current((n as MDSPlayer).gameplay)
	if n is MDSEnemy and (n as MDSEnemy).own_plane >= 0:
		return (n as MDSEnemy).own_plane
	var p := of(n) if n and n.is_inside_tree() else null
	return p.plane if p else -1

## Whether [param a] and [param b] are in different planes, where neither can touch the other.
static func apart(a: Node, b: Node) -> bool:
	var i := index_of(a)
	if i < 0:
		return false
	var j := index_of(b)
	return j >= 0 and i != j

## Where plane [param index] of [param room] is in 2.5D (metres from the play plane).
static func depth_of(room: Node, index: int) -> float:
	for n in in_room(room):
		if n.plane == index and not is_zero_approx(n.depth):
			return n.depth
	return 0.0

## Whether something solid of plane [param index] is where [param body] is, moved [param by]. It can
## be asked from any plane.
static func is_blocked(room: Node, index: int, body: CollisionObject2D, by := Vector2.ZERO) -> bool:
	var mine: Array = []
	for c in body.get_children():
		var cs := c as CollisionShape2D
		if cs and cs.shape and not cs.disabled:
			mine.append([cs.shape, cs.global_transform.scaled_local(Vector2(0.94, 0.97)).translated(by)])
	for n in in_room(room):
		if n.plane != index:
			continue
		for s: CollisionShape2D in n.find_children("*", "CollisionShape2D", true, false):
			if s.shape and not s.disabled and not s.one_way_collision and _is_ground(s.get_parent(), body) and _touch(mine, s.shape, s.global_transform):
				return true
		for s: CollisionPolygon2D in n.find_children("*", "CollisionPolygon2D", true, false):
			if s.disabled or s.one_way_collision or not _is_ground(s.get_parent(), body):
				continue
			for piece in Geometry2D.decompose_polygon_in_convex(s.polygon):
				var shape := ConvexPolygonShape2D.new()
				shape.points = piece
				if _touch(mine, shape, s.global_transform):
					return true
	return false

static func _is_ground(n: Node, body: CollisionObject2D) -> bool:
	return n is PhysicsBody2D and not n is CharacterBody2D and ((n as PhysicsBody2D).collision_layer & body.collision_mask) != 0

static func _touch(mine: Array, shape: Shape2D, at: Transform2D) -> bool:
	for m: Array in mine:
		if (m[0] as Shape2D).collide(m[1], shape, at):
			return true
	return false
