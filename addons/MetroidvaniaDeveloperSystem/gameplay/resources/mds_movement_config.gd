@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_movement_config.svg")
class_name MDSMovementConfig
extends Resource
## How the player moves ([MDSPlayer]): one feel profile, in px and seconds. MDS rooms are
## 1152 x 648 px by default. The Inspector previews the jump arc these values give (height
## and distance), next to that room size.

@export_group("Run")
@export var max_run_speed := 260.0
## px/s² while running, and while stopping.
@export var ground_accel := 2000.0
@export var ground_decel := 2400.0
@export var air_accel := 1400.0
@export var air_decel := 1000.0
@export_group("Gravity")
@export var gravity := 1500.0
## Falling (going down) is this much heavier, for a snappy arc.
@export var fall_gravity_multiplier := 1.6
@export var max_fall_speed := 700.0
## Near the top of a jump (slower than this, px/s, jump held) gravity is lighter.
@export var apex_threshold := 40.0
@export var apex_gravity_multiplier := 0.5
@export_group("Jump")
@export var jump_velocity := 520.0
## Velocity kept when jump is released early (a short hop).
@export var jump_cut_multiplier := 0.45
## A jump still works this long after running off a ledge.
@export var coyote_time := 0.10
## A jump pressed this long before landing still happens on landing.
@export var jump_buffer_time := 0.12
## Extra jumps in the air, with the double_jump ability.
@export var max_air_jumps := 1
## Nudges the player past a ceiling corner it would bump its head on, up to this many px.
@export var corner_correction_px := 6.0
@export_group("Walls")
@export var wall_slide_speed := 100.0
## Away from the wall (x) and up (y).
@export var wall_jump_velocity := Vector2(300, -500)
## Seconds after a wall jump before steering works again.
@export var wall_jump_lock := 0.15
## The jump up a wall gripped with cling_grip (pressing toward it and jump), px/s upward: each
## press jumps the player up the wall, and it grips again where the jump tops out. Under
## [member gravity] it rises about speed² / (2 × gravity) px (480: about 77 px).
@export var cling_hop_velocity := 480.0
## How far out from the wall the jump up a gripped wall arcs, px (0: straight up): out from the
## wall at first, the farthest halfway up, and back against it at the top, where the grip takes hold.
@export var cling_hop_arc := 24.0
## On: a wall touched in the air is gripped at once (jump onto it and stick). Off: only while
## pressing toward it.
@export var cling_on_touch := true
## Down a wall gripped with cling_grip when nothing is pressed, px/s (0: it holds still).
@export var cling_slide_speed := 60.0
## Down a wall gripped with cling_grip with down held, px/s.
@export var cling_fast_slide_speed := 280.0
## Seconds a cling grip holds before it tires and slides down (0: it never tires).
@export var cling_time := 0.0
## Kicking off a wall gripped with cling_grip and no wall_jump: away from the wall (x) and up (y).
@export var cling_jump_velocity := Vector2(240, -460)
@export_group("Wall run")
## With wall_run: up a wall at this speed, px/s, pressing toward it in a jump. It slows to nothing
## over [member wall_run_time] (480 and 0.45 s: about 110 px up).
@export var wall_run_speed := 480.0
## Seconds a wall run lasts, slowing all the way. One run up a wall, and one along a
## [MDSRunWall], each time the player lands or grips.
@export var wall_run_time := 0.45
## Along a [MDSRunWall] (the back wall over a pit), px/s.
@export var wall_run_side_speed := 330.0
## The run along a [MDSRunWall]: how long it holds up before the player drops off, in seconds.
@export var wall_run_side_time := 1.1
## Kicking off a wall run with jump and no wall_jump: away from the wall (x) and up (y). Off a
## [MDSRunWall] the x goes on in the way the run went.
@export var wall_run_kick := Vector2(300, -460)
@export_group("Dash and slide")
@export var dash_speed := 600.0
@export var dash_time := 0.16
@export var dash_cooldown := 0.35
## Dashes in the air before landing again, with air_dash.
@export var air_dashes := 1
@export var slide_speed := 400.0
@export var slide_time := 0.35
@export_group("Climb, swim, glide")
@export var climb_speed := 140.0
@export var swim_speed := 180.0
## Gravity in water: sinking without the swim ability, drifting with it.
@export var swim_gravity := 300.0
@export var glide_fall_speed := 80.0
@export_group("Fly")
## Seconds of flight before it runs out and the player falls (0: no limit). What is left of it
## carries over to the next flight; landing fills it again.
@export var fly_time := 3.0
## Flying speed, px/s, in any direction.
@export var fly_speed := 240.0
## px/s² while flying, speeding up and slowing down.
@export var fly_accel := 1400.0
@export_group("Grapple and pound")
@export var grapple_range := 260.0
@export var grapple_pull_speed := 700.0
@export var ground_pound_speed := 900.0
@export_group("Swing")
## How near a [MDSSwingPoint] the hands must come for the player to catch it, px.
@export var swing_catch := 28.0
## Push on a swing from left and right held, rad/s².
@export var swing_pump := 5.0
## Loss of a swing's speed each second (0: none).
@export_range(0.0, 1.0) var swing_damping := 0.15
## Furthest a swing goes from straight down, degrees.
@export_range(10.0, 175.0) var swing_max_angle := 120.0
## Furthest a rope goes from straight down, degrees (past level a rope would go slack).
@export_range(10.0, 175.0) var swing_rope_max_angle := 80.0
## Upward push on letting go of a swing with jump, px/s, added to the swing's own speed.
@export var swing_jump_boost := 320.0
## Seconds after letting go before a swing catches the player again.
@export var swing_regrab_time := 0.3
@export_group("Floors")
## Steepest floor walked on (degrees).
@export_range(0.0, 89.0) var max_floor_angle := 45.0
@export var floor_snap_length := 8.0

