extends "res://tests/test_case.gd"
## The dungeon generator's population step (MDSDungeonPopulate): what each room holds, where it
## stands, Reroll contents, Take over and Return to generator, and the Generate dungeon dialog.

const DIR := TMP + "/dungeon_populate"

var _host: SubViewport


func _run() -> void:
	_host = SubViewport.new()
	_host.disable_3d = true
	add_child(_host)
	var world := _world()
	var g := _gen(7)
	var r := g.generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	check(r.ok and r.issues.is_empty(), "a populated dungeon is made with no issues (%s)" % [r.issues])
	_contents(world, r)
	_placement(world)
	_reroll(world, g)
	_room_size(r)
	_art()
	_dialog()
	_host.free()


func _world() -> MDSWorld:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute(DIR.path_join(f))
	DirAccess.make_dir_recursive_absolute(DIR)
	var w := MDSWorld.new()
	w.data.name = "Populate"
	w.path = DIR.path_join("w.mdsworld.json")
	w.set_setting("scene_folder", DIR)
	return w


func _gen(seed_value: int) -> MDSDungeonGenerator:
	var g := MDSDungeonGenerator.new()
	g.seed_value = seed_value
	g.rooms = 16
	g.abilities = ["dash", "double_jump"]
	g.interiors = true
	return g


func _nodes(world: MDSWorld, id: String) -> Array:
	var root := (load(world.get_scene_path(id)) as PackedScene).instantiate()
	var out: Array = []
	for n in root.find_children("*", "", true, false):
		if n.has_meta(MDSDungeonPopulate.META):
			out.append({"kind": str(n.get_meta(MDSDungeonPopulate.META)), "name": String(n.name), "pos": (n as Node2D).position, "class": n.get_class(), "node": n.duplicate()})
	root.free()
	return out


func _contents(world: MDSWorld, r: Dictionary) -> void:
	var placed: Dictionary = r.get("placed", {})
	var locked := 0
	var barriers_ok := true
	var grants_ok := true
	var boss_ok := false
	var benches := 0
	for id in world.get_room_ids():
		var nodes := _nodes(world, id)
		var kinds := nodes.map(func(n: Dictionary) -> String: return n.kind)
		for g in world.get_gates(id):
			var reqs: Array = world.get_gate(id, g).get("requires", [])
			if reqs.is_empty():
				continue
			locked += 1
			var bar := nodes.filter(func(n: Dictionary) -> bool: return n.name == "Barrier_" + g)
			if bar.size() != 1 or Array((bar[0].node as MDSGateBarrier).requires) != reqs:
				barriers_ok = false
		for grant: String in world.get_room_value(id, "grants", []):
			var want := "key" if grant.begins_with("item:") else "ability"
			if not want in kinds:
				grants_ok = false
		var role := str(world.get_room_value(id, "generated", {}).get("role", ""))
		if role == "boss":
			boss_ok = "boss" in kinds and "arena" in kinds
		if role in ["save", "entrance"] and "bench" in kinds:
			benches += 1
		for n: Dictionary in nodes:
			(n.node as Node).free()
	check(locked > 0 and barriers_ok, "each of the %d locked gates has a barrier with the gate's requirements" % locked)
	check(grants_ok, "each room that grants an ability or a key holds its pickup")
	check(boss_ok, "the boss room has the boss in a boss arena")
	check(benches >= 2, "save rooms and the entrance have a bench (%d)" % benches)
	check(int(placed.get("enemy", 0)) > 0, "enemies in the fight rooms (%d)" % int(placed.get("enemy", 0)))
	check(int(placed.get("secret_wall", 0)) == 1, "a breakable wall in front of the secret room")
	var ability := MDSDungeonPopulate.ability_data("dash")
	check(ability.resource_path.ends_with("gameplay/data/dash.tres"), "a known ability is the Gameplay Kit's data")
	check(MDSDungeonPopulate.ability_data("moon_jump").id == "moon_jump", "an unknown one gets data of its own")


