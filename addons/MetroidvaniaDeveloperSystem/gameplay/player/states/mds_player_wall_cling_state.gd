@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_wall_cling_state.svg")
class_name MDSPlayerWallClingState
extends MDSPlayerState
## With [code]cling_grip[/code]: a wall touched in the air is gripped (jump onto it and stick; with
## [member MDSMovementConfig.cling_on_touch] off, only while pressing toward it). A jump press while pressing toward the wall jumps the player up it
## ([member MDSMovementConfig.cling_hop_velocity]) in an arc out from the wall and back
## ([member MDSMovementConfig.cling_hop_arc] px out), and it grips again where the jump tops out;
## jumping past the wall's top hops up onto it. Otherwise the player slides down
## ([member MDSMovementConfig.cling_slide_speed]), faster with down held
## ([member MDSMovementConfig.cling_fast_slide_speed]). A jump press while not pressing toward
## the wall kicks off (a wall jump with [code]wall_jump[/code], else
## [member MDSMovementConfig.cling_jump_velocity]); pressing away lets go. With
## [member MDSMovementConfig.cling_time] above 0 the grip tires after that many seconds and the
## player slides down instead of jumping up, until it lands or lets go.
## Gripping gives back the air dashes and air jumps, as a ledge does.
##
## Its animations: [member MDSPlayerState.animation] while gripping (empty: [code]wall_cling[/code]),
## [member climb_animation] while jumping up and [member slide_animation] while sliding; one a
## character lacks plays the grip's.

func _init() -> void:
	required_ability = "cling_grip"
	trigger = Trigger.AIR
	priority = 32

## Played while jumping up the wall (empty: the grip's animation).
@export var climb_animation: StringName = &"wall_climb"
## Played while sliding down (empty: the grip's animation).
@export var slide_animation: StringName = &"wall_cling_slide"

## Which side the wall gripped is on (-1 left, 1 right).
var side := 0
## When (ms, [method Time.get_ticks_msec]) the wall can be gripped again after letting go or
## kicking off.
var regrip_at := 0
## Seconds held on the wall since the player last stood or gripped afresh.
var held := 0.0
## What the player does on the wall: [code]&"grip"[/code], [code]&"climb"[/code] (jumping up it)
## or [code]&"slide"[/code].
var doing: StringName = &"grip"

## Seconds after letting go before gripping again, so a kick off or a drop isn't caught at once.
const REGRIP_TIME := 0.2
## With [member MDSMovementConfig.cling_on_touch] off: pressing toward the wall while still rising
## faster than this (px/s) doesn't grip yet, so a jump beside a wall isn't cut short.
const RISE_LIMIT := -120.0
## Seconds the hop over a wall's top carries on before steering works again.
const HOP_TIME := 0.2

func can_enter() -> bool:
	if not super() or player.is_on_floor() or Time.get_ticks_msec() < regrip_at or player.in_water():
		return false
	var s := player.wall_side()
	if s == 0:
		return false
	if player.config.cling_on_touch:
		# Not while pressing away from it.
		return signf(player.input_x()) != -s
	return signf(player.input_x()) == s and player.velocity.y >= RISE_LIMIT

func enter(_previous: StringName, _data: Dictionary) -> void:
	side = player.wall_side()
	player.facing = side
	player.velocity = Vector2.ZERO
	held = 0.0
	doing = &""
	# The jump that leapt onto the wall doesn't kick off it again.
	player.buffer.consume("jump")
	player.air_dashes_left = player.config.air_dashes
	player.air_jumps_left = player.config.max_air_jumps if player.has_ability("double_jump") else 0

## Whether the grip has tired ([member MDSMovementConfig.cling_time]).
func is_tired() -> bool:
	return player.config.cling_time > 0.0 and held >= player.config.cling_time

## Seconds since the jump up the wall began, and its speed out from the wall at the start (px/s):
## it slows to 0 halfway up and comes back by the top.
var _hop_time := 0.0
var _hop_out := 0.0

## Whether the player is jumping up the wall now (still rising from a jump press toward it).
func is_climbing() -> bool:
	return doing == &"climb"

