@tool
class_name MDSDungeonGenerator
extends RefCounted
## Makes a dungeon (one area) or a world of areas on an [MDSWorld]: the mission
## ([MDSDungeonMission], [MDSWorldMission]), its locks ([MDSDungeonLocks]) and its layout on the
## paint grid ([MDSDungeonLayout]), committed as rooms, doors and annotations in one undo step.
## See docs/plans/procedural_dungeon_generator_plan.md.
##
## [codeblock]
## var gen := MDSDungeonGenerator.new()
## gen.seed_value = 7
## gen.rooms = 18
## gen.abilities = ["dash", "double_jump"]
## var report := gen.generate(world, Rect2i(0, 0, 40, 24), 0, "The Sunken Keep")
##
## var world_gen := MDSDungeonGenerator.new()
## world_gen.areas = [{"biome": "cavern", "size": 12}, {"biome": "overgrown", "size": 14}, {"biome": "flooded", "size": 14}]
## world_gen.abilities = ["dash", "wall_jump", "double_jump"]
## var world_report := world_gen.generate_world(world, Rect2i(0, 0, 120, 80))
## [/codeblock]
##
## What it makes, it marks: each room gets [code]status: "blockout"[/code] and a
## [code]generated[/code] record (seed, version, the mission room it is, and a hash of the room
## as made); each area gets a [code]dungeon[/code] record (version, seed, parameters, mission).
## Generating again over the same areas replaces the rooms it made that nobody has touched. A
## room is the designer's once its status is no longer blockout or it differs from its hash
## (see [method is_owned]): it stays where it is, as it is, and the new rooms are laid out
## around it. [member force] names rooms to replace anyway.

const VERSION := 1

var seed_value := 0
## Rooms in a dungeon (one area): about, as [member MDSDungeonMission.rooms].
var rooms := 16
## For a world: one entry per area, {name (made up when missing), biome, size (rooms)}.
var areas: Array = []
var abilities: PackedStringArray = []
var start_abilities: PackedStringArray = []
var keys := 1
var loops := 0.25
var branching := 0.45
var shortcuts := 0.5
var secrets := 1
var shops := 1
var boss := "Boss"
var saves_every := 4
var min_payoff := 2
## World only: links between neighbouring areas besides the locked door ([MDSWorldMission]).
var world_loops := 0.5
var one_way_links := false
## Missions tried (each from its own seed) when one can't be laid out.
var tries := 4
## Rooms (ids) the generator may replace although they are the designer's.
var force: PackedStringArray = []
## Make the dungeon's entrance the world's start room even when the world has one.
var set_start := false
## A dungeon's biome ([MDSDungeonBiome]); a world's areas name their own ("biome").
var biome := MDSDungeonBiome.DEFAULT
## Make each room's scene too: a cave in the style of its biome and role, with the hazards of
## its place on the difficulty curve, the biome's rock, background and stamps.
var interiors := false
## Where the rooms' scenes go; empty: the world's scene_folder setting, else rooms/ beside the
## world file.
var scene_folder := ""
## Room-check each interior (see [MDSRoomCheck]) and make it again with another seed, up to
## this many times in all, until the player gets through it. The second half of the tries go
## through [constant FALLBACK_STYLES] in turn.
var interior_tries := 10
## With [member interiors]: put the rooms' objects in their scenes too ([MDSDungeonPopulate]):
## keys, abilities, barriers on locked gates, benches, the boss, enemies, secret walls.
var populate := true
## How big the rooms are: each of the layout's cells is this many paint cells across and down
## (1: a room is 1 to 6 paint cells wide by role; 2: twice that each way). The box stays in
## paint cells, so a larger size needs a larger box for as many rooms.
var room_size := 1
## The art the biomes would choose, changed for this dungeon: interior (rooms, cave, arena),
## rock (a tile palette), parallax (a preset), stamps (a stamp set's path, or "none") and
## stamp_category. Empty or missing: the biome's. See [method MDSDungeonBiome.override].
var art: Dictionary = {}
## The largest [member room_size].
const MAX_ROOM_SIZE := 4
## Asked (path -> bool) before each scene or tileset [member interiors] writes; false skips it.
## MCP's write guard, for one.
var write_check := Callable()
## The styles a room that keeps failing its room check falls back to, in turn: the plain cave,
## then open styles (a narrow shaft whose ledges don't climb often passes as outdoor).
const FALLBACK_STYLES := [{}, {"style": "outdoor"}, {"style": "arena"}]