## Pickups, benches and enemies stand on floor the room check reaches, off the doorsteps.
func _placement(world: MDSWorld) -> void:
	var off: Array = []
	for id in world.get_room_ids():
		# The floor as it was before the objects went in (they stand on it, in the way of the check).
		var painter := MDSRoomPainter.open(world.get_scene_path(id))
		MDSDungeonPopulate.clear(painter)
		var spots := MDSDungeonPopulate.floor_spots(world, id, painter, _host)
		painter.free_instance()
		var gates: Array[Vector2] = []
		for g in world.get_gates(id):
			gates.append(world.get_gate_local_pos(id, g))
		for n: Dictionary in _nodes(world, id):
			var node: Node = n.node
			if n.kind in ["key", "ability", "bench", "shop", "treasure"]:
				var feet: Vector2 = n.pos + (Vector2(0, 24) if n.kind == "ability" else (Vector2(0, 20) if n.kind in ["key", "treasure"] else Vector2.ZERO))
				var on_floor := spots.any(func(s: Vector2) -> bool: return s.distance_to(feet) < 2.0)
				var near_gate := gates.any(func(g: Vector2) -> bool: return g.distance_to(feet) < MDSDungeonPopulate.DOORSTEP)
				if not on_floor or near_gate:
					off.append("%s/%s" % [id, n.name])
			node.free()
	check(off.is_empty(), "pickups, benches and shops stand on reachable floor, off the doorsteps (not: %s)" % [off])


func _reroll(world: MDSWorld, g: MDSDungeonGenerator) -> void:
	var ids := world.get_room_ids()
	var fight := ""
	var mine := ""
	for id in ids:
		var role := str(world.get_room_value(id, "generated", {}).get("role", ""))
		if fight.is_empty() and role in ["normal", "hub"] and _nodes_of(world, id, "enemy") > 0:
			fight = id
		elif mine.is_empty() and role in ["normal", "hub"]:
			mine = id
	var rects_before := {}
	for id in ids:
		rects_before[id] = world.get_room_bounds(id)
	# Take over a room: the reroll leaves it as it is.
	world.set_room_value(mine, "status", "art_pass")
	var mine_bytes := FileAccess.get_file_as_bytes(world.get_scene_path(mine))
	var before := _positions(world, fight)
	var r := g.reroll_contents(world, "Keep", 999)
	check(r.skipped.has(mine) and not r.rooms.has(mine), "Reroll contents leaves a room taken over alone (%s)" % mine)
	check(FileAccess.get_file_as_bytes(world.get_scene_path(mine)) == mine_bytes, "its scene is not written")
	check(r.issues.is_empty(), "the reroll has no issues (%s)" % [r.issues])
	check(_positions(world, fight) != before, "the reroll puts %s's enemies elsewhere" % fight)
	check(ids.all(func(id: String) -> bool: return world.get_room_bounds(id) == rects_before[id]), "the layout is kept")
	check(not MDSDungeonGenerator.is_owned(world, fight), "a rerolled room is still the generator's")
	# Return to generator: the room is the generator's again.
	world.set_room_value(mine, "status", "blockout")
	var record: Dictionary = world.get_room_value(mine, "generated", {})
	record.hash = MDSDungeonGenerator.room_hash(world, mine)
	world.set_room_value(mine, "generated", record)
	check(not MDSDungeonGenerator.is_owned(world, mine), "a room returned to the generator is its again")
	var again := g.reroll_contents(world, "Keep", 999)
	check(again.rooms.has(mine), "and the next reroll does it too")


func _nodes_of(world: MDSWorld, id: String, kind: String) -> int:
	var n := 0
	for x: Dictionary in _nodes(world, id):
		if x.kind == kind:
			n += 1
		(x.node as Node).free()
	return n


func _positions(world: MDSWorld, id: String) -> Array:
	var out: Array = []
	for x: Dictionary in _nodes(world, id):
		if x.kind == "enemy":
			out.append(x.pos)
		(x.node as Node).free()
	out.sort()
	return out


