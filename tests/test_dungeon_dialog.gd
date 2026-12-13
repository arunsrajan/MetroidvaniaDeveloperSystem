extends "res://tests/test_case.gd"
## The panel's Generate dungeon dialog (MDSDungeonGenerateDialog, the Dungeon... buttons of Map
## tools and the Areas tab): it fills its fields for the world, shows what the plan holds, sets up
## the generator as its fields say, and Generate lays the area out beside the map as one undo
## step, the same area for the same settings. A Screens area takes the colors of its rock and open
## space.

func _run() -> void:
	_labels()
	await _fields()
	await _abilities()
	await _generate_flowing()
	await _generate_interlocked()
	await _beside_the_map()
	await _preview()
	await _old_names()
	await _color_and_graph()

func _dialog() -> MDSDungeonGenerateDialog:
	var d := MDSDungeonGenerateDialog.new()
	add_child(d)
	return d

func _labels() -> void:
	check(MDSDungeonGenerator.requirement_label("dash") == "Dash", "an ability reads as its name")
	check(MDSDungeonGenerator.requirement_label("item:moss_grotto_key_2") == "Key 2", "a key reads as Key 2")
	check(MDSDungeonGenerator.requirement_label("flag:weavers'_hollow_lever_1") == "Lever 1", "a lever reads as Lever 1")
	check(MDSDungeonGenerator.key_prefix("The Moss Grotto") == "moss_grotto_", "keys and levers are named after the area (%s)" % MDSDungeonGenerator.key_prefix("The Moss Grotto"))

func _fields() -> void:
	var world := MDSWorld.new()
	world.path = "res://tests/tmp/dialog.mdsworld.json"
	var d := _dialog()
	d.setup(world, Vector2i(5, 2), 0)
	await get_tree().process_frame
	check(d.at == Vector2i(5, 2) and d.layer == 0 and d.world == world, "it keeps where the area goes")
	check(not d.get_area_name().is_empty(), "it suggests a name (%s)" % d.get_area_name())
	check(d.get_info().begins_with("Plan:") and d.get_info().contains("can be finished"), "it shows what the plan holds: %s" % d.get_info())
	check(not d.get_ok_button().disabled, "Generate is on for a plan that can be finished")
	d.set_style("flowing")
	d.set_seed(3)
	d.set_room_count(0)
	var gen := d.make_generator()
	check(d.get_style() == "flowing" and gen.profile.style_name == MDSStyleProfile.flowing().style_name and gen.profile.rooms_max == MDSStyleProfile.flowing().rooms_max, "Flowing picks the Flowing style")
	check(gen.seed_value == 3 and gen.room_count == 0 and gen.layer == 0 and gen.set_start, "the seed, rooms, layer and start room come from the fields")
	check(Array(gen.abilities) == Array(MDSDungeonGenerateDialog.DEFAULT_FOUND) and gen.held.is_empty(), "first time, the generator's own abilities are ticked (%s)" % [gen.abilities])
	check(d.get_info().contains("Dash") and d.get_info().contains("a boss"), "the Flowing plan names its locks and its boss: %s" % d.get_info())
	d.set_style("interlocked")
	d.set_room_count(25)
	gen = d.make_generator()
	check(gen.profile.style_name == MDSStyleProfile.interlocked().style_name and gen.room_count == 25, "Interlocked picks the Interlocked style")
	check(d.get_info().contains("loop(s)"), "the Interlocked plan counts its loops: %s" % d.get_info())
	d.queue_free()

func _abilities() -> void:
	var d := _dialog()
	d.setup(MDSWorld.new(), Vector2i.ZERO, 0)
	d.set_abilities(["dash", "wall_jump", "glide"], ["double_jump"])
	var gen := d.make_generator()
	check(Array(gen.abilities) == ["dash", "wall_jump", "glide"], "the abilities found go in the list's order (%s)" % [gen.abilities])
	check(Array(gen.held) == ["double_jump"], "the abilities the player has go in held (%s)" % [gen.held])
	d._held["dash"].button_pressed = true
	gen = d.make_generator()
	check(not d._found["dash"].button_pressed and "dash" in gen.held and not "dash" in gen.abilities, "ticking Already has takes the ability out of Found here")
	d._found["dash"].button_pressed = true
	check(not d._held["dash"].button_pressed, "and the other way round")
	d.set_abilities([], [])
	check(d.make_generator().abilities.is_empty(), "no abilities: the locks are keys and levers (%s)" % d.get_info())
	d.queue_free()

