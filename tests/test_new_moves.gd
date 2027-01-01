extends "res://tests/move_arena.gd"
## The moves added for the library: a beam aims and sweeps, a wave runs the floor, a thrown blade
## comes back, orbs circle then fly, wind moves the player but not through a wall, a trail is left
## behind a dash, a burrow comes up under the player, homing shots turn, and all of them go when
## the fight is cut short.

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	await _beam()
	await _wave()
	await _throw()
	await _orbit()
	await _wind()
	await _trail()
	await _burrow()
	await _homing()
	await _cleared()
	clear_stage()
	await get_tree().process_frame

func _ctx(e: MDSEnemy) -> MDSMoveContext:
	var ctx := MDSMoveContext.new(e)
	ctx.arena = ROOM
	return ctx

func _beam() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var beam := MDSMoveBeam.of(MDSMoveBeam.Aim.AT_PLAYER, 1400.0, 0.3, 0.3)
	var frames := await run_move(beam, ctx, 200)
	check(frames < 60, "a beam ends after its warning and burn (%d frames)" % frames)
	check(player_hits > 0, "a beam at the player hits")
	await physics_frames(2)
	check(count(MDSCombatZone) == 0, "the beam is gone after")
	# A sweep turns while it burns.
	var sweep := MDSMoveBeam.of(MDSMoveBeam.Aim.ANGLE, 800.0, 0.1, 0.5, 60.0)
	sweep.angle = -60.0
	var turns: Array[float] = []
	await run_move(sweep, ctx, 200, func() -> void:
		for c in stage.get_children():
			if c is MDSCombatZone and not c.is_queued_for_deletion():
				turns.append((c as Node2D).global_rotation))
	check(turns.size() > 2 and absf(rad_to_deg(angle_difference(turns[0], turns[-1]))) > 40.0, "a sweep turns (%s)" % [turns.slice(0, 1) + turns.slice(-1)])

func _wave() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var wave := MDSMoveWave.of(MDSMoveWave.From.SELF, 900.0, Vector2(60, 90))
	wave.telegraph = 0.1
	var most := [0]
	var frames := await run_move(wave, ctx, 300, func() -> void: most[0] = maxi(most[0], count(MDSCombatZone)))
	check(most[0] == 2, "a wave both ways is two (%d)" % most[0])
	check(frames < 200, "the waves reach the walls and end (%d frames)" % frames)
	check(player_hits > 0, "a wave along the floor hits a player on it")
	await physics_frames(2)
	check(count(MDSCombatZone) == 0, "the waves are gone after")
	# From the walls, inward.
	var walls := MDSMoveWave.of(MDSMoveWave.From.ARENA_WALLS, 600.0, Vector2(50, 200))
	walls.telegraph = 0.0
	walls.begin(ctx)
	var xs: Array[float] = []
	for c in stage.get_children():
		if c is MDSCombatZone:
			xs.append((c as Node2D).global_position.x)
	for i in 20:
		ctx.step(walls, 1.0 / 60.0)
		await get_tree().physics_frame
	var after: Array[float] = []
	for c in stage.get_children():
		if c is MDSCombatZone and not c.is_queued_for_deletion():
			after.append((c as Node2D).global_position.x)
	walls.end(ctx)
	xs.sort()
	after.sort()
	check(xs.size() == 2 and after.size() == 2 and after[0] > xs[0] + 100.0 and after[1] < xs[1] - 100.0, "walls close in (%s → %s)" % [xs, after])

func _throw() -> void:
	await make_stage(Vector2(300, FLOOR_Y - 40.0))
	var e := holder()
	e.facing = -1
	await physics_frames(1)
	var ctx := _ctx(e)
	var blade := MDSMoveThrow.of(MDSMoveThrow.Aim.FORWARD, 900.0, 400.0, 0.2)
	blade.windup = 0.05
	var far := [0.0]
	var frames := await run_move(blade, ctx, 400, func() -> void:
		for c in stage.get_children():
			if c is MDSReturnShot:
				far[0] = maxf(far[0], (c as Node2D).global_position.distance_to(e.global_position)))
	check(far[0] > 350.0 and far[0] < 520.0, "it flies out its distance (%.0f)" % far[0])
	check(frames < 300, "it waits for it to come back (%d frames)" % frames)
	await physics_frames(2)
	check(count(MDSReturnShot) == 0, "and it is caught")
	# A thrower gone: the blade goes too.
	var again := MDSMoveThrow.of(MDSMoveThrow.Aim.FORWARD, 300.0, 1000.0, 1.0)
	again.windup = 0.0
	again.begin(ctx)
	for i in 3:
		ctx.step(again, 1.0 / 60.0)
		await get_tree().physics_frame
	check(count(MDSReturnShot) == 1, "a blade is out")
	e.queue_free()
	await physics_frames(3)
	check(count(MDSReturnShot) == 0, "it goes with its thrower")

