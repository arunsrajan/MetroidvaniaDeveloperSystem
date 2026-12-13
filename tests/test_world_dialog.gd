extends "res://tests/test_case.gd"
## The World... dialog's room preview and plan graph, as the Dungeon... dialog has them: the world
## laid out in a copy before Generate (the world itself untouched), the same rooms Generate then
## makes, an area shown alone, and a room selected by a click in either view and described. Each
## area's color on the map, and a Screens area's rock and open-space colors, as Generate uses them.
## Generate writes the world laid out for the preview, not laying it out again, and never on the
## editor's thread; the views keep their drawing inside them; room scenes are checked once.

func _run() -> void:
	await _preview()
	await _select()
	await _later()
	await _colors()
	await _fast()
	await _checked_once()

func _close(d: MDSWorldGenerateDialog) -> void:
	d.hide()
	d.free()

func _dialog(world: MDSWorld) -> MDSWorldGenerateDialog:
	var d := MDSWorldGenerateDialog.new()
	add_child(d)
	d.setup(world, Vector2i.ZERO, 0)
	d.popup()
	return d

func _preview() -> void:
	var world := MDSWorld.new()
	var d := _dialog(world)
	d.set_area_count(2)
	d.set_seed(11)
	d.refresh_preview()
	var p := d.get_preview()
	check(p.get("ok", false) and p.areas.size() == 2 and not p.rooms.is_empty(), "the dialog lays the world out before Generate (%d rooms)" % p.get("rooms", []).size())
	check(world.get_room_ids().is_empty() and not world.can_undo(), "the preview leaves the world as it was")
	check("Laid out: %d rooms in 2 areas" % p.rooms.size() in d.get_info(), "and says what it laid out: %s" % d.get_info())
	var plan: MDSProgressionGraph = p.plan
	check(plan.nodes.size() == p.rooms.size() and plan.start.begins_with("0:"), "the world's plan has a place per room and starts in the first area")
	check(plan.distances([plan.start]).size() == plan.nodes.size(), "every place of the world's plan is reached from its start")
	var areas_ok := true
	var area_doors := 0
	for door: Dictionary in p.doors:
		if int(p.rooms[door.a].area) != int(p.rooms[door.b].area):
			area_doors += 1
			areas_ok = areas_ok and not (door.requires as Array).is_empty()
	check(area_doors == 1 and areas_ok, "the areas are joined by one locked door")
	await get_tree().process_frame
	d.show_view(1)
	await get_tree().process_frame
	check(d._views.get_tab_title(0) == "Rooms" and d._views.get_tab_title(1) == "Plan graph" and d._views.get_current_tab_control() == d._graph_box, "the dialog has the Rooms and Plan graph tabs, as the Dungeon dialog has")
	var ids: Array = p.rooms.map(func(r: Dictionary) -> String: return r.id)
	var r := d.generate_now()
	var made: Array = Array(world.get_room_ids())
	ids.sort()
	made.sort()
	check(r.ok and made == ids, "Generate makes the rooms the preview showed")
	_close(d)

