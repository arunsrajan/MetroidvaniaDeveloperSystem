@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_toppling.svg")
class_name MDSToppling
extends MDSPlatform
## Something tall that stands at the back of the player's way, a cracked column, a statue, a dead tree,
## and falls across it when it is struck: it shakes for [member warn_time], falls in [member fall_time],
## hurts whoever is under it as it lands, enemies most ([member enemy_damage]), and then lies there as a
## low wall: solid, to jump over or stand on, and what charges runs into it. What stood in its way is
## pushed out to its side.
##
## [member size] is what of it lies across the way, seen from the side, centred on the node: put the node
## where it will lie, on the floor. While it stands it is in nobody's way. An [MDSRewindable] under it
## stands it up again, to be felled once more. Nothing of it is saved: whoever comes back finds it standing.
##
## In MDS 2.5D an [code]MDS25DObject[/code] under it that names a [code]part[/code] of the room's 3D scene
## tips that part toward the camera about its origin ([member fall_angle]): make it standing, its origin
## where its foot breaks.

## It was struck, and is about to fall.
signal struck
## It has come down and lies across the way.
signal toppled
## It stands again.
signal stood_up

enum State { STANDING, SHAKING, FALLING, LYING, RISING }

## Seconds it shakes before it falls: the time to get out from under it.
@export_range(0.0, 5.0, 0.05, "or_greater") var warn_time := 0.35
## Seconds it falls.
@export_range(0.05, 5.0, 0.05, "or_greater") var fall_time := 0.6
## How far it tips (degrees; MDS 2.5D): 90 lies level, more with its top lower than its foot.
@export_range(10.0, 120.0, 0.5) var fall_angle := 90.0
## Where it can be struck while it stands: this big, from the bottom of [member size] up, in its middle.
@export var strike_size := Vector2(96, 128):
	set(v):
		strike_size = v.max(Vector2(8, 8))
		queue_redraw()
@export_group("Hurts")
## Damage to the player under it (0: none).
@export var damage := 1
## Damage to an enemy under it (0: none).
@export var enemy_damage := 5
## How high above the floor it still hits as it lands (px).
@export var hit_height := 128.0
## Shakes the camera this much as it lands (px; 0: not at all).
@export_range(0.0, 40.0, 0.5) var camera_shake := 7.0

var state: State = State.STANDING
var _left := 0.0
var _whole := 1.0 ## seconds the present state takes in all
var _hitbox: MDSHitbox

## How fast what stands in its way is pushed aside (px/s).
const PUSH := 700.0

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	set_meta(MDSInDepth.LEAN, 0.0)
	var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, strike_size)
	hb.name = "Strike"
	hb.position.y = (size.y - strike_size.y) * 0.5
	add_child(hb)
	var a := MDSAttackData.make("topple", damage)
	a.knockback = Vector2(320, -260)
	_hitbox = MDSHitbox.make(MDSHitbox.Team.HAZARD, Vector2(size.x, hit_height), a)
	_hitbox.name = "Falls"
	_hitbox.position.y = (size.y - hit_height) * 0.5
	_hitbox.hits_enemies = enemy_damage > 0
	_hitbox.enemy_damage = enemy_damage
	_hitbox.strikes_objects = true
	_hitbox.active = false
	add_child(_hitbox)
	solid = false
	_fit_shape()

## A blow brings it down.
func mds_take_hit(_info: MDSDamageInfo) -> int:
	if state != State.STANDING:
		return 0
	_enter(State.SHAKING, warn_time)
	struck.emit()
	return 1

## Brings it down without a blow (from game code).
func topple() -> void:
	mds_take_hit(null)

func mds_can_rewind() -> bool:
	return state == State.LYING

## Stands it up again within [param seconds] ([MDSRewindable]).
func mds_rewind(seconds: float) -> void:
	if state == State.LYING:
		_hitbox.active = false
		set_solid(false)
		_enter(State.RISING, seconds)

func _enter(to: State, seconds: float) -> void:
	state = to
	_whole = maxf(seconds, 0.01)
	_left = _whole

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or state == State.STANDING:
		return
	_left -= delta
	if state == State.LYING:
		if _left <= 0.0:
			_hitbox.active = false
		if not solid:
			_push_out(delta)
		return
	var done := clampf(1.0 - _left / _whole, 0.0, 1.0)
	match state:
		State.SHAKING:
			_lean(0.012 * sin(done * _whole * 70.0) + 0.03 * done)
			if _left <= 0.0:
				_hitbox.reset_hits()
				_enter(State.FALLING, fall_time)
		State.FALLING:
			# Slowly at first, as what falls over does.
			_lean(lerpf(0.03, deg_to_rad(fall_angle), done * done * done))
			_hitbox.active = _left <= 0.1
			if _left <= 0.0:
				_land()
		State.RISING:
			_lean(deg_to_rad(fall_angle) * (1.0 - smoothstep(0.0, 1.0, done)))
			if _left <= 0.0:
				state = State.STANDING
				stood_up.emit()
	queue_redraw()

func _land() -> void:
	# It still hits for a moment, who came under it just now.
	_enter(State.LYING, 0.06)
	_lean(deg_to_rad(fall_angle))
	var cam := get_viewport().get_camera_2d()
	if camera_shake > 0.0 and cam and cam.has_method(&"shake"):
		cam.call(&"shake", camera_shake, 0.3)
	_push_out(0.0)
	toppled.emit()

func _lean(to: float) -> void:
	set_meta(MDSInDepth.LEAN, to)

## Pushes who is in its way out to the nearer side, or to the other where that is shut; it is solid once
## nobody is.
func _push_out(delta: float) -> void:
	var r := Rect2(global_position - size * 0.5, size).grow(-1.0)
	var clear := true
	for g: StringName in [&"player", &"enemy"]:
		for n in get_tree().get_nodes_in_group(g):
			var b := n as CharacterBody2D
			if not b or b is MDSEnemy and (b as MDSEnemy).dying or not b.can_process():
				continue
			var body := MDSRisingGround.body_rect(b)
			if not body.intersects(r):
				continue
			clear = false
			var left := body.end.x - r.position.x + 1.0
			var right := r.end.x - body.position.x + 1.0
			var way := -left if left < right else right
			if b.test_move(b.global_transform, Vector2(way, 0)):
				way = right if left < right else -left
			b.move_and_collide(Vector2(clampf(way, -PUSH * delta, PUSH * delta), 0))
	if clear:
		set_solid(true)

func platform_kind() -> String:
	return "toppling"

## It is there only once it is felled, so nothing counts on it.
func room_check_floors() -> Array:
	return []

func _draw() -> void:
	var r := get_effect_rect()
	var there := state == State.LYING
	if there:
		draw_rect(r, color)
		return
	draw_rect(r, Color(color, 0.4), false, 1.0)
	# Standing behind the way, or falling.
	var tall := maxf(strike_size.y, size.y * 2.0)
	var up := maxf(tall * cos(absf(float(get_meta(MDSInDepth.LEAN, 0.0)))), size.y)
	draw_rect(Rect2(-size.x * 0.5, size.y * 0.5 - up, size.x, up), Color(color, 0.55))
	if Engine.is_editor_hint():
		draw_rect(Rect2(-strike_size.x * 0.5, size.y * 0.5 - strike_size.y, strike_size.x, strike_size.y), Color(0.95, 0.8, 0.45, 0.7), false, 1.0)
