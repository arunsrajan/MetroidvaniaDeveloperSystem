extends "res://tests/test_case.gd"
## The procedural dungeon generator: progression plans (MDSProgressionGraph,
## MDSProgressionGenerator with its assumed fill), the Flowing and Interlocked style profiles
## (MDSStyleProfile), what a player can cross with which abilities and whether gates tell the
## truth (MDSTraversal), and whole areas laid out in a world (MDSDungeonGenerator).

func _run() -> void:
	_plan_by_hand()
	_plans_finishable()
	_plan_styles()
	_plan_same_seed()
	_profiles()
	_traversal()
	_gate_honesty()
	_ori_area()
	_interlocked_area()
	_beside_other_rooms()

func _plan_by_hand() -> void:
	var g := MDSProgressionGraph.new()
	g.add_node("start", "start")
	g.add_node("tree", "item", ["dash"])
	g.add_node("cliff", "path", [], false, 1)
	g.add_edge("start", "tree")
	g.add_edge("start", "cliff", ["dash"])
	var c := g.check()
	check(c.ok and c.spheres.size() == 2, "a plan whose dash is found before the cliff needs it can be finished in two rounds")
	check(g.loop_count() == 0 and g.dead_ends().size() == 2, "it has no loops and two dead ends")
	g.get_node("tree").grants = []
	c = g.check()
	check(not c.ok and c.unreached == ["cliff"] and c.missing == PackedStringArray(["dash"]), "without the dash the cliff is never reached")
	g.add_node("ledge", "path")
	g.add_edge("cliff", "ledge", [], true)
	check(g.reachable({"dash": 1}).has("ledge") and g.reachable({"dash": 1}, "ledge").size() == 1, "a one-way edge can be walked one way only")
	var copy := MDSProgressionGraph.from_dict(g.to_dict())
	check(copy.nodes.size() == g.nodes.size() and copy.edges.size() == g.edges.size() and copy.start == "start", "a plan survives being saved and loaded")

func _plans_finishable() -> void:
	var t := Time.get_ticks_msec()
	var bad: Array = []
	for style in ["flowing", "interlocked"]:
		var seeds := 1000 if style == "flowing" else 300
		for s in seeds:
			var gen := MDSProgressionGenerator.new()
			gen.profile = MDSStyleProfile.preset(style)
			gen.seed_value = s
			var plan := gen.generate()
			if not plan.check().ok:
				bad.append("%s %d" % [style, s])
	check(bad.is_empty(), "1000 Flowing and 300 Interlocked plans can all be finished (%s) in %d ms" % [", ".join(bad.slice(0, 5)), Time.get_ticks_msec() - t])

## Counts of what a plan has.
func _stats(plan: MDSProgressionGraph) -> Dictionary:
	var kinds: Dictionary = {}
	for id in plan.get_node_ids():
		var k: String = plan.get_node(id).kind
		kinds[k] = int(kinds.get(k, 0)) + 1
	var edge_kinds: Dictionary = {}
	for e: Dictionary in plan.edges:
		edge_kinds[e.kind] = int(edge_kinds.get(e.kind, 0)) + 1
	return {"kinds": kinds, "edges": edge_kinds}

func _plan_styles() -> void:
	var flow_ok := true
	var dense_ok := true
	var flow_loops := 0
	var dense_loops := 0
	var dense_keys := 0
	var dense_shortcuts := 0
	for s in 20:
		var gen := MDSProgressionGenerator.new()
		gen.profile = MDSStyleProfile.flowing()
		gen.seed_value = s
		var plan := gen.generate()
		var st := _stats(plan)
		var escape := plan.get_node_ids().filter(func(id: String) -> bool: return "escape" in plan.get_node(id).tags)
		var last: String = plan.get_node_ids().filter(func(id: String) -> bool: return not plan.get_node(id).optional).back()
		flow_ok = flow_ok and plan.nodes.size() <= gen.profile.rooms_max + 3 and int(st.kinds.get("boss", 0)) == 1 and escape.size() == 2 and "escape" in plan.get_node(last).tags
		flow_ok = flow_ok and plan.dead_ends().size() <= plan.meta.locks.size() + 3
		flow_loops += plan.loop_count()
		gen.profile = MDSStyleProfile.interlocked()
		plan = gen.generate()
		st = _stats(plan)
		var saves: Array = plan.get_node_ids().filter(func(id: String) -> bool: return plan.get_node(id).kind in ["save", "start"])
		var to_save := plan.distances(saves)
		var farthest: int = to_save.values().max()
		dense_ok = dense_ok and plan.nodes.size() >= 20 and saves.size() >= 2 and farthest <= 4 and int(st.kinds.get("boss", 0)) == 1
		dense_loops += plan.loop_count()
		dense_shortcuts += int(st.edges.get("shortcut", 0))
		for r in plan.requirements():
			if r.begins_with("item:") or r.begins_with("flag:"):
				dense_keys += 1
	check(flow_ok, "Flowing plans: about 8 to 12 rooms, one boss, an escape run of two rooms at the end, few dead ends")
	check(flow_loops >= 20, "Flowing plans have a loop or two (%d in 20 plans)" % flow_loops)
	check(dense_ok, "Interlocked plans: 20 or more rooms, every room within four of a save, one boss")
	check(dense_loops >= 20 * 4 and dense_shortcuts >= 20 * 2 and dense_keys >= 20, "Interlocked plans have many loops (%d), shortcuts (%d) and keys or levers (%d) in 20 plans" % [dense_loops, dense_shortcuts, dense_keys])
	# Saves before locks in Flowing: the room in front of each lock's gate.
	var gen := MDSProgressionGenerator.new()
	gen.profile = MDSStyleProfile.flowing()
	gen.seed_value = 5
	var plan := gen.generate()
	var saved := true
	for e: Dictionary in plan.edges:
		if e.requires.is_empty() or plan.get_node(e.a).optional or plan.get_node(e.b).optional:
			continue
		if not plan.get_node(e.a).kind in ["save", "start"]:
			saved = false
	check(saved, "Flowing puts a save in front of each lock")
	# Abilities held on arrival are never handed out.
	gen.held = ["dash"]
	plan = gen.generate()
	check(plan.sources_of("dash").is_empty() and not "dash" in plan.meta.locks and plan.check().ok, "an ability the player already has is not handed out again")