func _select() -> void:
	var world := MDSWorld.new()
	var d := _dialog(world)
	d.set_area_count(2)
	d.set_area_name(1, "Low Halls")
	d.set_seed(3)
	d.refresh_preview()
	var p := d.get_preview()
	await get_tree().process_frame
	check(d.get_selected_room() == -1 and "Click a room" in d.get_selected_text(), "nothing is selected at first, and the line says how to select")
	# A click on a cell of the second area's start.
	var pick := -1
	for i in p.rooms.size():
		if int(p.rooms[i].area) == 1 and p.rooms[i].kind == "start":
			pick = i
	var size: Vector2 = d._preview_box.size
	check(size.x > 100.0 and size.y > 100.0, "the room preview has room to draw (%s)" % size)
	var f := MDSPlanViews.fit(p, size)
	var cell: Vector2i = p.rooms[pick].cells.keys()[0]
	d.click_preview(f.offset + (Vector2(cell - f.lo) + Vector2(0.5, 0.5)) * f.k)
	check(d.get_selected_room() == pick, "a click on a room in the preview selects it")
	var text := d.get_selected_text()
	check(p.rooms[pick].id in text and "area 2, Low Halls" in text and "the area's start" in text, "the line names the room, its area and what it is: %s" % text)
	check("door to area 1" in text and "needs" in text, "and the locked door it opens off: %s" % text)
	d.click_preview(Vector2(-50, -50))
	check(d.get_selected_room() == -1, "a click off the rooms selects nothing")
	d.show_area(1)
	check(d.get_shown_area() == 1 and d.get_shown_plan() == p.areas[1].plan, "an area shown alone has its own plan in the graph")
	d.show_view(1)
	await get_tree().process_frame
	var g := d.get_shown_plan()
	var gsize: Vector2 = d._graph_box.size
	var pos := MDSPlanViews.graph_positions(g, Rect2(Vector2.ZERO, gsize))
	d.click_graph(pos[str(p.rooms[pick].node)])
	check(d.get_selected_room() == pick, "a click on a place in the graph selects its room")
	var first := -1
	for i in p.rooms.size():
		if int(p.rooms[i].area) == 0:
			first = i
			break
	d.select_room(first)
	check(d.get_shown_area() == 0 and "area 1" in d.get_selected_text(), "selecting a room of another area shows that area")
	d.show_area(-1)
	await get_tree().process_frame
	pos = MDSPlanViews.graph_positions(d.get_shown_plan(), Rect2(Vector2.ZERO, gsize))
	d.click_graph(pos["1:" + str(p.rooms[pick].node)])
	check(d.get_shown_area() == -1 and d.get_selected_room() == pick, "the whole world's graph selects rooms of any area")
	_close(d)

func _later() -> void:
	var world := MDSWorld.new()
	var d := _dialog(world)
	d.set_area_count(2)
	d.refresh_preview()
	var before: Array = d.get_preview().rooms.map(func(r: Dictionary) -> String: return r.id)
	d.set_seed(21)
	check(d.is_preview_pending() and "Laying out the preview" in d.get_info(), "a change waits a moment, then lays the world out again")
	var frames := 0
	while d.is_preview_pending() and frames < 3000:
		await get_tree().process_frame
		frames += 1
	var after: Array = d.get_preview().rooms.map(func(r: Dictionary) -> String: return r.id)
	check(not d.is_preview_pending() and d.get_preview().ok and after != before, "the new layout shows when it is ready, without holding the editor up")
	_close(d)

func _colors() -> void:
	var world := MDSWorld.new()
	world.add_area("Old Halls", Color.from_hsv(0.0, 0.55, 0.72))
	var d := _dialog(world)
	d.set_area_count(2)
	d.set_seed(5)
	var a := d.get_area_color(0)
	var b := d.get_area_color(1)
	var far := func(x: Color, y: Color) -> float: return minf(absf(x.h - y.h), 1.0 - absf(x.h - y.h))
	check(far.call(a, b) > 0.1 and far.call(a, world.get_area_color("Old Halls")) > 0.1 and far.call(b, world.get_area_color("Old Halls")) > 0.1, "each area starts on a map color far from the others (%s, %s)" % [a, b])
	d.set_area_style(0, "flowing")
	d.set_area_style(1, "screens")
	check(not d.is_area_passage_colors_shown(0) and d.is_area_passage_colors_shown(1), "rock and open-space colors show for a Screens area only")
	# 8-bit colors, as the world saves them.
	var mine := Color8(51, 153, 77)
	var rock := Color8(77, 26, 26)
	var back := Color8(26, 26, 77)
	d.set_area_color(1, mine)
	d.set_area_passage_colors(1, rock, back)
	d.refresh_preview()
	var p := d.get_preview()
	check(p.get("ok", false) and (p.area_colors[1] as Color).is_equal_approx(mine), "the preview draws the area in the color picked")
	var r := d.generate_now()
	check(r.ok, "the world is made")
	var area: String = r.areas[1].name
	check(world.get_area_color(area).is_equal_approx(mine), "Generate gives the area the color picked")
	var room: String = r.areas[1].rooms[0]
	var fills := MDSGeneratedScenes.room_fills(world, room)
	check(Color(fills.cave.get("rock_color", "")).is_equal_approx(rock) and Color(fills.cave.get("back_color", "")).is_equal_approx(back), "and paints its passages in the rock and open-space colors picked (%s)" % [fills.cave])
	_close(d)

