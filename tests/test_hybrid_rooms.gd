extends "res://tests/test_case.gd"
## Generate dungeon's Hybrid style (MDSStyleProfile.hybrid, MDSHybridRooms): rooms of whole
## screens built from halls and bands of blocks and shafts of random number, width and place,
## walled all round and filled edge to edge; and the room looks of an area's Tiles
## (MDSRoomLooks): a look picked for each room, rooms joined by a door in different looks, an
## accent on a share of the blocks and a frame on the walls. The rooms built can be crossed
## between their doors.

const DIR := TMP + "/hybrid_rooms"
const MOSSGROVE := "res://asset_packs/mossgrove/mossgrove_tileset.tres"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var p := MDSStyleProfile.preset("hybrid")
	check(p != null and p.style_name == "hybrid" and p.screen_rooms and not p.passages, "the hybrid preset makes rooms of whole screens, not passages")
	check(p.cave_fills("path").cave.style == "hybrid" and p.cave_fills("hub").cave.style == "hybrid" and p.cave_fills("boss").cave.style == "arena", "its rooms are painted in the Hybrid cave style, its boss room an arena")
	check(not p.cave_fills("path").cave.has("rock_color"), "no passage colors: the rooms take the area's tiles")
	check(MDSCaveShapes.wanted({"style": "hybrid"}) and MDSCaveShapes.STYLES.any(func(s: Array) -> bool: return s[0] == "hybrid"), "Hybrid is a cave style of Generate cave")
	check(MDSDungeonGenerateDialog.STYLES.any(func(s: Array) -> bool: return s[0] == "hybrid"), "Hybrid is listed in the Dungeon and World dialogs' styles")
	_rock()
	_looks_picked()
	_profile_round_trip()
	_area()
	_starter_area()
	await _dialogs()

## The rock of a room two screens wide and two tall, a door on each side and one in the ceiling.
func _rock() -> void:
	var lo := Vector2i(0, 0)
	var hi := Vector2i(71, 39)
	var inside: Dictionary = {}
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			inside[Vector2i(x, y)] = true
	var screens := {"rows": [[0, 19, 15], [20, 39, 35]], "cols": [[0, 35], [36, 71]]}
	var gates := [{"cell": Vector2i(0, 13), "side": "left"}, {"cell": Vector2i(71, 33), "side": "right"}, {"cell": Vector2i(50, 0), "side": "top"}]
	var make := func(seed: int) -> Dictionary:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		return MDSHybridRooms.build(inside, lo, hi, screens, gates, rng, 3, 2)
	var built: Dictionary = make.call(7)
	var solid: Dictionary = built.solid
	var walled := true
	for y in range(lo.y, hi.y + 1):
		for k in MDSHybridRooms.WALL:
			walled = walled and solid.has(Vector2i(lo.x + k, y)) and solid.has(Vector2i(hi.x - k, y))
	for x in range(lo.x, hi.x + 1):
		for k in MDSHybridRooms.WALL:
			walled = walled and solid.has(Vector2i(x, lo.y + k))
	check(walled, "walls and a ceiling round the room")
	var floor_full := true
	for x in range(lo.x, hi.x + 1):
		floor_full = floor_full and solid.has(Vector2i(x, 35)) and solid.has(Vector2i(x, hi.y))
	check(floor_full, "the floor runs edge to edge at the bottom screen's floor height")
	# A hall along each screen row's floor: open across, where the side doors stand.
	var halls_open := true
	for f in [15, 35]:
		for y in range(f - 4, f):
			for x in range(MDSHybridRooms.WALL, hi.x - MDSHybridRooms.WALL + 1):
				halls_open = halls_open and not solid.has(Vector2i(x, y))
	check(halls_open, "a hall open across the room above each screen row's floor, where the doors stand")
	check(built.blocks.size() >= 6, "the bands are cut into blocks (%d)" % built.blocks.size())
	# Every row of the bands: at least one shaft per screen across, each three tiles wide or more.
	var narrow := 0
	var too_few := 0
	var in_hall := func(y: int) -> bool:
		for h: Array in built.halls:
			if y >= int(h[0]) and y <= int(h[1]):
				return true
		return false
	for y in range(MDSHybridRooms.WALL, 35):
		if in_hall.call(y):
			continue
		var runs := 0
		var run := 0
		for x in range(MDSHybridRooms.WALL, hi.x - MDSHybridRooms.WALL + 2):
			if x <= hi.x - MDSHybridRooms.WALL and not solid.has(Vector2i(x, y)):
				run += 1
			elif run > 0:
				runs += 1
				if run < 2:
					narrow += 1
				run = 0
		if runs < 2:
			too_few += 1
	check(too_few == 0, "every band row has a shaft through it for each screen across (%d rows short)" % too_few)
	check(narrow == 0, "no gap in a band narrower than two tiles (%d)" % narrow)
	var top_open := true
	for y in range(MDSHybridRooms.WALL, 10):
		for x in range(48, 52):
			top_open = top_open and not solid.has(Vector2i(x, y))
	check(top_open, "a shaft kept open under the ceiling door")
	check((make.call(7) as Dictionary).solid == solid, "the same seed gives the same rock")
	var other: Dictionary = make.call(8)
	check(other.solid != solid and other.blocks.size() != built.blocks.size() or other.solid != solid, "another seed gives other blocks and shafts")
	# Blocks vary in width: not a grid.
	var widths: Dictionary = {}
	for b: Array in built.blocks:
		var xs: Array = b.map(func(c: Vector2i) -> int: return c.x)
		widths[xs.max() - xs.min() + 1] = true
	check(widths.size() >= 3, "blocks of several widths (%s)" % [widths.keys()])

