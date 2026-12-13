extends "res://tests/test_case.gd"
## Generate dungeon's Screens style (MDSStyleProfile.screens, MDSScreenRooms): every room is a
## rectangle of whole screens on the world's screen grid, one wide or tall, its doors where the
## screen grid puts them (side doors three quarters of the way down a screen on its edge, floor
## and ceiling doors halfway along), so neighbouring rooms line up at their openings. A room is
## walled all round and filled edge to edge, an upper floor of a tall room has planks across its
## gap, and the rooms built from it can be crossed between their doors.

const DIR := TMP + "/screen_rooms"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var p := MDSStyleProfile.preset("screens")
	check(p != null and p.style_name == "screens" and p.screen_rooms and p.cave_fills("path").cave.style == "screens" and p.cave_fills("hub").cave.style == "screens", "the screens preset paints its rooms in the Screens cave style")
	var boss: Dictionary = p.cave_fills("boss").cave
	check(boss.style == "arena" and not boss.has("passages") and boss.get("rock_color", "") == p.cave_fills("path").cave.rock_color, "its boss arena stays open, drawn in the passages' colors")
	_rock()
	_passage()
	_abilities()
	_area()

## The rock of a room two screens tall, one wide, with a door on each side.
func _rock() -> void:
	var lo := Vector2i(0, 0)
	var hi := Vector2i(35, 39)
	var inside: Dictionary = {}
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			inside[Vector2i(x, y)] = true
	var screens := {"rows": [[0, 19, 15], [20, 39, 35]], "cols": [[0, 35]]}
	var gates := [{"cell": Vector2i(0, 13), "side": "left"}, {"cell": Vector2i(35, 33), "side": "right"}]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var planks: Dictionary = {}
	var solid := MDSScreenRooms.rock(inside, lo, hi, screens, gates, rng, 3, 2, planks)
	var walled := true
	for y in range(lo.y, hi.y + 1):
		for k in MDSScreenRooms.WALL:
			walled = walled and solid.has(Vector2i(lo.x + k, y)) and solid.has(Vector2i(hi.x - k, y))
	for x in range(lo.x, hi.x + 1):
		for k in MDSScreenRooms.WALL:
			walled = walled and solid.has(Vector2i(x, lo.y + k))
	check(walled, "walls and a ceiling round the room")
	var floor_full := true
	for x in range(lo.x, hi.x + 1):
		floor_full = floor_full and solid.has(Vector2i(x, 35)) and solid.has(Vector2i(x, hi.y))
	check(floor_full, "the floor runs edge to edge at the bottom screen's floor height")
	check(solid.has(Vector2i(MDSScreenRooms.WALL, 15)) and solid.has(Vector2i(MDSScreenRooms.WALL + 5, 15)), "a shelf under the left door on the upper floor")
	var bridge := planks.keys().filter(func(c: Vector2i) -> bool: return c.y == 15 and not solid.has(c))
	check(bridge.size() >= 3, "planks across the gap in the upper floor (%d)" % bridge.size())
	var open := 0
	for c in inside:
		if not solid.has(c):
			open += 1
	check(open > inside.size() / 3, "the room is open inside (%d of %d cells)" % [open, inside.size()])
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 7
	check(MDSScreenRooms.rock(inside, lo, hi, screens, gates, rng2, 3, 2) == solid, "the same seed gives the same rock")