func _plan_same_seed() -> void:
	var a := MDSProgressionGenerator.new()
	a.profile = MDSStyleProfile.interlocked()
	a.seed_value = 9
	var b := MDSProgressionGenerator.new()
	b.profile = MDSStyleProfile.interlocked()
	b.seed_value = 9
	check(JSON.stringify(a.generate().to_dict()) == JSON.stringify(b.generate().to_dict()), "the same seed makes the same plan")
	b.seed_value = 10
	check(JSON.stringify(a.generate().to_dict()) != JSON.stringify(b.generate().to_dict()), "another seed makes another plan")

func _profiles() -> void:
	var world := MDSWorld.new()
	var flow := MDSStyleProfile.flowing()
	var sizes := flow.room_cells(world)
	check(sizes[0] == Vector2i(8, 4) and sizes[1] == Vector2i(12, 8), "Flowing rooms are 2 to 3 screens across and 1 to 2 down (%s, %s paint cells)" % [sizes[0], sizes[1]])
	var dense := MDSStyleProfile.interlocked()
	check(dense.rooms_min > flow.rooms_max and dense.loops_min > flow.loops_max and dense.ability_share < flow.ability_share and dense.save_every > 0 and flow.escape_run and not dense.escape_run, "Interlocked areas are bigger, loop more, use more keys and levers and save more often; Flowing ends with an escape run")
	var copy := MDSStyleProfile.from_dict(dense.to_dict())
	check(JSON.stringify(copy.to_dict()) == JSON.stringify(dense.to_dict()), "a profile survives being saved and loaded")
	check(flow.cave_fills("path").cave.style == "outdoor" and flow.cave_fills("boss").cave.style == "arena" and dense.cave_fills("hub").cave.style == "rooms", "rooms get cave styles to suit them")
	check(MDSStyleProfile.preset("Hollow Knight").style_name == "interlocked" and MDSStyleProfile.preset("nope").style_name == "custom", "presets by name")
	var old_flow := MDSStyleProfile.ori()
	var old_dense := MDSStyleProfile.silksong()
	check(old_flow.style_name == "flowing" and old_flow.rooms_max == flow.rooms_max and old_dense.style_name == "interlocked" and old_dense.rooms_min == dense.rooms_min, "the old preset names still make the same styles")
	check(MDSStyleProfile.preset("ori").style_name == "flowing" and MDSStyleProfile.preset("Silksong").style_name == "interlocked", "the old names still work as preset names")
	var saved_old := MDSStyleProfile.flowing()
	saved_old.style_name = "ori"
	check(saved_old.is_flowing() and flow.is_flowing() and not dense.is_flowing(), "a profile saved under the old name still lays out as flowing")

## Open cells of a box (x0..x1, y0..y1).
func _box(x0: int, y0: int, x1: int, y1: int, into: Dictionary = {}) -> Dictionary:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			into[Vector2i(x, y)] = true
	return into