func _orbit() -> void:
	await make_stage(Vector2(700, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var orbs := MDSMoveOrbit.of(4, MDSMoveOrbit.Launch.AT_PLAYER, 0.5, 100.0)
	orbs.begin(ctx)
	ctx.step(orbs, 1.0 / 60.0)
	var near := 0
	for c in stage.get_children():
		if c is MDSBossShot and absf((c as Node2D).global_position.distance_to(e.global_position) - 100.0) < 4.0:
			near += 1
	check(near == 4, "four orbs circle it (%d)" % near)
	var frames := 0
	var flying := 0
	while frames < 300 and ctx.step(orbs, 1.0 / 60.0) == MDSMove.Status.RUNNING:
		frames += 1
		await get_tree().physics_frame
		var now := 0
		for c in stage.get_children():
			if c is MDSBossShot and not c.is_queued_for_deletion() and (c as MDSBossShot).velocity.x < -100.0:
				now += 1
		flying = maxi(flying, now)
	orbs.end(ctx)
	check(flying >= 3, "they fly at the player (%d)" % flying)
	await physics_frames(40)
	check(player_hits > 0, "and hit")

func _wind() -> void:
	await make_stage(Vector2(700, FLOOR_Y - 32.0))
	var e := holder()
	await physics_frames(2)
	var ctx := _ctx(e)
	var from := player.global_position.x
	var gust := MDSMoveWind.of(600.0, false, 0.5)
	gust.windup = 0.0
	await run_move(gust, ctx, 120)
	check(player.global_position.x < from - 200.0, "a gust pushes the player away (%.0f → %.0f)" % [from, player.global_position.x])
	var pull := MDSMoveWind.of(600.0, true, 0.3)
	pull.windup = 0.0
	from = player.global_position.x
	await run_move(pull, ctx, 120)
	check(player.global_position.x > from + 100.0, "a pull drags the player in (%.0f → %.0f)" % [from, player.global_position.x])
	player.global_position = Vector2(60, FLOOR_Y - 32.0)
	await physics_frames(2)
	await run_move(gust, ctx, 120)
	check(player.global_position.x >= 14.0, "but never through a wall (%.0f)" % player.global_position.x)
	check(player_hits == 0, "wind does no damage")
	# Held still while the room changes, the player is out of the physics space.
	player.global_position = Vector2(400, FLOOR_Y - 32.0)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await physics_frames(2)
	from = player.global_position.x
	var errors := ErrorCount.new()
	OS.add_logger(errors)
	MDSMoveWind.push(player, Vector2(600, 0), 0.1)
	OS.remove_logger(errors)
	check(not PhysicsServer2D.body_get_space(player.get_rid()).is_valid() and player.global_position.x == from and errors.count == 0, "wind leaves a player alone who is held still")
	player.process_mode = Node.PROCESS_MODE_INHERIT

func _trail() -> void:
	await make_stage(Vector2(300, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var dash := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, 900.0, 0.5, 0.0)
	var trail := MDSMoveTrail.of(dash, 60.0, Vector2(60, 60), 1.0)
	var most := [0]
	await run_move(trail, ctx, 120, func() -> void: most[0] = maxi(most[0], count(MDSCombatZone)))
	check(most[0] >= 4, "a dash leaves a trail (%d zones)" % most[0])
	check(MDSMoveTree.slots_of(trail).size() == 1, "a trail holds its move, for the editor")
	var lone := MDSMoveTrail.new()
	check(not MDSFightCheck.check([], lone).filter(func(f: Dictionary) -> bool: return f["level"] == MDSFightCheck.Level.ERROR).is_empty(), "a trail of nothing is an error")

func _burrow() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var dig := MDSMoveBurrow.of(1.0, 900.0)
	dig.telegraph = 0.2
	var hidden := [false]
	await run_move(dig, ctx, 200, func() -> void: hidden[0] = hidden[0] or ctx.hidden)
	check(hidden[0], "it is under the floor for a while")
	check(not ctx.hidden and e.modulate.a > 0.9, "and comes out")
	check(absf(e.global_position.x - player.global_position.x) < 80.0, "under the player (%.0f vs %.0f)" % [e.global_position.x, player.global_position.x])
	await physics_frames(10)
	check(player_hits > 0, "its column hits the player")

func _homing() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var shot := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.UP, 1, 300.0, 0.0)
	shot.windup = 0.0
	shot.recovery = 0.0
	shot.homing = 360.0
	shot.passes_walls = true
	await run_move(shot, ctx, 5)
	await physics_frames(30)
	var turned := false
	for c in stage.get_children():
		if c is MDSBossShot and (c as MDSBossShot).velocity.x < -100.0:
			turned = true
	check(turned, "a homing shot fired up turns toward the player")

func _cleared() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var all: Array[MDSMove] = [
		MDSMoveBeam.of(MDSMoveBeam.Aim.AT_PLAYER, 1000.0, 2.0, 1.0),
		MDSMoveWave.of(MDSMoveWave.From.SELF, 100.0),
		MDSMoveOrbit.of(3, MDSMoveOrbit.Launch.NONE, 5.0),
		MDSMoveThrow.of(MDSMoveThrow.Aim.FORWARD, 100.0, 1000.0, 1.0),
	]
	(all[3] as MDSMoveThrow).windup = 0.0
	var both := MDSMoveParallel.of(all)
	both.begin(ctx)
	for i in 10:
		ctx.step(both, 1.0 / 60.0)
		await get_tree().physics_frame
	check(count(MDSCombatZone) + count(MDSBossShot) >= 6, "all of them have something out")
	ctx.clear_spawned()
	both.end(ctx)
	await physics_frames(2)
	check(count(MDSCombatZone) + count(MDSBossShot) == 0, "a stagger clears it all (%d left)" % (count(MDSCombatZone) + count(MDSBossShot)))
	# Under the floor when cut short: it comes back up.
	var dig := MDSMoveBurrow.of(5.0)
	dig.begin(ctx)
	ctx.step(dig, 1.0 / 60.0)
	check(ctx.hidden, "burrowed")
	dig.end(ctx)
	check(not ctx.hidden, "a burrow cut short comes back up")

## Counts the errors reported while it listens.
class ErrorCount extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += 1