## Looks picked for the rooms of an area: by weight, and two rooms joined by a door differ.
func _looks_picked() -> void:
	var world := MDSWorld.new()
	world.data.areas["Halls"] = {"color": "#8899aa"}
	var names: Array[String] = []
	for i in 6:
		var id := "Hall_%d" % i
		world.add_room(id, Rect2(i * 1152, 0, 1152, 648), 0, "Halls")
		names.append(id)
	for i in 5:
		world.add_gate(names[i], Vector2(1152, 486), "right", "right1", false)
		world.add_gate(names[i + 1], Vector2(0, 486), "left", "left1", false)
		world.set_gate_value(names[i], "right1", "to", names[i + 1])
		world.set_gate_value(names[i + 1], "left1", "to", names[i])
	var profile := MDSStyleProfile.hybrid()
	profile.looks = [{"set": 0, "terrain": 0, "weight": 3, "name": "A"}, {"set": 0, "terrain": 1, "weight": 2, "name": "B"}]
	var picks := MDSRoomLooks.pick(world, "Halls", profile)
	check(picks.size() == 6, "every room of the area gets a look (%d)" % picks.size())
	var differ := true
	for i in 5:
		differ = differ and picks[names[i]] != picks[names[i + 1]]
	check(differ, "rooms joined by a door get different looks (%s)" % [picks.values()])
	check(MDSRoomLooks.pick(world, "Halls", profile) == picks, "the same world picks the same looks")
	world.set_room_value(names[0], MDSRoomLooks.ROOM_VALUE, 1)
	var by_hand := MDSRoomLooks.pick(world, "Halls", profile)
	check(by_hand[names[0]] == 1 and by_hand[names[1]] == 0, "a room's own look is kept, its neighbour steers clear of it")
	profile.accent = {"set": 0, "terrain": 1, "name": "B"}
	profile.frame = {"set": 0, "terrain": 2, "name": "C"}
	var fills_a := MDSRoomLooks.fills_for(world, names[1], profile)
	check(fills_a.terrain.terrain == 0 and fills_a.room_looks.accent.terrain == 1 and fills_a.room_looks.frame.terrain == 2, "a room's fills: its look's terrain, the accent and the frame")
	var fills_b := MDSRoomLooks.fills_for(world, names[0], profile)
	check(not fills_b.room_looks.has("accent"), "no accent in a room whose look is the accent's terrain")
	check(MDSRoomLooks.fills_for(world, names[0], MDSStyleProfile.screens()).is_empty(), "no Tiles, no look fills")
	# Hybrid's own Tiles: the Sunken Gardens pack's, when it is in the project.
	var garden := MDSRoomLooks.fills_for(world, names[0], MDSStyleProfile.hybrid())
	if ResourceLoader.exists(MDSStyleProfile.SUNKEN_GARDENS):
		var ts: TileSet = load(MDSStyleProfile.SUNKEN_GARDENS)
		check(garden.room_tileset == MDSStyleProfile.SUNKEN_GARDENS and ts.get_terrain_name(0, 0) == "Garden limestone" and ts.get_terrain_name(3, 0) == "Garden wall",
			"Hybrid paints with the Sunken Gardens tiles by default")
		check(garden.background.set == 3 and garden.room_looks.frame.set == 2, "its back wall is the Garden wall, its frame Deep ground")
	else:
		check(garden.is_empty(), "without the Sunken Gardens pack, Hybrid keeps the world's tiles")

