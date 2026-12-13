@tool
class_name MDSScreenRooms
extends RefCounted
## Rooms built a screen at a time, like the rooms of a hand-made platformer, for Generate cave's
## "screens" style (see [constant MDSCaveShapes.STYLES]): the room is walled all round and filled
## edge to edge, with no rock left over where a cave doesn't reach. Its floor runs along the bottom
## screens at the height side doors stand on the screen grid (three quarters of the way down a
## screen, see [method MDSAreaTools.add_screen_door]), so rooms made apart line up at their
## openings. On it: ground that rises and falls a jump at a time, and now and then a hill in steps.
## A room more than one screen tall has shelves off its walls at each upper screen's floor height,
## with a gap between them to drop and climb through. Rock hangs from the ceiling, juts from the
## walls and floats in the middle, kept away from the openings. Generate cave then opens the
## gates, joins them with ledges and planks and checks the room as for any other (see
## [method MDSRoomPainter.generate_cave]).
## [codeblock]
## painter.generate_cave(world, "Ruins_03", 7, 0, 0, {}, {"cave": {"style": "screens"}})
## [/codeblock]

## The algorithm's version: bump it when a change would alter the room a seed gives.
const VERSION := 2
## Wall and ceiling thickness, tiles.
const WALL := 2
## Tiles kept clear of extra rock beside an opening.
const CLEAR := 5
## Width of the hole left in the planks across an upper floor, tiles: a short jump.
const HOLE := 3

static func wanted(cave: Dictionary) -> bool:
	return str(cave.get("style", "")) == "screens"

