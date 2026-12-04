extends "res://tests/move_arena.gd"
## Move looks: presets and specs, zones and shots drawn by a look's shaders, a look passed down to
## the moves a container holds, its effects played in place of the fighter's, the library's moves
## each in the look of its element, and the Fight editor's look section.

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_presets()
	_specs()
	_library()
	await _zone()
	await _shot()
	await _inherit()
	await _effects()
	await _editor()
	clear_stage()
	await get_tree().process_frame

func _ctx(e: MDSEnemy) -> MDSMoveContext:
	var ctx := MDSMoveContext.new(e)
	ctx.arena = ROOM
	return ctx

func _presets() -> void:
	for id in MDSMoveLook.PRESETS:
		var lk := MDSMoveLook.make(id)
		check(lk.preset == id, "preset %s is named" % id)
		check(lk.area in MDSMoveLook.AREAS and lk.shot in MDSMoveLook.SHOTS, "preset %s has an area and a shot" % id)
		for kind in [MDSFightFX.Kind.CAST, MDSFightFX.Kind.ZONE, MDSFightFX.Kind.HEAVY, MDSFightFX.Kind.HIT]:
			check(MDSAttackFX.EFFECTS.has(lk.id_of(kind)), "preset %s plays a real effect for %s" % [id, MDSFightFX.Kind.keys()[kind]])
	check(MDSMoveLook.make("energy").glow.a == 0.0, "energy takes the fighter's colors")
	var lk := MDSMoveLook.make("fire")
	lk.apply_preset("ice")
	check(lk.area == "ice" and lk.shot == "ice_shard" and lk.warning == "pulse", "a preset over another sets every part")
	lk.apply_preset("nothing")
	check(lk.area.is_empty() and lk.preset.is_empty(), "an unknown preset leaves it plain")

func _specs() -> void:
	check(MDSMoveLook.from_spec("none") == null and MDSMoveLook.from_spec("") == null and MDSMoveLook.from_spec(null) == null, "none, empty and null are no look")
	check(MDSMoveLook.from_spec({"preset": "none"}) == null and MDSMoveLook.from_spec({"preset": "none", "area": "ice"}) is String, "{preset: none} is no look")
	check(MDSMoveLook.from_spec("lava") is MDSMoveLook, "a preset's name is a look")
	check(MDSMoveLook.from_spec("plaid") is String, "an unknown preset is refused")
	var lk: Variant = MDSMoveLook.from_spec({"preset": "fire", "shot": "rock", "flow": 2, "glow": "#00ff00", "hit": "ice_shatter"})
	check(lk is MDSMoveLook and lk.area == "fire" and lk.shot == "rock" and is_equal_approx(lk.flow, 2.0) and lk.glow.is_equal_approx(Color(0, 1, 0)) and lk.hit == "ice_shatter", "a spec sets its parts over its preset")
	check(MDSMoveLook.from_spec({"area": "plasma"}) is String, "an unknown area is refused")
	check(MDSMoveLook.from_spec({"shot": "cannon"}) is String, "an unknown shot is refused")
	check(MDSMoveLook.from_spec({"zone": "nope"}) is String, "an unknown effect is refused")
	check(MDSMoveLook.from_spec({"sparkle": 1}) is String, "an unknown part is refused")
	check(MDSMoveLook.from_spec({"color": "not a color"}) is String, "a bad color is refused")
	var back: Variant = MDSMoveLook.from_spec((lk as MDSMoveLook).spec())
	check(back is MDSMoveLook and (back as MDSMoveLook).spec() == (lk as MDSMoveLook).spec(), "spec() reads back the same look")