func _profile_round_trip() -> void:
	var p := MDSStyleProfile.hybrid()
	p.room_tileset = MOSSGROVE
	p.looks = [{"set": 0, "terrain": 0, "weight": 3, "name": "Mossy stone"}]
	p.accent = {"set": 0, "terrain": 1, "name": "Pale shell"}
	p.accent_share = 0.3
	var back := MDSStyleProfile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	check(back.style_name == "hybrid" and back.room_tileset == MOSSGROVE and back.looks.size() == 1 and str(back.accent.name) == "Pale shell" and is_equal_approx(back.accent_share, 0.3), "an area's Tiles are kept with its style through JSON")
	check(int(MDSRoomLooks.terrain_of(back.looks[0]).terrain) == 0, "a look read back as whole numbers")

## A Hybrid area in the Mossgrove tiles: its rooms painted in their looks, walled and filled, and
## crossed between their doors.
func _area() -> void:
	var world := MDSWorld.new()
	var gen := MDSDungeonGenerator.new()
	# Hybrid's own tiles (Sunken Gardens), or Mossgrove's when that pack isn't there.
	var profile := MDSStyleProfile.hybrid()
	var has_moss := not profile.room_tileset.is_empty() or ResourceLoader.exists(MOSSGROVE)
	if profile.room_tileset.is_empty() and has_moss:
		profile.room_tileset = MOSSGROVE
		# Mossgrove's terrains are each a terrain set of their own (Cave wall, set 3, is a background).
		profile.looks = [{"set": 2, "terrain": 0, "weight": 3, "name": "Deep rock"}, {"set": 0, "terrain": 0, "weight": 2, "name": "Mossy stone"}]
		profile.accent = {"set": 1, "terrain": 0, "name": "Pale shell"}
		profile.frame = {"set": 0, "terrain": 0, "name": "Mossy stone"}
	gen.profile = profile
	gen.seed_value = 11
	var report := gen.generate(world, "Mossy Halls")
	var ids: Array[String] = []
	ids.assign(report.rooms)
	check(report.ok and ids.size() >= 10, "a Hybrid area (%d rooms)" % ids.size())
	# Generated on its own, with no cling grip to start with: its first room hands it out.
	var start := world.get_start_room()
	check(MDSHybridRooms.CLIMB_ABILITY in world.get_room_value(start, "grants", []), "an area on its own hands out cling grip in its first room (%s)" % [world.get_room_value(start, "grants", [])])
	var given := ids.filter(func(i: String) -> bool: return MDSHybridRooms.CLIMB_ABILITY in world.get_room_value(i, "grants", []))
	check(given.size() == 1, "and only there (%s)" % [given])
	# A few rooms of each size, with two doors or more.
	var some: Array[String] = []
	var sizes: Dictionary = {}
	for id in ids:
		var key := str(world.get_room_cells(id).size())
		if world.get_gates(id).size() >= 2 and some.size() < 5 and not sizes.has(key):
			sizes[key] = true
			some.append(id)
	# A room with a door in its floor, for the climb up through it.
	for id in ids:
		if some.size() < 6 and not id in some and world.get_gates(id).keys().any(func(g: String) -> bool: return world.get_gate_side(id, g) == "bot"):
			some.append(id)
			break
	if not start in some:
		some.append(start)
	var path_for := func(id: String) -> String: return DIR + "/" + id.to_snake_case() + ".tscn"
	var built := MDSGeneratedScenes.build(world, some, path_for, {"paths": true}, null, 5, self)
	check(built.failed.is_empty() and built.generated.size() == some.size(), "the rooms are painted (%s)" % [built.failed])
	var blocking: Array = []
	for id in built.issues:
		for i: Dictionary in built.issues[id]:
			if str(i.kind) in MDSGeneratedScenes.BLOCKING:
				blocking.append("%s: %s" % [id, i.message])
	check(blocking.is_empty(), "each room can be crossed between its doors (%s)" % [blocking])
	if not has_moss:
		return
	var dump: Dictionary = {}
	var looks_seen: Dictionary = {}
	var accented := 0
	var framed := 0
	for id in some:
		var painter := MDSRoomPainter.open(world.get_scene_path(id))
		check(painter.tile_set.resource_path == profile.room_tileset, "%s paints with its area's tileset" % id)
		var terrains: Dictionary = {}
		var cells: Array = []
		for c: Vector2i in painter.layers.Terrain.get_used_cells():
			var td: TileData = painter.layers.Terrain.get_cell_tile_data(c)
			var t: int = td.terrain_set if td else -1
			terrains[t] = int(terrains.get(t, 0)) + 1
			var ac: Vector2i = painter.layers.Terrain.get_cell_atlas_coords(c)
			cells.append([c.x, c.y, t, painter.layers.Terrain.get_cell_source_id(c), ac.x, ac.y])
		var look: int = int(MDSRoomLooks.pick(world, "Mossy Halls", profile)[id])
		var look_terrain := int(profile.looks[look].set)
		looks_seen[look_terrain] = true
		if terrains.has(int(profile.accent.set)):
			accented += 1
		if terrains.has(int(profile.frame.set)):
			framed += 1
		check(terrains.has(look_terrain), "%s is painted in its look, %s (%s)" % [id, profile.looks[look].name, terrains])
		var planks: Array = []
		for n in painter.root.get_children():
			if n.has_meta(MDSRoomPainter.PLANK_META):
				planks.append([n.position.x, n.position.y, n.size.x])
		check(planks.is_empty(), "%s has no wooden planks (%d)" % [id, planks.size()])
		check(not (painter.root.get_meta(MDSRoomPainter.WALL_SHAFTS_META, []) as Array).is_empty(), "%s's shafts are climbed up their walls" % id)
		if id == start:
			var pickup: Node = null
			for n in painter.root.find_children("*", "MDSAbilityPickup", true, false):
				pickup = n
			check(pickup != null, "%s has the cling grip pickup" % id)
		var back: Array = []
		for layer_name in ["Background", "Decor"]:
			var layer: TileMapLayer = painter.layers[layer_name]
			for c: Vector2i in layer.get_used_cells():
				var ac: Vector2i = layer.get_cell_atlas_coords(c)
				back.append([c.x, c.y, layer_name, layer.get_cell_source_id(c), ac.x, ac.y])
		dump[id] = {"cells": cells, "back": back, "look": profile.looks[look].name, "planks": planks, "tile": painter.tile_size().x,
			"tileset": profile.room_tileset}
		painter.free_instance()
	check(accented == some.size(), "every room has accent blocks (%d of %d)" % [accented, some.size()])
	check(framed == some.size(), "every room has its frame (%d of %d)" % [framed, some.size()])
	var out := FileAccess.open(DIR + "/rooms.json", FileAccess.WRITE)
	if out:
		out.store_string(JSON.stringify(dump))

