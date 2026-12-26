@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_anchorable.svg")
class_name MDSAnchorable
extends Node2D
## Makes an object one the player can hold still in time, with the [code]time_anchor[/code] ability (N,
## a gamepad's second paddle; [MDSPlayerPowers]): put it under the object, or name the object in
## [member target]. Held, it stops where it is, in the air too: a swinging bell, a saw on its rail, a
## platform on its way. It hurts nobody and what is solid of it stays solid, so a thing that was in the
## way is a step for as long as it holds. One thing is held at a time.
##
## Enemies need none of these: each of them can be held ([member MDSEnemy.can_be_held]), and is solid
## while it is.
##
## What is out of the play plane ([MDSInDepth]: a bell that swings toward the camera and back) can be held
## as it goes by, or while the player rides on it.
##
## With [member flag] a story flag is set while it is held, for what comes and goes with it: an
## [MDSPlatform] that is only there then ([member MDSPlatform.solid_when]), a door that jams.

## It stopped.
signal held
## It goes on.
signal released

## The object. Empty: the parent.
@export var target: NodePath
## Conditions to hold it at all (empty: only the ability).
@export var requires: PackedStringArray = []
## How near the player must be, px from this node.
@export var reach := 320.0
## Seconds it holds (0: as long as the player's anchor does, [member MDSPlayerPowers.anchor_time]).
@export var hold_time := 0.0
## The story flag set while it is held (empty: none).
@export var flag := "":
	set(v):
		flag = v
		if flag.strip_edges().is_empty():
			if has_meta(&"mds_grants"):
				remove_meta(&"mds_grants")
		else:
			set_meta(&"mds_grants", PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)]))
@export_group("Look")
## A mark on it while the player can hold it, and the time left while it is held.
@export var show_mark := true
@export var mark_color := Color(1.0, 0.82, 0.4)

const GROUP := &"mds_anchorable"

## Seconds it goes on being held (0: it isn't).
var left := 0.0
## Whether the player's anchor would take this one now ([MDSPlayerPowers] says so, for the mark).
var marked := false:
	set(v):
		if v != marked:
			marked = v
			queue_redraw()
var _object: Node2D
var _whole := 1.0
var _mode := Node.PROCESS_MODE_INHERIT
var _bodies: Array = [] ## [body, its disable_mode before]
var _freeze := false

func _init() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_object = (get_node_or_null(target) if not target.is_empty() else get_parent()) as Node2D
	if not _object:
		push_warning("MDSAnchorable '%s' has no object to hold." % name)
	# It counts on while the object it is under stands still.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if MDSGameplay.truthy(_flag_now()):
		_set_flag(false) # left while it was held

## The one of [param enemy], made if it has none.
static func of_enemy(enemy: MDSEnemy) -> MDSAnchorable:
	for c in enemy.get_children():
		if c is MDSAnchorable:
			return c
	var a := MDSAnchorable.new()
	a.name = "Anchorable"
	enemy.add_child(a)
	return a

func is_held() -> bool:
	return left > 0.0

## The object it holds.
func get_object() -> Node2D:
	return _object if is_instance_valid(_object) else null

## Whether it could be held now, were the player near enough.
func can_hold() -> bool:
	if is_held() or not is_instance_valid(_object) or not _object.is_visible_in_tree() or not _object.can_process():
		return false
	if MDSInDepth.is_out(_object):
		return false
	var en := _object as MDSEnemy
	if en and (not en.can_be_held or en.dying):
		return false
	var kit := MDSGameplay.find_from(self)
	return requires.is_empty() or (kit != null and kit.are_met(requires))

## Whether the player stands on it: on a platform that is the object, or a part of it.
func is_stood_on() -> bool:
	if not is_instance_valid(_object):
		return false
	for n: Node in [_object] + _object.find_children("*", "AnimatableBody2D", true, false):
		var on := n as MDSPlatform
		if on and (on.is_stood_on() or on.riders.any(func(b: Variant) -> bool: return is_instance_valid(b) and (b as Node).is_in_group(&"player"))):
			return true
	return false

