extends "res://tests/move_arena.gd"
## Switching moves off to try a fight without them, removing a move with or without what it holds,
## and the pieces the fighting-game moves need: zones on the floor under the player, a lob that
## comes down on them, and hits of a damage type.

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	await _runtime_off()
	_document_off()
	_remove_keeping()
	await _panel()
	await _pieces()
	clear_stage()
	await get_tree().process_frame

func _wait(title: String, seconds := 0.2) -> MDSMoveWait:
	var w := MDSMoveWait.of(seconds)
	w.title = title
	return w

# --- In the fight --------------------------------------------------------------------------------

func _runtime_off() -> void:
	await make_stage()
	var e := holder()
	await physics_frames(1)
	var ctx := MDSMoveContext.new(e)
	ctx.arena = ROOM
	var a := _wait("a")
	var b := _wait("b")
	a.enabled = false
	check(not a.can_start(ctx) and b.can_start(ctx), "a move switched off can't start")
	# A sequence goes on past it.
	var seq := MDSMoveSequence.of([a, b] as Array[MDSMove])
	seq.begin(ctx)
	ctx.step(seq, 1.0 / 60.0)
	check(ctx.memory(b).get(&"running", false) and not ctx.memory(a).get(&"running", false), "a sequence skips it and goes on")
	seq.end(ctx)
	# A pick never picks it.
	var pick := MDSMovePick.of([a, b] as Array[MDSMove])
	var picked := {}
	for i in 30:
		var chosen := pick.choose(ctx)
		picked[chosen.title if chosen else "none"] = true
	check(picked.keys() == ["b"], "a pick never picks it (%s)" % [picked.keys()])
	b.enabled = false
	check(pick.choose(ctx) == null, "with every move off it picks none")
	# Run on its own, it ends at once and does nothing.
	var strike := MDSMoveStrike.of(0.1, Vector2(100, 100), Vector2.ZERO)
	strike.enabled = false
	strike.begin(ctx)
	check(strike.tick(ctx, 0.016) == MDSMove.Status.DONE, "run anyway, it ends at once")
	strike.end(ctx)
	var rep := MDSMoveRepeat.of(strike, 0)
	rep.begin(ctx)
	check(ctx.step(rep, 0.016) == MDSMove.Status.DONE, "a repeat of it ends, even a forever one")
	rep.end(ctx)
	# A container switched off: nothing in it runs.
	var inner := _wait("inner")
	var off_seq := MDSMoveSequence.of([inner] as Array[MDSMove])
	off_seq.enabled = false
	var outer := MDSMoveSequence.of([off_seq, _wait("after")] as Array[MDSMove])
	outer.begin(ctx)
	ctx.step(outer, 1.0 / 60.0)
	check(not ctx.memory(inner).get(&"running", false), "nothing in a move switched off runs")
	outer.end(ctx)
	# A boss whose fight is off just stands there.
	var boss := idle_boss()
	boss.phases[0].moves.enabled = false
	await physics_frames(5)
	check(boss.fight._current == null, "a fight switched off does nothing")

# --- In the editor -------------------------------------------------------------------------------

func _fight() -> MDSMovePhase:
	var pick := MDSMovePick.of([_wait("a"), _wait("b")] as Array[MDSMove])
	var seq := MDSMoveSequence.of([pick, _wait("c")] as Array[MDSMove])
	return MDSMovePhase.of(1.0, seq)