func _fast() -> void:
	var world := MDSWorld.new()
	var d := _dialog(world)
	d.set_area_count(2)
	d.set_seed(5)
	d.refresh_preview()
	var p := d.get_preview()
	check(d._preview_box.clip_contents and d._graph_box.clip_contents, "the room preview and the plan graph keep their drawing inside them (an area shown alone leaves the others outside)")
	check(d.is_preview_current(), "the preview is the layout of the settings as they are")
	# Generate writes that layout: no laying out again (the generator isn't run).
	var t := Time.get_ticks_msec()
	var r := d.generate_now()
	var took := Time.get_ticks_msec() - t
	var made: Array = Array(world.get_room_ids())
	var ids: Array = p.rooms.map(func(x: Dictionary) -> String: return x.id)
	made.sort()
	ids.sort()
	check(r.ok and made == ids and r.rooms.size() == ids.size() and not world.get_start_room().is_empty(), "Generate writes the world the preview laid out (%d rooms)" % made.size())
	check(took < 1000, "and does it at once, without laying it out again (%d ms)" % took)
	check(world.undo() and world.get_room_ids().is_empty(), "as one undo step")
	_close(d)
	# Generate pressed while the settings just changed: the world is laid out on the worker thread
	# first, and written once it is ready; the editor's thread doesn't wait on it.
	world = MDSWorld.new()
	d = _dialog(world)
	d.set_area_count(2)
	d.set_seed(6)
	var got: Array = []
	d.generated.connect(func(rep: Dictionary) -> void: got.append(rep))
	check(not d.is_preview_current(), "a change of settings makes the shown layout out of date")
	d._on_generate_pressed()
	check(got.is_empty() and world.get_room_ids().is_empty() and d.get_ok_button().disabled, "Generate pressed then waits for the layout, the world untouched meanwhile")
	var waited := 0
	while got.is_empty() and waited < 1200:
		await get_tree().process_frame
		waited += 1
	check(got.size() == 1 and got[0].ok and world.get_room_ids().size() == (d.get_preview().rooms as Array).size(), "and writes it once it is laid out (%d rooms)" % world.get_room_ids().size())
	_close(d)
	# The world changed since the preview: laid out again for the world as it is.
	world = MDSWorld.new()
	d = _dialog(world)
	d.set_area_count(2)
	d.set_seed(7)
	d.refresh_preview()
	world.checkpoint()
	world.add_area("Elsewhere", Color(0.3, 0.3, 0.3))
	check(not d.is_preview_current(), "a change to the world makes the shown layout out of date")
	r = d.generate_now()
	check(r.ok and not world.get_room_ids().is_empty(), "Generate then lays the world out again (%d rooms)" % world.get_room_ids().size())
	_close(d)

# Room scenes: the check that runs after the objects are placed gives what a fresh check of the
# saved scene gives (the Issues tab's), though it reuses the jumps the first check tried.
func _checked_once() -> void:
	var world := MDSWorld.new()
	var gen := MDSWorldGenerator.new()
	gen.area_count = 2
	gen.abilities = MDSDungeonGenerateDialog.DEFAULT_FOUND
	gen.seed_value = 3
	var r := gen.generate(world, Vector2i.ZERO)
	var ids: Array[String] = []
	ids.assign(r.rooms.slice(0, 6))
	var tiles := MDSTilesetFactory.get_or_create(TMP + "/world_dialog_tiles.tres")
	var built := MDSGeneratedScenes.build(world, ids, func(id: String) -> String: return TMP + "/world_dialog_%s.tscn" % id, {}, tiles, 1, self)
	var same := true
	var objects := 0
	for id in ids:
		var after: Array = (built.issues.get(id, []) as Array).filter(func(i: Dictionary) -> bool: return i.kind != "placement").map(func(i: Dictionary) -> String: return i.message)
		var fresh: Array = MDSGeneratedScenes.check_room(world, id, self).map(func(i: Dictionary) -> String: return i.message)
		after.sort()
		fresh.sort()
		same = same and after == fresh
		objects += (built.placed.get(id, []) as Array).size()
	check(same and objects > 0, "a room scene's check after its %d objects are placed matches a fresh check of the saved scene" % objects)
