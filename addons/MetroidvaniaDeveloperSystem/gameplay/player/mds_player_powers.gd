@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_powers.svg")
class_name MDSPlayerPowers
extends Node2D
## The player's powers over time and place, a child of [MDSPlayer] ("Powers"):
##
## - [code]shadow[/code] (R, gamepad left trigger), with the [code]shadow[/code] ability: the first
##   press leaves the player's shadow where it is; the next press takes the player back to it at
##   once, and the shadow is gone. A shadow fades after [member shadow_time] seconds (0: it stays),
##   and is gone when the room changes or the player dies.
## - [code]time[/code] (T, gamepad left stick press), with [code]slow_time[/code]: everything but
##   the player runs at [member slow_scale] for [member slow_duration] seconds, then
##   [member slow_cooldown] seconds pass before it can again. Pressing it again ends it early.
##   Enemies, shots, platforms and hazards slow down; the player moves, jumps and attacks at full
##   speed. A hit-stop during it comes back to the slowed speed, not to full speed.
## - [code]rewind[/code] (Y, gamepad right stick press), with the [code]rewind[/code] ability: undoes
##   the last thing that happened to the nearest [MDSRewindable] in reach.
## - [code]shift[/code] (H, a gamepad's first paddle), with the [code]layer_shift[/code] ability: steps
##   into the room's next plane ([MDSPlane]) and back, where nothing solid is in the way.
## - [code]anchor[/code] (N, a gamepad's second paddle), with the [code]time_anchor[/code] ability: holds
##   the nearest [MDSAnchorable] or enemy still in time for [member anchor_time] seconds: it hurts
##   nobody and can be stood on. Pressed again it takes the next one near, or lets go.
##
## The first two count time as the player feels it (real time), not slowed time.

signal shadow_placed(at: Vector2)
signal shadow_returned(from: Vector2, to: Vector2)
signal slow_time_started
signal slow_time_ended
## [param object] began going back ([MDSRewindable]).
signal rewound(object: Node2D)
## The player stepped into plane [param plane] of the room ([MDSPlane]).
signal shifted(plane: int)
## The player tried to, and something is in the way there, or the room has no other plane.
signal shift_refused
## [param object] is held still in time ([MDSAnchorable]).
signal anchored(object: Node2D)
## The player tried to hold something, and nothing is near.
signal anchor_refused

## Seconds a shadow lasts (0: until it is used, the room changes or the player dies).
@export var shadow_time := 0.0
@export var shadow_color := Color(0.55, 0.4, 1.0, 0.6)
## How fast everything but the player runs while time is slowed (1: full speed).
@export_range(0.05, 1.0, 0.01) var slow_scale := 0.35
## Seconds time stays slowed.
@export var slow_duration := 4.0
## Seconds after slowed time ends before it can start again.
@export var slow_cooldown := 3.0
## Seconds between two steps from plane to plane.
@export var shift_cooldown := 0.25
## How far to the side a step to another plane may move the player to fit there (px).
@export var shift_nudge := 14.0
## Seconds the time anchor holds what it takes.
@export var anchor_time := 5.0
## How near an enemy must be for it (px; an [MDSAnchorable] has its own [member MDSAnchorable.reach]).
@export var anchor_reach := 320.0
## States the powers can't be used in.
@export var blocked_states: PackedStringArray = ["Locked", "Rest", "Dead"]

## Where the shadow is (global), or [constant Vector2.INF] with none.
var shadow_position := Vector2.INF
## The shadow in the room (a faded copy of the player).
var shadow: MDSPlayerShadow
## Seconds left of the shadow (with [member shadow_time] above 0).
var shadow_left := 0.0
## Seconds left of slowed time (0: time runs as usual).
var slow_left := 0.0
## Seconds before slowed time can start again.
var cooldown_left := 0.0

## Seconds before the next step to another plane.
var shift_left := 0.0
## What the time anchor holds (null: nothing).
var anchor: MDSAnchorable
var _in_reach: MDSAnchorable ## what it would take now

var _game: Node

func _player() -> MDSPlayer:
	return get_parent() as MDSPlayer

## Whether the player has a shadow out.
func has_shadow() -> bool:
	return shadow_position != Vector2.INF

