@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_geyser.svg")
class_name MDSGeyser
extends MDSCurrent
## A column of water, steam or air that shoots up when it is struck: a fountain, a cracked pipe, a vent. It
## lifts the player to its top and holds them there as long as it stands ([member stands]), to jump on from
## there; enemies it catches it throws into the air, hurts and dazes. Then it sinks back, and gathers itself
## for [member rest_time] before it can be struck again. With [member every] it also comes by itself.
## An [MDSGeyser] under another comes along with it: the other jets of the same fountain.
##
## [member MDSCurrent.size] is the column at its highest, centred on the node: its bottom on the floor.
## [member MDSCurrent.runs_when] are the conditions to come at all.

## It was struck, and is about to come.
signal struck
## It shoots up.
signal erupted
## It has sunk back.
signal ended
## It threw [param enemy] into the air.
signal threw(enemy: MDSEnemy)

enum State { RESTING, WARNING, RISING, STANDING, SINKING }

## Seconds from the blow until it comes.
@export_range(0.0, 10.0, 0.05) var warn_time := 0.35
## Seconds it takes to its full height.
@export_range(0.05, 10.0, 0.05) var rise_time := 0.35
## Seconds it stands.
@export_range(0.1, 60.0, 0.1) var stands := 3.2
## Seconds until it can be struck again.
@export_range(0.0, 60.0, 0.1) var rest_time := 1.5
## It comes by itself this many seconds after the last time (0: only when it is struck).
@export_range(0.0, 120.0, 0.1) var every := 0.0
@export_group("Struck")
## Where it can be struck: the middle of that from the node (px).
@export var strike_at := Vector2(0, 144):
	set(v):
		strike_at = v
		queue_redraw()
## How big that is (px; 0: it can't be struck).
@export var strike_size := Vector2(96, 96):
	set(v):
		strike_size = v.max(Vector2.ZERO)
		queue_redraw()
@export_group("Throws")
## Damage to an enemy it throws (0: it isn't hurt).
@export var enemy_damage := 3
## Seconds an enemy it threw is dazed.
@export var stun := 1.8
## How high it throws an enemy (px).
@export var throw_height := 200.0

var state: State = State.RESTING
## How much of its height it has (0 to 1).
var grown := 0.0
var _left := 0.0
var _hit := {}

func _init() -> void:
	size = Vector2(112, 384)
	flow = Vector2(0, -620)
	strength = 5200.0

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	collision_mask |= MDSGameplaySetup.bit("enemy")
	running = false
	_left = every
	if strike_size.x > 0.0 and strike_size.y > 0.0:
		var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, strike_size)
		hb.name = "Struck"
		hb.position = strike_at
		add_child(hb)

## Its conditions only say whether it can come.
func _check() -> void:
	pass

func mds_take_hit(_info: MDSDamageInfo) -> int:
	return 1 if erupt() else 0

## Makes it come (from game code, or a blow). Returns whether it does.
func erupt() -> bool:
	if state != State.RESTING or _left > 0.0 and every <= 0.0 or not runs_when.is_empty() and not (_kit and _kit.are_met(runs_when)):
		return false
	state = State.WARNING
	_left = warn_time
	struck.emit()
	for c in get_children():
		if c is MDSGeyser:
			(c as MDSGeyser).erupt()
	return true

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_left -= delta
	match state:
		State.RESTING:
			if every > 0.0 and _left <= 0.0:
				erupt()
		State.WARNING:
			if _left <= 0.0:
				state = State.RISING
				running = true
				_hit.clear()
				started.emit()
				erupted.emit()
		State.RISING:
			grown = minf(1.0, grown + delta / rise_time)
			if grown >= 1.0:
				state = State.STANDING
				_left = stands
		State.STANDING:
			if _left <= 0.0:
				state = State.SINKING
		State.SINKING:
			grown = maxf(0.0, grown - delta / (rise_time * 1.6))
			if grown <= 0.0:
				running = false
				state = State.RESTING
				_left = every if every > 0.0 else rest_time
				stopped.emit()
				ended.emit()
	if running:
		super(delta)
		_throw()
	queue_redraw()

## Its top now (global y).
func top() -> float:
	return global_position.y + size.y * (0.5 - grown)

## Who is in what there is of it now.
func bodies() -> Array[CharacterBody2D]:
	var y := top() - 8.0
	return super().filter(func(b: CharacterBody2D) -> bool: return MDSRisingGround.body_rect(b).end.y > y)

## Up to its top as it is now; there the player can jump as from the ground.
func _left_to_go(b: Node2D, way: Vector2) -> float:
	if way.y > -0.9:
		return super(b, way)
	var gap := maxf(0.0, MDSRisingGround.body_rect(b).end.y - top())
	var p := b as MDSPlayer
	if p and gap < 40.0:
		p.coyote_left = maxf(p.coyote_left, p.config.coyote_time)
		p.air_dashes_left = p.config.air_dashes
	return gap

## From its top.
func _jumps_out(p: MDSPlayer) -> bool:
	return p.machine != null and p.machine.current is MDSPlayerJumpState and MDSRisingGround.body_rect(p).end.y - top() < 48.0

func _throw() -> void:
	if state == State.SINKING or not monitoring:
		return
	for b in get_overlapping_bodies():
		var en := b as MDSEnemy
		if not en or en.dying or en is MDSBoss or _hit.has(en) or not en.can_process() or MDSPlane.apart(self, en):
			continue
		if MDSRisingGround.body_rect(en).end.y < top():
			continue
		_hit[en] = true
		if enemy_damage > 0 and en.health:
			en.health.apply_damage(MDSDamageInfo.make(enemy_damage, "physical", self))
		if not en.dying:
			en.stun(stun)
		# After the hurt, whose own push would take it back; aside, so that it doesn't fall in again.
		var side := 1.0 if en.global_position.x >= global_position.x else -1.0
		en.velocity = Vector2(side * 160.0, -sqrt(2.0 * maxf(en.gravity, 1.0) * throw_height))
		threw.emit(en)

func _draw() -> void:
	if Engine.is_editor_hint():
		super()
		draw_rect(Rect2(strike_at - strike_size * 0.5, strike_size), Color(0.95, 0.8, 0.45, 0.8), false, 1.0)
	elif grown > 0.0:
		draw_rect(Rect2(-size.x * 0.5, size.y * (0.5 - grown), size.x, size.y * grown), color)