## A one-screen room with a door on each side, cut as passages: once with its top door locked
## behind wall jump, once open.
func _passage() -> void:
	var tiles := MDSTilesetFactory.get_or_create(DIR + "/tiles.tres")
	for locked in [true, false]:
		var world := MDSWorld.new()
		world.data.areas["Old Ruins"] = {"color": "#8899aa"}
		world.add_room("Cross", Rect2(0, 0, 1152, 648), 0, "Old Ruins")
		world.add_gate("Cross", Vector2(0, 486), "left", "left1", false)
		world.add_gate("Cross", Vector2(1152, 486), "right", "right1", false)
		world.add_gate("Cross", Vector2(576, 0), "top", "top1", false)
		world.add_gate("Cross", Vector2(576, 648), "bot", "bot1", false)
		if locked:
			world.set_gate_value("Cross", "top1", "requires", ["wall_jump"])
		var root := Node2D.new()
		root.name = "Cross"
		var path := DIR + "/cross_%s.tscn" % ("locked" if locked else "open")
		save_scene(root, path)
		root.free()
		world.set_room_scene("Cross", path)
		var p := MDSRoomPainter.open(path, tiles)
		p.generate_cave(world, "Cross", 3, 0, 0, {}, {"cave": {"style": "screens", "passages": true}, "player": MDSGeneratedScenes.player_for(world)})
		var what := "locked top door" if locked else "open top door"
		check(p.paths_joined, "passage, %s: its doors joined" % what)
		var solid: Dictionary = {}
		for c in p.layers.Terrain.get_used_cells():
			solid[c] = true
		# The floor: the lowest open row at the left door, plus one.
		var f := 19
		while f > 0 and solid.has(Vector2i(4, f - 1)):
			f -= 1
		var shaft_open := true
		var shaft_planks := 0
		for x in range(16, 21):
			for y in range(2, f):
				shaft_open = shaft_open and not solid.has(Vector2i(x, y))
				if p.plank_cells.has(Vector2i(x, y)):
					shaft_planks += 1
		check(shaft_open, "passage, %s: the shaft up is open from the floor to the top door" % what)
		if locked:
			check(shaft_planks == 0, "passage, %s: nothing in the shaft up, climbed up its walls" % what)
		else:
			# Steps lead up to the door: rock beside the shaft where a stair fits, planks where
			# two side doors leave it no room (as in this one-screen room).
			var steps := 0
			for y in range(3, f - 3):
				for x in range(4, 33):
					var c := Vector2i(x, y)
					if solid.has(c) and not solid.has(c + Vector2i.UP) and not solid.has(c + Vector2i.DOWN):
						steps += 1
			check(steps >= 6 or shaft_planks >= 6, "passage, %s: steps up to the door (%d planks, %d step cells)" % [what, shaft_planks, steps])
		# The room's last row (its bottom wall's lowest).
		var bottom := f
		while solid.has(Vector2i(4, bottom + 1)):
			bottom += 1
		var across := true
		for x in range(16, 21):
			across = across and p.plank_cells.has(Vector2i(x, bottom - 1))
		for x in range(17, 20):
			across = across and not solid.has(Vector2i(x, f))
		across = across and solid.has(Vector2i(16, f)) and solid.has(Vector2i(20, f))
		check(across, "passage, %s: the shaft down opens in the floor between two lips, a plank across it just above the doorway" % what)
		# The room open across its width a little over the floor; a shaft climbed up its walls
		# stays narrow, rock each side of it down to a jump over the floor.
		var open_row := 0
		for x in range(3, 33):
			if not solid.has(Vector2i(x, f - 3)):
				open_row += 1
		check(open_row >= 24, "passage, %s: the room open across its width (%d of 30 tiles)" % [what, open_row])
		var pillar := 0
		for y in range(3, f - 5):
			for x in [14, 15, 21, 22]:
				if solid.has(Vector2i(x, y)):
					pillar += 1
		if locked:
			check(pillar == 4 * (f - 8), "passage, %s: rock each side of the narrow shaft (%d cells)" % [what, pillar])
		else:
			check(pillar < 2 * (f - 8), "passage, %s: no rock walls round the shaft (%d cells)" % [what, pillar])
		check(p.layers.Foreground.get_used_cells().size() > 100 and p.layers.Decor.get_used_cells().is_empty(), "passage, %s: rock colored deep in, no plants" % what)
		var inside := p.room_cells(world, "Cross")
		var climb := p.climb_params(world)
		var ends := [p.gate_end(world, "Cross", "left1", inside), p.gate_end(world, "Cross", "top1", inside)]
		var walking := p.gates_joined(inside, solid, ends, int(climb.reach), false)
		var climbing := p.gates_joined(inside, solid, ends, int(climb.reach), true)
		if locked:
			check(not walking and climbing, "passage, %s: the top door reached climbing the walls, not without" % what)
		else:
			check(walking, "passage, %s: the top door reached by jumping" % what)
		p.save()
		p.free_instance()
		var placed := MDSGeneratedScenes.place_objects(world, "Cross", tiles, self)
		var barrier: bool = placed.get("placed", []).any(func(o: Dictionary) -> bool: return o.kind == "barrier")
		check(barrier == locked, "passage, %s: a barrier at the top door only when locked" % what)
		var blocking: Array = placed.get("issues", []).filter(func(i: Dictionary) -> bool: return str(i.kind) in MDSGeneratedScenes.BLOCKING)
		check(blocking.is_empty(), "passage, %s: the room check finds no way blocked (%s)" % [what, blocking.map(func(i: Dictionary) -> String: return i.message)])


