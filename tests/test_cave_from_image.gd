extends "res://tests/test_case.gd"
## Cave from picture: a picture of a cave, a sketch in flat colors or painted art, is read
## (MDSCaveImageReader), laid over a room's box cell by cell, and makes the room's cave
## (MDSCaveFromImage, a style of Generate cave): the picture's rock ("match") or new caves with
## its feel ("variation", skeleton caves fit to a profile of it). Each layer's fill is picked
## from the picture's colors (MDSCaveFillMatcher). The cave is made on a copy of the room first
## (MDSRoomPainter.plan_cave): nothing in the room changes until it is applied (apply_plan),
## which is one undo step, hazards included. What else a picture shows is taken too: its
## floating platforms (round shapes), spikes (hazards), smoke (fog), floating lights (embers or
## fireflies), its open space's colors (a blended background, a parallax background); stamps
## are picked by its foliage's color, and rock no tile looks like is painted in its own color. The Room view's dialog shows it in the dialog and
## over the room, and paints it only on Make cave.

const DIR := TMP + "/cave_from_image"
const SKETCH := DIR + "/sketch.png"
const PAINTED := DIR + "/painted.png"
const SCENE := DIR + "/scene.png"
const W := 288
const H := 162
const SKETCH_ROCK := Color("#555555")
const SKETCH_LEDGE := Color("#d03020")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	MDSTilesetFactory.get_or_create(DIR + "/tiles.tres")
	_pictures()
	_reader()
	_reading()
	_profile()
	_matcher()
	_generate()
	_layers()
	_stamps_by_color()
	await _dialog()

## The cave both pictures show: rock along the edges, a pillar in the middle (normalized x, y).
static func is_rock(u: float, v: float) -> bool:
	return v > 0.8 or v < 0.12 or u < 0.08 or u > 0.92 or (u > 0.45 and u < 0.55 and v > 0.3)

## A ledge across the left part (red in the sketch).
static func is_ledge(u: float, v: float) -> bool:
	return u > 0.18 and u < 0.36 and v > 0.5 and v < 0.535

func _pictures() -> void:
	# A sketch: grey rock and a red ledge on white.
	var sketch := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var u := (x + 0.5) / W
			var v := (y + 0.5) / H
			sketch.set_pixel(x, y, SKETCH_LEDGE if is_ledge(u, v) else (SKETCH_ROCK if is_rock(u, v) else Color.WHITE))
	sketch.save_png(SKETCH)
	# Painted art: dark blue shaded open space, light textured rock, moss on the floor, a dark
	# shape in front in the bottom-left corner.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var painted := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var u := (x + 0.5) / W
			var v := (y + 0.5) / H
			var c: Color
			if is_rock(u, v):
				var k := 0.5 + rng.randf_range(-0.09, 0.09)
				c = Color(k * 1.1, k, k * 0.85)
				if v > 0.8 and v < 0.84 and u > 0.1 and u < 0.9:
					c = Color(0.25, 0.62 + rng.randf_range(-0.05, 0.05), 0.28)
			else:
				var k := 0.08 + 0.1 * v + rng.randf_range(-0.01, 0.01)
				c = Color(k * 0.8, k, k * 1.5)
			var du := u / 0.15
			var dv := (1.0 - v) / 0.25
			if du * du + dv * dv < 1.0:
				c = Color(0.02, 0.02, 0.03)
			painted.set_pixel(x, y, c)
	painted.save_png(PAINTED)

