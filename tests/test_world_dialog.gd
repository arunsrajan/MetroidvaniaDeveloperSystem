extends "res://tests/test_case.gd"
## The World... dialog's room preview and plan graph, as the Dungeon... dialog has them: the world
## laid out in a copy before Generate (the world itself untouched), the same rooms Generate then
## makes, an area shown alone, and a room selected by a click in either view and described. Each
## area's color on the map, and a Screens area's rock and open-space colors, as Generate uses them.

func _run() -> void:
	await _preview()
	await _select()
	await _later()
	await _colors()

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