## A passage room shaped by what its doors need: a pit of spikes too wide to jump before a dash
## door, a wall too high for one jump before a double jump door, rings to hook up to a grapple
## door, steps of rock too far apart for one jump up to a double jump door.
func _abilities() -> void:
	var lo := Vector2i.ZERO
	var hi := Vector2i(71, 19)
	var inside: Dictionary = {}
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			inside[Vector2i(x, y)] = true
	var screens := {"rows": [[0, 19, 17]], "cols": [[0, 35], [36, 71]]}
	var made := func(gates: Array) -> Dictionary:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		var planks: Dictionary = {}
		var hooks: Array = []
		var spikes: Array = []
		var walls: Array = []
		var solid := MDSScreenRooms.passage(inside, lo, hi, screens, gates, rng, 3, 2, 3, planks, hooks, spikes, walls)
		return {"solid": solid, "planks": planks, "hooks": hooks, "spikes": spikes, "walls": walls}
	var f := 17
	# Dash at the left door.
	var dash: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left", "requires": ["dash"]}, {"cell": Vector2i(71, 15), "side": "right"}])
	var pit: Array = dash.spikes
	var xs: Array = pit.map(func(c: Vector2i) -> int: return c.x)
	var wide: bool = not pit.is_empty() and xs.max() - xs.min() + 1 >= 5
	var open_pit := pit.all(func(c: Vector2i) -> bool: return c.y == f and not dash.solid.has(c) and dash.solid.has(c + Vector2i.DOWN))
	check(wide and open_pit and xs.min() >= MDSScreenRooms.DOOR_REACH, "passage, dash door: a pit of spikes past the doorway, too wide to jump (%s)" % [xs])
	var plain: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left"}, {"cell": Vector2i(71, 15), "side": "right"}])
	check(plain.spikes.is_empty() and plain.hooks.is_empty(), "passage, open doors: no pit, no rings")
	# Double jump at the right door: a wall up from the floor, higher than one jump.
	var dj: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left"}, {"cell": Vector2i(71, 15), "side": "right", "requires": ["double_jump"]}])
	var wall := 0
	for x in range(hi.x - 12, hi.x - MDSScreenRooms.DOOR_REACH + 1):
		var h := 0
		while dj.solid.has(Vector2i(x, f - 1 - h)) and h < 10:
			h += 1
		wall = maxi(wall, h)
	check(wall >= 4, "passage, double jump door: a wall before it higher than one jump (%d rows)" % wall)
	# Grapple at the right door: a ring over its wall.
	var gr: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left"}, {"cell": Vector2i(71, 15), "side": "right", "requires": ["grapple"]}])
	check(gr.hooks.size() == 1 and not gr.solid.has(gr.hooks[0]) and gr.hooks[0].x > hi.x - 14, "passage, grapple door: a ring to hook over the wall before it (%s)" % [gr.hooks])
	# A top door: grapple rings up a bare shaft; double jump planks too far apart for one jump.
	var up_g: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left"}, {"cell": Vector2i(20, 0), "side": "top", "requires": ["grapple"]}])
	var in_shaft: Array = up_g.planks.keys().filter(func(c: Vector2i) -> bool: return absi(c.x - 20) <= 2 and c.y < f - 4)
	check(up_g.hooks.size() >= 1 and in_shaft.is_empty(), "passage, grapple top door: rings up a bare shaft (%d)" % up_g.hooks.size())
	# The rows of the steps of rock up to the door (floating, one tile thick).
	var rows_of := func(d: Dictionary) -> Array:
		var ys: Dictionary = {}
		for c: Vector2i in d.solid:
			if c.y >= 3 and c.y < f - 3 and c.x > 3 and c.x < hi.x - 3 and not d.solid.has(c + Vector2i.UP) and not d.solid.has(c + Vector2i.DOWN):
				ys[c.y] = true
		var out: Array = ys.keys()
		out.sort()
		return out
	var dj_up: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left"}, {"cell": Vector2i(20, 0), "side": "top", "requires": ["double_jump"]}])
	var up_dj: Array = rows_of.call(dj_up)
	var open_up: Dictionary = made.call([{"cell": Vector2i(0, 15), "side": "left"}, {"cell": Vector2i(20, 0), "side": "top"}])
	var up_open: Array = rows_of.call(open_up)
	var gap := func(ys: Array) -> int:
		var g := 0
		for i in ys.size() - 1:
			g = maxi(g, int(ys[i + 1]) - int(ys[i]))
		return g
	check(not up_dj.is_empty() and gap.call(up_dj) > 2 and dj_up.walls.is_empty(), "passage, double jump top door: rock steps up to it too far apart for one jump (%s)" % [up_dj])
	# An open top door with room for steps: no slanting steps, a straight shaft between two walls,
	# open from the floor to the door, with nothing in it and walls each side down to a jump over
	# the floor.
	var sw: Array = open_up.walls
	var straight: bool = sw.size() == 1 and int(sw[0].x) == 20 and up_open.is_empty()
	if straight:
		for y in range(int(sw[0].top), int(sw[0].bottom) + 1):
			for x in range(18, 23):
				straight = straight and not open_up.solid.has(Vector2i(x, y)) and not open_up.planks.has(Vector2i(x, y))
		for y in range(3, f - 5):
			straight = straight and open_up.solid.has(Vector2i(17, y)) and open_up.solid.has(Vector2i(23, y))
	check(straight, "passage, open top door: a straight bare shaft between two walls, no steps (%s, steps %s)" % [sw, up_open])