func _reader() -> void:
	var r := MDSCaveImageReader.new()
	check(r.load_image(SKETCH) == OK and r.detected == MDSCaveImageReader.Kind.SKETCH and r.used_kind == MDSCaveImageReader.Kind.SKETCH, "flat colors: a sketch")
	var C := MDSCaveImageReader.Class
	check(float(r.shares.get(C.ROCK, 0.0)) > 0.3 and float(r.shares.get(C.OPEN, 0.0)) > 0.3 and float(r.shares.get(C.PLATFORM, 0.0)) > 0.005, "its grey is rock, its white open space, its red a ledge (%s)" % [r.shares])
	var grey := -1
	for k in r.sketch_colors.size():
		if (r.sketch_colors[k].color as Color).is_equal_approx(SKETCH_ROCK) or MDSMapImageImporter.color_distance(r.sketch_colors[k].color, SKETCH_ROCK) < 0.05:
			grey = k
	check(grey >= 0 and r.sketch_colors[grey]["class"] == C.ROCK, "its colors are listed with their class")
	r.class_overrides[grey] = C.OPEN
	r.classify()
	check(float(r.shares.get(C.ROCK, 0.0)) < 0.01, "a color's class can be changed: the grey made open, there is no rock")
	var p := MDSCaveImageReader.new()
	check(p.load_image(PAINTED) == OK and p.detected == MDSCaveImageReader.Kind.PAINTED, "shaded, textured art: painted")
	check(not p.rock_dark, "its rock is the lighter part: it covers the picture's edge and shows more texture")
	check(float(p.shares.get(C.FOREGROUND, 0.0)) >= MDSCaveFillMatcher.FOREGROUND_SHARE, "the dark shape joined to its edge is in front (%s)" % [p.shares])
	check(float(p.shares.get(C.FOLIAGE, 0.0)) >= MDSCaveFillMatcher.FOLIAGE_SHARE, "the green on the floor is foliage")
	var split := p.used_threshold
	check(split > 0.2 and split < 0.45, "split between the open space and the rock (%.2f)" % split)
	var light_open := float(p.shares.get(C.OPEN, 0.0))
	p.rock_side = MDSCaveImageReader.RockSide.DARK
	p.classify()
	check(p.rock_dark and float(p.shares.get(C.ROCK, 0.0)) >= light_open - 0.05 and float(p.shares.get(C.OPEN, 0.0)) < 0.5, "Rock is: the darker part, when told: rock and open space swap (%s)" % [p.shares])
	p.kind = MDSCaveImageReader.Kind.SKETCH
	p.classify()
	check(p.used_kind == MDSCaveImageReader.Kind.SKETCH and not p.sketch_colors.is_empty(), "Read as: a painted picture read as a sketch, when told")
	check(MDSCaveImageReader.otsu(PackedFloat32Array([0.1, 0.1, 0.12, 0.8, 0.82, 0.8])) > 0.12 and MDSCaveImageReader.otsu(PackedFloat32Array([0.1, 0.1, 0.12, 0.8, 0.82, 0.8])) < 0.8, "Otsu's split falls between two groups")

## The fraction of the box's cells where [param read] and the true picture agree on rock, as
## intersection over union of their rock inside a margin.
static func agreement(read: MDSCaveImageRead) -> float:
	var both := 0
	var either := 0
	for y in read.h:
		for x in read.w:
			var truth := is_rock((x + 0.5) / read.w, (y + 0.5) / read.h)
			var got := read.air[y * read.w + x] == 0
			if truth and got:
				both += 1
			if truth or got:
				either += 1
	return float(both) / maxf(either, 1)

static func _box(size: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	for y in size.y:
		for x in size.x:
			out[Vector2i(x, y)] = true
	return out

func _reading() -> void:
	var size := Vector2i(72, 40)
	for path in [SKETCH, PAINTED]:
		var r := MDSCaveImageReader.new()
		r.load_image(path)
		var read := r.read(_box(size), Vector2i.ZERO, size - Vector2i.ONE, MDSCaveImageReader.Fit.STRETCH)
		check(read != null and read.w == 72 and read.h == 40, "laid over a box of 72 x 40 cells")
		var a := agreement(read)
		check(a >= 0.85, "%s: its rock is where the picture's is (%.2f of it)" % [path.get_file(), a])
		check(read.stats.has("air_frac") and float(read.stats.air_frac) > 0.4 and float(read.stats.air_frac) < 0.8, "its numbers: open %.2f" % float(read.stats.air_frac))
		check(r.read(_box(size), Vector2i.ZERO, size - Vector2i.ONE, MDSCaveImageReader.Fit.STRETCH) == read, "read again the same way: the same read, kept")
		if path == SKETCH:
			var ledges := 0
			for k in read.cls:
				if k == MDSCaveImageReader.Class.PLATFORM:
					ledges += 1
			check(ledges >= 3, "the red ledge is rock, a ledge (%d cells)" % ledges)
	# All of it inside a square room: rock where the picture doesn't reach.
	var r := MDSCaveImageReader.new()
	r.load_image(SKETCH)
	var square := Vector2i(40, 40)
	var read := r.read(_box(square), Vector2i.ZERO, square - Vector2i.ONE, MDSCaveImageReader.Fit.CONTAIN)
	check(read.air[0] == 0 and read.air[(square.y - 1) * square.x + square.x / 2] == 0, "All of it: bands of rock over and under a wide picture in a square room")
	var cover := r.read(_box(square), Vector2i.ZERO, square - Vector2i.ONE, MDSCaveImageReader.Fit.COVER)
	check(float(cover.stats.air_frac) > float(read.stats.air_frac), "Fill the room: its middle fills the room, more open space")
	# Cells outside the room's shape are rock.
	var l_shape := _box(size)
	for y in range(0, 20):
		for x in range(36, 72):
			l_shape.erase(Vector2i(x, y))
	var cut := r.read(l_shape, Vector2i.ZERO, size - Vector2i.ONE, MDSCaveImageReader.Fit.STRETCH)
	check(cut.solid.has(Vector2i(60, 10)) and cut.area == l_shape.size(), "outside the room's shape: rock")

func _profile() -> void:
	var r := MDSCaveImageReader.new()
	r.load_image(PAINTED)
	var size := Vector2i(72, 40)
	var read := r.read(_box(size), Vector2i.ZERO, size - Vector2i.ONE, MDSCaveImageReader.Fit.STRETCH)
	var prof := read.profile()
	var p := MDSCaveProfile.from_value(prof)
	check(not p.is_empty() and p.targets().has("air_frac") and p.quantiles("passage.width", {}).has("p50"), "a profile of the picture's cave, with its passages' widths")
	check_near(p.distance(read.stats), 0.0, 0.0001, "the picture itself is inside its profile")
	var w: Dictionary = p.quantiles("passage.width", {})
	check(float(w.p10) < float(w.p50) and float(w.p50) < float(w.p90), "its widths go up: %s" % [w])

## A tileset of three terrains, red, grey and green, and a kind of green tiles.
static func _colored_tiles() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	ts.add_terrain_set()
	for i in 3:
		ts.add_terrain(0)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, MDSTilesetFactory.KIND_LAYER)
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
	var cols := [Color(0.8, 0.15, 0.1), Color(0.5, 0.5, 0.52), Color(0.2, 0.7, 0.25), Color(0.25, 0.6, 0.3)]
	for i in 4:
		img.fill_rect(Rect2i(i * 16, 0, 16, 16), cols[i])
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(16, 16)
	ts.add_source(src, 0)
	for i in 4:
		src.create_tile(Vector2i(i, 0))
		var td := src.get_tile_data(Vector2i(i, 0), 0)
		if i < 3:
			td.terrain_set = 0
			td.terrain = i
		else:
			td.set_custom_data(MDSTilesetFactory.KIND_LAYER, "grass")
	return ts

