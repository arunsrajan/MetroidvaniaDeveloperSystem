@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_rewindable.svg")
class_name MDSRewindable
extends Node2D
## Makes an object one the player can rewind, with the [code]rewind[/code] ability (Y, gamepad right
## stick press; [MDSPlayerPowers]): put it under the object, or name the object in [member target].
## The nearest one within its [member reach] is rewound.
##
## - PLACED: the object goes back to where it was before it fell or broke: [member past_offset] and
##   [member past_rotation] from where it stands in the room (a fallen arch rises, a bridge swings
##   back). It stays there, kept in the save, and sets [member flag]. With [member hold_time] it only
##   holds that long and then falls again, unless [member holds_when] is met (a hook that catches it).
##   With [member falls_when] it still stands there when the room is first seen, and comes down once
##   those conditions are met: an arch that falls in behind the player.
## - MOTION: the object goes back along its own last movement (at most [member seconds] of it): a
##   thrown crate, a ball that rolled off. For bodies that move by themselves ([RigidBody2D],
##   [CharacterBody2D]). Where it ends up is not saved.
##
## An object that knows itself how to go back ([MDSToppling]: it has [code]mds_can_rewind()[/code] and
## [code]mds_rewind(seconds)[/code]) is only told to, whatever the mode; nothing of it is saved.
##
## For PLACED solids use an [AnimatableBody2D] (an [MDSPlatform]), so whoever stands on it rides along.

## It began going back.
signal rewinding
## It is back where it was.
signal rewound
## It fell again ([member hold_time] ran out).
signal fell_back
## It came down for the first time ([member falls_when] was met).
signal fell

enum Mode { PLACED, MOTION }
enum State { STILL, REWINDING, HOLDING, FALLING, DONE, STANDING }

## The object. Empty: the parent.
@export var target: NodePath
@export var mode: Mode = Mode.PLACED
## The story flag set once it is back for good (empty: only the object is remembered).
@export var flag := "":
	set(v):
		flag = v
		_update_meta()
## A story flag set as soon as it begins going back, and cleared when it falls again: for what moves
## along with it (an MDS25D clip of the same stones). [member flag] is only set once it is back.
@export var moving_flag := "":
	set(v):
		moving_flag = v
		_update_meta()
## Conditions to rewind it at all (empty: only the ability).
@export var requires: PackedStringArray = []
## How near the player must be, px from this node.
@export var reach := 240.0
## Seconds going back takes.
@export var rewind_time := 0.8
@export_group("Placed")
## Where it was, from where it stands (px).
@export var past_offset := Vector2(0, -128)
## How it was turned, from how it stands (degrees).
@export var past_rotation := 0.0
## Seconds it holds before it falls again (0: it stays for good).
@export var hold_time := 0.0
## Met while it holds, it stays for good.
@export var holds_when: PackedStringArray = []
## It stands where it was until these are met, then it falls to where the room has it (empty: it
## lies there from the start). It waits while the player is under it.
@export var falls_when: PackedStringArray = []
## Seconds falling takes.
@export var fall_time := 0.3
## Off: where it was it is in nobody's way (a vault overhead, rubble that was part of a wall), so
## its collision is only on where it lies.
@export var past_solid := true
@export_group("Motion")
## How much of its last movement is remembered, in seconds of moving.
@export var seconds := 3.0
@export_group("Look")
## A ring over it while the player can rewind it.
@export var show_mark := true
@export var mark_color := Color(0.75, 0.6, 1.0)

var state: State = State.STILL
var _object: Node2D
var _present := Transform2D.IDENTITY ## the object's own transform where the room has it
var _track: Array[Transform2D] = [] ## MOTION: where it has been, the latest last
var _tween: Tween
var _hold := 0.0
var _play := 0.0
var _was_frozen := false
var _was_processing := false
var _marked := false
var _by_itself := false ## the object goes back by itself
var _game: MDSWorldGame
var _kit: MDSGameplay

func _init() -> void:
	add_to_group(&"mds_rewindable")