func _area() -> void:
	var world := MDSWorld.new()
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.screens()
	gen.seed_value = 5
	var report := gen.generate(world, "Old Ruins")
	var ids: Array[String] = []
	ids.assign(report.rooms)
	check(report.ok and ids.size() >= 10, "a Screens area (%d rooms)" % ids.size())
	var per := MDSDungeonGenerator.screen_cells(world)
	var screen := world.get_default_room_size()
	var rects := true
	var sizes: Dictionary = {}
	for id in ids:
		var cells := world.get_room_cells(id)
		var a := Vector2i(1 << 30, 1 << 30)
		var b := -a
		for c: Vector2i in cells:
			a = a.min(c)
			b = b.max(c)
		var size := b - a + Vector2i.ONE
		var whole := cells.size() == size.x * size.y and size.x % per.x == 0 and size.y % per.y == 0 and posmod(a.x, per.x) == 0 and posmod(a.y, per.y) == 0
		if not whole:
			rects = false
			print("  not whole screens: %s %s at %s" % [id, size, a])
		sizes[size / per] = true
	check(rects, "every room is a rectangle of whole screens")
	check(sizes.keys().any(func(s: Vector2i) -> bool: return s.x > 1 and s.y == 1) and sizes.keys().any(func(s: Vector2i) -> bool: return s.y > 1), "wide rooms and tall rooms among them (%s)" % [sizes.keys()])
	var aligned := true
	var doors := 0
	for id in ids:
		for g: String in world.get_gates(id):
			var pos := world.get_gate_world_pos(id, g) / screen
			var side := world.get_gate_side(id, g)
			doors += 1
			var ok := false
			if side == "left" or side == "right":
				ok = is_equal_approx(pos.x, roundf(pos.x)) and is_equal_approx(fposmod(pos.y, 1.0), 0.75)
			else:
				ok = is_equal_approx(pos.y, roundf(pos.y)) and is_equal_approx(fposmod(pos.x, 1.0), 0.5)
			if not ok:
				aligned = false
				print("  door off the screen grid: %s %s %s" % [id, g, pos])
	check(doors > 0 and aligned, "every door (%d) stands where the screen grid puts it" % doors)
	# A few rooms built: painted, walled, and crossed between their doors.
	var some: Array[String] = []
	for id in ids:
		if world.get_gates(id).size() >= 2 and some.size() < 3:
			some.append(id)
	var path_for := func(id: String) -> String: return DIR + "/" + id.to_snake_case() + ".tscn"
	var built := MDSGeneratedScenes.build(world, some, path_for, {"paths": true}, null, 5, self)
	check(built.failed.is_empty() and built.generated.size() == some.size(), "the rooms are painted (%s)" % [built.failed])
	var routes: Array = []
	for id in built.issues:
		for i: Dictionary in built.issues[id]:
			if i.kind == "route":
				routes.append(i.message)
	check(routes.is_empty(), "each room's doors are joined (%s)" % [routes])