## The parameters as plain data (stored with what is made, and echoed in reports).
func params() -> Dictionary:
	return {
		"seed": seed_value, "rooms": rooms, "areas": areas.duplicate(true), "abilities": Array(abilities),
		"start_abilities": Array(start_abilities), "keys": keys, "loops": loops, "branching": branching,
		"shortcuts": shortcuts, "secrets": secrets, "shops": shops, "boss": boss, "saves_every": saves_every,
		"min_payoff": min_payoff, "world_loops": world_loops, "one_way_links": one_way_links,
		"biome": biome, "interiors": interiors, "interior_tries": interior_tries, "populate": populate, "room_size": room_size, "art": art.duplicate(),
	}


## Sets the parameters from [param p] (as [method params] gives them); keys left out keep
## their value.
func set_params(p: Dictionary) -> void:
	for key in p:
		match key:
			"seed":
				seed_value = int(p.seed)
			"abilities", "start_abilities", "force":
				set(key, PackedStringArray(p[key]))
			"areas":
				areas = p.areas.duplicate(true)
			_:
				if key in self:
					set(key, p[key])


## The mission alone, from mission seed [param attempt]: {ok, mission, report, attempts}.
func mission_only(attempt := 0) -> Dictionary:
	var m: MDSDungeonMission = MDSWorldMission.new() if not areas.is_empty() else MDSDungeonMission.new()
	m.seed_value = seed_value if attempt == 0 else hash([seed_value, "plan", attempt])
	m.rooms = rooms
	m.abilities = abilities
	m.start_abilities = start_abilities
	m.keys = keys
	m.loops = loops
	m.branching = branching
	m.shortcuts = shortcuts
	m.secrets = secrets
	m.shops = shops
	m.boss = boss
	m.saves_every = saves_every
	m.min_payoff = min_payoff
	if m is MDSWorldMission:
		var list: Array = []
		for a: Dictionary in areas:
			list.append({"name": str(a.get("name", "")), "biome": str(a.get("biome", "")), "size": int(a.get("size", 0))})
		m.areas = list
		m.world_loops = world_loops
		m.one_way_links = one_way_links
	return m.generate()


## The mission and its layout in [param box] (paint cells), keeping off [param taken] (cell ->
## anything), making nothing: {ok, mission, report (the mission's checks), layout (see
## [method MDSDungeonLayout.layout]), laid_out (the checks run again on the laid-out map),
## attempts, issues}.
func plan(box: Rect2i, taken: Dictionary = {}) -> Dictionary:
	var k := clampi(room_size, 1, MAX_ROOM_SIZE)
	if k == 1:
		return _plan(box, taken)
	# Laid out on cells k paint cells big, then put back on paint cells.
	var big_box := Rect2i(Vector2i.ZERO, box.size / k)
	var big_taken: Dictionary = {}
	for c: Vector2i in taken:
		if box.has_point(c):
			big_taken[Vector2i((c - box.position) / k)] = true
	var out := _plan(big_box, big_taken)
	if out.has("layout"):
		out.layout = scale_layout(out.layout, box.position, k)
	return out


## [param layout] (on cells [param k] paint cells big, its corner at [param origin]) on paint
## cells: its rooms, area boxes and box k times bigger, each door on the paint cells either side
## of the middle of its edge (side doors on the bottom row, at the floor).
static func scale_layout(layout: Dictionary, origin: Vector2i, k: int) -> Dictionary:
	var out := layout.duplicate(true)
	var grow := func(r: Rect2i) -> Rect2i: return Rect2i(origin + r.position * k, r.size * k)
	var rooms := {}
	for id in layout.rooms:
		rooms[id] = grow.call(layout.rooms[id])
	out.rooms = rooms
	out.area_boxes = layout.get("area_boxes", []).map(func(r: Rect2i) -> Rect2i: return grow.call(r))
	if layout.has("box"):
		out.box = grow.call(layout.box)
	for d: Dictionary in out.doors:
		var dir: Vector2i = d.cell_b - d.cell_a
		var a_off: Vector2i
		var b_off: Vector2i
		match dir:
			Vector2i(1, 0):
				a_off = Vector2i(k - 1, k - 1)
				b_off = Vector2i(0, k - 1)
			Vector2i(-1, 0):
				a_off = Vector2i(0, k - 1)
				b_off = Vector2i(k - 1, k - 1)
			Vector2i(0, 1):
				a_off = Vector2i(k / 2, k - 1)
				b_off = Vector2i(k / 2, 0)
			_:
				a_off = Vector2i(k / 2, 0)
				b_off = Vector2i(k / 2, k - 1)
		d.cell_a = origin + d.cell_a * k + a_off
		d.cell_b = origin + d.cell_b * k + b_off
	return out


