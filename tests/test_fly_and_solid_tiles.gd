extends "res://tests/test_case.gd"
## Fly in the generators and area Tiles' Solid: the World dialog lists fly to hand out or start
## with, a world generated with it writes it to its JSON (the room that hands it out, the area's
## found list, the start abilities) and is played through to the end; fly crosses as far as a
## flight goes. Solid is on by default in the Tiles dialog, goes into the area's profile and its
## JSON, and gives the tiles of a room's looks, accent and frame a collision shape where the
## tileset has none; off leaves them as they are.

func _run() -> void:
	_traversal()
	await _world_dialog()
	_world_json()
	await _tiles_dialog()
	_profile()
	_make_solid()

func _traversal() -> void:
	check("fly" in MDSTraversal.GENERATOR_ABILITIES, "fly is one of the abilities the generators hand out")
	var t := MDSTraversal.from_config(MDSMovementConfig.new(), 32.0)
	var c := MDSMovementConfig.new()
	check_near(t.fly_px, c.fly_speed * c.fly_time, 0.5, "a flight goes fly_speed x fly_time px")
	var plain := t.params([])
	var fly := t.params(["fly"])
	check(fly.jump_h > plain.jump_h and fly.jump_w > plain.jump_w and fly.wall_climb, "fly gets higher and farther than a jump, and up shafts (%s)" % fly)

func _world_dialog() -> void:
	var world := MDSWorld.new()
	var w := MDSWorldGenerateDialog.new()
	add_child(w)
	w.setup(world, Vector2i.ZERO, 0)
	w.set_abilities(["dash", "fly"], ["double_jump"])
	var gen := w.make_generator()
	check("fly" in gen.abilities, "the World dialog hands out fly when ticked (%s)" % [gen.abilities])
	w.set_abilities(["dash"], ["fly"])
	check("fly" in w.make_generator().held, "and starts the player with it when ticked as had")
	w.queue_free()
	await get_tree().process_frame

func _world_json() -> void:
	var world := MDSWorld.new()
	var gen := MDSWorldGenerator.new()
	gen.area_count = 2
	gen.seed_value = 4
	gen.abilities = PackedStringArray(["dash", "fly"])
	gen.held = PackedStringArray(["double_jump"])
	var r := gen.generate(world, Vector2i.ZERO)
	check(r.ok, "a world handing out fly is generated and can be finished (%s)" % [r.issues])
	if not r.ok:
		return
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.data))
	var grants := []
	for id: String in saved.rooms:
		for g in (saved.rooms[id] as Dictionary).get("grants", []):
			grants.append(str(g))
	check("fly" in grants, "the JSON has fly on the room that hands it out (%s)" % [grants])
	var found := []
	for a: String in saved.areas:
		found.append_array(((saved.areas[a] as Dictionary).get("gen", {}).get("world", {}) as Dictionary).get("found", []))
	check("fly" in found, "and in an area's found list (%s)" % [found])
	var start := MDSWorld.new()
	var held_gen := MDSWorldGenerator.new()
	held_gen.area_count = 1
	held_gen.seed_value = 5
	held_gen.held = PackedStringArray(["fly"])
	var r2 := held_gen.generate(start, Vector2i.ZERO)
	var saved2: Dictionary = JSON.parse_string(JSON.stringify(start.data))
	check(r2.ok and "fly" in saved2.get("settings", {}).get("start_abilities", []), "fly had from the start goes in the JSON's start abilities")

func _tiles_dialog() -> void:
	var d := MDSAreaTilesDialog.new()
	add_child(d)
	d.setup(MDSWorld.new(), {})
	check(d.get_tiles().get("solid") == true, "Solid is on by default in an area's Tiles")
	d.set_solid(false)
	check(d.get_tiles().get("solid") == false, "and can be turned off")
	d.setup(MDSWorld.new(), {"solid": false})
	check(d.get_tiles().get("solid") == false, "the dialog opens with the area's Solid")
	check(MDSRoomLooks.summary({"looks": [{"set": 0, "terrain": 0}], "solid": false}).contains("collision as the tileset says"), "its summary says when Solid is off")
	d.queue_free()
	await get_tree().process_frame

func _profile() -> void:
	var p := MDSStyleProfile.screens()
	check(p.solid_tiles, "a profile's tiles are solid by default")
	MDSRoomLooks.apply(p, {"looks": [{"set": 0, "terrain": 1, "weight": 1, "name": "Rock"}], "solid": false})
	check(not p.solid_tiles and MDSRoomLooks.tiles_of(p).solid == false, "Tiles' Solid goes into the area's profile")
	var d := p.to_dict()
	var json: Dictionary = JSON.parse_string(JSON.stringify(d))
	check(json.get("solid_tiles") == false and MDSStyleProfile.from_dict(json).solid_tiles == false, "and into the area's JSON, and back")
	var world := MDSWorld.new()
	var cell := world.get_paint_cell()
	world.add_room("R", Rect2(Vector2.ZERO, cell * Vector2(10, 6)), 0, "Area")
	p.solid_tiles = false
	check(not MDSRoomLooks.fills_for(world, "R", p).has(MDSRoomLooks.SOLID_KEY), "Solid off: the room's fills don't ask for solid tiles")
	p.solid_tiles = true
	p.accent = {"set": 0, "terrain": 2, "name": "Moss"}
	p.frame = {"set": 0, "terrain": 3, "name": "Frame"}
	var fills := MDSRoomLooks.fills_for(world, "R", p)
	check(fills.get(MDSRoomLooks.SOLID_KEY) == true, "Solid on: they do")
	var terrains := MDSRoomLooks.rock_terrains(fills)
	check(terrains.size() == 3 and {"set": 0, "terrain": 1} in terrains and {"set": 0, "terrain": 2} in terrains and {"set": 0, "terrain": 3} in terrains, "the rock's terrains are the look, the accent and the frame (%s)" % [terrains])

func _make_solid() -> void:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	ts.add_terrain_set()
	ts.add_terrain(0)
	ts.add_terrain(0)
	var img := Image.create(96, 32, false, Image.FORMAT_RGBA8)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(32, 32)
	ts.add_source(src)
	for x in 3:
		src.create_tile(Vector2i(x, 0))
		var td := src.get_tile_data(Vector2i(x, 0), 0)
		td.terrain_set = 0
		td.terrain = 0 if x < 2 else 1
	check(ts.get_physics_layers_count() == 0, "a tileset with no collision")
	var made := MDSRoomLooks.make_solid(ts, [{"set": 0, "terrain": 0}])
	check(made == 2, "Solid gives the look's tiles a collision shape (%d)" % made)
	check(src.get_tile_data(Vector2i(0, 0), 0).get_collision_polygons_count(0) == 1, "a full-tile shape")
	check(src.get_tile_data(Vector2i(2, 0), 0).get_collision_polygons_count(0) == 0, "tiles of other terrains are left alone")
	check(MDSRoomLooks.make_solid(ts, [{"set": 0, "terrain": 0}]) == 0, "tiles with a shape keep it, none added twice")
