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
	_rock()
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
