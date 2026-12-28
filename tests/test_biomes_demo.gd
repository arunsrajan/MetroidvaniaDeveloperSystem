extends "res://tests/test_case.gd"
## The biomes demo (examples/biomes_demo, built by build_biomes_demo.gd): two areas, each in a biome
## of its own, in 3D; its steps are within a jump, its doors open, and the player walks into the next room.

const DEMO := "res://examples/biomes_demo"

func _run() -> void:
	var world := MDSWorld.load_world(DEMO + "/biomes_demo.mdsworld.json")
	var looks := {}
	for id in world.get_room_ids():
		looks[world.get_room_area(id)] = MDS25DBiome.name_of(MDS25DView.place_style(world, id))
	check(looks == {"Green Wood": "forest", "Hollow": "cave"}, "two areas, a forest and a cave (%s)" % looks)
	check(MDS25DBiomePlaces.plays_3d(world), "its game is in 3D")
	var game := (load(DEMO + "/game.tscn") as PackedScene).instantiate() as MDSWorldGame
	game.save_file = ""
	game.exploration_file = ""
	add_child(game)
	await _until(func() -> bool: return not game.current_room.is_empty() and not game.changing_room)
	check(game.current_room == "Wood_Clearing", "it starts in the clearing")
	var view := game.get_node(^"View25D") as MDS25DView
	check(view != null and MDS25DBiome.name_of(view.room_style_of("Wood_Clearing")) == "forest", "seen through a view of its own")
	# Every way over the ground is within a jump, and the way out of each room is open.
	for id in world.get_room_ids():
		var room := (load(world.get_scene_path(id)) as PackedScene).instantiate()
		add_child(room)
		var solids := MDS25DRoomBuilder.collect(room, MDS25DRoomStyle.new())
		var tops: Array = [576.0]
		for s: Dictionary in solids:
			tops.append(MDS25DRoomBuilder._rect(s.polygon).position.y)
		check(tops.all(func(y: float) -> bool: return y < 200.0 or tops.any(func(o: float) -> bool: return o - y > 0.0 and o - y <= 85.0) or y == 576.0), "%s: each step is a jump from the one below" % id)
		var doors := world.get_gates(id).values().map(func(g: Dictionary) -> Vector2: return Vector2(clampf(float(g.pos[0]), 20.0, 1900.0), 540.0))
		check(doors.all(func(p: Vector2) -> bool: return not solids.any(func(s: Dictionary) -> bool: return s.kind == MDS25DRoomBuilder.SOLID and Geometry2D.is_point_in_polygon(p, s.polygon))), "%s: its doors are open" % id)
		check(MDS25DRoomChecks.check(room, MDS25DView.place_style(world, id), world, id).is_empty(), "%s: nothing to complain of" % id)
		room.queue_free()
	Input.action_press(&"move_right")
	game.player.global_position.x = 1700.0
	await _until(func() -> bool: return game.current_room == "Wood_Hill" and not game.changing_room)
	Input.action_release(&"move_right")
	check(game.current_room == "Wood_Hill", "walking on comes to the hill")
	game.queue_free()
	await get_tree().process_frame

func _until(met: Callable) -> void:
	for i in 600:
		if met.call():
			return
		await get_tree().physics_frame