## Room size 2: the same dungeon twice as big each way, every room still passing the room check.
func _room_size(small: Dictionary) -> void:
	var world := _world()
	var g := _gen(7)
	g.room_size = 2
	var r := g.generate(world, Rect2i(0, 0, 80, 48), 0, "Keep")
	check(r.ok and r.issues.is_empty(), "a dungeon at room size 2 is made with no issues (%s)" % [r.issues])
	check((r.rooms as Dictionary).size() == (small.rooms as Dictionary).size() and r.doors == small.doors, "it is the same dungeon as at size 1 (%d rooms, %d doors)" % [(r.rooms as Dictionary).size(), r.doors])
	var cell := world.get_paint_cell()
	var odd := world.get_room_ids().filter(func(id: String) -> bool:
		var cells := (world.get_room_bounds(id).size / cell).round()
		return int(cells.x) % 2 != 0 or int(cells.y) % 2 != 0)
	check(odd.is_empty(), "every room is a whole number of 2x2 paint cells (not: %s)" % [odd])
	var failing := world.get_room_ids().filter(func(id: String) -> bool: return not MDSDungeonGenerator.check_room(world, id, _host).is_empty())
	check(failing.is_empty(), "every room passes the room check (not: %s)" % [failing])
	var dropped := world.get_room_ids().filter(func(id: String) -> bool:
		return world.get_gates(id).values().any(func(gate: Dictionary) -> bool: return str(gate.get("to", "")).is_empty() and not gate.get("one_way", false)))
	check(dropped.is_empty(), "every door joins two rooms (not: %s)" % [dropped])


## Art over the biome's: interior style, rock, parallax, stamps.
func _art() -> void:
	var b := MDSDungeonBiome.find("cavern")
	var bad := b.override({"interior": "rooms", "rock": "ruins", "parallax": "night_sky", "stamps": "none"})
	check(bad.is_empty(), "the overrides are all known (%s)" % [bad])
	check(b.data.styles.normal.style == "rooms" and b.data.styles.boss.style == "arena" and b.data.styles.shaft.style == "linear", "Interior Rooms makes the rooms rectangular chambers, keeping the boss's arena and the shafts")
	check(b.palette() == "ruins" and b.tileset_path("res://r").ends_with("tiles/cavern_ruins_tileset.tres"), "Rock changes the palette, in a tileset of its own (%s)" % b.tileset_path("res://r"))
	check(b.area_values().parallax == "night_sky" and not b.data.has("stamps"), "Parallax is the area's; Stamps none takes the stamps away")
	var c := MDSDungeonBiome.find("cavern")
	c.override({"stamp_category": "fern"})
	check(c.data.stamps.category == "fern" and str(c.data.stamps.set).ends_with("mossgrove.stamps.tres"), "Stamp kind alone keeps the biome's set")
	check(MDSDungeonBiome.find("cavern").override({"interior": "maze", "rock": "lava_glass"}).size() == 2, "unknown interiors and rocks are reported")
	check(MDSDungeonBiome.stamp_sets().has("res://asset_packs/sunken_gardens/freeform/sunken_gardens.stamps.tres"), "the project's stamp sets are found")
	check(MDSDungeonBiome.stamp_categories("res://asset_packs/sunken_gardens/freeform/sunken_gardens.stamps.tres").has("ivy"), "a stamp set's kinds are listed")
	var world := _world()
	var g := _gen(3)
	g.art = {"interior": "rooms", "rock": "ruins", "parallax": "ruined_city", "stamps": "res://asset_packs/sunken_gardens/freeform/sunken_gardens.stamps.tres", "stamp_category": "ivy"}
	var r := g.generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	check(r.ok and r.issues.is_empty() and (r.get("warnings", []) as Array).is_empty(), "a Cavern dungeon with Rooms, Ruins rock and Sunken Gardens ivy is made (%s %s)" % [r.issues, r.get("warnings", [])])
	check(world.get_areas().Keep.parallax == "ruined_city" and FileAccess.file_exists(DIR.path_join("tiles/cavern_ruins_tileset.tres")), "with its parallax and its rock")
	var failing := world.get_room_ids().filter(func(id: String) -> bool: return not MDSDungeonGenerator.check_room(world, id, _host).is_empty())
	check(failing.is_empty(), "every room passes the room check (not: %s)" % [failing])
	var ivy := 0
	for id in world.get_room_ids():
		var root := (load(world.get_scene_path(id)) as PackedScene).instantiate()
		for st in root.find_children("*", "Sprite2D", true, false):
			if MDSRoomPainter.is_stamp(st) and (st as Sprite2D).texture and (st as Sprite2D).texture.resource_path.contains("sunken_gardens"):
				ivy += 1
		root.free()
	check(ivy > 0, "the rooms have the Sunken Gardens stamps (%d)" % ivy)


