extends "res://tests/test_case.gd"
## Status effects: MDSStatusEffect's built-ins, MDSHealth ticking damage for the duration with no
## invulnerability, resistance and immunity, stacking, slow and freeze, a hit carrying a status,
## the tint and particles, clearing on death, at a bench and with MDSCureEffect; on the player
## (slower running, frozen input, no hurt reaction to ticks, the HUD's icons) and on an enemy
## (slowed and frozen moves).

const Fixture := preload("res://tests/game_fixture.gd")

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_resources()
	await _health()
	Fixture.build()
	var game := Fixture.make_game()
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	game.remove_child(game.player)
	game.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	game.add_child(pl)
	game.player = pl
	var hud := MDSHud.new()
	hud.name = "Hud"
	game.add_child(hud)
	add_child(game)
	await game.room_loaded
	await physics_frames(5)
	await _player(game, hud)
	await _enemy(game)
	game.queue_free()
	await get_tree().process_frame
	get_tree().paused = false

func _resources() -> void:
	for id in MDSStatusEffect.PRESETS:
		var s := MDSStatusEffect.preset(id)
		check(s and s.id == id and s.problems().is_empty(), "the built-in %s is whole (%s)" % [id, s.problems() if s else "none"])
		var path := MDSGameplay.DATA_DIR + "status/%s.tres" % id
		var saved := load(path) as MDSStatusEffect
		check(saved and saved.id == id and saved.duration == s.duration and saved.freeze == s.freeze, "and saved in %s" % path)
	check(MDSStatusEffect.preset("nope") == null, "no built-in for another id")
	check(MDSStatusEffect.preset("burn").get_sound_event() == &"status_burn" and MDSSoundBank.DEFAULT_EVENTS.has(&"status_burn"), "its sound is status_<id>, a default sound event")
	check(MDSStatusEffect.preset("poison").get_display_name() == "Poison", "it has a name to show")
	var nothing := MDSStatusEffect.new()
	nothing.damage_per_tick = 0
	check(not nothing.problems().is_empty(), "a status that does nothing has a problem")
	var found := {}
	MDSGameTextTools._resource(MDSStatusEffect.preset("slow"), "slow.tres", found, {})
	check(found.has("Slowed"), "its name is game text to translate")

func _body(hp := 10, resist := {}) -> MDSHealth:
	var body := Node2D.new()
	var vis := Node2D.new()
	vis.name = "Visual"
	body.add_child(vis)
	var h := MDSHealth.new()
	h.stats = MDSCombatStats.make(hp)
	h.stats.resistances = resist
	h.flash_on_hit = false
	body.add_child(h)
	add_child(body)
	h.process_mode = Node.PROCESS_MODE_DISABLED # ticked by hand
	return h

func _advance(h: MDSHealth, seconds: float, step := 0.1) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		h._tick_statuses(step)
		t += step
	h._tick_statuses(0.001) # past the float rounding at the boundary