func _plan(box: Rect2i, taken: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	for attempt in maxi(1, tries):
		var made := mission_only(attempt)
		var out := {"ok": false, "mission": made.mission, "report": made.report, "attempts": attempt + 1, "issues": PackedStringArray()}
		if not made.ok:
			out.issues.append_array(made.report.issues)
		else:
			var lay := MDSDungeonLayout.new()
			lay.seed_value = seed_value
			out.layout = lay.layout(made.mission, box, taken)
			if out.layout.ok:
				out.laid_out = MDSDungeonLocks.verify(MDSDungeonLayout.as_mission(made.mission, out.layout))
				# Corridor rooms can put a room further from a save; that is not the layout's to fix.
				for issue: String in out.laid_out.issues:
					if not issue.contains("from a save"):
						out.issues.append(issue)
				out.ok = out.issues.is_empty()
			else:
				out.issues.append("no layout fits: %d rooms without a place, %d passages without a door" % [out.layout.unplaced.size(), out.layout.missing.size() + out.layout.dropped.size()])
		if best.is_empty() or (out.ok and not best.ok):
			best = out
		if out.ok:
			break
	return best


## Makes a dungeon of one area, [param area] (made up when empty), in [param box] (paint cells)
## on [param layer]. Returns the report (see [method _commit]).
func generate(world: MDSWorld, box: Rect2i, layer := 0, area := "") -> Dictionary:
	areas = []
	var name := area.strip_edges()
	if name.is_empty():
		name = _new_names(world, 1)[0]
	return _commit(world, box, layer, [name])


## Makes a world of the [member areas] in [param box] (paint cells) on [param layer]. Returns
## the report (see [method _commit]).
func generate_world(world: MDSWorld, box: Rect2i, layer := 0) -> Dictionary:
	if areas.is_empty():
		return {"ok": false, "issues": ["a world needs areas"], "rooms": [], "areas": []}
	var names: Array = []
	var missing := 0
	for a: Dictionary in areas:
		if str(a.get("name", "")).strip_edges().is_empty():
			missing += 1
	var made := _new_names(world, missing)
	for a: Dictionary in areas:
		var n := str(a.get("name", "")).strip_edges()
		names.append(n if not n.is_empty() else made.pop_front())
	for i in areas.size():
		areas[i].name = names[i]
	return _commit(world, box, layer, names)


## Whether room [param id] is the designer's: its status is no longer blockout, or it is not
## as the generator made it. Rooms the generator didn't make are always the designer's.
static func is_owned(world: MDSWorld, id: String) -> bool:
	var record: Variant = world.get_room_value(id, "generated", null)
	if not record is Dictionary:
		return true
	if str(world.get_room_value(id, "status", "")) != "blockout":
		return true
	return str(record.get("hash", "")) != room_hash(world, id)


## A hash of what a designer edits in room [param id]: its place, shape, type and values on the
## map, and its scene file's bytes when it has one. Its gates and the generator's own record
## and status are left out (the gates change when its neighbours are made again).
static func room_hash(world: MDSWorld, id: String) -> String:
	var room: Dictionary = world.data.rooms.get(id, {}).duplicate(true)
	for key in ["gates", "generated", "status"]:
		room.erase(key)
	var text := JSON.stringify(room, "", true)
	var path := world.get_scene_path(id)
	if not path.is_empty() and FileAccess.file_exists(path):
		text += FileAccess.get_file_as_bytes(path).hex_encode().md5_text()
	return text.md5_text()


## Names for [param n] new areas, none used in [param world].
func _new_names(world: MDSWorld, n: int) -> Array:
	var out: Array = []
	var namer := MDSAreaGenerator.new()
	for i in n:
		namer.seed_value = hash([seed_value, "area", i])
		var name := namer.random_name(world)
		while name in out:
			namer.seed_value += 1
			name = namer.random_name(world)
		out.append(name)
	return out


## Plans, then makes it all in one undo step: the areas named [param names] (index = mission
## area), their rooms and doors, the start room, and the records. Rooms the generator made
## there before are replaced, unless they are the designer's. Returns {ok, areas, rooms (ids, by
## mission room: node id -> room id), entrance, goal, doors (made), skipped (the designer's rooms
## kept), removed (rooms replaced), dropped (loop passages left out), unmatched (gates of kept
## rooms that lead nowhere now), report, laid_out, attempts, issues}. Nothing is made when not ok.
func _commit(world: MDSWorld, box: Rect2i, layer: int, names: Array) -> Dictionary:
	var before := _existing(world, layer, names)
	var replace: Array[String] = before[0]
	var skipped: Array[String] = before[1]
	var taken := MDSAreaTools.occupied(world, layer, replace)
	var p := plan(box, taken)
	var out := {
		"ok": p.ok, "areas": names, "rooms": {}, "entrance": "", "goal": "", "doors": 0,
		"skipped": skipped, "removed": [], "dropped": [], "unmatched": [],
		"report": _brief(p.report), "attempts": p.attempts, "issues": Array(p.issues), "params": params(),
	}
	if p.has("laid_out"):
		out.laid_out = _brief(p.laid_out)
	if not p.ok:
		return out
	var mission: Dictionary = p.mission
	var layout: Dictionary = p.layout

	world.checkpoint()
	for i in names.size():
		if not world.has_area(names[i]):
			world.add_area(names[i], MDSAreaGenerator.free_color(world, hash([seed_value, i])))
	for id in replace:
		world.remove_room(id)
	out.removed = replace

	# Rooms.
	var s := world.get_paint_cell()
	var ids: Dictionary = {}
	for n: Dictionary in layout.nodes:
		var r: Rect2i = layout.rooms[n.id]
		var name: String = names[clampi(int(n.area), 0, names.size() - 1)]
		var id := world.add_room(MDSAreaGenerator.room_base(name), Rect2(Vector2(r.position) * s, Vector2(r.size) * s), layer, name)
		ids[n.id] = id
		world.set_room_value(id, "type", MDSDungeonLocks.ROLE_TYPES.get(n.role, "normal"))
		world.set_room_value(id, "grants", n.grants.filter(func(x: String) -> bool: return not x.begins_with("boss:")))
		world.set_room_value(id, "boss", str(n.boss))
		world.set_room_value(id, "status", "blockout")

	# Doors: a pair of connected gates on the layout's cells, with the passage's lock on the
	# gate it is entered by; a one-way passage's far gate is a landing that leads nowhere.
	for d: Dictionary in layout.doors:
		var a: String = ids[d.a]
		var b: String = ids[d.b]
		var gates := MDSAreaTools.add_door(world, a, b, false, {d.cell_a: true}, {d.cell_b: true})
		if gates.is_empty():
			out.issues.append("no door between %s and %s" % [a, b])
			continue
		out.doors += 1
		if not d.requires.is_empty():
			world.set_gate_value(a, gates[0], "requires", Array(d.requires))
		if d.one_way:
			world.set_gate_value(b, gates[1], "to", null)
			world.set_gate_value(b, gates[1], "to_gate", null)
			world.set_gate_value(a, gates[0], "one_way", true)
			world.set_gate_value(b, gates[1], "one_way", true)

	out.entrance = ids[int(mission.entrance)]
	out.goal = ids[int(mission.goal)]
	if set_start or world.get_start_room().is_empty() or not world.has_room(world.get_start_room()):
		world.set_start_room(out.entrance)

	# Each area's biome, and what it sets on the area (its parallax, music).
	for i in names.size():
		var b := biome_of_area(_biome_of(i))
		for key: String in b.area_values():
			world.set_area_value(names[i], key, b.area_values()[key])

	# Records: what each room is (its mission room, role and sphere), and how each area was made.
	var sphere_of: Dictionary = p.laid_out.get("sphere_of", {})
	var last_sphere := 0
	for node_id in sphere_of:
		last_sphere = maxi(last_sphere, int(sphere_of[node_id]))
	for n: Dictionary in layout.nodes:
		world.set_room_value(ids[n.id], "generated", {"seed": seed_value, "version": VERSION, "node": n.id, "role": n.role, "sphere": int(sphere_of.get(n.id, 0)), "last_sphere": last_sphere})
	if interiors:
		var made := make_interiors(world, ids.values())
		out.issues.append_array(made.failed)
		out.warnings = made.warnings
		out.scenes = made.scenes
		out.tries = made.tries
		out.fallback = made.fallback
		if populate:
			var filled := populate_rooms(world, made.scenes.keys())
			out.issues.append_array(filled.issues)
			out.placed = filled.placed
	for node_id: int in ids:
		var id: String = ids[node_id]
		var record: Dictionary = world.get_room_value(id, "generated", {})
		record.hash = room_hash(world, id)
		world.set_room_value(id, "generated", record)
	var record := {"version": VERSION, "seed": seed_value, "params": params(), "areas": names, "mission": mission, "layer": layer, "box": [box.position.x, box.position.y, box.size.x, box.size.y]}
	for i in names.size():
		var own := record.duplicate(true)
		own.area_index = i
		world.set_area_value(names[i], "dungeon", own)

	for id in skipped:
		for gate_name: String in world.get_gates(id):
			if str(world.get_gate(id, gate_name).get("to", "")).is_empty() and not world.get_gate(id, gate_name).get("one_way", false):
				out.unmatched.append("%s.%s" % [id, gate_name])
	out.dropped = layout.dropped
	var by_node := {}
	for node_id: int in ids:
		by_node[str(node_id)] = ids[node_id]
	out.rooms = by_node
	out.ok = out.issues.is_empty()
	return out


## What the generator made before in areas [param names] on [param layer]: [the rooms it
## would replace, the designer's rooms it keeps].
func _existing(world: MDSWorld, layer: int, names: Array) -> Array:
	var replace: Array[String] = []
	var skipped: Array[String] = []
	for name: String in names:
		for id in world.get_area_rooms(name):
			if world.get_room_layer(id) != layer or not world.get_room_value(id, "generated", null) is Dictionary:
				continue
			if is_owned(world, id) and not id in force:
				skipped.append(id)
			else:
				replace.append(id)
	return [replace, skipped]


## What [method generate] (when [member areas] is empty, with [param area]) or
## [method generate_world] would make in [param world], making nothing: {ok, dry_run, rooms
## (how many, corridors included), corridors, doors, dropped, replace, skipped, report,
## laid_out, attempts, issues}.
func dry_run(world: MDSWorld, box: Rect2i, layer := 0, area := "") -> Dictionary:
	var names: Array = []
	if areas.is_empty():
		if not area.strip_edges().is_empty():
			names.append(area.strip_edges())
	else:
		for a: Dictionary in areas:
			var n := str(a.get("name", "")).strip_edges()
			if not n.is_empty():
				names.append(n)
	var before := _existing(world, layer, names)
	var p := plan(box, MDSAreaTools.occupied(world, layer, before[0]))
	var out := {
		"ok": p.ok, "dry_run": true, "rooms": 0, "corridors": 0, "doors": 0, "dropped": [],
		"replace": before[0], "skipped": before[1], "report": _brief(p.report), "attempts": p.attempts, "issues": Array(p.issues),
	}
	if p.has("layout"):
		out.rooms = p.layout.nodes.size()
		out.corridors = p.layout.nodes.size() - p.mission.nodes.size()
		out.doors = p.layout.doors.size()
		out.dropped = p.layout.dropped
	if p.has("laid_out"):
		out.laid_out = _brief(p.laid_out)
	return out


## The biome of mission area [param index].
func _biome_of(index: int) -> String:
	if areas.is_empty() or index >= areas.size():
		return biome
	return str(areas[index].get("biome", biome))


## Where the rooms' scenes go in [param world] (see [member scene_folder]); "" when nowhere.
func scenes_in(world: MDSWorld) -> String:
	if not scene_folder.is_empty():
		return scene_folder
	var s := str(world.get_setting("scene_folder", ""))
	if not s.is_empty():
		return s
	return world.path.get_base_dir().path_join("rooms") if not world.path.is_empty() else ""


## Makes the scene of each of the generated rooms [param ids] (see [member interiors]): a cave
## in its biome's style for its role, hazards by its sphere, and its darkness. [param
## before_write] (path -> bool; default [member write_check]), when given, is asked before each
## scene and tileset is written; false skips the room. Each room is room-checked and made again with another seed until it passes (see
## [member interior_tries]). Returns {scenes (room -> path), failed (strings), warnings,
## unchecked (rooms still failing the room check: id -> its first issue), tries (made in all),
## fallback (rooms made in a fallback style: id -> the style)}.
func make_interiors(world: MDSWorld, ids: Array, before_write := Callable()) -> Dictionary:
	var out := {"scenes": {}, "failed": [], "warnings": PackedStringArray(), "unchecked": {}, "tries": 0, "fallback": {}}
	var host: SubViewport = null
	var tree := Engine.get_main_loop() as SceneTree
	if tree and interior_tries > 1:
		host = SubViewport.new()
		host.disable_3d = true
		host.size = Vector2i(4, 4)
		host.render_target_update_mode = SubViewport.UPDATE_DISABLED
		tree.root.add_child(host)
	if not before_write.is_valid():
		before_write = write_check
	var folder := scenes_in(world)
	if folder.is_empty():
		out.failed.append("no folder for the rooms' scenes: set scene_folder")
		return out
	var biomes: Dictionary = {}
	var tiles: Dictionary = {}
	var sorted := ids.duplicate()
	sorted.sort()
	for id: String in sorted:
		var record: Dictionary = world.get_room_value(id, "generated", {})
		var area := world.get_room_area(id)
		var b: MDSDungeonBiome = biomes.get(area)
		if not b:
			b = biome_of_area(str((world.get_areas().get(area, {}) as Dictionary).get("biome", biome)), out.warnings)
			biomes[area] = b
		if not tiles.has(b.id):
			var tiles_path := b.tileset_path(folder)
			if not ResourceLoader.exists(tiles_path) and before_write.is_valid() and not (before_write.call(tiles_path) and before_write.call(tiles_path.get_basename() + ".png")):
				out.failed.append("%s: can't write its tileset %s" % [id, tiles_path])
				continue
			tiles[b.id] = b.tileset(folder)
		var t := float(record.get("sphere", 0)) / maxf(1.0, float(record.get("last_sphere", 1)))
		var size := world.get_room_bounds(id).size
		var fills := b.fills(str(record.get("role", "normal")), size, t, tiles[b.id], out.warnings)
		var path := folder.path_join(id.to_snake_case() + ".tscn")
		if before_write.is_valid() and not before_write.call(path):
			out.failed.append("%s: can't write %s" % [id, path])
			continue
		var one: Array[String] = [id]
		var made := false
		var tries := maxi(1, interior_tries)
		for attempt in tries:
			out.tries += 1
			var room_fills := fills
			if host and attempt >= tries / 2 and tries > 2:
				var fallback: Dictionary = FALLBACK_STYLES[(attempt - tries / 2) % FALLBACK_STYLES.size()]
				room_fills = fills.duplicate()
				var cave: Dictionary = fills.get("cave", {})
				room_fills.cave = fallback.duplicate()
				for key in ["hazards", "hazard_kinds"]:
					if cave.has(key):
						room_fills.cave[key] = cave[key]
				if room_fills.cave.is_empty():
					room_fills.erase("cave")
				out.fallback[id] = fallback
			var r := MDSWorldSceneTools.generate_area_caves(world, one, func(_id: String) -> String: return path, room_fills, tiles[b.id], false, hash([seed_value, "interior", attempt]))
			if r.failed.has(id):
				out.failed.append("%s: %s" % [id, r.failed[id]])
				break
			made = true
			out.unchecked.erase(id)
			if not host:
				break
			var issues := check_room(world, id, host)
			if issues.is_empty():
				break
			out.unchecked[id] = str(issues[0].get("message", ""))
		if not made:
			continue
		out.scenes[id] = world.get_scene_path(id)
		var dark := b.darkness(t)
		world.set_room_value(id, "darkness", dark if dark > 0.0 else null)
	if host:
		host.free()
	for id: String in out.unchecked:
		out.failed.append("%s: %s" % [id, out.unchecked[id]])
	return out


## Reroll contents: the objects of area [param area]'s generated rooms put in again with
## [param new_seed], its layout and caves kept. Rooms a designer took over ([method is_owned])
## are left as they are. Returns {rooms, skipped, placed, issues}.
func reroll_contents(world: MDSWorld, area: String, new_seed: int) -> Dictionary:
	var ids: Array = []
	var skipped: Array = []
	for id in world.get_room_ids():
		if world.get_room_area(id) != area or not world.get_room_value(id, "generated", null) is Dictionary:
			continue
		if is_owned(world, id):
			skipped.append(id)
		else:
			ids.append(id)
	world.checkpoint()
	var r := populate_rooms(world, ids, new_seed)
	for id: String in ids:
		var record: Dictionary = world.get_room_value(id, "generated", {})
		record.contents_seed = new_seed
		record.hash = room_hash(world, id)
		world.set_room_value(id, "generated", record)
	return {"rooms": ids, "skipped": skipped, "placed": r.placed, "issues": r.issues}


## Biome [param biome_id] with this dungeon's [member art] over it. What [member art] names that
## doesn't exist goes in [param warnings].
func biome_of_area(biome_id: String, warnings: PackedStringArray = PackedStringArray()) -> MDSDungeonBiome:
	var b := MDSDungeonBiome.find(biome_id)
	for w in b.override(art):
		if not w in warnings:
			warnings.append(w)
	return b


## Puts the objects of generated rooms [param ids] in their scenes ([MDSDungeonPopulate]),
## replacing what an earlier populate put there. Returns {placed: {kind: count}, issues}.
func populate_rooms(world: MDSWorld, ids: Array, rng_seed := -1) -> Dictionary:
	var out := {"placed": {}, "issues": []}
	var tree := Engine.get_main_loop() as SceneTree
	if not tree:
		out.issues.append("no scene tree to check the rooms' floors in")
		return out
	var host := SubViewport.new()
	host.disable_3d = true
	host.size = Vector2i(4, 4)
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	tree.root.add_child(host)
	var pop := MDSDungeonPopulate.new()
	pop.seed_value = seed_value if rng_seed < 0 else rng_seed
	var sorted := ids.duplicate()
	sorted.sort()
	for id: String in sorted:
		var path := world.get_scene_path(id)
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		if write_check.is_valid() and not write_check.call(path):
			out.issues.append("%s: can't write %s" % [id, path])
			continue
		MDSWorldSceneTools.load_fresh(path)
		var painter := MDSRoomPainter.open(path)
		if not painter:
			out.issues.append("%s: can't open %s" % [id, path])
			continue
		var r := pop.populate(world, id, painter, host)
		for kind: String in r.placed:
			out.placed[kind] = int(out.placed.get(kind, 0)) + int(r.placed[kind])
		out.issues.append_array(r.issues)
		if painter.save() != OK:
			out.issues.append("%s: can't save %s" % [id, path])
		painter.free_instance()
	host.free()
	return out


## [MDSRoomCheck]'s issues with room [param id]'s scene as saved ([param host]: a node in the
## tree, ideally a [SubViewport]).
static func check_room(world: MDSWorld, id: String, host: Node) -> Array:
	var path := world.get_scene_path(id)
	if path.is_empty() or not ResourceLoader.exists(path):
		return [{"kind": "scene", "message": "%s has no scene" % id}]
	MDSWorldSceneTools.load_fresh(path)
	return MDSGeometryChecker.check_now({
		"path": path, "name": id, "rects": world.get_local_rects(id),
		"passages": MDSRoomCheck.passages_from_world(world, id), "player": world.get_setting("player", {}),
	}, host)


## The checks' summary for a report (no per-room tables).
static func _brief(report: Dictionary) -> Dictionary:
	var out := {}
	for key in ["ok", "issues", "score", "spheres", "payoff", "revisits", "critical_path", "save_max", "rooms"]:
		if report.has(key):
			out[key] = report[key]
	return out
