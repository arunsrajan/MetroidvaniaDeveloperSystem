extends "res://tests/mcp_test_case.gd"
## The MCP dungeon tool: mds_dungeon_generate (a dungeon, or a world with areas) makes what
## MDSDungeonGenerator makes, a dry run makes nothing, and one mds_undo takes it all back.

func _run() -> void:
	start_server()
	await make_world()
	var box := {"x": 10, "y": 0, "w": 40, "h": 24}
	var args := {"world": WORLD, "area": "Keep", "box": box, "seed": 3, "rooms": 18, "abilities": ["dash", "double_jump"]}

	var dry := args.duplicate()
	dry.dry_run = true
	var preview: Dictionary = await ok("mds_dungeon_generate", dry)
	check(preview.get("ok", false) and preview.rooms > 0 and not MDSWorld.load_world(WORLD).has_area("Keep"), "a dry run plans and makes nothing: %s" % [preview.get("issues")])

	# The same as the class does on the same world.
	var copy := MDSWorld.load_world(WORLD)
	var direct := MDSDungeonGenerator.new()
	direct.seed_value = 3
	direct.rooms = 18
	direct.abilities = ["dash", "double_jump"]
	var want := direct.generate(copy, Rect2i(10, 0, 40, 24), 0, "Keep")
	var made: Dictionary = await ok("mds_dungeon_generate", args)
	var w := MDSWorld.load_world(WORLD)
	check(made.get("ok", false) and made.rooms.size() == want.rooms.size() and made.entrance == want.entrance, "the same as MDSDungeonGenerator")
	check(w.has_area("Keep") and w.get_area_rooms("Keep").size() == made.rooms.size() and preview.rooms == made.rooms.size(), "the rooms are saved, as many as the dry run said")
	check(w.get_start_room() == "R1", "the world's start room stays")

	await ok("mds_undo")
	w = MDSWorld.load_world(WORLD)
	check(not w.has_area("Keep") and w.get_room_ids().size() == 2, "one undo takes the dungeon back")

	await refused("mds_dungeon_generate", {"world": WORLD, "area": "Tiny", "box": {"x": 10, "y": 0, "w": 4, "h": 4}, "seed": 1}, "nothing_generated")

	# Interiors: each room's scene, in the biome's style, through the write guard; undone too.
	var inside := {"world": WORLD, "area": "Sunk", "box": {"x": 10, "y": 0, "w": 30, "h": 20}, "seed": 5, "rooms": 8, "biome": "flooded", "interiors": true}
	var dressed: Dictionary = await ok("mds_dungeon_generate", inside)
	w = MDSWorld.load_world(WORLD)
	var scenes: Dictionary = dressed.get("scenes", {})
	check(not scenes.is_empty() and scenes.size() == dressed.rooms.size() and scenes.values().all(func(path: String) -> bool: return FileAccess.file_exists(path) and path.begins_with(WORK + "/rooms")), "interiors: every room gets its scene in the world's scene folder (%d of %d)" % [scenes.size(), dressed.rooms.size()])
	check(w.get_areas()["Sunk"].get("parallax", "") == "sunken_garden" and w.get_areas()["Sunk"].get("biome", "") == "flooded", "the area gets its biome's parallax")
	check(dressed.get("ok", false) and dressed.get("issues", []).is_empty(), "every room passes its room check: %s" % [dressed.get("issues")])
	await ok("mds_undo")
	check(not MDSWorld.load_world(WORLD).has_area("Sunk") and scenes.values().all(func(path: String) -> bool: return not FileAccess.file_exists(path)), "one undo takes the rooms and their scenes back")

	var world_args := {
		"world": WORLD, "box": {"x": 10, "y": 0, "w": 120, "h": 80}, "seed": 2, "abilities": ["dash", "wall_jump", "double_jump"],
		"areas": [{"name": "Caverns", "biome": "cavern", "size": 12}, {"biome": "overgrown", "size": 14}, {"name": "Grotto", "biome": "flooded", "size": 14}],
	}
	var world_dry := world_args.duplicate()
	world_dry.dry_run = true
	var plan: Dictionary = await ok("mds_dungeon_generate", world_dry)
	check(plan.get("ok", false) and plan.rooms > 30, "a world dry run plans: %s rooms" % plan.get("rooms"))
	var made_world: Dictionary = await ok("mds_dungeon_generate", world_args)
	w = MDSWorld.load_world(WORLD)
	check(made_world.get("ok", false) and made_world.areas.size() == 3 and w.has_area("Caverns") and w.has_area("Grotto") and w.has_area(made_world.areas[1]), "a world of three areas is made: %s" % [made_world.get("areas")])
	var dungeon: Dictionary = w.get_areas()["Grotto"].get("dungeon", {})
	check(dungeon.get("seed", -1) == 2 and dungeon.get("area_index", -1) == 2, "each area keeps how it was made")
	end_server()