func _matcher() -> void:
	var painter := MDSRoomPainter.for_tile_set(_colored_tiles())
	check(painter.get_decor_tiles().has("grass"), "a tileset with a kind of tiles")
	var C := MDSCaveImageReader.Class
	var read := MDSCaveImageRead.new()
	read.colors = {C.ROCK: Color(0.48, 0.5, 0.5), C.OPEN: Color(0.05, 0.05, 0.3)}
	read.shares = {C.ROCK: 0.5, C.OPEN: 0.5}
	var picked := MDSCaveFillMatcher.pick(read, painter)
	check(picked.fills.terrain == {"type": "terrain", "set": 0, "terrain": 1}, "the Terrain is the grey terrain, the closest to the picture's rock (%s)" % [picked.fills.terrain])
	check(picked.fills.background.type == "color" and (picked.fills.background.color as Color).is_equal_approx(Color(0.05, 0.05, 0.3)), "nothing of the tileset looks like its dark blue open space: the Background takes its own color")
	check(not picked.options.decor and not picked.options.foreground and not picked.fills.has("decor"), "no foliage, nothing in front: no decorations or foreground picked")
	read.colors[C.ROCK] = Color(0.75, 0.2, 0.1)
	read.colors[C.FOLIAGE] = Color(0.3, 0.6, 0.3)
	read.shares[C.FOLIAGE] = 0.05
	read.colors[C.FOREGROUND] = Color(0.02, 0.02, 0.03)
	read.shares[C.FOREGROUND] = 0.05
	picked = MDSCaveFillMatcher.pick(read, painter)
	check(picked.fills.terrain.terrain == 0, "red rock: the red terrain")
	check(picked.options.decor and picked.fills.decor == {"type": "kind", "kind": "grass"}, "green foliage: decorations of the green kind")
	check(picked.options.foreground and (picked.fills.foreground.color as Color).is_equal_approx(Color(0.02, 0.02, 0.03)), "dark shapes in front: a foreground of their color")
	var green := MDSCaveFillMatcher.fill_color(painter, {"type": "terrain", "set": 0, "terrain": 2})
	check(absf(green.r - 0.2) < 0.01 and absf(green.g - 0.7) < 0.01 and absf(green.b - 0.25) < 0.01, "a fill's color is its tiles' mean color (%s)" % green)

## A world with room [param id] (gates left and right) and a painter on its scene.
func _room(world: MDSWorld, id: String) -> MDSRoomPainter:
	world.add_room(id, Rect2(0, 0, 2304, 1296))
	world.add_gate(id, Vector2(0, 1000), "left", "left1", false)
	world.add_gate(id, Vector2(2304, 1000), "right", "right1", false)
	var root := Node2D.new()
	root.name = id
	var path := DIR + "/%s.tscn" % id.to_lower()
	save_scene(root, path)
	root.free()
	world.set_room_scene(id, path)
	return MDSRoomPainter.open(path, load(DIR + "/tiles.tres"))

static var _ids := RegEx.create_from_string("<Resource#-?[0-9]+>")