func _update_meta() -> void:
	var grants: PackedStringArray = []
	for f in [flag, moving_flag]:
		if not f.strip_edges().is_empty():
			grants.append("flag:" + MDSGameplay.normalize_id(f))
	if not grants.is_empty():
		set_meta(&"mds_grants", grants)
	elif has_meta(&"mds_grants"):
		remove_meta(&"mds_grants")

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_object = (get_node_or_null(target) if not target.is_empty() else get_parent()) as Node2D
	if not _object:
		push_warning("MDSRewindable '%s' has no object to rewind." % name)
		return
	_present = _object.transform
	_by_itself = _object.has_method(&"mds_can_rewind") and _object.has_method(&"mds_rewind")
	_kit = MDSGameplay.find_from(self)
	_game = _kit.get_game() if _kit else MDSWorldGame.instance
	if mode != Mode.PLACED or _by_itself:
		return
	if _is_kept():
		_object.transform = _past()
		_set_solid(past_solid)
		state = State.DONE
	else:
		_stand()
	_set_moving(state == State.DONE) # left while it was going back, it lies there again
	if _kit:
		_kit.flag_changed.connect(_on_flag_changed)

## Stands it where it was while [member falls_when] isn't met yet.
func _stand() -> void:
	if falls_when.is_empty() or (_kit != null and _kit.are_met(falls_when)):
		return
	_object.transform = _past()
	_set_solid(past_solid)
	state = State.STANDING

func _fall(done: Callable) -> void:
	state = State.FALLING
	_set_moving(false)
	_set_solid(true)
	_move_to(_present, fall_time, func() -> void:
		state = State.STILL
		done.call())

func _set_moving(on: bool) -> void:
	if _kit and not moving_flag.strip_edges().is_empty() and MDSGameplay.truthy(_kit.get_flag(moving_flag)) != on:
		_kit.set_flag(moving_flag, on)

## Turns the object's collision on or off.
func _set_solid(on: bool) -> void:
	if _object is MDSPlatform:
		(_object as MDSPlatform).set_solid(on)
		return
	for c in _object.get_children():
		if c is CollisionShape2D or c is CollisionPolygon2D:
			c.set_deferred(&"disabled", not on)

## Whether it could be rewound now, were the player near enough.
func can_rewind() -> bool:
	if _by_itself:
		return is_instance_valid(_object) and _object.call(&"mds_can_rewind") and (requires.is_empty() or (_kit != null and _kit.are_met(requires)))
	if state != State.STILL or not is_instance_valid(_object) or (mode == Mode.MOTION and _track.size() < 2):
		return false
	return requires.is_empty() or (_kit != null and _kit.are_met(requires))

## Rewinds it. Returns whether it did.
func rewind() -> bool:
	if not can_rewind():
		return false
	if _by_itself:
		_object.call(&"mds_rewind", rewind_time)
		rewinding.emit()
		get_tree().create_timer(maxf(rewind_time, 0.01), false, true).timeout.connect(rewound.emit)
		return true
	state = State.REWINDING
	if mode == Mode.PLACED:
		_move_to(_past(), rewind_time, _arrived)
	else:
		_play = float(_track.size() - 1)
		if _object is RigidBody2D:
			_was_frozen = (_object as RigidBody2D).freeze
			(_object as RigidBody2D).freeze = true
		else:
			_was_processing = _object.is_physics_processing()
			_object.set_physics_process(false)
	_set_moving(true)
	rewinding.emit()
	return true

## The nearest one a player at [param from] can rewind, or null.
static func nearest(tree: SceneTree, from: Vector2) -> MDSRewindable:
	var best: MDSRewindable = null
	var best_d := INF
	for n in tree.get_nodes_in_group(&"mds_rewindable"):
		var r := n as MDSRewindable
		if not r or not r.can_process() or not r.is_visible_in_tree():
			continue
		var d := r.global_position.distance_to(from)
		if d <= r.reach and d < best_d and r.can_rewind():
			best = r
			best_d = d
	return best

func _past() -> Transform2D:
	return Transform2D(_present.get_rotation() + deg_to_rad(past_rotation), _present.get_scale(), _present.get_skew(), _present.origin + past_offset)

func _is_kept() -> bool:
	if not flag.strip_edges().is_empty():
		return _kit != null and MDSGameplay.truthy(_kit.get_flag(flag))
	return _game != null and _game.is_object_stored(self)