func _traversal() -> void:
	var t := MDSTraversal.from_config(MDSMovementConfig.new(), 32.0)
	check_near(t.jump_px, 90.1, 0.5, "the jump is v²/2g high")
	check_near(t.dash_px, 96.0, 0.1, "the dash is speed times time long")
	var base := t.params([])
	var double := t.params(["double_jump"])
	check(base.jump_h == 2 and double.jump_h == 5 and t.params(["dash"]).jump_w > base.jump_w and t.params(["wall_jump"]).wall_climb, "abilities reach higher and farther (%s, %s)" % [base, double])
	# A flat room: anyone crosses it.
	var flat := _box(1, 1, 18, 10)
	var sig := t.signature(flat, {"left1": Vector2i(1, 10), "right1": Vector2i(18, 10)})
	check(sig["left1>right1"] == [[]] and sig["right1>left1"] == [[]], "a flat room needs nothing")
	# A wall four tiles high in the middle: a second jump or the grapple gets over it.
	var walled := flat.duplicate()
	for y in range(7, 11):
		walled.erase(Vector2i(10, y))
	sig = t.signature(walled, {"left1": Vector2i(1, 10), "right1": Vector2i(18, 10)})
	var over: Array = sig["left1>right1"]
	check(not over.has([]) and over.has(["double_jump"]) and over.has(["grapple"]), "a wall needs a second jump or the grapple (%s)" % [over])
	check(not MDSTraversal.passes(over, ["dash"]) and MDSTraversal.passes(over, ["dash", "double_jump"]), "dash alone doesn't get over it")
	# A narrow shaft up to a top gate: only wall jumps climb it; falling back needs nothing.
	var shaft := _box(1, 10, 10, 10)
	_box(5, 1, 5, 9, shaft)
	sig = t.signature(shaft, {"left1": Vector2i(1, 10), "top1": Vector2i(5, 1)})
	check(sig["left1>top1"] == [["wall_jump"]] and sig["top1>left1"] == [[]], "a tall shaft needs wall jumps up and nothing down (%s, %s)" % [sig["left1>top1"], sig["top1>left1"]])
	check(MDSTraversal.minimal([["dash"], ["dash", "glide"], []]) == [[]], "only the smallest sets are kept")
	check(MDSTraversal.ability_requirements(["dash", "ability:wall_jump", "item:key", "flag:x"]) == ["dash", "wall_jump"], "the abilities among a gate's requirements")

func _gate_honesty() -> void:
	var world := MDSWorld.new()
	var s := world.get_default_room_size()
	var a := world.add_room("A", Rect2(Vector2.ZERO, s), 0)
	var b := world.add_room("B", Rect2(Vector2(s.x, 0), s), 0)
	var a_left := world.add_gate(a, Vector2(0, s.y - 64), "left", "left1", false)
	var a_right := world.add_gate(a, Vector2(s.x, s.y - 64), "right", "right1", false)
	var b_left := world.add_gate(b, Vector2(s.x, s.y - 64), "left", "left1", false)
	world.connect_gates(a, a_right, b, b_left)
	world.set_gate_value(a, a_right, "requires", ["dash"])
	world.set_room_value(a, "traverse", {"left1>right1": [["dash"]], "right1>left1": [[]]})
	check(MDSTraversal.check_world(world).is_empty(), "a dash door is honest when its room can't be crossed to it without dash")
	world.set_room_value(a, "traverse", {"left1>right1": [[]], "right1>left1": [[]]})
	var issues := MDSTraversal.check_world(world)
	check(issues.size() == 1 and issues[0].problem == "too_easy" and issues[0].requires == ["dash"], "it is too easy when the room is crossed without dash")
	world.set_room_value(a, "traverse", {"left1>right1": [], "right1>left1": [[]]})
	issues = MDSTraversal.check_world(world)
	check(issues.size() == 1 and issues[0].problem == "blocked", "it is blocked when nothing gets to it")
	world.set_room_value(a, "traverse", {})
	check(MDSTraversal.check_world(world).is_empty(), "rooms with no signature are left out")
	var cells := MDSTraversal.gate_cells(world, a, 32.0)
	check(cells.left1.x == 1 and cells.right1.x == int(s.x / 32) - 2, "gate cells sit one tile inside the room (%s)" % [cells])
	check(not a_left.is_empty(), "the test room has its gates")

## Plays the whole world from its start (MDSAnalysis): {analysis, ok}.
func _play(world: MDSWorld) -> MDSAnalysis:
	return MDSAnalysis.new(MDSGraph.from_world(world, {}), world, {}).run()

