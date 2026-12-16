@tool
class_name MDSHybridRooms
extends RefCounted
## Rooms built from blocks and shafts, for Generate cave's "hybrid" style (see
## [constant MDSCaveShapes.STYLES]), after the hybrid approach of Dead Cells' level design: the
## pieces are hand-made (hall heights, block bands, shaft widths, a few block shapes) and the
## generator picks, places and checks them. The room is walled all round and filled edge to edge:
## its height is cut into halls (open rows to walk along, one along each screen row's floor, where
## side doors stand on the screen grid, see [method MDSAreaTools.add_screen_door]) and bands of
## solid blocks between them. Each band is cut across into blocks and shafts of random number,
## width and place, so no two rooms or seeds line up the same; the blocks are mostly plain
## rectangles, set in a little at the top or bottom so heights vary, a few with a step cut out
## of a corner, and now and then one tall block joins the blocks above and below a hall. A shaft
## is kept under each ceiling door. In rooms with halls between bands the bands are mostly rock:
## the end blocks reach the walls and the shafts are narrow, as in the reference rooms. Generate
## cave then opens the gates, leaves the shafts bare to climb with cling grip, and checks the room as for any other (see [method MDSRoomPainter.generate_cave]), so
## every door and floor can be reached and left.
##
## [method build] also hands back each block's cells, which the room's looks paint with their own
## terrain (see [MDSRoomLooks]).
## [codeblock]
## painter.generate_cave(world, "Ruins_03", 7, 0, 0, {}, {"cave": {"style": "hybrid"}})
## [/codeblock]

## The algorithm's version: bump it when a change would alter the room a seed gives.
const VERSION := 2
## Wall and ceiling thickness, tiles.
const WALL := 2
## Block band heights (tiles), the hand-made pieces bands are cut from.
const BAND := [4, 5, 5, 6, 7, 8]
## Shaft widths, tiles.
const SHAFT := [3, 3, 4, 5]
## Shaft widths in filled rooms (halls between bands): narrow, mostly rock.
const SHAFT_FILLED := [3, 3, 3, 4]
## Block widths, tiles (wider ones too in rooms more than a screen across).
const BLOCK_MIN := 4
const BLOCK_MAX := 14
const BLOCK_WIDE := [16, 18, 20]
## The ability a hybrid room's shafts are climbed with: they are bare (no ledges, no planks). A
## world whose player hasn't it yet gets a starter area before its Hybrid area that hands it out
## ([MDSWorldGenerator]); an area generated on its own hands it out in its first room
## ([MDSDungeonGenerator]).
const CLIMB_ABILITY := "cling_grip"
## Share of blocks with a step cut out of a top corner, and of halls (between two bands, with no
## door) crossed by one tall block.
const STEP_SHARE := 0.15
const JOIN_SHARE := 0.5

static func wanted(cave: Dictionary) -> bool:
	return str(cave.get("style", "")) == "hybrid"

## Whether [param cave] is a starter area's hybrid room ([member MDSStyleProfile.climb_planks]):
## one band of blocks hanging from the ceiling over each hall, crossed without cling grip.
static func starter(cave: Dictionary) -> bool:
	return wanted(cave) and bool(cave.get("starter", false))

## Whether [param profile] makes Hybrid rooms climbed with cling grip (its path, hub or boss
## interior; not a starter area's).
static func profile_wanted(profile: MDSStyleProfile) -> bool:
	for kind in ["", "hub", "boss"]:
		var cave: Dictionary = profile.cave_fills(kind).get("cave", {})
		if wanted(cave) and not starter(cave):
			return true
	return false

## The rock of a room ([method build]'s solid cells).
static func rock(inside: Dictionary, lo: Vector2i, hi: Vector2i, screens: Dictionary, gates: Array, rng: RandomNumberGenerator, tall := 3, reach := 2, one_band := false) -> Dictionary:
	return build(inside, lo, hi, screens, gates, rng, tall, reach, one_band).solid