## Whether time is slowed now.
func is_slowing() -> bool:
	return slow_left > 0.0

## Whether the powers can be used now.
func can_use() -> bool:
	var p := _player()
	return p != null and p.can_take_input() and p.machine and p.machine.current != null and not blocked_states.has(String(p.machine.get_state()))

func _physics_process(_delta: float) -> void:
	var p := _player()
	if not p:
		return
	_watch_rooms(p)
	# One physics tick of real time, whatever the time scale.
	var real := 1.0 / float(Engine.physics_ticks_per_second)
	cooldown_left = maxf(0.0, cooldown_left - real)
	shift_left = maxf(0.0, shift_left - real)
	if slow_left > 0.0:
		slow_left -= real
		if slow_left <= 0.0:
			end_slow_time()
	if has_shadow() and shadow_time > 0.0:
		shadow_left -= real
		if shadow_left <= 0.0:
			clear_shadow()
		elif shadow:
			shadow.modulate.a = shadow_color.a * clampf(shadow_left / minf(shadow_time, 1.0), 0.0, 1.0)
	_mark_anchorable(p)
	if not can_use():
		return
	if p.pressed("shadow") and p.has_ability("shadow"):
		p.buffer.consume("shadow")
		if has_shadow():
			return_to_shadow()
		else:
			place_shadow()
	if p.pressed("time") and p.has_ability("slow_time"):
		p.buffer.consume("time")
		if is_slowing():
			end_slow_time()
		else:
			start_slow_time()
	if p.pressed("rewind") and p.has_ability("rewind"):
		p.buffer.consume("rewind")
		rewind_nearest()
	if p.pressed("shift") and p.has_ability("layer_shift") and shift_left <= 0.0:
		p.buffer.consume("shift")
		shift_left = shift_cooldown
		shift_plane()
	if p.pressed("anchor") and p.has_ability("time_anchor"):
		p.buffer.consume("anchor")
		drop_anchor()

## Rewinds the nearest [MDSRewindable] in reach. Returns it, or null with none.
func rewind_nearest() -> MDSRewindable:
	var p := _player()
	var object := MDSRewindable.nearest(get_tree(), p.global_position) if p else null
	if not object or not object.rewind():
		return null
	rewound.emit(object)
	return object

## Holds the nearest [MDSAnchorable] or enemy in reach still ([method MDSAnchorable.nearest]); what was
## held goes on. With nothing near it only lets go of that. Returns what is held now, or null.
func drop_anchor() -> MDSAnchorable:
	var p := _player()
	var next := MDSAnchorable.nearest(get_tree(), p.global_position, anchor_reach, p.facing) if p else null
	var had := is_instance_valid(anchor) and anchor.is_held()
	if had:
		anchor.release()
	anchor = null
	if not next or not next.hold(anchor_time):
		if not had:
			anchor_refused.emit()
		return null
	anchor = next
	next.marked = false
	anchored.emit(next.get_object())
	return next

## Lets go of what the time anchor holds.
func lift_anchor() -> void:
	if is_instance_valid(anchor):
		anchor.release()
	anchor = null

## Marks what the time anchor would take.
func _mark_anchorable(p: MDSPlayer) -> void:
	var now := MDSAnchorable.nearest(get_tree(), p.global_position, anchor_reach, p.facing) if p.has_ability("time_anchor") else null
	if now == _in_reach and is_instance_valid(now):
		return
	if is_instance_valid(_in_reach):
		_in_reach.marked = false
	_in_reach = now
	if now:
		now.marked = true

func _watch_rooms(p: MDSPlayer) -> void:
	if p.game == _game:
		return
	if _game and is_instance_valid(_game) and _game.is_connected(&"room_loaded", _on_room_loaded):
		_game.disconnect(&"room_loaded", _on_room_loaded)
	_game = p.game
	if _game:
		_game.connect(&"room_loaded", _on_room_loaded)
	if not p.died.is_connected(clear_shadow):
		p.died.connect(clear_shadow)
		p.died.connect(lift_anchor)

func _on_room_loaded(_room: String) -> void:
	clear_shadow()
	settle_plane.call_deferred()

# --- Planes ----------------------------------------------------------------------------------------

func _kit() -> MDSGameplay:
	return _player().gameplay if _player() else null

