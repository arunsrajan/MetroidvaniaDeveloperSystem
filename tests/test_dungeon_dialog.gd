extends "res://tests/test_case.gd"
## The panel's Generate dungeon dialog (MDSDungeonGenerateDialog, the Dungeon... buttons of Map
## tools and the Areas tab): it fills its fields for the world, shows what the plan holds, sets up
## the generator as its fields say, and Generate lays the area out beside the map as one undo
## step, the same area for the same settings.

func _run() -> void:
	_labels()
	await _fields()
	await _abilities()
	await _generate_ori()
	await _generate_silksong()
	await _beside_the_map()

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
	d.set_style("ori")
	d.set_seed(3)
	d.set_room_count(0)
	var gen := d.make_generator()
	check(d.get_style() == "ori" and gen.profile.style_name == MDSStyleProfile.ori().style_name and gen.profile.rooms_max == MDSStyleProfile.ori().rooms_max, "Ori picks the Ori style")
	check(gen.seed_value == 3 and gen.room_count == 0 and gen.layer == 0 and gen.set_start, "the seed, rooms, layer and start room come from the fields")
	check(Array(gen.abilities) == Array(MDSDungeonGenerateDialog.DEFAULT_FOUND) and gen.held.is_empty(), "first time, the generator's own abilities are ticked (%s)" % [gen.abilities])
	check(d.get_info().contains("Dash") and d.get_info().contains("a boss"), "the Ori plan names its locks and its boss: %s" % d.get_info())
	d.set_style("silksong")
	d.set_room_count(25)
	gen = d.make_generator()
	check(gen.profile.style_name == MDSStyleProfile.silksong().style_name and gen.room_count == 25, "Silksong picks the Silksong style")
	check(d.get_info().contains("loop(s)"), "the Silksong plan counts its loops: %s" % d.get_info())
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

func _generate_ori() -> void:
	var world := MDSWorld.new()
	var d := _dialog()
	d.setup(world, Vector2i.ZERO, 0)
	d.set_style("ori")
	d.set_seed(3)
	d.set_area_name("The Spirit Grove")
	var got: Array = []
	d.generated.connect(func(r: Dictionary) -> void: got.append(r))
	var r := d.generate_now()
	check(r.ok and got.size() == 1 and got[0].area == "The Spirit Grove", "Generate makes the area and says so")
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
	d.queue_free()

func _cells(world: MDSWorld) -> Dictionary:
	var out := {}
	for id in world.get_room_ids():
		out[id] = world.get_room_cells(id)
	return out

func _generate_silksong() -> void:
	var worlds: Array[MDSWorld] = [MDSWorld.new(), MDSWorld.new()]
	var reports: Array = []
	for w in worlds:
		var d := _dialog()
		d.setup(w, Vector2i.ZERO, 0)
		d.set_style("silksong")
		d.set_seed(1)
		d.set_room_count(25)
		d.set_abilities(["dash", "wall_jump", "double_jump"])
		d.set_area_name("The Weavers' Hollow")
		reports.append(d.generate_now())
		d.queue_free()
	check(reports[0].ok and reports[0].rooms.size() >= 20, "a Silksong dungeon of %d rooms" % reports[0].rooms.size())
	check(_cells(worlds[0]) == _cells(worlds[1]), "the same settings make the same area")
	var a := MDSAnalysis.new(MDSGraph.from_world(worlds[0], {}), worlds[0], {}).run()
	check(a.locked.is_empty() and a.disconnected.is_empty() and a.spheres.size() >= 2, "it can be finished, in %d rounds" % a.spheres.size())

func _beside_the_map() -> void:
	var world := MDSWorld.new()
	var d := _dialog()
	d.setup(world, Vector2i.ZERO, 0)
	d.set_style("ori")
	d.set_seed(5)
	var first := d.generate_now()
	var taken := {}
	for id in first.rooms:
		for c in world.get_room_cells(id):
			taken[c] = true
	var b := world.get_layer_bounds(0)
	var at := Vector2i((b.end / world.get_paint_cell()).ceil()) + Vector2i(1, 0)
	d.setup(world, at, 0)
	d.set_style("silksong")
	d.set_seed(2)
	var second := d.generate_now()
	var overlap := 0
	for id in second.rooms:
		for c in world.get_room_cells(id):
			overlap += 1 if taken.has(c) else 0
	check(second.ok and overlap == 0, "a second dungeon beside the first takes none of its cells")
	check(second.area != first.area and world.get_areas().size() == 2, "it is an area of its own (%s, %s)" % [first.area, second.area])
	d.queue_free()