## The room's state: its four layers' tiles, its items, its scene edits, its generated hazards.
static func _state(p: MDSRoomPainter) -> Array:
	var out: Array = []
	for n in MDSRoomPainter.LAYER_ORDER:
		out.append(MDSRoomPainter.cells_of(p.layers[n].tile_map_data))
	var snap := p._snapshot()
	# Resources copied by undo (an effect's parallax layers) by what they hold, not which copy.
	out.append(_ids.sub(str(snap[&"_items"]), "<Resource>", true))
	out.append(str(snap[&"_scene"]))
	out.append(str(p._generated_hazards()))
	return out

## Whether two layers' tiles are the same (erased cells a layer keeps as empty entries aside).
static func _same(a: PackedByteArray, b: PackedByteArray) -> bool:
	return MDSRoomPainter.cells_of(a) == MDSRoomPainter.cells_of(b)

static func _rock_cells(p: MDSRoomPainter) -> Dictionary:
	var out: Dictionary = {}
	for c in p.layers.Terrain.get_used_cells():
		out[c] = true
	return out

func _generate() -> void:
	var world := MDSWorld.new()
	world.set_setting("room_tileset", DIR + "/tiles.tres")
	var p := _room(world, "Pictured")
	# Something already in the room, to see it left as it is.
	p.paint_terrain("Terrain", [Vector2i(5, 5), Vector2i(6, 5)], 0, 0)
	var reader := MDSCaveImageReader.new()
	reader.load_image(SKETCH)
	var cave := {"image": reader, "image_mode": "match", "image_fit": MDSCaveImageReader.Fit.STRETCH}
	check(MDSCaveFromImage.wanted(cave) and not MDSCaveFromImage.wanted({"shape": "skeleton"}), "a picture asks for a cave from it")
	var before := _state(p)
	var plan := p.plan_cave(world, "Pictured", 7, 0, 0, {}, {"cave": cave})
	check(plan.ok and plan.paths_joined and plan.gate_openings.size() == 2, "a cave planned from the picture, its gates joined (%s)" % plan.message)
	check(_state(p) == before, "planning it changes nothing in the room: tiles, items, gate nodes, hazards")
	var planned := {}
	for c in plan.cells("Terrain", p.tile_set):
		planned[c] = true
	var box := p.room_cells(world, "Pictured", false)
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c: Vector2i in box:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var read := reader.read(p.room_cells(world, "Pictured"), lo, hi, MDSCaveImageReader.Fit.STRETCH)
	# Floating platforms are round shapes, not Terrain tiles: rock all the same.
	check(plan.count("freeform") == read.platforms.size() and not read.platforms.is_empty(), "the sketch's floating platform is a round shape (%d)" % plan.count("freeform"))
	for cells: Array in read.platforms:
		for c: Vector2i in cells:
			planned[c] = true
	var both := 0
	var either := 0
	for c: Vector2i in box:
		var a := read.solid.has(c)
		var b := planned.has(c)
		both += 1 if a and b else 0
		either += 1 if a or b else 0
	check(float(both) / either >= 0.9, "match: the cave's rock is the picture's, but for its doorways and paths (%.2f)" % (float(both) / either))
	check(plan.stats.has("air_frac") and plan.area > 0, "its numbers")
	var again := p.plan_cave(world, "Pictured", 7, 0, 0, {}, {"cave": cave})
	check(_same(again.layers.Terrain, plan.layers.Terrain), "the same picture and seed: the same cave")
	# New variations: other caves, as open as the picture.
	var vary := cave.duplicate()
	vary.image_mode = "variation"
	var v1 := p.plan_cave(world, "Pictured", 1, 0, 0, {}, {"cave": vary})
	var v1b := p.plan_cave(world, "Pictured", 1, 0, 0, {}, {"cave": vary})
	var v2 := p.plan_cave(world, "Pictured", 2, 0, 0, {}, {"cave": vary})
	check(v1.ok and v1.paths_joined and v2.ok, "variations are made, their gates joined")
	check(_same(v1.layers.Terrain, v1b.layers.Terrain) and not _same(v1.layers.Terrain, v2.layers.Terrain), "the same seed, the same variation; another seed, another cave")
	check(not _same(v1.layers.Terrain, plan.layers.Terrain), "a variation isn't the picture's cave")
	check(absf(float(v1.stats.air_frac) - float(read.stats.air_frac)) < 0.25, "about as open as the picture (%.2f against %.2f)" % [float(v1.stats.air_frac), float(read.stats.air_frac)])
	check(_state(p) == before, "still nothing changed in the room")
	# Applied: the room is the plan, one undo step brings it back, hazards included.
	var hazardous := cave.duplicate()
	hazardous.hazards = "many"
	var risky := p.plan_cave(world, "Pictured", 3, 0, 0, {}, {"cave": hazardous})
	check(_state(p) == before and p.root.get_children().filter(func(n: Node) -> bool: return n is MDSHazard).is_empty(), "planned hazards aren't in the room either")
	check(p.apply_plan(risky), "applied")
	var same := true
	for n in MDSRoomPainter.LAYER_ORDER:
		same = same and _same(p.layers[n].tile_map_data, risky.layers[n])
	check(same and p.paths_joined == risky.paths_joined, "the room is the plan, tile for tile")
	check(p._generated_hazards().size() == risky.hazard_rects.size(), "its hazards are placed (%d)" % risky.hazard_rects.size())
	check(p.undo() and _state(p) == before, "one undo: the room as it was, the hazards gone")
	check(p.redo() and p._generated_hazards().size() == risky.hazard_rects.size() and _same(p.layers.Terrain.tile_map_data, risky.layers.Terrain), "redo: the cave again, with its hazards")
	check(not p.apply_plan(MDSCavePlan.new()), "a plan that wasn't made isn't applied")
	# A picture that can't be read leaves the room open, with a warning.
	var missing := p.plan_cave(world, "Pictured", 3, 0, 0, {}, {"paths": false, "cave": {"image_path": DIR + "/none.png"}})
	check(missing.ok and float(missing.stats.air_frac) > 0.9, "no picture: the room is left open")
	# Read from its file, kept between rooms.
	var by_path := {"image_path": SKETCH, "image_fit": MDSCaveImageReader.Fit.STRETCH}
	check(MDSCaveFromImage.reader_for(by_path) == MDSCaveFromImage.reader_for(by_path) and MDSCaveFromImage.reader_for(by_path).has_image(), "a picture's file is read once")
	var from_file := p.plan_cave(world, "Pictured", 7, 0, 0, {}, {"cave": by_path})
	check(_same(from_file.layers.Terrain, plan.layers.Terrain), "the same cave from the file as from the reader")
	p.free_instance()