## A world whose player hasn't cling grip: a starter area before each Hybrid area hands it out,
## and the door into the Hybrid area needs it; none when the player already has it.
func _starter_area() -> void:
	var gen := MDSWorldGenerator.new()
	gen.area_count = 2
	gen.styles = ["flowing", "hybrid"]
	gen.abilities = PackedStringArray(["dash", "double_jump"])
	gen.seed_value = 4
	var plan := gen.make_plan()
	check(plan.size() == 3 and plan[1].starter and Array(plan[1].found) == [MDSHybridRooms.CLIMB_ABILITY], "a starter area goes before the Hybrid area and hands out cling grip (%s)" % [plan.map(func(e: Dictionary) -> String: return "%s %s" % [e.style, e.found])])
	check(plan.size() == 3 and plan[2].parent == 1 and Array(plan[2].requires) == [MDSHybridRooms.CLIMB_ABILITY] and MDSHybridRooms.CLIMB_ABILITY in plan[2].held, "the Hybrid area opens off it, behind a door that needs cling grip")
	var first := MDSWorldGenerator.new()
	first.area_count = 1
	first.styles = ["hybrid"]
	var fp := first.make_plan()
	check(fp.size() == 2 and fp[0].starter and fp[0].parent == -1 and fp[1].parent == 0, "a world that starts in a Hybrid area starts in its starter area")
	var has := MDSWorldGenerator.new()
	has.area_count = 2
	has.styles = ["flowing", "hybrid"]
	has.held = PackedStringArray([MDSHybridRooms.CLIMB_ABILITY])
	check(has.make_plan().size() == 2, "no starter area when the player already has cling grip")
	var has_moss := ResourceLoader.exists(MOSSGROVE)
	if has_moss:
		var moss := {"room_tileset": MOSSGROVE, "looks": [{"set": 2, "terrain": 0, "weight": 3, "name": "Deep rock"}], "accent": {"set": 1, "terrain": 0, "name": "Pale shell"}, "frame": {"set": 0, "terrain": 0, "name": "Mossy stone"}}
		gen.tiles = [moss, moss]
	var world := MDSWorld.new()
	var report := gen.generate(world)
	check(report.ok and report.areas.size() == 3, "the world with its starter area is laid out and can be finished (%s)" % [report.issues])
	if report.ok and report.areas.size() == 3:
		var starter: Dictionary = report.areas[1]
		var hybrid: Dictionary = report.areas[2]
		check(starter.rooms.any(func(i: String) -> bool: return MDSHybridRooms.CLIMB_ABILITY in world.get_room_value(i, "grants", [])), "a room of the starter area hands out cling grip")
		check(not hybrid.rooms.any(func(i: String) -> bool: return MDSHybridRooms.CLIMB_ABILITY in world.get_room_value(i, "grants", [])), "the Hybrid area hands none out")
		check(hybrid.parent == starter.name and Array(hybrid.entry.requires) == [MDSHybridRooms.CLIMB_ABILITY], "the door into the Hybrid area needs cling grip")
		# Its rooms are climbed on a few wooden planks, the player having no cling grip yet.
		var ids: Array[String] = []
		ids.assign(starter.rooms)
		var path_for := func(id: String) -> String: return DIR + "/" + id.to_snake_case() + ".tscn"
		var built := MDSGeneratedScenes.build(world, ids, path_for, {"paths": true}, null, 5, self)
		check(built.failed.is_empty() and built.generated.size() == ids.size(), "the starter rooms are painted (%s)" % [built.failed])
		var blocking: Array = []
		for id in built.issues:
			for i: Dictionary in built.issues[id]:
				if str(i.kind) in MDSGeneratedScenes.BLOCKING:
					blocking.append("%s: %s" % [id, i.message])
		check(blocking.is_empty(), "each starter room can be crossed between its doors (%s)" % [blocking])
		var dump: Dictionary = {}
		for id in ids:
			var painter := MDSRoomPainter.open(world.get_scene_path(id))
			var planks: Array = []
			for n in painter.root.get_children():
				if n.has_meta(MDSRoomPainter.PLANK_META):
					planks.append([n.position.x, n.position.y, n.size.x])
			check(planks.size() <= 3, "%s has three wooden planks or fewer (%d)" % [id, planks.size()])
			var cells: Array = []
			for c: Vector2i in painter.layers.Terrain.get_used_cells():
				var td: TileData = painter.layers.Terrain.get_cell_tile_data(c)
				var ac: Vector2i = painter.layers.Terrain.get_cell_atlas_coords(c)
				cells.append([c.x, c.y, td.terrain_set if td else -1, painter.layers.Terrain.get_cell_source_id(c), ac.x, ac.y])
			var gates: Array = []
			for g: String in world.get_gates(id):
				var gd := world.get_gate(id, g)
				gates.append([world.get_gate_side(id, g), str(gd)])
			dump[id] = {"cells": cells, "look": "starter", "planks": planks, "tile": painter.tile_size().x, "gates": gates}
			painter.free_instance()
		if has_moss:
			var out := FileAccess.open(DIR + "/starter_rooms.json", FileAccess.WRITE)
			if out:
				out.store_string(JSON.stringify(dump))