func _dialog() -> void:
	var w := MDSWorld.new()
	w.path = DIR.path_join("dialog.mdsworld.json")
	var d := MDSDungeonGenerateDialog.new()
	add_child(d)
	d.open(w, Rect2i(0, 0, 40, 24), 0)
	check(d.get_plan().ok and not d.get_ok_button().disabled, "the Generate dungeon dialog previews a dungeon that fits")
	var first: Dictionary = d.get_plan().layout.rooms.duplicate()
	d._seed.value = d._seed.value + 1
	check(d.get_plan().layout.rooms != first, "another seed previews another layout")
	d._room_size.select(1)
	d._room_size.item_selected.emit(1)
	check(d.generator.room_size == 2 and d.box.size == Vector2i(80, 48) and d.get_plan().ok, "Room size 2 doubles the box (%s), and it still fits" % d.box.size)
	var big: Rect2i = d.get_plan().layout.rooms.values().reduce(func(a: Rect2i, b: Rect2i) -> Rect2i: return a if a.get_area() > b.get_area() else b)
	check(big.size.x % 2 == 0 and big.size.y % 2 == 0, "the preview draws the rooms at that size (%s)" % big.size)
	d._box_w.value = 100
	check(d.box.size == Vector2i(100, 48) and d.box.get_center().x == 20, "Box sets the box's size about its middle (%s)" % d.box)
	# Zoom: the wheel zooms about the mouse, Fit rooms frames the rooms, Whole box goes back.
	d._preview_box.size = Vector2(400, 300)
	var at := Vector2(120, 90)
	var cell_before := (at - d._offset()) / d._scale()
	d.zoom_by(2.0, at)
	check(is_equal_approx(d._zoom, 2.0) and ((at - d._offset()) / d._scale()).distance_to(cell_before) < 0.01, "zooming in keeps the cell under the mouse where it is")
	d.fit_to_rooms()
	var rooms: Array = d.get_plan().layout.rooms.values()
	var bounds: Rect2i = rooms.reduce(func(a: Rect2i, b: Rect2i) -> Rect2i: return a.merge(b))
	var drawn := Rect2(d._offset() + Vector2(bounds.position - d.box.position) * d._scale(), Vector2(bounds.size) * d._scale())
	check(Rect2(Vector2.ZERO, d._preview_box.size).grow(1.0).encloses(drawn) and (drawn.size.x > 380.0 or drawn.size.y > 280.0), "Fit rooms fills the preview with the rooms (%s)" % drawn)
	d.show_whole_box()
	check(d._zoom == 1.0 and d._pan == Vector2.ZERO, "Whole box shows the whole box again")
	# Art: each list starts with the biome's; get_art() has what is picked.
	check(d.get_art().is_empty(), "the art lists start at the biome's")
	d._select(d._interior, "rooms")
	d._select(d._stamps, "res://asset_packs/sunken_gardens/freeform/sunken_gardens.stamps.tres")
	d._fill_categories()
	d._select(d._stamp_category, "ivy")
	d._changed()
	check(d.generator.art == {"interior": "rooms", "stamps": "res://asset_packs/sunken_gardens/freeform/sunken_gardens.stamps.tres", "stamp_category": "ivy"}, "the picked art goes to the generator (%s)" % [d.generator.art])
	d._select(d._stamps, "none")
	d._fill_categories()
	d._changed()
	check(d.generator.art.get("stamps") == "none" and not d.generator.art.has("stamp_category"), "Stamps None turns off Stamp kind")
	d._rooms.value = 60
	d._box_w.value = 6
	d._box_h.value = 4
	check(not d.get_plan().ok and d.get_ok_button().disabled, "a box too small for the rooms: Generate is off and it says why")
	d.queue_free()