func _dialog() -> void:
	var world := MDSWorld.new()
	world.path = DIR + "/dialog.mdsworld.json"
	world.set_setting("room_tileset", DIR + "/tiles.tres")
	world.add_room("Grotto", Rect2(0, 0, 2304, 1296))
	world.add_gate("Grotto", Vector2(0, 1000), "left", "left1", false)
	world.add_gate("Grotto", Vector2(2304, 1000), "right", "right1", false)
	var root := Node2D.new()
	root.name = "Grotto"
	save_scene(root, DIR + "/grotto.tscn")
	root.free()
	world.set_room_scene("Grotto", DIR + "/grotto.tscn")
	var view := MDSRoomView.new()
	view.size = Vector2(1300, 800)
	add_child(view)
	await get_tree().process_frame
	check(view.open_room(world, "Grotto").is_empty(), "the Room view opens the room")
	check(view.cave_image_button != null and view.cave_image_button.text.begins_with("Cave from picture"), "it has Cave from picture...")
	var p := view.painter
	var before := _state(p)
	view.open_cave_image_dialog(PAINTED)
	var d: MDSCaveImageDialog = view._cave_image_dialog
	check(d != null and d.visible and d.reader.has_image(), "the dialog opens with the picture")
	var steps := p._undo.size()
	check(d.plan != null and d.plan.ok and d._classes.texture != null, "it shows how the picture is read")
	check(_state(p) != before and view.canvas.plan_preview == null, "the cave is shown in the room itself, no ghost over it")
	var rock := p.items("Freeform").filter(func(n: Node) -> bool: return str(n.name).begins_with("PictureRock"))
	check(not rock.is_empty() and p.layers.Terrain.get_used_cells().is_empty(), "painted art: its rock as rock shapes, no square tiles (%d shapes)" % rock.size())
	check(not p.drawings().filter(func(n: Node) -> bool: return str(n.name) == "PictureBackground").is_empty() and p.layers.Background.get_used_cells().is_empty(), "and its background one smooth picture")
	check(d._layer_checks.foreground.button_pressed and d.generation_fills().has("foreground"), "the picture's dark shapes in front: the Foreground layer is picked")
	check(d._layer_checks.decor.button_pressed, "its foliage: decorations are picked")
	check(not d._numbers.text.is_empty(), "the picture's and the cave's numbers are compared")
	# Choices change the cave shown: the one before is taken back, one undo step in all.
	var first := _state(p)
	d.new_variation()
	d.update_preview()
	check(d._mode.selected == 1 and _state(p) != first and p._undo.size() == steps and not p.can_redo(), "New variation: another cave shown in its place")
	var t_opt: OptionButton = d._layer_opts.background
	t_opt.select(0)
	t_opt.item_selected.emit(0)
	d.update_preview()
	check(d.overrides.has("background") and d.plan.fills.background == d._layer_fills.background[0], "a layer's fill picked by hand is used")
	d._rock_as.select(MDSCaveRockShapes.ROCK_AS.find("tiles"))
	d.update_preview()
	check(not p.layers.Terrain.get_used_cells().is_empty() and p.items("Freeform").filter(func(n: Node) -> bool: return str(n.name).begins_with("PictureRock")).is_empty(), "Rock as tiles: square tiles again")
	# Cancel: the room as it was.
	d.canceled.emit()
	d.hide()
	check(_state(p) == before and p._undo.size() == steps - 1 and not p.can_redo(), "Cancel: the room as it was, nothing to redo")
	# Make cave: the cave shown is kept, one undo step.
	view.open_cave_image_dialog(SKETCH)
	var shown := _state(p)
	check(shown != before, "a sketch shown in the room")
	check(d.make_cave(), "Make cave")
	check(_state(p) == shown, "the room keeps the cave shown")
	var kept: Dictionary = world.get_room_value("Grotto", "cave_image", {})
	check(str(kept.get("path", "")) == SKETCH and kept.has("seed") and kept.has("options") and kept.has("rock"), "the room remembers the picture and its settings")
	d.hide()
	check(_state(p) == shown, "closing the dialog after keeps it")
	check(p.undo() and _state(p) == before, "one undo: the room as it was")
	d.hide()
	view.close_room(false)
	view.queue_free()
	await get_tree().process_frame