## The rock of a room whose cells are [param inside], in its box [param lo] to [param hi] (tiles).
## [param screens]: {rows: [[top, bottom, floor] (tile rows of each screen row, top to bottom, and
## the row its floor's top is on)], cols: [[left, right] (tile columns of each screen column)]}.
## [param gates]: [{cell, side}] as Generate cave finds them. [param tall]: the player's height in
## tiles, [param reach]: rows a jump climbs. The planks bridging the gap between an upper floor's
## shelves are added to [param planks] (cells, see [member MDSRoomPainter.plank_cells]).
static func rock(inside: Dictionary, lo: Vector2i, hi: Vector2i, screens: Dictionary, gates: Array, rng: RandomNumberGenerator, tall := 3, reach := 2, planks: Dictionary = {}) -> Dictionary:
	var solid: Dictionary = {}
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if not inside.has(c) or x < lo.x + WALL or x > hi.x - WALL or y < lo.y + WALL:
				solid[c] = true
	var rows: Array = screens.get("rows", [])
	var cols: Array = screens.get("cols", [])
	if rows.is_empty() or cols.is_empty():
		return solid
	var rise := clampi(reach, 1, 2)
	# Where extra rock stays away from: the openings, and the way in from each.
	var near := func(c: Vector2i, pad: int) -> bool:
		for g: Dictionary in gates:
			var gc: Vector2i = g.cell
			match str(g.side):
				"left", "right":
					if absi(c.y - gc.y) <= pad and absi(c.x - gc.x) <= pad + 4:
						return true
				_:
					if absi(c.x - gc.x) <= pad and absi(c.y - gc.y) <= pad + 6:
						return true
		return false
	var base: int = int(rows[rows.size() - 1][2])
	# The floor of the bottom screens.
	for y in range(base, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			solid[Vector2i(x, y)] = true
	# Ground rising and falling a jump at a time, level by the openings.
	var x := lo.x + WALL
	var h := 0
	while x <= hi.x - WALL:
		var seg := rng.randi_range(4, 9)
		if rng.randf() < 0.6:
			h = clampi(h + (rng.randi_range(1, rise) * (1 if rng.randf() < 0.5 else -1)), 0, 4)
		for xx in range(x, mini(x + seg, hi.x - WALL + 1)):
			if near.call(Vector2i(xx, base - 1), CLEAR):
				continue
			for k in range(1, h + 1):
				solid[Vector2i(xx, base - k)] = true
		x += seg
	# A hill in steps (each a jump high) in some bottom screens.
	for col: Array in cols:
		if rng.randf() >= 0.45:
			continue
		var tiers := rng.randi_range(2, 3)
		var width := tiers * 4 + rng.randi_range(0, 4)
		var left := rng.randi_range(int(col[0]) + 3, maxi(int(col[0]) + 3, int(col[1]) - 3 - width))
		var ok := left >= lo.x + WALL + 2 and left + width <= hi.x - WALL - 2
		for xx in range(left - 2, left + width + 2):
			ok = ok and not near.call(Vector2i(xx, base - 1), CLEAR)
		if not ok:
			continue
		for t in tiers:
			var y0 := base - 1 - t * rise
			for xx in range(left + t * 2, left + width - t * 2):
				for k in rise:
					solid[Vector2i(xx, y0 - k)] = true
		# Ground under it, so no gap is left between the hill and the floor.
		for xx in range(left, left + width):
			var y := base - 1
			while y > base - 4 and not solid.has(Vector2i(xx, y)):
				solid[Vector2i(xx, y)] = true
				y -= 1
	# Shelves off the walls at each upper screen's floor height, a gap between them.
	for r in rows.size() - 1:
		var floor_y: int = int(rows[r][2])
		var width := hi.x - lo.x + 1 - WALL * 2
		var gap := maxi(6, int(width * rng.randf_range(0.3, 0.5)))
		var left_len := int((width - gap) * rng.randf_range(0.3, 0.7))
		var right_len := width - gap - left_len
		for g: Dictionary in gates:
			if absi(int(g.cell.y) - floor_y) > 4:
				continue
			# A side opening on this floor has a shelf under it.
			if str(g.side) == "left":
				left_len = maxi(left_len, 6)
			elif str(g.side) == "right":
				right_len = maxi(right_len, 6)
		if left_len + right_len > width - 6:
			var over := left_len + right_len - (width - 6)
			var cut := mini(over, maxi(0, left_len - 6))
			left_len -= cut
			right_len -= over - cut
		for k in 2:
			for xx in range(lo.x + WALL, lo.x + WALL + left_len):
				solid[Vector2i(xx, floor_y + k)] = true
			for xx in range(hi.x - WALL - right_len + 1, hi.x - WALL + 1):
				solid[Vector2i(xx, floor_y + k)] = true
		# Planks across the gap, so the floor can be crossed and jumped up through, with a hole
		# a short jump wide at one end to drop through.
		var gap_l := lo.x + WALL + left_len
		var gap_r := hi.x - WALL - right_len
		var hole := HOLE if rng.randf() < 0.5 else gap_r - gap_l + 1 - HOLE * 2
		for xx in range(gap_l, gap_r + 1):
			var off := xx - gap_l
			if off >= hole and off < hole + HOLE:
				continue
			planks[Vector2i(xx, floor_y)] = true
	# Rock hanging from the ceiling of the top screens.
	var ceiling := lo.y + WALL
	for col: Array in cols:
		for i in rng.randi_range(1, 3):
			var w := rng.randi_range(3, 8)
			var left := rng.randi_range(int(col[0]), maxi(int(col[0]), int(col[1]) - w))
			var depth := rng.randi_range(1, 4)
			for xx in range(left, left + w):
				if near.call(Vector2i(xx, ceiling), CLEAR) or xx < lo.x + WALL or xx > hi.x - WALL:
					continue
				var d := depth if xx > left and xx < left + w - 1 else depth - 1
				for k in d:
					solid[Vector2i(xx, ceiling + k)] = true
	# Rock jutting from the side walls.
	for row: Array in rows:
		var top: int = maxi(int(row[0]), ceiling) + 3
		var bottom: int = int(row[2]) - tall - 2
		if bottom - top < 4:
			continue
		for side in [-1, 1]:
			if rng.randf() >= 0.45:
				continue
			var t := rng.randi_range(3, mini(6, bottom - top))
			var y0 := rng.randi_range(top, bottom - t)
			var deep := rng.randi_range(1, 3)
			var wall_x := lo.x + WALL if side < 0 else hi.x - WALL
			var ok := true
			for y in range(y0 - 2, y0 + t + 2):
				ok = ok and not near.call(Vector2i(wall_x, y), CLEAR)
			if not ok:
				continue
			for y in range(y0, y0 + t):
				var d := deep if y > y0 and y < y0 + t - 1 else maxi(1, deep - 1)
				for k in d:
					solid[Vector2i(wall_x - side * k, y)] = true
	# Blocks floating in the middle of a screen, well above the ground.
	for row: Array in rows:
		for col: Array in cols:
			for chance in [0.65, 0.35]:
				if rng.randf() >= chance:
					continue
				var w := rng.randi_range(4, 8)
				var t := rng.randi_range(2, 3)
				var top: int = maxi(int(row[0]), ceiling) + 4
				var bottom: int = int(row[2]) - tall - 3 - t
				if bottom < top:
					continue
				var y0 := rng.randi_range(top, bottom)
				var x0 := rng.randi_range(int(col[0]) + 3, maxi(int(col[0]) + 3, int(col[1]) - 3 - w))
				var ok := x0 >= lo.x + WALL + 3 and x0 + w <= hi.x - WALL - 3
				for yy in range(y0 - 2, y0 + t + 2):
					for xx in range(x0 - 2, x0 + w + 2):
						ok = ok and not solid.has(Vector2i(xx, yy)) and not near.call(Vector2i(xx, yy), CLEAR)
				if not ok:
					continue
				for yy in range(y0, y0 + t):
					for xx in range(x0, x0 + w):
						solid[Vector2i(xx, yy)] = true
	return solid