## How high a full jump goes (px): rising at [member jump_velocity] under [member gravity], the
## lighter gravity near the apex taken into account.
func jump_height() -> float:
	var v := jump_velocity
	var a := clampf(apex_threshold, 0.0, v)
	# Up to the apex band at full gravity, through it at the apex gravity.
	return (v * v - a * a) / (2.0 * gravity) + (a * a) / (2.0 * gravity * maxf(apex_gravity_multiplier, 0.01))

## The upward speed (px/s) that rises [param height] px under [member gravity] (jump not held):
## what an [MDSSpring] launches with.
func launch_velocity(height: float) -> float:
	return sqrt(2.0 * gravity * maxf(height, 0.0))

## Seconds from take-off to the apex of a full jump.
func rise_time() -> float:
	var a := clampf(apex_threshold, 0.0, jump_velocity)
	return (jump_velocity - a) / gravity + a / (gravity * maxf(apex_gravity_multiplier, 0.01))

## Seconds from the apex back down to the take-off height.
func fall_time() -> float:
	return sqrt(2.0 * jump_height() / (gravity * fall_gravity_multiplier))

## How far a full jump at full speed goes (px), landing at the take-off height.
func jump_distance() -> float:
	return max_run_speed * (rise_time() + fall_time())

## Points of a full jump at full speed from (0, 0), every [param step] seconds (up is negative y).
func jump_arc(step := 1.0 / 30.0) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2.ZERO])
	var p := Vector2.ZERO
	var v := Vector2(max_run_speed, -jump_velocity)
	for i in 400:
		var g := gravity
		if v.y > 0.0:
			g *= fall_gravity_multiplier
		elif absf(v.y) < apex_threshold:
			g *= apex_gravity_multiplier
		v.y = minf(v.y + g * step, max_fall_speed)
		p += v * step
		pts.append(p)
		if p.y >= 0.0 and v.y > 0.0:
			break
	return pts