func _room() -> Node:
	var p := _player()
	if not p:
		return null
	return p.game.room_node if p.game and is_instance_valid(p.game.room_node) else p.get_parent()

## The plane of the room the player is in ([MDSPlane]; 0: the front one).
func get_plane() -> int:
	return MDSPlane.current(_kit())

## Steps into the next plane of the room, or into [param to]. Returns whether it did: not where
## something solid is in the way there, nor in a room with one plane.
func shift_plane(to := -1) -> bool:
	var p := _player()
	var room := _room()
	var planes := MDSPlane.planes_of(room)
	var now := get_plane()
	var next := to if to >= 0 else planes[(planes.find(now) + 1) % planes.size()]
	if p and _kit() and next != now and planes.has(next):
		for by: float in [0.0, -0.5, 0.5, -1.0, 1.0]:
			var off := Vector2(by * shift_nudge, 0.0)
			if MDSPlane.is_blocked(room, next, p, off) or by != 0.0 and p.test_move(p.global_transform, off):
				continue
			p.global_position += off
			_kit().set_flag(MDSPlane.FLAG, next)
			shifted.emit(next)
			return true
	shift_refused.emit()
	return false

## After a new room, or being put somewhere else: the player stays in the same plane if the room has it
## and nothing is in the way there, else goes to one where nothing is.
func settle_plane() -> void:
	var p := _player()
	var kit := _kit()
	if not p or not kit or not p.is_inside_tree():
		return
	var room := _room()
	var planes := MDSPlane.planes_of(room)
	var now := get_plane()
	var order: Array[int] = []
	if planes.has(now):
		order.append(now)
	order.append_array(Array(planes))
	for q in order:
		if planes.size() == 1 or not MDSPlane.is_blocked(room, q, p):
			if q != now:
				kit.set_flag(MDSPlane.FLAG, q)
			return

# --- Shadow ---------------------------------------------------------------------------------------

## Leaves the shadow where the player is (one at a time: a new one takes the old one's place).
func place_shadow() -> void:
	var p := _player()
	if not p:
		return
	clear_shadow()
	shadow_position = p.global_position
	shadow_left = shadow_time
	shadow = MDSPlayerShadow.of(p, shadow_color)
	var parent: Node = p.get_parent() if p.get_parent() else p
	parent.add_child(shadow)
	shadow.global_position = shadow_position
	shadow_placed.emit(shadow_position)

## Takes the player back to the shadow, at rest, and the shadow is gone. Returns whether it did.
func return_to_shadow() -> bool:
	var p := _player()
	if not p or not has_shadow():
		return false
	var from := p.global_position
	var to := shadow_position
	clear_shadow()
	p.global_position = to
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	if p.machine.has_state(&"Fall"):
		p.machine.force(&"Fall")
	shadow_returned.emit(from, to)
	return true

## The shadow is gone, if there is one.
func clear_shadow() -> void:
	shadow_position = Vector2.INF
	shadow_left = 0.0
	if is_instance_valid(shadow):
		shadow.queue_free()
	shadow = null

# --- Slowed time -----------------------------------------------------------------------------------

## Slows everything but the player for [member slow_duration] seconds. Returns whether it did.
func start_slow_time() -> bool:
	var p := _player()
	if not p or is_slowing() or cooldown_left > 0.0:
		return false
	slow_left = slow_duration
	_set_scale(slow_scale)
	p.time_factor = 1.0 / slow_scale
	slow_time_started.emit()
	return true

## Time runs as usual again, and the cooldown starts.
func end_slow_time() -> void:
	if slow_left <= 0.0 and is_equal_approx(_player().time_factor if _player() else 1.0, 1.0):
		return
	slow_left = 0.0
	cooldown_left = slow_cooldown
	_set_scale(1.0)
	if _player():
		_player().time_factor = 1.0
	slow_time_ended.emit()

func _set_scale(s: float) -> void:
	var p := _player()
	if p and p.gameplay and p.gameplay.has_method(&"set_base_time_scale"):
		p.gameplay.set_base_time_scale(s)
	else:
		Engine.time_scale = s

func _exit_tree() -> void:
	if is_slowing():
		end_slow_time()
	clear_shadow()
