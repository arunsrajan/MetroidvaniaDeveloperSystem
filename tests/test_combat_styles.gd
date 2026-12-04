extends "res://tests/move_arena.gd"
## Combat styles: each of the twenty gives a boss two to four phases from full health down and an
## enemy a light version, both passing the Fight editor's checks; a boss or an enemy named with a
## style fights with it, a boss reaches its later phases, and a pair calls its partner.

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_lists()
	_builds()
	await _enemy_in_room()
	for id in MDSCombatStyles.STYLE_IDS:
		await _fight(id)
	await _partner()
	clear_stage()
	await get_tree().process_frame

func _lists() -> void:
	var ids := MDSCombatStyles.STYLE_IDS
	check(ids.size() == 20, "twenty styles (%d)" % ids.size())
	check(MDSCombatStyles.NAMES.size() == 20 and MDSCombatStyles.INFO.size() == 20, "a name and a description for each")
	check(MDSCombatStyles.HINT == ",".join(ids), "the style hint lists every style")
	for script: Script in [MDSMoveBoss, MDSMoveEnemy]:
		for prop: Dictionary in script.get_script_property_list():
			if prop["name"] == "style":
				check(String(prop["hint_string"]) == MDSCombatStyles.HINT, "%s's style offers them all" % script.get_global_name())
	for id in ids:
		check(MDSCombatStyles.SPECS.has(id), "%s is built" % id)
		for m in MDSCombatStyles.move_ids(id):
			check(MDSMoveLibrary.has(m), "%s uses the library's %s" % [id, m])

func _builds() -> void:
	for id in MDSCombatStyles.STYLE_IDS:
		var b := MDSMoveBoss.new()
		MDSCombatStyles.setup_boss(b, id)
		var n := b.phases.size()
		check(n >= 2 and n <= 4, "%s: a boss has 2 to 4 phases (%d)" % [id, n])
		check(n > 0 and is_equal_approx(b.phases[0].health_threshold, 1.0), "%s: the first starts at full health" % id)
		for i in range(1, n):
			check(b.phases[i].health_threshold < b.phases[i - 1].health_threshold, "%s: phase %d starts lower" % [id, i + 1])
			check((b.phases[i] as MDSMovePhase).speed_multiplier > (b.phases[i - 1] as MDSMovePhase).speed_multiplier, "%s: phase %d is faster" % [id, i + 1])
		var found := errors(b.phases)
		check(found.is_empty(), "%s: the boss passes the checks (%s)" % [id, found])
		b.free()
		var e := MDSMoveEnemy.new()
		MDSCombatStyles.setup_enemy(e, id)
		check(e.moves != null, "%s: an enemy gets moves" % id)
		found = errors([], e)
		check(found.is_empty(), "%s: the enemy passes the checks (%s)" % [id, found])
		e.free()

func _enemy_in_room() -> void:
	await make_stage(Vector2(900, FLOOR_Y - 40.0))
	var e := MDSMoveEnemy.new()
	e.name = "Styled"
	e.style = "blade_dancer"
	e.wait_to_see = false
	stage.add_child(e)
	e.global_position = Vector2(1100, FLOOR_Y - 60.0)
	check(e.moves != null and e.look == MDSEnemy.Look.KNIGHT and e.body_size == Vector2(44, 84), "an enemy named with a style takes its look and moves")
	for i in 300:
		await get_tree().physics_frame
	check(player_hits > 0, "and fights with them (%d hits)" % player_hits)
	# An enemy with moves of its own keeps them.
	var own := MDSMoveEnemy.new()
	own.moves = MDSMoveWait.of(1.0)
	own.style = "gunslinger"
	stage.add_child(own)
	check(own.moves is MDSMoveWait, "moves of its own come first")

func _fight(id: String) -> void:
	await make_stage(Vector2(700, FLOOR_Y - 40.0))
	var b := MDSMoveBoss.new()
	b.name = "Boss"
	b.style = id
	b.boss_name = id
	stage.add_child(b)
	b.global_position = Vector2(1100, 300 if not b.uses_gravity else FLOOR_Y - b.body_size.y * 0.5 - 4.0)
	b.home = b.global_position
	b.fight._context().arena = ROOM
	check(not b.phases.is_empty(), "%s: a boss named with it gets its phases" % id)
	b.health.invulnerable = false
	b.start_fight()
	var left_room := false
	var lost := ""
	var watch := func(frames: int) -> void:
		for i in frames:
			await get_tree().physics_frame
			if not ROOM.grow(90.0).has_point(b.global_position):
				left_room = true
			if not b.dying and not b.machine.is_in(&"Idle") and not b.machine.is_in(&"Stagger"):
				lost = String(b.machine.current.name)
	await watch.call(150)
	b.health.set_current(ceili(b.health.get_max() * 0.45))
	await watch.call(int(b.phase_pause * 60.0) + 150)
	check(b.phase_index >= 1, "%s reaches a later phase" % id)
	check(not left_room, "%s stays in the room" % id)
	check(lost.is_empty(), "%s stays in the fight (%s)" % [id, lost])
	print("  %s: %d hits" % [id, player_hits])
	b.health.take_damage(1000000.0)
	await physics_frames(4)
	check(b.dying, "%s dies" % id)

func _partner() -> void:
	await make_stage(Vector2(700, FLOOR_Y - 40.0))
	var b := MDSMoveBoss.new()
	b.name = "Boss"
	b.style = "twin_blades"
	stage.add_child(b)
	b.global_position = Vector2(1100, FLOOR_Y - 50.0)
	b.home = b.global_position
	b.fight._context().arena = ROOM
	check(b.on_death is MDSMoveSummon and (b.on_death as MDSMoveSummon).partner, "a pair calls its partner when it falls, if not before")
	b.health.invulnerable = false
	b.start_fight()
	b.health.set_current(ceili(b.health.get_max() * 0.45))
	var called := false
	for i in 900:
		await get_tree().physics_frame
		if not b.partners.is_empty():
			called = true
			break
	check(called, "at half health it calls its partner")
	if called:
		var p := b.partners[0] as MDSMoveBoss
		check(p != null and p.style == "blade_dancer" and not p.phases.is_empty(), "who fights in its own style")