## The scene picture's rock: dark borders and a slope down to the right.
static func is_scene_rock(u: float, v: float) -> bool:
	return v > 0.82 or v < 0.1 or u < 0.1 or u > 0.9 or (u > 0.6 and v > 0.82 - (u - 0.6) * 1.2)

## Where the scene's slope is (its top edge), at [param u].
static func scene_slope(u: float) -> float:
	return 0.82 - (u - 0.6) * 1.2

func _scene_picture() -> void:
	# Painted art of everything a picture can show: dark rock, a green glow brightest in the
	# middle, a grey stone platform floating in it, white spikes on the slope, a pale smooth
	# patch of smoke, small orange embers.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var u := (x + 0.5) / W
			var v := (y + 0.5) / H
			var c: Color
			if is_scene_rock(u, v):
				var k := 0.03 + rng.randf_range(-0.01, 0.01)
				c = Color(k, k * 1.1, k)
			else:
				var glow := 1.0 - clampf(Vector2(u - 0.45, v - 0.5).length() * 2.0, 0.0, 1.0)
				var k := 0.55 + 0.6 * glow + rng.randf_range(-0.04, 0.04)
				c = Color(0.18 * k, 0.36 * k, 0.14 * k)
				# Smoke: pale and smooth.
				var smoke := Vector2((u - 0.72) / 0.12, (v - 0.3) / 0.09).length()
				if smoke < 1.0:
					c = c.lerp(Color(0.58, 0.6, 0.52), 0.85 * (1.0 - smoke * smoke))
				# The platform: grey textured stone in a dark outline.
				if u > 0.3 and u < 0.42 and v > 0.55 and v < 0.62:
					var edge := u < 0.31 or u > 0.41 or v < 0.565 or v > 0.605
					var g := 0.02 if edge else 0.1 + rng.randf_range(-0.05, 0.05)
					c = Color(g, g, g * 0.95)
				# Spikes standing on the slope: white strokes two pixels wide.
				if u > 0.62 and u < 0.88 and x % 4 < 2 and v > scene_slope(u) - 0.07:
					c = Color(0.86, 0.87, 0.83)
			img.set_pixel(x, y, c)
	# Embers: tiny orange dots.
	for k in 9:
		var at := Vector2i(int(W * (0.2 + 0.05 * k)), int(H * (0.25 + 0.03 * (k % 3))))
		img.fill_rect(Rect2i(at, Vector2i(2, 2)), Color(0.95, 0.55, 0.2))
	img.save_png(SCENE)

