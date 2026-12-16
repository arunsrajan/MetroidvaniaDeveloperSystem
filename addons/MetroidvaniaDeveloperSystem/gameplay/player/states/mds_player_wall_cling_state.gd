@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_wall_cling_state.svg")
class_name MDSPlayerWallClingState
extends MDSPlayerState
## With [code]cling_grip[/code]: in the air against a wall, pressing toward it, the player grips the
## wall and holds still on it. Up and down climb it ([member MDSMovementConfig.wall_climb_speed]);
## climbing past its top hops up onto it. Jump kicks off (a wall jump with [code]wall_jump[/code],
## else [member MDSMovementConfig.cling_jump_velocity]); pressing away lets go. With
## [member MDSMovementConfig.cling_time] above 0 the grip tires after that many seconds and the
## player slides down instead of climbing up, until it lands or lets go.
## Gripping gives back the air dashes and air jumps, as a ledge does.

func _init() -> void:
	required_ability = "cling_grip"
	trigger = Trigger.AIR
	priority = 32

## Which side the wall gripped is on (-1 left, 1 right).
var side := 0
## When (ms, [method Time.get_ticks_msec]) the wall can be gripped again after letting go or
## kicking off.
var regrip_at := 0
## Seconds held on the wall since the player last stood or gripped afresh.
var held := 0.0

## Seconds after letting go before gripping again, so a kick off or a drop isn't caught at once.
const REGRIP_TIME := 0.2
## Pressing toward the wall while still rising faster than this (px/s) doesn't grip yet, so a
## jump beside a wall isn't cut short.
const RISE_LIMIT := -120.0
## Seconds the hop over a wall's top carries on before steering works again.
const HOP_TIME := 0.2

func can_enter() -> bool:
	if not super() or player.is_on_floor() or Time.get_ticks_msec() < regrip_at or player.velocity.y < RISE_LIMIT:
		return false
	var s := player.wall_side()
	return s != 0 and signf(player.input_x()) == s

func enter(_previous: StringName, _data: Dictionary) -> void:
	side = player.wall_side()
	player.facing = side
	player.velocity = Vector2.ZERO
	held = 0.0
	player.air_dashes_left = player.config.air_dashes
	player.air_jumps_left = player.config.max_air_jumps if player.has_ability("double_jump") else 0

## Whether the grip has tired ([member MDSMovementConfig.cling_time]).
func is_tired() -> bool:
	return player.config.cling_time > 0.0 and held >= player.config.cling_time

func physics_update(delta: float) -> void:
	held += delta
	var climb := player.input_y()
	var vy := 0.0
	if is_tired():
		vy = player.config.wall_slide_speed
	elif absf(climb) > 0.3:
		vy = signf(climb) * player.config.wall_climb_speed
	player.velocity = Vector2(side * 60.0, vy)
	player.move()
	if player.pressed("jump"):
		_kick_off()
		return
	if land_or_fall():
		return
	if signf(player.input_x()) == -side:
		_let_go()
		return
	if not player.touching_wall(side):
		if climb < -0.3:
			# Climbed past the top: up and over onto it.
			player.velocity = Vector2(side * player.config.max_run_speed * 0.6, -player.config.wall_climb_speed * 2.0)
			player.steer_lock_left = HOP_TIME
		_let_go()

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
