extends "res://tests/test_case.gd"
## The dungeon generator's fourth stage: biomes, interiors and dressing (MDSDungeonBiome and
## MDSDungeonGenerator.interiors). Every generated room passes the room check; each biome has its
## own rock, parallax and stamps; hazards follow the difficulty curve and keep out of safe rooms;
## darkness deepens with the spheres; hubs are mostly open; the same seed makes the same scenes;
## a room a designer has taken over keeps its scene. Also the painter fixes from the sample run:
## a "none" background lets the parallax show, and a stamp set given as a path is loaded.

## Four-area worlds (one biome each) generated with interiors and room-checked. Pass a number
## after "--" to change it (the plan's bar is 50).
const WORLDS := 2
const DIR := TMP + "/dungeon_interiors"
const DEFAULT_BIOMES: PackedStringArray = ["cavern", "flooded", "overgrown", "ruins"]

var _host: SubViewport


func _run() -> void:
	_host = SubViewport.new()
	_host.disable_3d = true
	_host.size = Vector2i(4, 4)
	add_child(_host)
	_biomes()
	_missing_stamps()
	_painter_fixes()
	_dressed()
	_deterministic()
	_owned_scene_kept()
	_many_worlds()
	_host.free()
	_clean(DIR)


func _clean(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_clean(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _world(folder: String) -> MDSWorld:
	_clean(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var w := MDSWorld.new()
	w.data.name = "Test"
	w.path = folder.path_join("w.mdsworld.json")
	return w


func _gen(seed_value: int, biome: String) -> MDSDungeonGenerator:
	var g := MDSDungeonGenerator.new()
	g.seed_value = seed_value
	g.rooms = 16
	g.abilities = ["dash", "double_jump"]
	g.biome = biome
	g.interiors = true
	return g


## Each room's MDSRoomCheck issues; {} when all pass.
func _failing(world: MDSWorld) -> Dictionary:
	var out := {}
	for id in world.get_room_ids():
		var issues := MDSDungeonGenerator.check_room(world, id, _host)
		if not issues.is_empty():
			out[id] = str(issues[0].get("message", ""))
	return out


func _biomes() -> void:
	var ids := MDSDungeonBiome.ids()
	check(Array(DEFAULT_BIOMES).all(func(b: String) -> bool: return b in ids), "the default biomes are there: %s" % [ids])
	check(MDSDungeonBiome.find("no such biome").id == "cavern" and MDSDungeonBiome.find("").id == "cavern", "an unknown biome is the default one")
	var palettes := {}
	var parallaxes := {}
	for id in DEFAULT_BIOMES:
		var b := MDSDungeonBiome.find(id)
		palettes[b.palette()] = true
		parallaxes[b.area_values().get("parallax", "")] = true
		var warnings := PackedStringArray()
		var fills := b.fills("normal", Vector2(1152, 648), 0.5, MDSTilesetFactory.build_tileset(null, b.palette()), warnings)
		check(fills.get("background", {}).get("type", "") == "none" and fills.get("stamps", {}).get("set") is MDSStampSet and fills.has("terrain") and warnings.is_empty(),
			"%s: no background (the parallax shows), its stamps loaded, its rock (%s)" % [id, warnings])
	check(palettes.size() == DEFAULT_BIOMES.size() and parallaxes.size() == DEFAULT_BIOMES.size() and not parallaxes.has(""), "each biome has its own rock and parallax")
	check(MDSDungeonBiome.style_key("corridor", Vector2(100, 400)) == "shaft" and MDSDungeonBiome.style_key("corridor", Vector2(400, 100)) == "corridor"
		and MDSDungeonBiome.style_key("save", Vector2(300, 300)) == "small" and MDSDungeonBiome.style_key("mini_boss", Vector2(300, 300)) == "boss", "style by role and shape")
	var levels: Array = MDSRoomHazards.LEVELS.map(func(l: Array) -> String: return l[0])
	var rising := true
	var last := 0
	for i in 11:
		var level := levels.find(MDSDungeonBiome.hazard_level("normal", i / 10.0))
		rising = rising and level >= last
		last = level
	check(rising and MDSDungeonBiome.hazard_level("normal", 0.0) == "none" and MDSDungeonBiome.hazard_level("normal", 1.0) == "many", "hazards rise from none in the first spheres to many in the last")
	check(["entrance", "save", "shop", "boss", "goal"].all(func(r: String) -> bool: return MDSDungeonBiome.hazard_level(r, 1.0) == "none"), "no hazards in safe rooms, however late")
	var ruins := MDSDungeonBiome.find("ruins")
	check(ruins.fills("normal", Vector2(1152, 648), 1.0, MDSTilesetFactory.build_tileset()).cave.get("hazard_kinds", []) == Array(ruins.data.hazard_kinds), "a biome's hazard kinds are used")
	check(MDSDungeonBiome.find("cavern").darkness(1.0) > MDSDungeonBiome.find("cavern").darkness(0.0), "darkness deepens toward the last sphere")


func _missing_stamps() -> void:
	var b := MDSDungeonBiome.new()
	b.id = "test"
	b.data = {"stamps": {"set": "res://no/such.stamps.tres"}}
	var warnings := PackedStringArray()
	var fills := b.fills("normal", Vector2(576, 324), 0.0, MDSTilesetFactory.build_tileset(), warnings)
	check(not fills.has("stamps") and warnings.size() == 1 and "no/such" in warnings[0], "a stamp set that can't be loaded: no stamps, and a warning (%s)" % [warnings])


func _painter_fixes() -> void:
	var folder := DIR + "/painter"
	var world := _world(folder)
	var id := world.add_room("R", Rect2(0, 0, 1152, 648))
	var path := folder.path_join("r.tscn")
	MDSWorldSceneTools.create_scene_for_room(world, id, path)
	var tiles := MDSTilesetFactory.get_or_create(folder.path_join("tiles.tres"))
	var p := MDSRoomPainter.open(path, tiles)
	var first: Array = p.get_terrains()[0]
	p.generate_cave(world, id, 4, first[0], first[1], {}, {
		"background": {"type": "none"},
		"stamps": {"set": "res://asset_packs/mossgrove/freeform/mossgrove.stamps.tres", "category": "moss", "scale": 0.5},
	})
	check(p.layers.Background.get_used_cells().is_empty() and not p.layers.Terrain.get_used_cells().is_empty(), "a \"none\" background paints none (so the parallax shows)")
	var stamps := p.items("StampsFront").filter(func(n: Node) -> bool: return n.has_meta(MDSRoomPainter.GENERATED_META))
	check(not stamps.is_empty(), "a stamp set given as a path is loaded and laid: %d stamps" % stamps.size())
	p.free_instance()


func _hazards(scene: Node) -> int:
	var n := 0
	for c in scene.find_children("*", "", true, false):
		if c is MDSHazard:
			n += 1
	return n


func _dressed() -> void:
	var tilesets := {}
	var all_late := 0
	for biome in DEFAULT_BIOMES:
		var folder := DIR.path_join(biome)
		var world := _world(folder)
		var t0 := Time.get_ticks_msec()
		var r := _gen(7, biome).generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
		var ms := Time.get_ticks_msec() - t0
		var ids: Array = r.rooms.values()
		check(r.ok and r.get("scenes", {}).size() == ids.size() and ids.all(func(i: String) -> bool: return FileAccess.file_exists(world.get_scene_path(i))),
			"%s: a dungeon with every room's scene (%d rooms, %d ms, %s)" % [biome, ids.size(), ms, r.issues])
		var failing := _failing(world)
		check(failing.is_empty(), "%s: every room passes the room check %s" % [biome, failing])
		check(world.get_areas()["Keep"].get("parallax", "") == MDSDungeonBiome.find(biome).data.parallax and world.get_areas()["Keep"].get("biome", "") == biome, "%s: the area gets its biome and parallax" % biome)
		var stamps := 0
		var early_hazards := 0
		var late_hazards := 0
		var safe_hazards := 0
		var dark_ok := true
		var hub_open: Array = []
		for id: String in ids:
			var rec: Dictionary = world.get_room_value(id, "generated", {})
			var p := MDSRoomPainter.open(world.get_scene_path(id))
			tilesets[p.tile_set.resource_path] = biome
			stamps += p.items("StampsFront").filter(func(n: Node) -> bool: return n.has_meta(MDSRoomPainter.GENERATED_META)).size()
			var hazards := _hazards(p.root)
			var t := float(rec.sphere) / maxf(1.0, float(rec.last_sphere))
			if MDSDungeonBiome.hazard_level(rec.role, t) == "none":
				early_hazards += hazards if not rec.role in MDSDungeonBiome.SAFE_ROLES else 0
				safe_hazards += hazards if rec.role in MDSDungeonBiome.SAFE_ROLES else 0
			else:
				late_hazards += hazards
			var dark := float(world.get_room_value(id, "darkness", 0.0))
			dark_ok = dark_ok and is_equal_approx(dark, MDSDungeonBiome.find(biome).darkness(t))
			if rec.role == "hub":
				var inside := p.room_cells(world, id)
				var solid := 0
				for c in inside:
					if p.layers.Terrain.get_cell_source_id(c) >= 0:
						solid += 1
				hub_open.append(1.0 - float(solid) / inside.size())
			p.free_instance()
		check(stamps > 0, "%s: its stamps are laid (%d)" % [biome, stamps])
		check(early_hazards == 0 and safe_hazards == 0, "%s: no hazards in early or safe rooms (%d, %d)" % [biome, early_hazards, safe_hazards])
		all_late += late_hazards
		check(dark_ok, "%s: each room's darkness is its place on the curve" % biome)
		check(hub_open.all(func(o: float) -> bool: return o >= 0.5), "%s: hubs are mostly open %s" % [biome, hub_open])
	check(all_late > 0, "hazards in the later rooms (%d; a small dungeon's few late rooms may have none)" % all_late)
	check(tilesets.size() == DEFAULT_BIOMES.size(), "each biome paints with its own tileset: %s" % [tilesets])


## What each room's scene has painted: its tile layers, its stamps and its hazards (the files
## themselves differ: Godot names their resources at random).
func _md5s(world: MDSWorld) -> Dictionary:
	var out := {}
	for id in world.get_room_ids():
		var p := MDSRoomPainter.open(world.get_scene_path(id))
		var parts: Array = []
		for layer in ["Terrain", "Background", "Foreground"]:
			parts.append(Marshalls.raw_to_base64(p.layers[layer].tile_map_data))
		for st in p.items("StampsFront"):
			parts.append(str(st.position))
		for c in p.root.find_children("*", "", true, false):
			if c is MDSHazard:
				parts.append(str(c.position))
		out[id] = str(parts).md5_text()
		p.free_instance()
	return out


func _deterministic() -> void:
	var folder := DIR + "/same"
	var a := _world(folder)
	_gen(11, "ruins").generate(a, Rect2i(0, 0, 40, 24), 0, "Keep")
	var first := _md5s(a)
	var b := _world(folder)
	_gen(11, "ruins").generate(b, Rect2i(0, 0, 40, 24), 0, "Keep")
	check(first == _md5s(b) and not first.is_empty(), "the same seed makes the same scenes")


func _owned_scene_kept() -> void:
	var folder := DIR + "/owned"
	var world := _world(folder)
	var r := _gen(5, "cavern").generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	var ids: Array = r.rooms.values()
	ids.sort()
	var taken: String = ids[0]
	var p := MDSRoomPainter.open(world.get_scene_path(taken))
	p.layers.Terrain.erase_cell(p.layers.Terrain.get_used_cells()[0])
	p.dirty = true
	p.save()
	p.free_instance()
	var kept := FileAccess.get_md5(world.get_scene_path(taken))
	check(MDSDungeonGenerator.is_owned(world, taken), "a room whose scene was edited is the designer's")
	var again := _gen(6, "cavern").generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	check(taken in again.skipped and world.has_room(taken) and FileAccess.get_md5(world.get_scene_path(taken)) == kept, "generating again keeps its scene byte for byte")
	check(again.get("scenes", {}).size() == again.rooms.size() and not again.scenes.has(taken), "and makes the scenes of the new rooms only")


func _many_worlds() -> void:
	var n := WORLDS
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			n = int(arg)
	var rooms := 0
	var failing := {}
	var fallback := 0
	var t0 := Time.get_ticks_msec()
	for s in n:
		var world := _world(DIR + "/world")
		var g := _gen(s + 1, "cavern")
		g.areas = [{"size": 10, "biome": "overgrown"}, {"size": 12, "biome": "cavern"}, {"size": 12, "biome": "flooded"}, {"size": 12, "biome": "ruins"}]
		g.abilities = ["dash", "double_jump", "wall_climb"]
		var r := g.generate_world(world, Rect2i(0, 0, 120, 80), 0)
		rooms += world.get_room_ids().size()
		fallback += r.get("fallback", {}).size()
		for id in _failing(world):
			failing["%d:%s" % [s, id]] = true
		if not r.ok:
			failing["%d" % s] = r.issues
	print("  %d four-biome worlds: %d rooms, %d in a fallback style, %d ms" % [n, rooms, fallback, Time.get_ticks_msec() - t0])
	check(failing.is_empty(), "%d four-biome worlds with interiors: every one of their %d rooms passes the room check (%d in a fallback style, %d ms) %s" % [n, rooms, fallback, Time.get_ticks_msec() - t0, failing.keys()])
