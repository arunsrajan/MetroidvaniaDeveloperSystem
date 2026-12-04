extends "res://tests/move_arena.gd"
## Fight effects: each combat style has its own, every effect named in them is a real one, a fighter
## of a style gets them, its attacks take them on, its zones and shots its colors, and every move
## of the library plays at least one shader effect on a fighter that has them.

## Effects seen (their ids), of [member _only] when it is set.
var _seen: Array[String] = []
var _only: Dictionary = {}

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	get_tree().node_added.connect(_on_added)
	_themes()
	_styled_fighters()
	_editor_copies()
	await _tinted()
	await _every_move()
	clear_stage()
	await get_tree().process_frame

func _on_added(n: Node) -> void:
	if n is MDSAttackFX and (_only.is_empty() or _only.has((n as MDSAttackFX).effect)):
		_seen.append((n as MDSAttackFX).effect)

func _themes() -> void:
	check(MDSCombatStyles.FX.size() == MDSCombatStyles.STYLE_IDS.size(), "every style has its effects")
	var bad := []
	for id in MDSCombatStyles.STYLE_IDS:
		var fx := MDSCombatStyles.fx_of(id)
		check(fx != null and fx.glow.a > 0.0, "%s has its colors" % id)
		if not fx:
			continue
		for kind in MDSFightFX.Kind.values():
			var effect := fx.id_of(kind)
			if effect.is_empty() or not MDSAttackFX.EFFECTS.has(effect):
				bad.append("%s.%s=%s" % [id, MDSFightFX.Kind.keys()[kind], effect])
	check(bad.is_empty(), "every effect they name is real, and none is left out (%s)" % [bad])
	check(MDSCombatStyles.fx_of("nobody") == null, "an unknown style has none")
	var fx := MDSCombatStyles.fx_of("ember_dervish")
	var a := fx.style(MDSAttackData.make("cut", 1, []))
	check(a.swing_fx == "spin_slash" and a.hit_fx == "fire_burst" and a.fx_glow == fx.glow, "an attack takes on its swing, hit and colors")
	var own := MDSAttackData.make("cut", 1, [])
	own.swing_fx = "thrust"
	check(fx.style(own).swing_fx == "thrust" and own.swing_fx == "thrust", "but keeps its own, and isn't changed")
	check(fx.tint(Color(1, 1, 1, 0.3)) == Color(fx.glow, 0.3), "a hazard's color is its glow, keeping the alpha")

func _styled_fighters() -> void:
	var e := MDSMoveEnemy.new()
	MDSCombatStyles.setup_enemy(e, "storm_herald")
	check(e.fight_fx != null and e.fight_fx.zone == "lightning_strike", "a style's enemy gets its effects")
	var styled := e.style_attack(MDSAttackData.make("x", 1, []))
	check(styled.hit_fx == "lightning_strike", "and its attacks land with them")
	e.free()
	var b := MDSMoveBoss.new()
	MDSCombatStyles.setup_boss(b, "void_sovereign")
	check(b.fight_fx != null and b.fight_fx.vanish == "void_rift", "a style's boss too")
	b.free()

func _editor_copies() -> void:
	var b := MDSMoveBoss.new()
	b.name = "Boss"
	var doc := MDSFightDocument.new()
	doc.open(b)
	check(doc.start_from_style("tide_colossus") and b.fight_fx and b.fight_fx.hit == "water_splash", "starting from a style in the editor brings its effects")
	(doc.undo as UndoRedo).undo()
	check(b.fight_fx == null, "and undo takes them away")
	b.free()
	var e := MDSMoveEnemy.new()
	e.name = "Grub"
	doc.open(e)
	check(doc.start_from_style("hive_queen") and e.fight_fx and e.fight_fx.cast == "poison_cloud", "an enemy's too")
	e.free()
	doc.open(null)

func _tinted() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	e.fight_fx = MDSCombatStyles.fx_of("ember_dervish")
	await physics_frames(1)
	var ctx := MDSMoveContext.new(e)
	ctx.arena = ROOM
	_seen.clear()
	var zones := MDSMoveZones.new()
	zones.count = 1
	zones.telegraph = 0.1
	zones.begin(ctx)
	ctx.step(zones, 1.0 / 60.0)
	var zone: MDSCombatZone
	for c in stage.get_children():
		if c is MDSCombatZone:
			zone = c
	check(zone != null and Color(zone.color, 1.0) == Color(e.fight_fx.glow, 1.0), "its zones warn in its colors")
	for i in 20:
		ctx.step(zones, 1.0 / 60.0)
		await get_tree().physics_frame
	zones.end(ctx)
	check("fire_burst" in _seen, "and go off with its effect (%s)" % [_seen])
	var shot := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.AT_PLAYER, 1, 300.0, 0.0)
	shot.windup = 0.0
	_seen.clear()
	await run_move(shot, ctx, 30)
	var fired: MDSBossShot
	for c in stage.get_children():
		if c is MDSBossShot:
			fired = c
	check(fired != null and Color(fired.color, 1.0) == Color(e.fight_fx.glow, 1.0), "its shots fly in its colors")
	check("fire_burst" in _seen, "and leave with a flare (%s)" % [_seen])
	# A fighter of a style touches with them too.
	var styled := MDSMoveEnemy.new()
	styled.style = "storm_herald"
	styled.wait_to_see = false
	stage.add_child(styled)
	check(styled.contact.attack.hit_fx == "lightning_strike", "touching a style's enemy hurts with its effect too")
	styled.queue_free()
	# Without effects: nothing more than before.
	e.fight_fx = null
	_seen.clear()
	ctx.fx(MDSFightFX.Kind.ZONE)
	check(_seen.is_empty(), "a fighter without them plays none of them")

## Every move of the library plays at least one effect on a fighter with them.
func _every_move() -> void:
	var b := await _fresh_boss()
	var none := []
	for id in MDSMoveLibrary.IDS:
		if id == MDSMoveLibrary.RANDOM_ONE:
			continue
		if await _plays(b, id):
			continue
		# Not by what the move before left it doing: once more, on a new stage.
		b = await _fresh_boss()
		if not await _plays(b, id):
			none.append(id)
	check(none.is_empty(), "every library move plays an effect of its own (none: %s)" % [none])
	b.fight._stop_current()
	_only.clear()

func _fresh_boss() -> MDSMoveBoss:
	await make_stage(Vector2(960, FLOOR_Y - 40.0))
	var b := idle_boss()
	b.fight_fx = MDSCombatStyles.fx_of("void_sovereign")
	b.health.invulnerable = true
	# Only its own effects count, not the sparks of a hit by touch.
	_only.clear()
	for kind in MDSFightFX.Kind.values():
		_only[b.fight_fx.id_of(kind)] = true
	await physics_frames(2)
	return b

## Whether move [param id] played one of the boss's effects, while it ran or soon after.
func _plays(b: MDSMoveBoss, id: String) -> bool:
	b.fight._context().clear_spawned()
	b.global_position = b.home
	b.velocity = Vector2.ZERO
	await physics_frames(2)
	_seen.clear()
	var move := MDSMoveLibrary.make(id, 1, "none") # the fighter's effects, not a look's
	move.when = []
	b.fight._stop_current()
	b.fight.pending(move)
	for i in 400:
		await get_tree().physics_frame
		if not _seen.is_empty() or (i > 2 and b.fight._current != move):
			break
	# Zones it left go off after it ends.
	for i in 120:
		if not _seen.is_empty():
			break
		await get_tree().physics_frame
	return not _seen.is_empty()
