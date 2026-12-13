extends "res://tests/test_case.gd"
## Caves the player gets through: gentler steps on their floors, ledges up out of a pit the
## player would otherwise drop into and never leave (MDSRoomPainter.smooth_floors and climb_out),
## and thin floating rock turned into planks jumped through from below, the ones no one reaches
## taken out (thin_rock_to_planks, drop_unreached_planks).

func _run() -> void:
	_smooth_steps()
	_ladder_out_of_pit()
	_thin_rock()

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

## A slab two tiles thick floating over the floor, a ledge off the right wall, a thick block, a
## lone tile and a long bridge: the slab and the ledge become planks, the rest stays rock.
func _thin_rock() -> void:
	var inside := {}
	_box(inside, 0, 0, 30, 19)
	var solid := {}
	_box(solid, 0, 18, 30, 19) # floor
	_box(solid, 30, 0, 30, 19) # right wall
	_box(solid, 5, 14, 10, 15) # a slab, two thick, two rows over the floor
	_box(solid, 24, 9, 29, 9) # a ledge off the wall
	_box(solid, 2, 4, 13, 4) # a bridge twelve tiles long
	_box(solid, 14, 11, 17, 14) # a block four thick
	solid[Vector2i(20, 14)] = true # a lone tile
	var rock := solid.size()
	var planks := {}
	var taken := MDSRoomPainter.thin_rock_to_planks(inside, solid, {}, planks, 3)
	check(taken.size() == 12 + 6 and solid.size() == rock - 18, "the slab and the ledge are taken out of the rock (%d tiles)" % taken.size())
	check(planks.size() == 12 and planks.has(Vector2i(5, 14)) and planks.has(Vector2i(29, 9)) and not planks.has(Vector2i(5, 15)), "planks along their tops instead (%d)" % planks.size())
	check(solid.has(Vector2i(14, 11)) and solid.has(Vector2i(20, 14)) and solid.has(Vector2i(0, 18)) and solid.has(Vector2i(30, 5)) and solid.has(Vector2i(7, 4)), "the thick block, the lone tile, the bridge, the floor and the wall stay rock")
	var open := MDSRoomPainter._open_cells(inside, solid)
	var land := MDSRoomPainter.land_map(open, planks)
	var from_floor := MDSRoomPainter.climb_reach(open, Vector2i(7, 17), 4, 3, land)
	check(from_floor.has(Vector2i(7, 13)), "a player under the slab jumps up through it and stands on it")
	# Kept cells stay rock; a slab with too little room above it isn't a platform to stand on.
	var kept := {}
	_box(kept, 0, 18, 30, 19)
	_box(kept, 5, 14, 10, 15)
	var keep := {Vector2i(7, 14): true}
	check(MDSRoomPainter.thin_rock_to_planks(inside, kept, keep, {}, 3).is_empty(), "a slab with a kept tile in it stays rock, all of it")
	var low := {}
	_box(low, 0, 18, 30, 19)
	_box(low, 0, 0, 30, 9) # a ceiling
	_box(low, 5, 11, 10, 11) # one row under it, no room to stand
	check(MDSRoomPainter.thin_rock_to_planks(inside, low, {}, {}, 3).is_empty(), "a slab without room to stand on it stays rock")
	# The ground's crust over a sealed hollow stays rock when the doors are given: as a plank it
	# would be dropped through into a place the player can't get back out of.
	var sealed := {}
	_box(sealed, 0, 11, 30, 19) # the ground, its top row 11
	for x in range(8, 13):
		for y in range(12, 18):
			sealed.erase(Vector2i(x, y)) # a hollow under one row of crust
	var to_ends := [{"cell": Vector2i(1, 10), "side": "left", "mouth": Vector2i(0, 10)}]
	check(MDSRoomPainter.thin_rock_to_planks(inside, sealed.duplicate(), {}, {}, 3).size() == 5, "(without the doors, the crust is thin rock like any other)")
	check(MDSRoomPainter.thin_rock_to_planks(inside, sealed, {}, {}, 3, 2, to_ends, 4).is_empty(), "with them, a thin roof over a hollow no one gets into stays rock")
	# A plank up where no jump gets to goes: a platform that leads nowhere.
	var far := {Vector2i(12, 2): true, Vector2i(13, 2): true, Vector2i(7, 14): true}
	var ends := [{"cell": Vector2i(1, 17), "side": "left", "mouth": Vector2i(0, 17)}]
	var gone := MDSRoomPainter.drop_unreached_planks(inside, solid, ends, far, 4)
	check(gone.size() == 2 and far.has(Vector2i(7, 14)) and not far.has(Vector2i(12, 2)), "a plank no one reaches is taken out, one they reach stays (%s)" % [gone])