func _layers() -> void:
	_scene_picture()
	var r := MDSCaveImageReader.new()
	check(r.load_image(SCENE) == OK and r.used_kind == MDSCaveImageReader.Kind.PAINTED and r.rock_dark, "the scene: painted, its rock the dark part")
	check(not r.fog.is_empty() and float(r.fog.share) >= MDSCaveImageReader.FOG_SHARE, "its pale smooth smoke is fog (%s)" % [r.fog])
	check(not r.motes.is_empty() and int(r.motes.count) >= 6 and MDSCaveFromImage.motes_effect(r.motes.color) == "embers", "its orange dots are floating lights: embers (%s)" % [r.motes])
	var lo := Vector2i.ZERO
	var hi := Vector2i(71, 39)
	var read := r.read(_box(Vector2i(72, 40)), lo, hi, MDSCaveImageReader.Fit.STRETCH)
	check(read.platforms.size() == 1, "its stone floating in the open is a platform (%d)" % read.platforms.size())
	check(read.spike_share > 0.005, "its white strokes on the slope are spikes (%.3f of the open space)" % read.spike_share)
	var spiked_right := true
	for i in read.spikes.size():
		if read.spikes[i] == 1 and (i % read.w) < read.w / 2:
			spiked_right = false
	check(spiked_right, "the spikes are on the slope, on the right")
	var middle := read.color_at(Vector2i(32, 20))
	var corner := read.color_at(Vector2i(8, 6))
	check(middle.get_luminance() > corner.get_luminance() + 0.03 and middle.g > middle.r, "each cell takes the picture's open-space color there: green, brighter in the middle")
	check(MDSCaveFromImage.hazard_level(read) != "none", "new caves of it get spikes too (%s)" % MDSCaveFromImage.hazard_level(read))
	# Made into a room.
	var world := MDSWorld.new()
	world.set_setting("room_tileset", DIR + "/tiles.tres")
	var p := _room(world, "Layered")
	var by_hand := p.add_effect("rain", Vector2(300, 300))
	by_hand.name = "HandRain"
	var before := _state(p)
	var cave := {"image": r, "image_mode": "match", "image_fit": MDSCaveImageReader.Fit.STRETCH, "image_rock": "shapes"}
	var plan := p.plan_cave(world, "Layered", 4, 0, 0, {}, {"cave": cave})
	check(plan.ok and plan.picture and _state(p) == before, "planned: nothing in the room changes")
	var rock_shapes := plan.items.filter(func(it: Dictionary) -> bool: return str(it.data.get("name", "")).begins_with("PictureRock"))
	var platform_shapes := plan.items.filter(func(it: Dictionary) -> bool: return str(it.data.get("name", "")).begins_with("PicturePlatform"))
	check(not rock_shapes.is_empty(), "the rock is traced into rock shapes (%d)" % rock_shapes.size())
	var tiles_left := plan.layer_node("Terrain", p.tile_set)
	check(tiles_left.get_used_cells().is_empty() and plan.paths_joined, "no square Terrain tiles, the paths still joined")
	check(absf(float(plan.stats.air_frac) - float(read.stats.air_frac)) < 0.15, "its numbers measure the rock traced, not the tiles taken out (%.2f, the picture %.2f)" % [plan.stats.air_frac, read.stats.air_frac])
	tiles_left.free()
	check(rock_shapes.all(func(it: Dictionary) -> bool: return bool(it.data.get("smooth", false)) or (it.data.get("meta", {}) as Dictionary).has(&"mds_seams")), "the shapes are smooth")
	var blocky := MDSCaveImageReader.new()
	blocky.load_image(SKETCH)
	check(blocky.read(_box(Vector2i(72, 40)), Vector2i.ZERO, Vector2i(71, 39)).square, "a sketch of straight, square rock is blocky: it keeps tiles")
	check(platform_shapes.size() == 1, "the platform is a round shape (%d)" % platform_shapes.size())
	var platform_cells: Array = read.platforms[0]
	var terrain := plan.layer_node("Terrain", p.tile_set)
	var tiled := 0
	for c: Vector2i in platform_cells:
		tiled += 1 if terrain.get_cell_source_id(c) != -1 else 0
	terrain.free()
	check(tiled == 0, "with no square Terrain tiles under it")
	check(plan.hazard_rects.size() >= 1, "spikes on the slope (%d)" % plan.hazard_rects.size())
	var names: Array = []
	for it: Dictionary in plan.items:
		if str(it.data.kind) == "effect":
			names.append(str(it.data.name))
	check("PictureParallax" in names and names.size() == 3, "fog, embers and a parallax background in the picture's colors (%s)" % [names])
	var back := plan.layer_node("Background", p.tile_set)
	var pictured_back := plan.items.filter(func(it: Dictionary) -> bool: return str(it.data.get("name", "")) == "PictureBackground")
	check(back.get_used_cells().is_empty() and pictured_back.size() == 1 and int(pictured_back[0].data.get("filter", 0)) == CanvasItem.TEXTURE_FILTER_LINEAR, "the background blended: one smooth picture of the picture's colors, no square tiles")
	back.free()
	var shades: Dictionary = {}
	# Applied, undone, redone.
	check(p.apply_plan(plan), "applied")
	var made := p.items("Freeform").filter(func(n: Node) -> bool: return str(n.name).begins_with("PicturePlatform"))
	var fx := p.items("Effects").filter(func(n: Node) -> bool: return n.has_meta(MDSCaveFromImage.PICTURE_META))
	check(made.size() == 1 and fx.size() == 3 and is_instance_valid(by_hand) and by_hand.get_parent() != null, "the room gets the platform and the effects; the rain placed by hand stays")
	check(p._generated_hazards().size() == plan.hazard_rects.size(), "and the spikes")
	var applied := _state(p)
	var again := p.plan_cave(world, "Layered", 4, 0, 0, {}, {"cave": cave})
	p.apply_plan(again)
	var rock_count := p.items("Freeform").filter(func(n: Node) -> bool: return str(n.name).begins_with("PictureRock")).size()
	check(p.items("Freeform").filter(func(n: Node) -> bool: return str(n.name).begins_with("PicturePlatform")).size() == 1 and rock_count == rock_shapes.size() and p.items("Effects").size() == 4, "made again: what the picture put in is replaced, not doubled")
	p.undo()
	check(p.undo() and _state(p) == before, "undone: the room as it was, platform, effects and spikes gone")
	check(p.redo() and _state(p) == applied, "redone")
	# Replacing the room's own effects.
	var replacing := cave.duplicate()
	replacing.image_replace = true
	var moss := load("res://asset_packs/mossgrove/freeform/mossgrove.stamps.tres") as MDSStampSet
	var by_hand_stamp := p.add_stamp(moss, 0, Vector2(200, 200), Vector2.ONE, 0.0, "StampsFront")
	by_hand_stamp.name = "HandStamp"
	var stamps := {"set": moss, "category": moss.get_categories()[0], "group": "StampsFront", "scale": 1.0, "random": true}
	var replaced := p.plan_cave(world, "Layered", 4, 0, 0, {}, {"cave": replacing, "stamps": stamps})
	check(replaced.items_replaced and replaced.count("stamp") > 0, "a plan that replaces the room's stamps and effects, and scatters its own (%d)" % replaced.count("stamp"))
	p.apply_plan(replaced)
	check(p.items("Effects").filter(func(n: Node) -> bool: return str(n.name) == "HandRain").is_empty() and p.items("Effects").size() == 3, "applied: the rain placed by hand goes too")
	var front := p.items("StampsFront")
	check(front.size() == replaced.count("stamp") and front.all(func(n: Node) -> bool: return str(n.name) != "HandStamp"), "and the stamp placed by hand; the scattered ones are in")
	p.undo()
	# Everything turned off.
	var plain := cave.duplicate()
	plain.image_layers = {"blend": false, "platforms": false, "hazards": false, "fog": false, "motes": false, "parallax": false}
	var bare := p.plan_cave(world, "Layered", 4, 0, 0, {}, {"cave": plain})
	back = bare.layer_node("Background", p.tile_set)
	shades.clear()
	for c in back.get_used_cells():
		shades[back.get_cell_alternative_tile(c)] = true
	back.free()
	check(bare.ok and bare.items.all(func(it: Dictionary) -> bool: return str(it.data.get("name", "")).begins_with("PictureRock")) and bare.hazard_rects.is_empty() and shades.size() <= 1, "with every layer off: only the cave")
	# A new variation: spikes as many as the picture shows, no platform shapes (its layout is new).
	var vary := cave.duplicate()
	vary.image_mode = "variation"
	var v := p.plan_cave(world, "Layered", 5, 0, 0, {}, {"cave": vary})
	var v_platforms := v.items.filter(func(it: Dictionary) -> bool: return str(it.data.get("name", "")).begins_with("PicturePlatform"))
	check(v.ok and v_platforms.is_empty() and v.count("effect") == 3, "a variation: the effects, no platform shapes")
	p.free_instance()