## The Tiles window lists a tileset's terrains and hands back what's ticked; the World dialog keeps
## Tiles for each area and the Dungeon dialog for its area, and both give them to the generator.
func _dialogs() -> void:
	var world := MDSWorld.new()
	var t := MDSAreaTilesDialog.new()
	add_child(t)
	check(MDSAreaTilesDialog.find_tilesets().has(MOSSGROVE), "the Tiles window finds the project's tilesets")
	t.setup(world, {"room_tileset": MOSSGROVE})
	var names: Array = t.get_terrains().map(func(e: Array) -> String: return str(e[2]))
	check(t.get_terrains().size() == 4 and names.has("Deep rock") and names.has("Pale shell"), "and lists the terrains of the tileset picked: %s" % [names])
	t.set_look(2, 0, true, 3)
	t.set_look(0, 0, true, 2)
	t.set_accent(1)
	t.set_frame(0)
	var tiles := t.get_tiles()
	check(tiles.room_tileset == MOSSGROVE and tiles.looks.size() == 2 and int(tiles.looks[0].weight) == 2 and int(tiles.looks[1].weight) == 3, "it hands back the looks ticked with how often each comes up")
	check(int(tiles.accent.set) == 1 and int(tiles.frame.set) == 0, "and the accent and frame picked")
	t.setup(world, tiles)
	check(t.get_tiles() == tiles, "opened again with those tiles, it shows them as they were")
	t.free()
	var w := MDSWorldGenerateDialog.new()
	add_child(w)
	w.setup(world, Vector2i.ZERO, 0)
	w.set_area_count(2)
	w.set_area_tiles(1, tiles)
	var gen := w.make_generator()
	check(gen.tiles.size() == 2 and (gen.tiles[0] as Dictionary).is_empty() and gen.tiles[1] == tiles, "the World dialog keeps Tiles for each area and gives them to the generator")
	check(w.get_area_tiles(1) == tiles and w._tile_buttons[1].text != w._tile_buttons[0].text, "and its Tiles button says the area has its own")
	w.set_area_count(3)
	check(w.get_area_tiles(1) == tiles and w.get_area_tiles(2).is_empty(), "adding an area keeps the others' Tiles")
	w.free()
	var d := MDSDungeonGenerateDialog.new()
	add_child(d)
	d.setup(world, Vector2i.ZERO, 0)
	d.set_tiles(tiles)
	var dg := d.make_generator()
	check(dg.profile.room_tileset == MOSSGROVE and dg.profile.looks.size() == 2 and int(dg.profile.accent.set) == 1, "the Dungeon dialog gives its Tiles to the generator's profile")
	d.free()
	await get_tree().process_frame