## A room whose cells are [param inside], in its box [param lo] to [param hi] (tiles), built from
## halls and bands of blocks. [param screens]: {rows: [[top, bottom, floor]], cols: [[left,
## right]]} as [method MDSRoomPainter.screen_grid] gives them. [param gates]: [{cell, side}] as
## Generate cave finds them. [param tall]: the player's height in tiles (a hall is a tile or two
## taller), [param reach]: rows a jump climbs (how far a block's top may sit under a hall's floor).
## Returns {solid (cells -> true), blocks (Array of Array[Vector2i]: each block's cells),
## halls ([[top, bottom]] rows), shafts (Array of Rect2i, tiles: each shaft between blocks, from
## its band's top down to the floor of the hall under it)}. With [param one_band], one band over
## each hall, with no hall between two bands (a starter room: nothing stands to climb onto).
static func build(inside: Dictionary, lo: Vector2i, hi: Vector2i, screens: Dictionary, gates: Array, rng: RandomNumberGenerator, tall := 3, reach := 2, one_band := false) -> Dictionary:
	var solid: Dictionary = {}
	var blocks: Array = []
	var halls: Array = []
	var shafts: Array = []
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if not inside.has(c) or x < lo.x + WALL or x > hi.x - WALL or y < lo.y + WALL:
				solid[c] = true
	# A sliver of a screen row past the room's last full one (its edge cell) joins that row.
	var rows: Array = []
	for row: Array in screens.get("rows", []):
		if not rows.is_empty() and int(row[1]) - int(row[0]) < 8:
			rows[-1] = [rows[-1][0], row[1], rows[-1][2]]
		else:
			rows.append(row.duplicate())
	var cols: Array = screens.get("cols", [])
	if rows.is_empty() or cols.is_empty():
		return {"solid": solid, "blocks": blocks, "halls": halls, "shafts": shafts}
	var left := lo.x + WALL
	var right := hi.x - WALL
	var base: int = int(rows[rows.size() - 1][2])
	# The floor of the bottom screens.
	for y in range(base, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			solid[Vector2i(x, y)] = true
	var hall_min := maxi(tall + 1, 4)
	var dip := clampi(reach - 1, 0, 2)
	# Columns kept open from the ceiling down to the first hall: under each ceiling door.
	var top_shafts: Array = []
	for g: Dictionary in gates:
		if str(g.side) == "top":
			var gx: int = int(g.cell.x)
			top_shafts.append([clampi(gx - 3, left, right), clampi(gx + 2, left, right)])
	var top := lo.y + WALL
	for r in rows.size():
		var f: int = int(rows[r][2])
		# The hall along this screen row's floor, tall enough for its side doors' openings.
		var h: int = [hall_min, hall_min, hall_min + 1][rng.randi_range(0, 2)]
		for g: Dictionary in gates:
			var side := str(g.side)
			if (side == "left" or side == "right") and absi(int(g.cell.y) + 2 - f) <= 3:
				h = maxi(h, f - (int(g.cell.y) - 3))
		var hall_top := maxi(top, f - h)
		halls.append([hall_top, f - 1])
		# The rows above it, down from the last hall's floor (or the ceiling): bands of blocks,
		# with a hall between two of them where there's room.
		var region_bottom := hall_top - 1
		var height := region_bottom - top + 1
		if height >= 2:
			var pieces: Array = [] ## [kind, top, bottom]
			if one_band:
				pieces.append(["band", top, region_bottom])
			else:
				pieces = _pieces(top, region_bottom, r == 0, hall_min, rng)
			var band_blocks: Array = [] ## per band piece: its blocks [rect, cells]
			for pi in pieces.size():
				var p: Array = pieces[pi]
				if p[0] == "hall":
					halls.append([p[1], p[2]])
					band_blocks.append([])
					continue
				# The first band of the top screens keeps a shaft open under each ceiling door.
				var forced: Array = top_shafts if r == 0 and pieces.slice(0, pi).all(func(q: Array) -> bool: return q[0] == "hall") else []
				# Hanging from the ceiling, a block's top isn't set in (no pocket under the rock).
				var under_ceiling: bool = int(p[1]) == lo.y + WALL
				var made := _band(left, right, int(p[1]), int(p[2]), cols.size(), forced, under_ceiling, dip, rng, not one_band)
				if not forced.is_empty() and not under_ceiling:
					# Under a ceiling door, across the hall along the ceiling: the blocks either
					# side of its shaft reach up to the ceiling, the shaft's walls to climb.
					for b: Array in made:
						var rb: Rect2i = b[0]
						for span: Array in forced:
							if rb.end.x == int(span[0]) or rb.position.x == int(span[1]) + 1 or (rb.end.x > int(span[0]) - 1 and rb.position.x < int(span[1]) + 2):
								var cells: Array = b[1]
								for y in range(lo.y + WALL, rb.position.y):
									for x in range(rb.position.x, rb.end.x):
										cells.append(Vector2i(x, y))
								b[0] = Rect2i(rb.position.x, lo.y + WALL, rb.size.x, rb.end.y - lo.y - WALL)
								break
				band_blocks.append(made)
				for b: Array in made:
					blocks.append(b[1])
					for c: Vector2i in b[1]:
						solid[c] = true
				# The shafts between its blocks, down to the floor below: the hall under the band.
				var floor_row: int = int(pieces[pi + 1][2]) if pi + 1 < pieces.size() else f - 1
				shafts.append_array(_shafts(made, left, right, int(p[1]), floor_row))
			# A tall block through a hall between two bands, joining a block above to one below.
			for hi_ in range(1, pieces.size() - 1):
				if pieces[hi_][0] != "hall" or pieces[hi_ - 1][0] != "band" or pieces[hi_ + 1][0] != "band" or rng.randf() >= JOIN_SHARE:
					continue
				var above: Array = band_blocks[hi_ - 1]
				var below: Array = band_blocks[hi_ + 1]
				var pairs: Array = []
				for a: Array in above:
					for b: Array in below:
						var ra: Rect2i = a[0]
						var rb: Rect2i = b[0]
						if mini(ra.end.x, rb.end.x) - maxi(ra.position.x, rb.position.x) >= BLOCK_MIN:
							pairs.append([ra, rb])
				if not pairs.is_empty():
					var pick: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
					var ra: Rect2i = pick[0]
					var rb: Rect2i = pick[1]
					var x0 := maxi(ra.position.x, rb.position.x)
					var x1 := mini(ra.end.x, rb.end.x)
					var w := rng.randi_range(BLOCK_MIN, x1 - x0)
					var at := rng.randi_range(x0, x1 - w)
					# No sliver beside it narrower than a shaft: flush with the blocks' sides instead.
					if at - x0 < int(SHAFT.min()):
						w += at - x0
						at = x0
					if x1 - (at + w) < int(SHAFT.min()):
						w = x1 - at
					x0 = at
					var cells: Array[Vector2i] = []
					for y in range(ra.end.y, rb.position.y):
						for x in range(x0, x0 + w):
							cells.append(Vector2i(x, y))
							solid[Vector2i(x, y)] = true
					blocks.append(cells)
		top = f
	return {"solid": solid, "blocks": blocks, "halls": halls, "shafts": shafts}

## Rows [param top] to [param bottom] cut into bands of blocks and halls between them, ending on
## a band, as the reference rooms are: blocks you walk above and below, never hanging from the
## ceiling where there's room for a hall along it ([param ceiling_hall], the top screens).
## [[kind, top, bottom]].
static func _pieces(top: int, bottom: int, ceiling_hall: bool, hall_min: int, rng: RandomNumberGenerator) -> Array:
	var pieces: Array = []
	var y := top
	if ceiling_hall and bottom - top + 1 >= hall_min + BAND[0]:
		pieces.append(["hall", y, y + hall_min - 1])
		y += hall_min
	while true:
		var rest := bottom - y + 1
		if rest >= BAND[0] * 2 + hall_min:
			var fits: Array = BAND.filter(func(b: int) -> bool: return b <= rest - hall_min - BAND[0])
			var b: int = fits[rng.randi_range(0, fits.size() - 1)]
			pieces.append(["band", y, y + b - 1])
			y += b
			var h := hall_min + (1 if rest - b - hall_min - 1 >= BAND[0] and rng.randf() < 0.25 else 0)
			pieces.append(["hall", y, y + h - 1])
			y += h
		else:
			if rest > 0:
				pieces.append(["band", y, bottom])
			break
	return pieces

## The shafts of a band whose blocks are [param made] ([method _band]), columns [param x0] to
## [param x1]: the runs of columns no block stands in, rows [param y0] to [param y1].
static func _shafts(made: Array, x0: int, x1: int, y0: int, y1: int) -> Array:
	var kinds: Array = []
	kinds.resize(x1 - x0 + 1)
	kinds.fill(true)
	for b: Array in made:
		var r: Rect2i = b[0]
		for x in range(r.position.x, r.end.x):
			if x >= x0 and x <= x1:
				kinds[x - x0] = false
	var out: Array = []
	for run: Array in _runs(kinds, true):
		out.append(Rect2i(x0 + int(run[0]), y0, int(run[1]) - int(run[0]) + 1, y1 - y0 + 1))
	return out

## One band of blocks, rows [param y0] to [param y1], columns [param x0] to [param x1]: cut across
## into blocks and shafts, at least [param shafts] of them, with the columns of [param forced]
## ([[left, right]]) a shaft. Returns [[Rect2i, Array[Vector2i]]] (each block's box and cells).
## With [param filled] (rooms with halls between bands, as the reference rooms), the band is
## mostly rock: wider blocks, the end ones against the walls, narrow shafts, plain rectangles.
static func _band(x0: int, x1: int, y0: int, y1: int, shafts: int, forced: Array, under_ceiling: bool, dip: int, rng: RandomNumberGenerator, filled := false) -> Array:
	var width := x1 - x0 + 1
	var kinds: Array = []
	for attempt in 30:
		kinds.clear()
		kinds.resize(width)
		var x := 0
		var next_gap := rng.randf() < (0.0 if filled else 0.35)
		while x < width:
			var w: int
			if next_gap:
				w = SHAFT_FILLED[rng.randi_range(0, SHAFT_FILLED.size() - 1)] if filled else SHAFT[rng.randi_range(0, SHAFT.size() - 1)]
			elif (shafts > 1 or filled) and rng.randf() < (0.4 if filled else 0.25):
				w = BLOCK_WIDE[rng.randi_range(0, BLOCK_WIDE.size() - 1)]
			else:
				w = rng.randi_range(BLOCK_MIN + 3 if filled else BLOCK_MIN, BLOCK_MAX)
			for i in range(x, mini(x + w, width)):
				kinds[i] = next_gap
			x += w
			next_gap = not next_gap
		for span: Array in forced:
			for i in range(int(span[0]) - x0, int(span[1]) - x0 + 1):
				if i >= 0 and i < width:
					kinds[i] = true
		_tidy(kinds, forced, x0, filled)
		if _runs(kinds, true).size() >= shafts:
			break
	if _runs(kinds, true).size() < shafts:
		# A shaft in the middle of each screen's share of the band, whatever the cut gave.
		for k in shafts:
			var mid := int(width * (k + 0.5) / shafts)
			for i in range(mid - 1, mid + 2):
				if i >= 0 and i < width:
					kinds[i] = true
		_tidy(kinds, forced, x0, filled)
	var out: Array = []
	var height := y1 - y0 + 1
	for run: Array in _runs(kinds, false):
		var bx := x0 + int(run[0])
		var w := int(run[1]) - int(run[0]) + 1
		# Mostly plain rectangles, the top or bottom set in a little so heights vary.
		var t := 0
		var b := 0
		if filled:
			# Plain rectangles: now and then a top set in a row, so not every ledge is level.
			if not under_ceiling and height >= 5 and dip > 0 and rng.randf() < 0.2:
				t = 1
		else:
			if not under_ceiling and height >= 4 and dip > 0:
				t = [0, 0, mini(1, dip), dip][rng.randi_range(0, 3)] if height >= 6 else [0, 0, mini(1, dip)][rng.randi_range(0, 2)]
			if height - t >= 4:
				b = [0, 0, 1, 2][rng.randi_range(0, 3)] if height - t >= 6 else [0, 0, 1][rng.randi_range(0, 2)]
		var rect := Rect2i(bx, y0 + t, w, height - t - b)
		var cells: Array[Vector2i] = []
		var cut_from := -1
		var cut_to := -1
		if w >= 7 and rect.size.y >= 3 and rng.randf() < STEP_SHARE:
			# A step cut out of a top corner.
			var k := maxi(2, w / 3)
			if rng.randf() < 0.5:
				cut_from = bx
				cut_to = bx + k - 1
			else:
				cut_from = bx + w - k
				cut_to = bx + w - 1
		for y in range(rect.position.y, rect.end.y):
			for xx in range(bx, bx + w):
				if y == rect.position.y and xx >= cut_from and xx <= cut_to and not under_ceiling:
					continue
				cells.append(Vector2i(xx, y))
		out.append([rect, cells])
	return out

## Blocks narrower than [constant BLOCK_MIN] become shaft; a shaft narrower than the narrowest
## shaft is widened into the block beside it, or joins it when it isn't forced.
## With [param filled], a shaft against a wall that isn't forced becomes rock: the blocks reach
## the walls.
static func _tidy(kinds: Array, forced: Array, x0: int, filled := false) -> void:
	for run: Array in _runs(kinds, false):
		if int(run[1]) - int(run[0]) + 1 < BLOCK_MIN:
			for i in range(int(run[0]), int(run[1]) + 1):
				kinds[i] = true
	var narrow: int = SHAFT.min()
	for run: Array in _runs(kinds, true):
		var a := int(run[0])
		var b := int(run[1])
		if b - a + 1 >= narrow and not (filled and (a == 0 or b == kinds.size() - 1)):
			continue
		var is_forced := false
		for span: Array in forced:
			if a + x0 <= int(span[1]) and b + x0 >= int(span[0]):
				is_forced = true
		if filled and not is_forced and (a == 0 or b == kinds.size() - 1):
			for i in range(a, b + 1):
				kinds[i] = false
		elif is_forced or a == 0 or b == kinds.size() - 1:
			# Widened into the block beside it (by the wall, a shaft stays: the wall is its side).
			var need := narrow - (b - a + 1)
			for i in need:
				if b + 1 < kinds.size():
					b += 1
				elif a > 0:
					a -= 1
			for i in range(a, b + 1):
				kinds[i] = true
		else:
			for i in range(a, b + 1):
				kinds[i] = false
	# Blocks left too narrow by the widening become shaft too.
	for run: Array in _runs(kinds, false):
		if int(run[1]) - int(run[0]) + 1 < BLOCK_MIN:
			for i in range(int(run[0]), int(run[1]) + 1):
				kinds[i] = true

## The runs of [param kinds] equal to [param value]: [[first, last]] indices.
static func _runs(kinds: Array, value: bool) -> Array:
	var out: Array = []
	var start := -1
	for i in kinds.size():
		if bool(kinds[i]) == value:
			if start < 0:
				start = i
		elif start >= 0:
			out.append([start, i - 1])
			start = -1
	if start >= 0:
		out.append([start, kinds.size() - 1])
	return out