func _health() -> void:
	var poison := MDSStatusEffect.preset("poison")
	var h := _body()
	check(h.apply_status(poison) and h.has_status("poison"), "a status takes hold")
	_advance(h, 2.0)
	check(h.current == 8 and h.can_be_hurt() and not h.is_invincible(), "poison hurts 1 a second, with no invulnerability (%d)" % h.current)
	_advance(h, 3.2)
	check(h.current == 5 and not h.has_status("poison"), "five ticks in its five seconds, then it ends (%d)" % h.current)
	var bits := h.get_parent().get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Status_"))
	await get_tree().process_frame
	check(h.get_parent().get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Status_") and not n.is_queued_for_deletion()).is_empty(), "its particles go with it (%d were there)" % bits.size())
	# Stacking.
	check(h.apply_status(poison) and h.apply_status(poison) and h.status_stacks("poison") == 2, "poison stacks")
	var before := h.current
	_advance(h, 1.0)
	check(before - h.current == 2, "two stacks hurt 2 a tick (%d)" % (before - h.current))
	h.clear_statuses()
	h.set_current(10)
	var burn := MDSStatusEffect.preset("burn")
	h.apply_status(burn)
	_advance(h, 1.5)
	h.apply_status(burn)
	check(is_equal_approx(h.status_time_left("burn"), 2.0), "burn starts over when applied again")
	burn.stacking = MDSStatusEffect.Stacking.EXTEND
	h.apply_status(burn)
	check(is_equal_approx(h.status_time_left("burn"), 4.0), "an EXTEND status adds its time")
	var freeze := MDSStatusEffect.preset("freeze")
	h.apply_status(freeze)
	check(not h.apply_status(freeze), "an IGNORE status isn't applied again")
	check(h.is_frozen() and h.get_speed_factor() == 0.0, "freeze holds it still")
	h.clear_statuses()
	check(h.statuses.is_empty() and not h.is_frozen(), "clear_statuses ends them all")
	# Resistance and immunity.
	var strong := _body(10, {"poison": 0.5, "ice": 0.5})
	var heavy := poison.duplicate() as MDSStatusEffect
	heavy.damage_per_tick = 2
	strong.apply_status(heavy)
	_advance(strong, 1.0)
	check(strong.current == 9, "a resistance of 0.5 halves the ticks (%d)" % strong.current)
	strong.apply_status(MDSStatusEffect.preset("slow"))
	check(is_equal_approx(strong.get_speed_factor(), 0.75), "and a slow (%f)" % strong.get_speed_factor())
	strong.apply_status(freeze)
	check(is_equal_approx(strong.status_time_left("freeze"), 0.75), "and how long a freeze lasts")
	var immune := _body(10, {"poison": 0.0})
	check(not immune.apply_status(poison) and immune.statuses.is_empty(), "a resistance of 0 is immune")
	var weak := _body(10, {"fire": 2.0})
	weak.apply_status(MDSStatusEffect.preset("burn"))
	_advance(weak, 0.5)
	check(weak.current == 8, "a weakness of 2 doubles the ticks (%d)" % weak.current)
	# Slow alone.
	var slow_body := _body()
	slow_body.apply_status(MDSStatusEffect.preset("slow"))
	check(is_equal_approx(slow_body.get_speed_factor(), 0.5) and not slow_body.is_frozen(), "slow halves the speed")
	# A hit carrying a status.
	var hit := _body()
	var info := MDSDamageInfo.make(1, "physical")
	info.status = poison
	info.status_chance = 0.0
	hit.apply_damage(info)
	check(not hit.has_status("poison"), "a hit with no chance applies nothing")
	hit._iframes = 0.0
	info.status_chance = 1.0
	hit.apply_damage(info)
	check(hit.has_status("poison"), "a hit carrying a status applies it")
	var attack := MDSAttackData.make("sting", 1, [])
	attack.status = MDSStatusEffect.preset("burn")
	attack.status_chance = 0.5
	var hb := MDSHitbox.make(MDSHitbox.Team.ENEMY, Vector2(10, 10), attack)
	add_child(hb)
	var made := hb.make_info(hit.get_parent() as Node2D)
	check(made.status == attack.status and is_equal_approx(made.status_chance, 0.5) and made.copy().status == attack.status, "an attack's status goes into its hits")
	hb.queue_free()
	var hazard := MDSHazard.new()
	hazard.status = poison
	hazard.damage_type = "poison"
	add_child(hazard)
	check(hazard.hitbox.attack.status == poison and hazard.hitbox.attack.damage_type == "poison", "a hazard's status and type go into its hits")
	hazard.queue_free()
	# The tint.
	var vis := hit.get_visual()
	check(vis.modulate != Color.WHITE, "the owner is tinted while a status lasts (%s)" % vis.modulate)
	hit.clear_statuses()
	check(vis.modulate == Color.WHITE, "and back after")
	# Death and revive.
	hit.apply_status(poison)
	hit.set_current(1)
	_advance(hit, 1.0)
	check(hit.is_dead() and hit.statuses.is_empty(), "a status that kills ends with the death")
	hit.revive()
	hit.apply_status(poison)
	hit.revive()
	check(hit.statuses.is_empty(), "revive clears statuses")
	# The cure.
	hit.apply_status(poison)
	hit.apply_status(MDSStatusEffect.preset("slow"))
	var antidote := MDSCureEffect.new()
	antidote.ids = PackedStringArray(["poison"])
	check(antidote.apply(hit.get_parent()) and not hit.has_status("poison") and hit.has_status("slow"), "a cure for poison clears poison only")
	check(MDSCureEffect.new().apply(hit.get_parent()) and hit.statuses.is_empty(), "a cure with no ids clears all")
	check(not MDSCureEffect.new().apply(hit.get_parent()), "and is not used up for nothing")
	for b in [h, strong, immune, weak, slow_body, hit]:
		b.get_parent().queue_free()
	await get_tree().process_frame

func _player(game: MDSWorldGame, hud: MDSHud) -> void:
	var p := game.player as MDSPlayer
	var run := p.config.max_run_speed
	p.health.apply_status(MDSStatusEffect.preset("slow"))
	check(is_equal_approx(p.config.max_run_speed, run * 0.5), "slow halves the player's running speed (%f of %f)" % [p.config.max_run_speed, run])
	await get_tree().process_frame
	await get_tree().process_frame
	var shown := hud.get_statuses()
	check(shown.size() == 1 and shown[0].id == "slow" and shown[0].left == 4, "the HUD shows it with its time left (%s)" % [shown])
	p.health.remove_status("slow")
	check(is_equal_approx(p.config.max_run_speed, run), "back to full speed after")
	var freeze := MDSStatusEffect.preset("freeze")
	freeze.duration = 0.3
	p.health.apply_status(freeze)
	check(p.is_locked() and &"frozen" in p.lock_reasons(), "freeze holds the player's input")
	await physics_frames(30)
	check(not p.is_locked(), "and lets go when it thaws")
	var hp := p.health.current
	var poison := MDSStatusEffect.preset("poison")
	poison.duration = 1.0
	p.health.apply_status(poison)
	await physics_frames(70)
	check(p.health.current == hp - 1 and not p.machine.is_in(&"Hurt") and not p.health.is_invincible(), "a tick hurts the player with no hurt reaction (%d -> %d, %s)" % [hp, p.health.current, p.machine.get_state()])
	p.health.apply_status(MDSStatusEffect.preset("poison"))
	var bench := Node2D.new()
	bench.global_position = p.global_position
	game.room_node.add_child(bench)
	p.mds_bench_rest(bench)
	check(p.health.statuses.is_empty(), "resting at a bench clears statuses")
	p.mds_bench_leave(bench)
	bench.queue_free()
	await physics_frames(5)

func _enemy(game: MDSWorldGame) -> void:
	var room := game.room_node
	game.player.global_position = Vector2(room.global_position.x + 100, game.player.global_position.y)
	var walker := MDSWalker.new()
	walker.facing = 1
	walker.position = Vector2(500, 540)
	room.add_child(walker)
	await physics_frames(20)
	var x := walker.global_position.x
	await physics_frames(30)
	var normal := absf(walker.global_position.x - x)
	walker.health.apply_status(MDSStatusEffect.preset("slow"))
	x = walker.global_position.x
	await physics_frames(30)
	var slowed := absf(walker.global_position.x - x)
	check(normal > 10.0 and slowed < normal * 0.7 and slowed > normal * 0.3, "a slowed enemy moves about half as far (%.1f vs %.1f)" % [slowed, normal])
	walker.health.clear_statuses()
	var freeze := MDSStatusEffect.preset("freeze")
	freeze.duration = 0.5
	walker.health.apply_status(freeze)
	await physics_frames(2)
	x = walker.global_position.x
	await physics_frames(15)
	check(absf(walker.global_position.x - x) < 1.0 and walker.machine.process_mode == Node.PROCESS_MODE_DISABLED, "a frozen enemy stands still")
	await physics_frames(30)
	x = walker.global_position.x
	await physics_frames(20)
	check(absf(walker.global_position.x - x) > 3.0, "and moves again after")
	walker.queue_free()