func _document_off() -> void:
	var phase := _fight()
	var doc := MDSFightDocument.new()
	doc.open(phase)
	check(doc.set_enabled(["moves/moves.0"], false), "a move goes off")
	var pick := (phase.moves as MDSMoveSequence).moves[0]
	check(not pick.enabled, "and is off")
	check(doc.skipped("moves/moves.0") and doc.skipped("moves/moves.0/moves.1"), "it, and what is in it, are skipped")
	check(not doc.skipped("moves/moves.1") and not doc.skipped("moves"), "the rest are not")
	check(doc.moves_off() == [pick], "the fight knows what is off")
	var findings := MDSFightCheck.check([phase])
	check(findings.any(func(f: Dictionary) -> bool: return f["path"] == "moves/moves.0" and f["level"] == MDSFightCheck.Level.INFO), "the checks say it's off")
	(doc.undo as UndoRedo).undo()
	check(pick.enabled, "undo puts it back on")
	(doc.undo as UndoRedo).redo()
	check(doc.set_enabled(["moves/moves.1", "moves"], false), "several go off as one step")
	check(doc.moves_off().size() == 3, "three are off (%d)" % doc.moves_off().size())
	findings = MDSFightCheck.check([phase])
	check(findings.any(func(f: Dictionary) -> bool: return f["path"] == "moves" and f["level"] == MDSFightCheck.Level.WARNING), "the whole fight off is a warning")
	check(doc.all_on() and doc.moves_off().is_empty(), "all on")
	check(not doc.all_on(), "and nothing more to switch on")
	(doc.undo as UndoRedo).undo()
	check(doc.moves_off().size() == 3, "undo takes back all on")
	check(not doc.set_enabled(["moves/moves.1"], false), "nothing changes when it is off already")
	# Every move a pick holds off: a warning.
	var all_off := _fight()
	for m in ((all_off.moves as MDSMoveSequence).moves[0] as MDSMovePick).moves:
		m.enabled = false
	findings = MDSFightCheck.check([all_off])
	check(findings.any(func(f: Dictionary) -> bool: return f["path"] == "moves/moves.0" and f["level"] == MDSFightCheck.Level.WARNING), "a pick with every move off is a warning")
	doc.open(null)

func _remove_keeping() -> void:
	var phase := _fight()
	var seq := phase.moves as MDSMoveSequence
	var pick := seq.moves[0] as MDSMovePick
	var a := pick.moves[0]
	var b := pick.moves[1]
	var c := seq.moves[1]
	var doc := MDSFightDocument.new()
	doc.open(phase)
	check(doc.held_moves("moves/moves.0") == [a, b], "what a move holds, in order")
	check(doc.keep_children_problem("moves/moves.0").is_empty(), "in a list, what it holds fits in its place")
	check(doc.remove("moves/moves.0", true), "only the pick goes")
	check(seq.moves == [a, b, c], "what it held takes its place, in order (%s)" % [seq.moves.map(func(m: MDSMove) -> String: return m.title)])
	(doc.undo as UndoRedo).undo()
	check(seq.moves == [pick, c] and pick.moves == [a, b], "undo brings it back, holding them")
	check(doc.remove("moves/moves.0", false) and seq.moves == [c], "or it goes with everything in it")
	(doc.undo as UndoRedo).undo()
	# A single place holds one: two moves don't fit.
	var problem := doc.keep_children_problem("moves")
	check(not problem.is_empty(), "the phase holds one move, so a sequence of two can't leave them both (%s)" % problem)
	check(not doc.remove("moves", true) and phase.moves == seq, "so it isn't removed that way")
	check(doc.remove("moves", false) and phase.moves == null, "with everything in it, it is")
	(doc.undo as UndoRedo).undo()
	# One fits.
	var once := MDSMoveRepeat.of(_wait("x"), 2)
	var x := once.move
	var one := MDSMovePhase.of(1.0, once)
	doc.open(one)
	check(doc.remove("moves", true) and one.moves == x, "one move takes the single place")
	# A move holding nothing goes as before.
	doc.open(phase)
	check(doc.remove("moves/moves.1", true) and seq.moves == [pick], "a move holding nothing just goes")
	doc.open(null)

