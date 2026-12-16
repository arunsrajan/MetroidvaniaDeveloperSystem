@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_glide_state.svg")
class_name MDSPlayerFlyState
extends MDSPlayerState
## With [code]fly[/code]: the fly button (action [code]fly[/code]) takes off, from the ground or the
## air, and the player flies in any direction the move keys point
## ([member MDSMovementConfig.fly_speed]), with no gravity. The flight runs out after
## [member MDSMovementConfig.fly_time] seconds ([member MDSPlayer.fly_left]) and the player falls;
## the fly button again ends it sooner, keeping what is left for the next flight. Landing fills it
## again. Flying down onto the ground lands.
##
## Its animations: [member MDSPlayerState.animation] while flying (empty: [code]fly[/code]) and
## [member ending_animation] in the last [member ending_time] seconds of a flight that runs out.

## The input action that takes off and lands.
const ACTION := "fly"

## Played in the last [member ending_time] seconds of the flight (empty: the flying animation).
@export var ending_animation: StringName = &"fly_end"
## Seconds before the flight runs out that [member ending_animation] starts.
@export var ending_time := 0.75

var _time := 0.0
var _ending := false

func _init() -> void:
	required_ability = "fly"
	trigger = Trigger.ANY
	priority = 66

func can_enter() -> bool:
	if not super() or player.in_water() or not player.pressed(ACTION):
		return false
	return player.config.fly_time <= 0.0 or player.fly_left > 0.0

func enter(_previous: StringName, _data: Dictionary) -> void:
	player.buffer.consume(ACTION)
	_time = 0.0
	_ending = false
	if player.is_on_floor():
		player.velocity.y = -player.config.fly_speed * 0.5
	else:
		player.velocity.y = minf(player.velocity.y, 0.0)

## Whether the flight is in its last [member ending_time] seconds.
func is_ending() -> bool:
	return player.config.fly_time > 0.0 and player.fly_left <= ending_time

## Every animation it plays.
func animation_keys() -> Array[StringName]:
	var out: Array[StringName] = [get_animation()]
	if ending_animation != &"" and not ending_animation in out:
		out.append(ending_animation)
	return out

func physics_update(delta: float) -> void:
	if player.pressed(ACTION):
		player.buffer.consume(ACTION)
		go(&"Fall")
		return
	_time += delta
	if player.config.fly_time > 0.0:
		player.fly_left = maxf(0.0, player.fly_left - delta)
	if is_ending() != _ending:
		_ending = is_ending()
		player.show_animation(ending_animation if _ending and ending_animation != &"" else get_animation(), get_animation())
	var dir := Vector2(player.input_x(), player.input_y()).limit_length(1.0)
	if absf(dir.x) > 0.01:
		player.facing = 1 if dir.x > 0.0 else -1
	player.velocity = player.velocity.move_toward(dir * player.config.fly_speed, player.config.fly_accel * delta)
	player.move()
	if player.config.fly_time > 0.0 and player.fly_left <= 0.0:
		go(&"Fall")
		return
	# Flying down (or not up) onto the ground lands, once off it.
	if _time > 0.15 and dir.y >= 0.0 and land_or_fall():
		return