func _stamps_by_color() -> void:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 0, 32, 32), Color(0.85, 0.2, 0.15))
	img.fill_rect(Rect2i(32, 0, 32, 32), Color(0.25, 0.6, 0.25))
	var st := MDSStampSet.new()
	st.texture = ImageTexture.create_from_image(img)
	st.regions = [Rect2(0, 0, 32, 32), Rect2(32, 0, 32, 32)]
	st.categories = PackedStringArray(["flowers", "moss"])
	var picked := MDSCaveFillMatcher.nearest_stamps(Color(0.3, 0.55, 0.3), [st])
	check(picked.get("set") == st and picked.get("category") == "moss", "stamps for green foliage: the green category (%s)" % [picked.get("category")])
	check(MDSCaveFillMatcher.nearest_stamps(Color(0.1, 0.2, 0.9), [st]).is_empty(), "no category near blue: no stamps")
	var painter := MDSRoomPainter.for_tile_set(_colored_tiles())
	var C := MDSCaveImageReader.Class
	var read := MDSCaveImageRead.new()
	read.colors = {C.ROCK: Color(0.02, 0.02, 0.02), C.OPEN: Color(0.2, 0.35, 0.15)}
	read.shares = {C.ROCK: 0.5, C.OPEN: 0.5}
	var black := MDSCaveFillMatcher.pick(read, painter)
	check(black.fills.terrain.type == "color" and (black.fills.terrain.color as Color).is_equal_approx(Color(0.02, 0.02, 0.02)), "black rock and no black terrain: the Terrain is tiles of the rock's own black")