func _generate_flowing() -> void:
	var world := MDSWorld.new()
	var d := _dialog()
	d.setup(world, Vector2i.ZERO, 0)
	d.set_style("flowing")
	d.set_seed(3)
	d.set_area_name("The Spirit Grove")
	var got: Array = []
	d.generated.connect(func(r: Dictionary) -> void: got.append(r))
	var r := d.generate_now()
	check(r.ok and got.size() == 1 and got[0].area == "The Spirit Grove", "Generate makes the area and says so")
	check(not d.get_make_scenes() and r.make_scenes == false, "room scenes are not made unless asked")
	check(world.has_area("The Spirit Grove") and world.get_area_rooms("The Spirit Grove").size() == r.rooms.size() and r.rooms.size() >= 8, "its %d rooms are in the world" % r.rooms.size())
	check(world.get_start_room() in r.rooms, "a world with no start room starts in it")
	var a := MDSAnalysis.new(MDSGraph.from_world(world, {}), world, {}).run()
	check(a.locked.is_empty() and a.disconnected.is_empty(), "the panel's own check can finish it")
	world.undo()
	check(world.get_room_ids().is_empty(), "one undo takes it all back")
	# An area name already in the world gets a new one: the dungeon is never mixed into it.
	world.add_area("Taken")
	d.set_area_name("Taken")
	r = d.generate_now()
	check(r.ok and r.area != "Taken" and world.get_area_rooms("Taken").is_empty(), "a taken name is swapped for a new one (%s)" % r.area)
	d.set_make_scenes(true)
	world.undo()
	r = d.generate_now()
	check(r.ok and r.make_scenes == true, "Create room scenes is passed on with the report, for the panel to build them")
	d.queue_free()

func _cells(world: MDSWorld) -> Dictionary:
	var out := {}
	for id in world.get_room_ids():
		out[id] = world.get_room_cells(id)
	return out

func _generate_interlocked() -> void:
	var worlds: Array[MDSWorld] = [MDSWorld.new(), MDSWorld.new()]
	var reports: Array = []
	for w in worlds:
		var d := _dialog()
		d.setup(w, Vector2i.ZERO, 0)
		d.set_style("interlocked")
		d.set_seed(1)
		d.set_room_count(25)
		d.set_abilities(["dash", "wall_jump", "double_jump"])
		d.set_area_name("The Weavers' Hollow")
		reports.append(d.generate_now())
		d.queue_free()
	check(reports[0].ok and reports[0].rooms.size() >= 20, "a Interlocked dungeon of %d rooms" % reports[0].rooms.size())
	check(_cells(worlds[0]) == _cells(worlds[1]), "the same settings make the same area")
	var a := MDSAnalysis.new(MDSGraph.from_world(worlds[0], {}), worlds[0], {}).run()
	check(a.locked.is_empty() and a.disconnected.is_empty() and a.spheres.size() >= 2, "it can be finished, in %d rounds" % a.spheres.size())

func _beside_the_map() -> void:
	var world := MDSWorld.new()
	var d := _dialog()
	d.setup(world, Vector2i.ZERO, 0)
	d.set_style("flowing")
	d.set_seed(5)
	var first := d.generate_now()
	var taken := {}
	for id in first.rooms:
		for c in world.get_room_cells(id):
			taken[c] = true
	var b := world.get_layer_bounds(0)
	var at := Vector2i((b.end / world.get_paint_cell()).ceil()) + Vector2i(1, 0)
	d.setup(world, at, 0)
	d.set_style("interlocked")
	d.set_seed(2)
	var second := d.generate_now()
	var overlap := 0
	for id in second.rooms:
		for c in world.get_room_cells(id):
			overlap += 1 if taken.has(c) else 0
	check(second.ok and overlap == 0, "a second dungeon beside the first takes none of its cells")
	check(second.area != first.area and world.get_areas().size() == 2, "it is an area of its own (%s, %s)" % [first.area, second.area])
	d.queue_free()