## Holds it still for [param seconds] ([member hold_time], when that is set). Returns whether it does.
func hold(seconds: float) -> bool:
	if not can_hold():
		return false
	_whole = hold_time if hold_time > 0.0 else maxf(seconds, 0.05)
	left = _whole
	var en := _object as MDSEnemy
	if en:
		en.set_held(true)
		if not en.died.is_connected(release):
			en.died.connect(release)
	else:
		if _object is RigidBody2D:
			_freeze = (_object as RigidBody2D).freeze
			(_object as RigidBody2D).freeze = true
		_bodies.clear()
		for n: Node in [_object] + _object.find_children("*", "PhysicsBody2D", true, false):
			if n is PhysicsBody2D:
				# Solid still, though nothing of it runs.
				_bodies.append([n, (n as PhysicsBody2D).disable_mode])
				(n as PhysicsBody2D).disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		_mode = _object.process_mode
		_object.process_mode = Node.PROCESS_MODE_DISABLED
	_set_flag(true)
	queue_redraw()
	held.emit()
	return true

## Lets it go on.
func release() -> void:
	if not is_held():
		return
	left = 0.0
	if is_instance_valid(_object):
		var en := _object as MDSEnemy
		if en:
			en.set_held(false)
		else:
			_object.process_mode = _mode
			if _object is RigidBody2D:
				(_object as RigidBody2D).freeze = _freeze
	for b: Array in _bodies:
		if is_instance_valid(b[0]):
			(b[0] as PhysicsBody2D).disable_mode = b[1]
	_bodies.clear()
	_set_flag(false)
	queue_redraw()
	released.emit()

## What a player at [param from], looking to [param facing] (-1, 1; 0: either way), would hold: the
## nearest one in reach, enemies ([param enemy_reach] px) too; what is behind them counts as further, and
## so does what they stand on (from one swinging bell they reach for the next). Null: nothing.
static func nearest(tree: SceneTree, from: Vector2, enemy_reach := 320.0, facing := 0) -> MDSAnchorable:
	var best: MDSAnchorable = null
	var best_enemy: MDSEnemy = null
	var best_d := INF
	for n in tree.get_nodes_in_group(GROUP):
		var a := n as MDSAnchorable
		if not a or not is_instance_valid(a._object) or a._object is MDSEnemy or not a.can_hold():
			continue
		var d := _far(from, a.global_position, facing) * (1.6 if a.is_stood_on() else 1.0)
		if from.distance_to(a.global_position) <= a.reach and d < best_d:
			best = a
			best_d = d
	for n in tree.get_nodes_in_group(&"enemy"):
		var en := n as MDSEnemy
		if not en or not en.can_be_held or en.is_held() or en.dying or not en.is_visible_in_tree() or not en.can_process():
			continue
		var d := _far(from, en.global_position, facing)
		if from.distance_to(en.global_position) <= enemy_reach and d < best_d:
			best_enemy = en
			best_d = d
	return of_enemy(best_enemy) if best_enemy else best

static func _far(from: Vector2, to: Vector2, facing: int) -> float:
	return from.distance_to(to) * (1.6 if facing != 0 and signf(to.x - from.x) == -facing else 1.0)

func _flag_now() -> Variant:
	var kit := MDSGameplay.find_from(self)
	return kit.get_flag(flag) if kit and not flag.strip_edges().is_empty() else false

func _set_flag(on: bool) -> void:
	var kit := MDSGameplay.find_from(self)
	if kit and not flag.strip_edges().is_empty():
		kit.set_flag(flag, on)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_held():
		return
	if left <= delta:
		release()
	else:
		left -= delta
		queue_redraw()

func _exit_tree() -> void:
	if not Engine.is_editor_hint() and is_held():
		release()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(mark_color, 0.35), 1.0)
	if not show_mark or not (marked or is_held() or Engine.is_editor_hint()):
		return
	if is_held():
		# The time left, running out round it.
		draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * left / _whole, 32, mark_color, 4.0)
		draw_line(Vector2(-6, -8), Vector2(-6, 8), mark_color, 4.0)
		draw_line(Vector2(6, -8), Vector2(6, 8), mark_color, 4.0)
		return
	# An anchor.
	draw_arc(Vector2(0, -11), 4.0, 0.0, TAU, 16, mark_color, 2.5)
	draw_line(Vector2(0, -7), Vector2(0, 14), mark_color, 3.0)
	draw_line(Vector2(-7, -2), Vector2(7, -2), mark_color, 3.0)
	draw_arc(Vector2(0, 3), 11.0, 0.15 * PI, 0.85 * PI, 16, mark_color, 3.0)