func _ori_area() -> void:
	var world := MDSWorld.new()
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.flowing()
	gen.seed_value = 3
	var t := Time.get_ticks_msec()
	var report := gen.generate(world, "The Spirit Grove")
	var ids: Array = report.rooms
	check(report.ok and ids.size() >= 8 and ids.size() <= 16, "an Flowing area is laid out (%d rooms, %d ms)" % [ids.size(), Time.get_ticks_msec() - t])
	check(report.dropped.is_empty(), "every edge of its plan is held by touching rooms (%s)" % [report.issues])
	check(ids.all(func(id: String) -> bool: return world.get_room_area(id) == "The Spirit Grove" and world.get_room_value(id, "gen", {}).has("node")), "each room is in the area and knows its place in the plan")
	var bosses := ids.filter(func(id: String) -> bool: return world.get_room_value(id, "type", "") == "boss")
	var saves := ids.filter(func(id: String) -> bool: return world.get_room_value(id, "type", "") == "save")
	check(bosses.size() == 1 and saves.size() >= 2, "one boss room and save rooms (%d)" % saves.size())
	check(world.get_start_room() == report.room_of["start"], "the area's start is the world's start")
	var a := _play(world)
	check(a.locked.is_empty() and a.disconnected.is_empty(), "played from the start, every room is reached (locked %s, cut off %s)" % [a.locked, a.disconnected])
	var plan := MDSProgressionGraph.from_dict(report.plan)
	check(a.spheres.size() >= plan.meta.locks.size() + 1, "it takes a round per lock (%d rounds)" % a.spheres.size())
	var lock_doors := 0
	for id in ids:
		for g in world.get_gates(id).values():
			if not g.get("requires", []).is_empty():
				lock_doors += 1
	check(lock_doors >= plan.meta.locks.size() * 2, "its locks are door requirements, on both sides (%d gates)" % lock_doors)
	var escape := ids.filter(func(id: String) -> bool: return "escape" in world.get_room_value(id, "gen", {}).get("tags", []))
	var one_way := 0
	for id in escape:
		for g in world.get_gates(id).values():
			if g.get("one_way", false):
				one_way += 1
	check(escape.size() == 2 and one_way >= 1, "the escape run is one way (%d one-way gates)" % one_way)
	check(world.get_areas()["The Spirit Grove"].has("gen"), "the area keeps its seed and plan")
	world.undo()
	check(world.get_room_ids().is_empty(), "one undo takes the whole area away")

func _interlocked_area() -> void:
	var world := MDSWorld.new()
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.interlocked()
	gen.seed_value = 1
	gen.room_count = 25
	var t := Time.get_ticks_msec()
	var report := gen.generate(world, "The Weavers' Hollow")
	var ids: Array = report.rooms
	check(report.ok and ids.size() >= 25, "a 25-room Interlocked area is laid out (%d rooms, %d ms)" % [ids.size(), Time.get_ticks_msec() - t])
	var a := _play(world)
	check(a.locked.is_empty() and a.disconnected.is_empty(), "played from the start, every room is reached (locked %s, cut off %s)" % [a.locked, a.disconnected])
	var plan := MDSProgressionGraph.from_dict(report.plan)
	check(plan.check().ok and plan.loop_count() >= 1, "the laid-out plan can be finished and keeps loops (%d)" % plan.loop_count())
	var keys := 0
	for id in ids:
		for g in world.get_room_grants(id):
			if g.begins_with("item:") or g.begins_with("flag:"):
				keys += 1
	var shortcuts := 0
	for e: Dictionary in plan.edges:
		if e.kind == "shortcut":
			shortcuts += 1
	check(keys + shortcuts >= 1, "keys, levers or shortcuts are in it (%d, %d)" % [keys, shortcuts])
	var types: Dictionary = {}
	for id in ids:
		var ty: String = world.get_room_value(id, "type", "")
		types[ty] = int(types.get(ty, 0)) + 1
	check(int(types.get("save", 0)) >= 3 and int(types.get("treasure", 0)) >= 2, "saves every few rooms and treasure rooms (%s)" % [types])
	# The same seed lays out the same area.
	var again := MDSWorld.new()
	var gen2 := MDSDungeonGenerator.new()
	gen2.profile = MDSStyleProfile.interlocked()
	gen2.seed_value = 1
	gen2.room_count = 25
	gen2.generate(again, "The Weavers' Hollow")
	check(JSON.stringify(again.data.rooms) == JSON.stringify(world.data.rooms), "the same seed lays out the same area")

func _beside_other_rooms() -> void:
	var world := MDSWorld.new()
	var cell := world.get_paint_cell()
	world.add_room("Old", Rect2(Vector2.ZERO, cell * Vector2(12, 8)), 0, "Old Town")
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.flowing()
	gen.seed_value = 8
	var report := gen.generate(world, "The New Reach", Vector2i(0, 0))
	var old_cells := world.get_room_cells("Old")
	var overlap := false
	for id: String in report.rooms:
		for c in world.get_room_cells(id):
			if old_cells.has(c):
				overlap = true
	check(report.ok and not overlap, "an area made over other rooms leaves them alone")
	check(world.get_start_room() == report.room_of["start"], "a world with no start room gets the area's")