func _move_to(to: Transform2D, time: float, then: Callable) -> void:
	if _tween:
		_tween.kill()
	var from := _object.transform
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(func(t: float) -> void: _object.transform = from.interpolate_with(to, t), 0.0, 1.0, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(then)

func _arrived() -> void:
	_set_solid(past_solid)
	rewound.emit()
	if hold_time <= 0.0 or _caught():
		_keep()
	else:
		state = State.HOLDING
		_hold = hold_time

func _caught() -> bool:
	return not holds_when.is_empty() and _kit != null and _kit.are_met(holds_when)

func _keep() -> void:
	state = State.DONE
	if not flag.strip_edges().is_empty():
		if _kit:
			_kit.set_flag(flag)
	elif _game:
		_game.store_object(self)

## The flag was cleared (an [MDSPuzzle] starting afresh), or set by something else.
func _on_flag_changed(f: String, v: Variant) -> void:
	if flag.strip_edges().is_empty() or f != MDSGameplay.normalize_id(flag):
		return
	var done := MDSGameplay.truthy(v)
	if done == (state == State.DONE):
		return
	if _tween:
		_tween.kill()
	state = State.DONE if done else State.STILL
	_object.transform = _past() if done else _present
	_set_solid(past_solid if done else true)
	_set_moving(done)
	if not done:
		_stand()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(_object):
		return
	if _by_itself:
		pass
	elif state == State.STANDING:
		if _kit and _kit.are_met(falls_when) and not _player_under():
			_fall(fell.emit)
	elif state == State.HOLDING:
		_hold -= delta
		if _caught():
			_keep()
		elif _hold <= 0.0 and not _player_under():
			_fall(fell_back.emit)
	elif mode == Mode.MOTION:
		if state == State.REWINDING:
			_step_back(delta)
		elif _track.is_empty() or not _track[-1].is_equal_approx(_object.global_transform):
			_track.append(_object.global_transform)
			if _track.size() > int(maxf(seconds, 0.1) * Engine.physics_ticks_per_second) + 1:
				_track.pop_front()
	_update_mark()

func _step_back(delta: float) -> void:
	_play -= float(_track.size()) * delta / maxf(rewind_time, 0.01)
	_object.global_transform = _track[maxi(0, ceili(_play))]
	if _play > 0.0:
		return
	_track.clear()
	state = State.STILL
	if _object is RigidBody2D:
		var body := _object as RigidBody2D
		body.linear_velocity = Vector2.ZERO
		body.angular_velocity = 0.0
		body.freeze = _was_frozen
	else:
		if "velocity" in _object:
			_object.set(&"velocity", Vector2.ZERO)
		_object.set_physics_process(_was_processing)
	_set_moving(false)
	rewound.emit()
	if _kit and not flag.strip_edges().is_empty():
		_kit.set_flag(flag)

## Whether the player is where it would fall: it waits rather than crush them.
func _player_under() -> bool:
	var parent := _object.get_parent() as Node2D
	var present := (parent.global_transform if parent else Transform2D.IDENTITY) * _present
	for c in _object.get_children():
		var cs := c as CollisionShape2D
		if not cs or not cs.shape:
			continue
		var here := cs.global_transform * cs.shape.get_rect()
		var way := here.merge((present * cs.transform) * cs.shape.get_rect())
		for p in get_tree().get_nodes_in_group(&"player"):
			if p is Node2D:
				var r := MDSRisingGround.body_rect(p as Node2D)
				if r.has_area() and way.intersects(r) and r.end.y > here.position.y + 1.0:
					return true
	return false

func _update_mark() -> void:
	var on := false
	if show_mark and _game and _game.player is MDSPlayer and (_game.player as MDSPlayer).has_ability("rewind"):
		on = nearest(get_tree(), _game.player.global_position) == self
	if on != _marked:
		_marked = on
		queue_redraw()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(mark_color, 0.35), 1.0)
		if mode == Mode.PLACED:
			draw_dashed_line(Vector2.ZERO, past_offset, mark_color, 2.0, 8.0)
			draw_circle(past_offset, 6.0, mark_color)
	if _marked or Engine.is_editor_hint():
		# A ring with an arrow turning back.
		draw_arc(Vector2.ZERO, 16.0, -PI * 0.5, PI, 24, mark_color, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -16), Vector2(2, -24), Vector2(2, -8)]), mark_color)
