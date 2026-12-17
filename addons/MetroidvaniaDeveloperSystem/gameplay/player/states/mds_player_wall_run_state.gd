@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_wall_run_state.svg")
class_name MDSPlayerWallRunState
extends MDSPlayerState
## With [code]wall_run[/code]: a run on a wall, two ways.
##
## - Up a wall: jumping beside a wall while pressing toward it runs up it
##   ([member MDSMovementConfig.wall_run_speed]), slowing to nothing over
##   [member MDSMovementConfig.wall_run_time]. Running past the wall's top hops up onto it.
## - Along a [MDSRunWall] (a stretch of back wall over a pit): jumping into it while pressing left
##   or right runs along it ([member MDSMovementConfig.wall_run_side_speed]) for
##   [member MDSMovementConfig.wall_run_side_time] seconds, holding up, then drops off.
##
## Jump kicks off (a wall jump with [code]wall_jump[/code], else
## [member MDSMovementConfig.wall_run_kick]); pressing away lets go. There is one run up a wall
## and one along a run wall each time the player lands, grips or swings; a run up the wall across
## (the other side) is always there, so two walls close together are climbed by running and
## kicking from one to the other. After a run up a wall ends, the other wall moves (cling grip,
## wall slide) take over.
##
## Its animations: [member MDSPlayerState.animation] up a wall (empty: [code]wall_run[/code]) and
## [member side_animation] along a run wall; one a character lacks plays the nearest it has.

func _init() -> void:
	required_ability = "wall_run"
	trigger = Trigger.AIR
	priority = 34

## Played while running along an [MDSRunWall] (empty: the run up a wall's).
@export var side_animation: StringName = &"wall_run_side"

enum Mode { UP, SIDE }

## Along a run wall: the share of the run spent climbing toward the wall's middle, and the
## fastest climb (pixels a second).
const LANE_SHARE := 0.5
const LANE_CLIMB := 260.0

## Up a wall or along a run wall.
var mode: Mode = Mode.UP
## Up a wall: the wall's side (-1 left, 1 right). Along a run wall: the way it runs.
var side := 0
## The run up a wall and the run along a run wall are used up (until a landing, a grip or a swing).
var up_used := false
var side_used := false
## Along a run wall: the wall being run along.
var run_wall: MDSRunWall
## The side of the last wall run up (a wall on the other side can be run up at once).
var last_side := 0
## Seconds into the run.
var time := 0.0

## Hopping over a wall's top: up (px/s) and toward it.
const HOP := Vector2(220.0, -340.0)
## Against the wall while running up it, px/s (keeps the wall touched).
const PRESS := 60.0
## States that give the runs back, as landing does.
const REFILLS: Array[StringName] = [&"WallCling", &"LedgeGrab", &"Swing", &"Climb", &"Grapple"]

var _bound := false

func _bind() -> void:
	if _bound or not player:
		return
	_bound = true
	player.landed.connect(refill)
	player.state_changed.connect(func(_from: StringName, to: StringName) -> void:
		if to in REFILLS:
			refill())

## Gives both runs back.
func refill() -> void:
	up_used = false
	side_used = false
	last_side = 0

func can_enter() -> bool:
	if not super() or player.is_on_floor() or player.in_water():
		return false
	_bind()
	return _mode_now() >= 0

## The run that can start now (a [enum Mode]), or -1.
func _mode_now() -> int:
	var s := player.wall_side()
	if s != 0 and signf(player.input_x()) == s and player.velocity.y < 0.0 and (not up_used or s != last_side):
		return Mode.UP
	if not side_used and absf(player.input_x()) > 0.5 and MDSRunWall.at_point(player.get_tree(), player.global_position):
		return Mode.SIDE
	return -1

func enter(_previous: StringName, _data: Dictionary) -> void:
	_bind()
	mode = Mode.SIDE if _mode_now() == Mode.SIDE else Mode.UP
	time = 0.0
	if mode == Mode.UP:
		side = player.wall_side()
		last_side = side
		up_used = true
		player.velocity = Vector2(side * PRESS, -player.config.wall_run_speed)
	else:
		side = 1 if player.input_x() > 0.0 else -1
		side_used = true
		run_wall = MDSRunWall.at_point(player.get_tree(), player.global_position)
		player.velocity = Vector2(side * player.config.wall_run_side_speed, -60.0)
		player.show_animation(side_animation, get_animation())
	player.facing = side
	# Running gives back an air dash, as a wall does.
	player.air_dashes_left = player.config.air_dashes

func animation_keys() -> Array[StringName]:
	var out: Array[StringName] = [get_animation()]
	if side_animation != &"" and side_animation != get_animation():
		out.append(side_animation)
	return out

func physics_update(delta: float) -> void:
	time += delta
	if mode == Mode.UP:
		_run_up()
	else:
		_run_along()

func _run_up() -> void:
	var share := 1.0 - time / maxf(player.config.wall_run_time, 0.01)
	player.velocity = Vector2(side * PRESS, -player.config.wall_run_speed * maxf(share, 0.0))
	player.move()
	if player.pressed("jump"):
		_kick(-side)
		return
	if not _chest_on_wall():
		# The chest past the top (the feet may still touch): up and over onto it.
		player.velocity = Vector2(side * HOP.x, HOP.y)
		player.steer_lock_left = 0.2
		go(&"Fall")
		return
	if share <= 0.0 or player.is_on_ceiling() or signf(player.input_x()) == -side:
		go(&"Fall")
		player.try_air_moves()

## Whether the wall is still beside the player's middle (its wall ray), not only its feet.
func _chest_on_wall() -> bool:
	var r := player.wall_check_right if side > 0 else player.wall_check_left
	if not r:
		return player.touching_wall(side)
	r.force_raycast_update()
	return r.is_colliding()

func _run_along() -> void:
	var t := time / maxf(player.config.wall_run_side_time, 0.01)
	var vy := lerpf(-60.0, 160.0, minf(t, 1.0))
	if is_instance_valid(run_wall) and t < LANE_SHARE:
		# Caught low on it, the run climbs onto the wall's middle first, then holds up and sags.
		var lane := run_wall.get_global_rect().get_center().y
		vy = minf(vy, clampf((lane - player.global_position.y) * 6.0, -LANE_CLIMB, 0.0))
	player.velocity = Vector2(side * player.config.wall_run_side_speed, vy)
	player.move()
	if land_or_fall():
		return
	if player.pressed("jump"):
		_kick(side)
		return
	if t >= 1.0 or player.is_on_wall() or signf(player.input_x()) == -side or not MDSRunWall.overlapping(player.get_tree(), Rect2(player.global_position - player.body_size * 0.5, player.body_size)):
		go(&"Fall")

## Off the wall, up and toward [param away].
func _kick(away: int) -> void:
	if mode == Mode.UP and player.has_ability("wall_jump") and machine.has_node(^"WallJump"):
		machine.force(&"WallJump", {"side": side})
		return
	var v := player.config.wall_run_kick
	player.velocity = Vector2(v.x * away, v.y)
	player.facing = away
	player.steer_lock_left = player.config.wall_jump_lock
	player.buffer.consume("jump")
	player.jumped.emit()
	if machine.has_node(^"Jump"):
		machine.force(&"Jump", {"keep_velocity": true})
	else:
		go(&"Fall")