func _library() -> void:
	var plain := 0
	for id in MDSMoveLibrary.IDS:
		var move := MDSMoveLibrary.make(id)
		if id == MDSMoveLibrary.RANDOM_ONE:
			continue
		if not move.look or not move.look.preset in MDSMoveLook.PRESETS:
			plain += 1
	check(plain == 0, "every library move has a look (%d without)" % plain)
	check(MDSMoveLibrary.make("acid_spit").look.preset == "acid", "acid spit looks like acid")
	var combo := MDSMoveLibrary.make("slam_and_shockwave")
	var own := 0
	for e in MDSMoveTree.walk(combo):
		if e["res"] is MDSMove and e["res"] != combo and (e["res"] as MDSMove).look:
			own += 1
	check(combo.look != null and own == 0, "a combo's parts wear its look (%d of their own)" % own)
	check(MDSMoveLibrary.make("quick_slash", 1, "ice").look.preset == "ice", "a look can be asked for")
	check(MDSMoveLibrary.make("quick_slash", 1, "none").look == null, "none gives no look")
	var spit := MDSMoveLibrary.make("acid_spit")
	var shots := 0
	for m in MDSMoveTree.walk(spit):
		if m["res"] is MDSMoveShoot:
			shots = maxi(shots, (m["res"] as MDSMoveShoot).count)
	check(shots >= 4, "acid spit is a spray of bubbles (%d)" % shots)

func _zone() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var zones := MDSMoveZones.new()
	zones.look = MDSMoveLook.make("lava")
	var looks: Array[Polygon2D] = []
	var seen := {} # shader and style of the first look node, read while it lives
	var warned := [false]
	var burned := [false]
	var watch := func() -> void:
		for c in stage.get_children():
			if c is MDSCombatZone and not c.is_queued_for_deletion():
				var n := (c as MDSCombatZone).get_look_node()
				if n and not n in looks:
					looks.append(n)
					if seen.is_empty():
						seen.merge({"shader": (n.material as ShaderMaterial).shader, "style": int((n.material as ShaderMaterial).get_shader_parameter(&"style"))})
				if n:
					var warn := float((n.material as ShaderMaterial).get_shader_parameter(&"warn"))
					warned[0] = warned[0] or warn > 0.5
					burned[0] = burned[0] or warn < 0.5
	await run_move(zones, ctx, 300, watch)
	for i in 90: # the zones outlive the move: they switch on after it
		await get_tree().physics_frame
		watch.call()
	check(not looks.is_empty(), "a zone with a look is drawn by its shader")
	check(seen.get("shader") == MDSMoveLook.AREA_SHADER, "with the area shader")
	check(seen.get("style") == MDSMoveLook.AREAS.find("lava"), "in its area's style")
	check(warned[0] and burned[0], "it warns, then burns")
	# No look: as before.
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	e = holder()
	await physics_frames(1)
	ctx = _ctx(e)
	var none := [0]
	await run_move(MDSMoveZones.new(), ctx, 300, func() -> void:
		for c in stage.get_children():
			if c is MDSCombatZone and (c as MDSCombatZone).get_look_node():
				none[0] += 1)
	check(none[0] == 0, "a zone with no look draws plain")

func _shot() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var shoot := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FORWARD, 1, 200.0, 0.0)
	shoot.windup = 0.0
	shoot.recovery = 0.0
	shoot.look = MDSMoveLook.make("ice")
	await run_move(shoot, ctx, 5)
	await physics_frames(2)
	var node: Polygon2D
	var shot: MDSBossShot
	for c in stage.get_children():
		if c is MDSBossShot:
			shot = c
			node = (c as MDSBossShot).get_look_node()
	check(node != null and (node.material as ShaderMaterial).shader == MDSMoveLook.SHOT_SHADER, "a shot with a look is drawn by the shot shader")
	check(node != null and int((node.material as ShaderMaterial).get_shader_parameter(&"style")) == MDSMoveLook.SHOTS.find("ice_shard"), "as an ice shard")
	check(node != null and absf(angle_difference(node.global_rotation, shot.velocity.angle())) < 0.05, "turned the way it flies")