func _preview() -> void:
	var world := MDSWorld.new()
	var d := _dialog()
	d.setup(world, Vector2i.ZERO, 0)
	d.set_style("flowing")
	d.set_seed(3)
	d.set_area_name("The Spirit Grove")
	d.refresh_preview()
	await get_tree().process_frame
	var p := d.get_preview()
	check(not p.is_empty() and p.rooms.size() >= p.plan.nodes.size() and p.assign.size() == p.plan.nodes.size(), "the preview lays the rooms out (%d rooms)" % (p.plan.nodes.size() if not p.is_empty() else 0))
	check(world.get_room_ids().is_empty() and world.get_areas().is_empty(), "the preview writes nothing")
	check(d.get_info().contains("Laid out:") and d.get_info().contains("locked"), "the info counts the laid-out rooms and doors: %s" % d.get_info())
	# The preview is what Generate makes.
	var cells: Array = []
	for id: String in p.assign:
		var c: Dictionary = p.rooms[p.assign[id]]
		cells.append(c.size())
	cells.sort()
	var r := d.generate_now()
	await get_tree().process_frame
	var made: Array = []
	for id: String in r.rooms:
		made.append(world.get_room_cells(id).size())
	made.sort()
	check(r.ok and r.rooms.size() == p.plan.nodes.size() and made == cells, "Generate makes the rooms the preview showed (%d rooms)" % r.rooms.size())
	# Changing a setting redraws it a moment later.
	var before := d.get_preview()
	d.setup(world, Vector2i(200, 0), 0)
	d.set_style("interlocked")
	d.set_room_count(25)
	await get_tree().create_timer(0.1).timeout
	check(d.is_preview_pending() and d.get_preview() == before, "a change waits a moment, then lays out on a worker thread")
	var waited := 0
	while d.is_preview_pending() and waited < 600:
		await get_tree().create_timer(0.05).timeout
		waited += 1
	var after := d.get_preview()
	check(not after.is_empty() and after.plan.nodes.size() >= 25 and after != before, "a new style shows a new preview a moment later (%d rooms)" % (after.plan.nodes.size() if not after.is_empty() else 0))
	d.queue_free()

func _old_names() -> void:
	var d := _dialog()
	d.setup(MDSWorld.new(), Vector2i.ZERO, 0)
	d.set_style("ori")
	check(d.get_style() == "flowing", "the old name ori picks Flowing")
	d.set_style("silksong")
	check(d.get_style() == "interlocked", "the old name silksong picks Interlocked")
	var labels: Array[String] = []
	for s: Array in MDSDungeonGenerateDialog.STYLES:
		labels.append(s[1])
	var text := " ".join(labels)
	check(not text.contains("Ori") and not text.contains("Silksong"), "the style list names no game: %s" % text)
	d.queue_free()

func _color_and_graph() -> void:
	var world := MDSWorld.new()
	world.add_area("Red Place", Color(0.9, 0.1, 0.1))
	var d := _dialog()
	d.setup(world, Vector2i.ZERO, 0)
	var start := d.get_area_color()
	check(start.a > 0.0 and absf(start.h - 0.0) > 0.08 and absf(start.h - 1.0) > 0.08, "the color starts on a free hue, away from the red area (%s)" % start)
	check(d.make_generator().area_color == start, "the generator gets the color")
	var teal := Color(0.1, 0.7, 0.65)
	d.set_area_color(teal)
	d.set_style("screens")
	var rock := Color(0.25, 0.1, 0.1)
	var back := Color(0.1, 0.12, 0.3)
	d.set_passage_colors(rock, back)
	var prof := d.make_generator().profile
	check(d.is_passage_colors_shown() and prof.passage_rock == rock and prof.passage_back == back, "a Screens area takes the rock and open-space colors picked")
	d.set_style("interlocked")
	check(not d.is_passage_colors_shown(), "and only a Screens area shows them")
	d.set_seed(2)
	d.set_area_name("The Teal Caves")
	var plan := d.get_plan()
	check(plan != null and plan.nodes.size() >= 20 and not plan.edges.is_empty(), "the plan graph has the plan's places and links (%d places)" % (plan.nodes.size() if plan else 0))
	var pos := d._graph_positions(plan, Rect2(0, 0, 400, 400))
	var inside := pos.size() == plan.nodes.size()
	var start_left := true
	for id: String in pos:
		inside = inside and Rect2(0, 0, 400, 400).has_point(pos[id])
		start_left = start_left and pos[plan.start].x <= pos[id].x
	check(inside and start_left, "every place is drawn inside the graph, the start furthest left")
	d.show_view(1)
	await get_tree().process_frame
	check(d._views.get_current_tab_control() == d._graph_box and d._views.get_tab_title(1) == "Plan graph", "the Plan graph tab shows the graph")
	d.set_seed(5)
	check(d.get_plan() != plan, "a new seed draws a new plan")
	var r := d.generate_now()
	var got := world.get_area_color("The Teal Caves")
	check(r.ok and absf(got.r - teal.r) < 0.01 and absf(got.g - teal.g) < 0.01 and absf(got.b - teal.b) < 0.01, "the area gets the color picked (%s)" % got)
	d.setup(world, Vector2i(300, 0), 0)
	check(absf(d.get_area_color().h - teal.h) > 0.03, "opening again starts on another free color (%s)" % d.get_area_color())
	d.queue_free()