func _panel() -> void:
	var panel := MDSFightPanel.new()
	panel.size = Vector2(1400, 800)
	add_child(panel)
	await get_tree().process_frame
	var boss := MDSMoveBoss.new()
	boss.name = "Boss"
	boss.wake_range = 400.0
	var phase := _fight()
	boss.phases = [phase] as Array[MDSBossPhase]
	panel.set_target(boss)
	var node: GraphNode = panel.nodes_by_path["moves/moves.0"]
	var on := node.find_child("On", true, false) as CheckBox
	check(on != null and on.button_pressed, "each move has an on/off box, on")
	on.button_pressed = false
	await get_tree().process_frame
	var pick := (phase.moves as MDSMoveSequence).moves[0]
	check(not pick.enabled, "unticking it switches the move off")
	node = panel.nodes_by_path["moves/moves.0"]
	check(node.title.ends_with("(off)") and node.modulate.a < 1.0, "it shows off, dimmed (%s)" % node.title)
	check(panel.nodes_by_path["moves/moves.0/moves.0"].modulate.a < 1.0, "and what it holds too")
	check(is_equal_approx(panel.nodes_by_path["moves/moves.1"].modulate.a, 1.0), "the rest stay bright")
	panel.selected_path = "moves/moves.0"
	(panel.find_child("Toggle", true, false) as Button).pressed.emit()
	check(pick.enabled, "On / off switches it back on")
	(panel.find_child("Toggle", true, false) as Button).pressed.emit()
	(panel.find_child("AllOn", true, false) as Button).pressed.emit()
	check(pick.enabled, "All on")
	# Removing a move that holds others asks.
	panel.ask_remove(["moves/moves.0"] as Array[String])
	check(panel.remove_dialog != null and panel.remove_dialog.visible, "removing a move that holds others asks first")
	check(not panel.remove_keep.disabled, "and can keep what it holds")
	panel.remove_dialog.custom_action.emit(&"keep")
	var seq := phase.moves as MDSMoveSequence
	check(seq.moves.size() == 3 and seq.moves[0].title == "a", "Remove only it: what it held takes its place")
	(panel.doc.undo as UndoRedo).undo()
	panel.ask_remove(["moves/moves.0"] as Array[String])
	panel.remove_dialog.confirmed.emit()
	check(seq.moves.size() == 1 and seq.moves[0].title == "c", "Remove all: everything in it goes")
	(panel.doc.undo as UndoRedo).undo()
	panel.ask_remove(["moves"] as Array[String])
	check(panel.remove_keep.disabled and panel.remove_dialog.dialog_text.contains("holds only one"), "when they can't all fit, it says so")
	panel.remove_dialog.hide()
	var before := seq.moves.size()
	panel.ask_remove(["moves/moves.1"] as Array[String])
	check(seq.moves.size() == before - 1, "a move holding nothing goes without asking")
	panel.queue_free()
	boss.free()
	await get_tree().process_frame

# --- What the new moves need ---------------------------------------------------------------------

func _pieces() -> void:
	await make_stage(Vector2(700, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := MDSMoveContext.new(e)
	ctx.arena = ROOM
	var pool := MDSMoveZones.of(MDSMoveZones.Place.FLOOR_AT_PLAYER, 1, Vector2(160, 24), 0.5, 0.5, MDSCombatZone.Shape.BOX)
	pool.begin(ctx)
	ctx.step(pool, 1.0 / 60.0)
	var zone: MDSCombatZone
	for c in stage.get_children():
		if c is MDSCombatZone:
			zone = c
	check(zone != null and absf(zone.global_position.x - 700.0) < 2.0 and absf(zone.global_position.y - FLOOR_Y) < 4.0 and zone.anchor_bottom,
		"a zone on the floor under the player (%s)" % [zone.global_position if zone else null])
	pool.end(ctx)
	clear_stage()
	await make_stage(Vector2(700, FLOOR_Y - 40.0))
	e = holder()
	await physics_frames(1)
	ctx = MDSMoveContext.new(e)
	ctx.arena = ROOM
	var lob := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.LOB_AT_PLAYER, 1, 450.0, 0.0)
	lob.windup = 0.0
	lob.drop = 900.0
	lob.radius = 6.0
	var low := INF
	var closest := INF
	lob.begin(ctx)
	for i in 180:
		ctx.step(lob, 1.0 / 60.0)
		await get_tree().physics_frame
		for c in stage.get_children():
			if c is MDSBossShot:
				low = minf(low, (c as Node2D).global_position.y)
				closest = minf(closest, (c as Node2D).global_position.distance_to(player.global_position))
	lob.end(ctx)
	check(low < e.global_position.y - 60.0, "a lob rises first (%s)" % low)
	check(closest < 50.0 or player_hits > 0, "and comes down on the player (%.0f px)" % closest)
	# Hits of a type.
	var spit := MDSMoveLibrary.make("acid_spit")
	var types := []
	for x in MDSMoveTree.walk(spit):
		var m := x["res"] as MDSMove
		if m and m.attack:
			types.append(m.attack.damage_type)
	check(not types.is_empty() and types.all(func(t: String) -> bool: return t == "acid"), "acid spit hits as acid (%s)" % [types])
	var frost := MDSMoveLibrary.make("frost_ball") as MDSMoveShoot
	check(frost.attack.damage_type == "ice" and frost.attack.hitstop_ms == 220, "a frost ball freezes the moment it lands")
	check((MDSMoveLibrary.make("shoulder_charge") as MDSMove).attack.knockback.x > 500.0, "a shoulder charge knocks far back")
