extends "res://tests/test_case.gd"
## Caves the player gets through: gentler steps on their floors, and ledges up out of a pit the
## player would otherwise drop into and never leave (MDSRoomPainter.smooth_floors and climb_out).

func _run() -> void:
	_smooth_steps()
	_ladder_out_of_pit()

## A box of cells x0..x1, y0..y1.
func _box(into: Dictionary, x0: int, y0: int, x1: int, y1: int) -> void:
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			into[Vector2i(x, y)] = true

## A step three tiles high, one more than the player climbs: a tile at its foot halves it.
func _smooth_steps() -> void:
	var inside := {}
	_box(inside, 0, 0, 20, 11)
	var solid := {}
	_box(solid, 0, 10, 20, 11) # floor
	_box(solid, 10, 7, 20, 9) # a step up of three tiles
	var added := MDSRoomPainter.smooth_floors(inside, solid, {}, 2, 3)
	check(added.has(Vector2i(9, 9)) and solid.has(Vector2i(9, 9)), "a tile at the foot of a step too high to climb (%s)" % [added])
	var again := MDSRoomPainter.smooth_floors(inside, solid, {}, 2, 3)
	check(again.is_empty(), "nothing more once every step is low enough")
	var low := {}
	_box(low, 0, 10, 20, 11)
	_box(low, 10, 9, 20, 9) # one tile: stepped up as it is
	check(MDSRoomPainter.smooth_floors(inside, low, {}, 2, 3).is_empty(), "a step the player climbs is left alone")

## A pit eight tiles deep and eleven wide between the two doors: ledges lead up out of it.
func _ladder_out_of_pit() -> void:
	var inside := {}
	_box(inside, 0, 0, 30, 19)
	var solid := {}
	_box(solid, 0, 10, 9, 19)
	_box(solid, 21, 10, 30, 19)
	_box(solid, 10, 18, 20, 19)
	var ends := [{"cell": Vector2i(1, 9), "side": "left", "mouth": Vector2i(0, 9)}, {"cell": Vector2i(29, 9), "side": "right", "mouth": Vector2i(30, 9)}]
	var open := MDSRoomPainter._open_cells(inside, solid)
	var before := MDSRoomPainter.stuck_floors(open, MDSRoomPainter.land_map(open), ends, 2)
	check(before.bad.any(func(c: Vector2i) -> bool: return c.y == 17), "the pit's floor is a dead end at first (%d stuck floors)" % before.bad.size())
	var added := MDSRoomPainter.climb_out(inside, solid, ends, {}, 2, 2, 3)
	open = MDSRoomPainter._open_cells(inside, solid)
	var after := MDSRoomPainter.stuck_floors(open, MDSRoomPainter.land_map(open), ends, 2)
	check(not added.is_empty() and after.bad.is_empty(), "ledges lead out of it (%d ledge tiles, %s still stuck)" % [added.size(), after.bad])
	# Each ledge has room above it for the player to stand.
	var headroom := true
	for c in added:
		if solid.has(c + Vector2i.UP) and not added.has(c + Vector2i.UP):
			headroom = false
	check(headroom, "every ledge has room to stand on it")
	# The same pit with the real player's hint: the ladder starts from the floor it got stuck on.
	solid = {}
	_box(solid, 0, 10, 9, 19)
	_box(solid, 21, 10, 30, 19)
	_box(solid, 10, 18, 20, 19)
	added = MDSRoomPainter.climb_out(inside, solid, ends, {}, 2, 2, 3, false, [Vector2i(15, 17)], [Vector2i(3, 9)])
	open = MDSRoomPainter._open_cells(inside, solid)
	check(MDSRoomPainter.stuck_floors(open, MDSRoomPainter.land_map(open), ends, 2).bad.is_empty(), "and from where a check with the player's own moves found it stuck")
	# As one-way planks (as rooms are painted): no rock added, the player jumps up through them.
	solid = {}
	_box(solid, 0, 10, 9, 19)
	_box(solid, 21, 10, 30, 19)
	_box(solid, 10, 18, 20, 19)
	var rock := solid.size()
	var planks := {}
	added = MDSRoomPainter.climb_out(inside, solid, ends, {}, 2, 2, 3, false, [], [], planks, planks)
	open = MDSRoomPainter._open_cells(inside, solid)
	check(solid.size() == rock and planks.size() == added.size() and not added.is_empty(), "or of one-way planks, with no rock added (%d plank tiles)" % planks.size())
	check(MDSRoomPainter.stuck_floors(open, MDSRoomPainter.land_map(open, planks), ends, 2).bad.is_empty(), "which lead out of the pit too")