## Whether a jump press toward the wall jumps up it now: the grip not tired.
func can_hop() -> bool:
	return not is_tired()

func physics_update(delta: float) -> void:
	held += delta
	var toward := signf(player.input_x()) == side
	var rising := doing == &"climb" and player.velocity.y < 0.0
	if player.pressed("jump"):
		player.buffer.consume("jump")
		if not toward:
			_kick_off()
			return
		if can_hop():
			# Toward the wall a jump press jumps up it, in an arc out and back.
			player.velocity.y = -player.config.cling_hop_velocity
			_hop_time = 0.0
			var rise_time := player.config.cling_hop_velocity / maxf(player.config.gravity, 1.0)
			_hop_out = 4.0 * maxf(player.config.cling_hop_arc, 0.0) / maxf(rise_time, 0.01)
			rising = true
			player.jumped.emit()
	if rising:
		_hop(delta)
		return
	var vy := 0.0
	var now := &"grip"
	if is_tired():
		vy = player.config.wall_slide_speed
		now = &"slide"
	elif player.input_y() > 0.3:
		vy = player.config.cling_fast_slide_speed
		now = &"slide"
	else:
		vy = player.config.cling_slide_speed
		now = &"slide" if vy > 0.0 else &"grip"
	_show(now)
	player.velocity = Vector2(side * 60.0, vy)
	player.move()
	if land_or_fall():
		return
	if signf(player.input_x()) == -side:
		_let_go()
		return
	if not player.touching_wall(side):
		_let_go()

## One step of the jump up the wall: out from it and back in an arc, under gravity. At its top
## the player is back against the wall and grips; past the wall's top it hops up onto it.
func _hop(delta: float) -> void:
	var rise_time := player.config.cling_hop_velocity / maxf(player.config.gravity, 1.0)
	_hop_time += delta
	var vy := player.velocity.y + player.config.gravity * delta
	# Away from the wall at first, slowing, then back: out and in again by the top.
	var vx := -side * _hop_out * (1.0 - 2.0 * minf(_hop_time / maxf(rise_time, 0.01), 1.0))
	var now := &"slide" if is_tired() else &"climb"
	_show(now)
	player.velocity = Vector2(vx, vy)
	player.move()
	if land_or_fall():
		return
	if signf(player.input_x()) == -side:
		_let_go()
		return
	var reach := maxf(player.config.cling_hop_arc, 0.0) + 8.0
	if not player.test_move(player.global_transform, Vector2(side * reach, 0.0)):
		# Jumped past the top: up and over onto it.
		player.velocity = Vector2(side * player.config.max_run_speed * 0.6, minf(vy, -player.config.cling_hop_velocity * 0.5))
		player.steer_lock_left = HOP_TIME
		_let_go()
		return
	if vy >= 0.0:
		# The top of the jump: back against the wall, gripping it.
		player.move_and_collide(Vector2(side * reach, 0.0))
		player.velocity = Vector2.ZERO
		_show(&"grip")

## Every animation it plays.
func animation_keys() -> Array[StringName]:
	var out: Array[StringName] = [get_animation()]
	for k in [climb_animation, slide_animation]:
		if k != &"" and not k in out:
			out.append(k)
	return out

func _show(now: StringName) -> void:
	if now == doing:
		return
	doing = now
	var key := get_animation()
	if now == &"climb" and climb_animation != &"":
		key = climb_animation
	elif now == &"slide" and slide_animation != &"":
		key = slide_animation
	player.show_animation(key, get_animation())

func _kick_off() -> void:
	regrip_at = Time.get_ticks_msec() + int(REGRIP_TIME * 1000.0)
	if player.has_ability("wall_jump") and machine.has_node(^"WallJump"):
		machine.force(&"WallJump", {"side": side})
		return
	var v := player.config.cling_jump_velocity
	player.velocity = Vector2(-side * v.x, v.y)
	player.facing = -side
	player.steer_lock_left = player.config.wall_jump_lock
	player.buffer.consume("jump")
	player.jumped.emit()
	go(&"Fall")

func _let_go() -> void:
	regrip_at = Time.get_ticks_msec() + int(REGRIP_TIME * 1000.0)
	go(&"Fall")