func _inherit() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var inner := MDSMoveZones.new()
	var own := MDSMoveZones.new()
	own.look = MDSMoveLook.make("ice")
	var seq := MDSMoveSequence.new()
	seq.moves = [inner, own] as Array[MDSMove]
	seq.look = MDSMoveLook.make("acid")
	seq.begin(ctx)
	check(ctx.look_of(inner) == seq.look, "a move with no look wears its holder's")
	check(ctx.look_of(own) == own.look, "a move with its own keeps it")
	var styles := {}
	var frames := 0
	while frames < 600 and ctx.step(seq, 1.0 / 60.0) == MDSMove.Status.RUNNING:
		frames += 1
		await get_tree().physics_frame
		for c in stage.get_children():
			if c is MDSCombatZone and (c as MDSCombatZone).get_look_node():
				styles[int(((c as MDSCombatZone).get_look_node().material as ShaderMaterial).get_shader_parameter(&"style"))] = true
	check(styles.has(MDSMoveLook.AREAS.find("acid")) and styles.has(MDSMoveLook.AREAS.find("ice")), "each drew its own area (%s)" % [styles.keys()])

func _effects() -> void:
	await make_stage(Vector2(500, FLOOR_Y - 40.0))
	var e := holder()
	await physics_frames(1)
	var ctx := _ctx(e)
	var move := MDSMoveZones.new()
	move.look = MDSMoveLook.make("water")
	var fx := ctx.fx(MDSFightFX.Kind.CAST, e.global_position, 1.0, false, move)
	check(fx != null and fx.effect == "water_splash", "a move's look plays its own effect (%s)" % (fx.effect if fx else "none"))
	var plain := ctx.fx(MDSFightFX.Kind.CAST, e.global_position, 1.0, false, MDSMoveZones.new())
	check(plain == null or plain.effect != "water_splash", "a move with no look plays the fighter's")

func _editor() -> void:
	var tree_root := MDSMoveSequence.new()
	var a := MDSMoveZones.new()
	var b := MDSMoveZones.new()
	b.look = MDSMoveLook.make("fire")
	tree_root.moves = [a, b] as Array[MDSMove]
	var doc := MDSFightDocument.new()
	doc.open(tree_root)
	check(doc.set_look_preset("", "void") and tree_root.look and tree_root.look.preset == "void", "the editor sets a preset")
	check(doc.inherited_look("moves.0") == tree_root.look, "a move without one wears the root's")
	check(doc.looks_below("").size() == 1, "one move below has its own")
	check(doc.share_look("") and b.look == null, "sharing takes the moves' own looks away")
	(doc.undo as UndoRedo).undo()
	check(b.look and b.look.preset == "fire", "undo gives it back")
	check(doc.set_look("", null) and tree_root.look == null, "a look can be cleared")
	# The panel's section.
	var panel := MDSFightPanel.new()
	add_child(panel)
	await get_tree().process_frame
	panel.doc.open(tree_root)
	panel.selected_path = "moves.1"
	panel._rebuild_fields()
	var pick := panel.fields.find_child("LookPreset", true, false) as OptionButton
	check(pick != null and pick.get_item_text(pick.selected) == "fire", "the panel shows the move's preset")
	check(panel.fields.find_child("Field_area", true, false) is OptionButton, "and its area as a menu")
	check(panel.fields.find_child("Field_look", true, false) == null, "and no plain look field")
	(panel.fields.find_child("CopyLook", true, false) as Button).pressed.emit()
	check(panel.look_clipboard != null and panel.look_clipboard != b.look, "copy keeps a copy")
	panel.selected_path = "moves.0"
	panel._rebuild_fields()
	check(panel.fields.find_child("LookNote", true, false) != null, "a move with no look says what it wears")
	(panel.fields.find_child("PasteLook", true, false) as Button).pressed.emit()
	check(a.look != null and a.look.preset == "fire" and a.look != b.look, "paste gives it a copy")
	panel.queue_free()
	await get_tree().process_frame
