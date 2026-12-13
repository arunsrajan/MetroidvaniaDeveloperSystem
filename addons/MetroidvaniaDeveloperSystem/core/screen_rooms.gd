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
## Tiles in from a side door that its doorway's floor runs (the painter keeps them solid):
## what a door that needs an ability gets past stands beyond them.
const DOOR_REACH := 7
## Tiles kept clear of extra rock beside an opening.
const CLEAR := 5
## Width of the hole left in the planks across an upper floor, tiles: a short jump.
const HOLE := 3
## A passage's colors (see [method passage]): behind it, and its rock deep in.
const BACK_COLOR := Color8(34, 36, 49)
const ROCK_COLOR := Color.BLACK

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

## Whether [param cave] asks for its rooms cut as passages through solid rock
## ([method passage]) rather than open ([method rock]).
static func passage_wanted(cave: Dictionary) -> bool:
	return wanted(cave) and bool(cave.get("passages", false))

## A room cut as passages through solid rock, as on a hand-made map, the rest of it rock: a
## corridor along the floor of each screen row a door or a way between floors reaches, a shaft up
## to each ceiling door and down to each floor door, and a shaft between floors joining the
## corridors. A corridor is [param tall] + 1 tiles high, higher by its side doors. A long stretch
## of it is left plain, or made a hall (higher in its middle), or given a step of rock to hop, or
## made higher beside one end with a block hanging down after, leaving the player's height
## under it ([param tall] - 1). A shaft between floors opens three tiles wide in the upper one, a
## lip of floor each side, and so does a shaft down to a floor door, with a plank across it just
## above the doorway.
## Any other shaft has planks every [param step] rows on alternate sides, to jump up through.
## A way up where steps of rock would fit (an open ceiling door, a hole up to the row above) is
## a straight shaft between two walls instead, like a wall-jump shaft: fallen down, and climbed
## up its walls with wall jump. Those shafts go in [param walls] ({x, top, bottom}: its columns
## x-2..x+2, rows top..bottom). Up to a door that needs double jump, steps of rock still.
##
## A door that needs an ability ([code]requires[/code] in [param gates]) is got to with it. Up
## to a ceiling door: wall jump, a bare shaft, climbed up its walls; double jump, planks too far
## apart for one jump; grapple, a bare shaft with rings up it (cells added to [param hooks]).
## Inside a side door: dash, a pit of spikes too wide to jump (its cells added to
## [param spikes]); double jump, a wall too high for one jump; grapple, a higher wall with a
## ring over it.
## [param screens] as [method rock] takes it; [param gates]: [{cell, side, requires}];
## [param reach]: rows a jump climbs. Planks go in [param planks].
static func passage(inside: Dictionary, lo: Vector2i, hi: Vector2i, screens: Dictionary, gates: Array, rng: RandomNumberGenerator, tall := 3, reach := 2, step := 3, planks: Dictionary = {}, hooks: Array = [], spikes: Array = [], walls: Array = []) -> Dictionary:
	var solid: Dictionary = {}
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			solid[Vector2i(x, y)] = true
	# A sliver of a screen row past the room's last full one (its edge cell) joins that row.
	var rows: Array = []
	for row: Array in screens.get("rows", []):
		if not rows.is_empty() and int(row[1]) - int(row[0]) < 8:
			rows[-1] = [rows[-1][0], row[1], rows[-1][2]]
		else:
			rows.append(row.duplicate())
	var cols: Array = screens.get("cols", [])
	if rows.is_empty() or cols.is_empty():
		return solid
	var head := tall + 1
	var high := head + 2
	var gap := maxi(2, tall - 1)
	var rise := maxi(2, step)
	var floors: Array[int] = []
	for row: Array in rows:
		floors.append(int(row[2]))
	var row_of := func(y: int) -> int:
		for r in rows.size():
			if y <= int(rows[r][1]):
				return r
		return rows.size() - 1
	# What each corridor reaches: x -> "door" (a side door at the room's edge) or "shaft".
	var anchors: Array = []
	for r in rows.size():
		anchors.append({})
	var used: Dictionary = {}
	var shafts: Array = [] ## {x, top, bottom (rows open), bare, across (the floor row it cuts, -1)}
	var drops: Array[int] = [] ## shafts down to floor doors (x)
	for g: Dictionary in gates:
		var gc: Vector2i = g.cell
		match str(g.side):
			"left", "right":
				var r: int = row_of.call(gc.y)
				anchors[r][lo.x if g.side == "left" else hi.x] = "door"
				used[r] = true
			"top":
				var x := clampi(gc.x, lo.x + WALL + 3, hi.x - WALL - 3)
				anchors[0][x] = "shaft"
				used[0] = true
				var req: Array = g.get("requires", [])
				# Wall jump: bare walls to climb. Double jump: planks too far apart for one
				# jump. Grapple: bare, with rings up it to hook.
				shafts.append({"x": x, "top": lo.y, "bottom": floors[0] - 1, "bare": "wall_jump" in req or "grapple" in req,
					"across": -1, "rise": maxi(reach + 2, reach * 2) if "double_jump" in req else -1, "hook": "grapple" in req and not "wall_jump" in req})
			"bot":
				var last := rows.size() - 1
				var x := clampi(gc.x, lo.x + WALL + 3, hi.x - WALL - 3)
				anchors[last][x] = "shaft"
				used[last] = true
				drops.append(x)
	# The corridors joined: a shaft between each floor used and the next one down.
	var ur: Array = used.keys()
	ur.sort()
	for i in ur.size() - 1:
		var a: int = ur[i]
		var b: int = ur[i + 1]
		# In a screen column's middle or a little off it, away from a shaft climbed up its walls
		# (the steps up to the hole stand in the room below).
		var picks: Array = []
		for col: Array in cols:
			var mid := (int(col[0]) + int(col[1])) / 2
			for off in [0, -8, 8]:
				var cx := clampi(mid + off, lo.x + WALL + 3, hi.x - WALL - 3)
				var near := false
				for sh: Dictionary in shafts:
					if sh.bare and absi(int(sh.x) - cx) < 12:
						near = true
				if not near and not picks.has(cx):
					picks.append(cx)
		# Where the steps up to the hole fit beside it (one side wide enough for all of them).
		var steps := (floors[b] - 4 - (floors[a] + 2) + reach - 1) / maxi(reach, 1) + 1
		var need := 2 * steps + 3
		var fits: Array = picks.filter(func(cx: int) -> bool: return maxi(cx - lo.x - WALL, hi.x - WALL - cx) >= need)
		if not fits.is_empty():
			picks = fits
		var x: int
		if not picks.is_empty():
			x = picks[rng.randi_range(0, picks.size() - 1)]
		else:
			var col: Array = cols[rng.randi_range(0, cols.size() - 1)]
			x = clampi((int(col[0]) + int(col[1])) / 2, lo.x + WALL + 3, hi.x - WALL - 3)
		anchors[a][x] = "shaft"
		anchors[b][x] = "shaft"
		shafts.append({"x": x, "top": floors[a], "bottom": floors[b] - 1, "bare": false, "across": floors[a]})
	var bumps: Dictionary = {} ## steps of rock on corridor floors
	var stairs: Dictionary = {} ## shaft index -> true once steps of rock lead up to it
	for r: int in ur:
		var f: int = floors[r]
		var top_row: int = int(rows[r][0])
		var xs: Array = anchors[r].keys()
		xs.sort()
		# The room's whole width, open up to near its top: a screen row's floor to a ceiling a
		# tile or three under the rock above (the top wall, or the floor of the row above).
		var plain_top := true
		for sh: Dictionary in shafts:
			if int(sh.bottom) == f - 1 and int(sh.across) < 0 and not sh.bare:
				plain_top = false
		var cb := (lo.y + WALL if r == 0 else top_row + 1) + (rng.randi_range(0, 2) if plain_top else 0)
		var left_end := lo.x + WALL
		var right_end := hi.x - WALL
		var ceil: Dictionary = {}
		for x in range(left_end, right_end + 1):
			ceil[x] = cb
		var reserved: Array = [] ## [left x, right x] kept clear of steps and extra rock
		if anchors[r].has(lo.x):
			for x in range(lo.x, lo.x + WALL):
				ceil[x] = f - high
			reserved.append([lo.x, lo.x + DOOR_REACH, true])
		if anchors[r].has(hi.x):
			for x in range(hi.x - WALL + 1, hi.x + 1):
				ceil[x] = f - high
			reserved.append([hi.x - DOOR_REACH, hi.x, true])
		for x: int in drops:
			if r == ur[-1]:
				reserved.append([x - 4, x + 4, true])
		for sh: Dictionary in shafts:
			if int(sh.across) == f:
				# A hole down to the row below.
				reserved.append([int(sh.x) - 4, int(sh.x) + 4, true])
		# A side door that needs an ability: what it gets past, past the doorway's own floor
		# (DOOR_REACH): dash, a pit of spikes too wide to jump; double jump, a wall too high for
		# one jump; grapple, a higher wall with a ring over it.
		var blocks: Array = [] ## {kind, xs (door side first), wall}
		for g: Dictionary in gates:
			var side := str(g.side)
			var gc: Vector2i = g.cell
			var req: Array = g.get("requires", [])
			if (side != "left" and side != "right") or req.is_empty() or row_of.call(gc.y) != r:
				continue
			var kind := ""
			for k: String in ["dash", "double_jump", "grapple"]:
				if k in req:
					kind = k
					break
			if kind.is_empty():
				continue
			var inward := 1 if side == "left" else -1
			var edge: int = lo.x if side == "left" else hi.x
			var width := 6 if kind == "dash" else 3
			var far := DOOR_REACH + width + 3
			var clash := false
			for ax: int in anchors[r]:
				if anchors[r][ax] == "shaft" and absi(ax - edge) < far:
					clash = true
			if clash:
				continue
			var cells: Array[int] = []
			for i in width:
				cells.append(edge + inward * (DOOR_REACH + i))
			var wall := reach + 2 if kind == "double_jump" else reach + 3
			blocks.append({"kind": kind, "xs": cells, "wall": wall})
			reserved.append([mini(edge, edge + inward * far), maxi(edge, edge + inward * far)])
			if kind == "grapple":
				hooks.append(Vector2i(edge + inward * (DOOR_REACH + 1), f - wall - 3))
		# A shaft climbed up its walls (wall jump) or hooked up (grapple) stays a narrow way
		# through the rock, its walls coming down to a jump over the floor.
		for sh: Dictionary in shafts:
			if sh.bare and int(sh.bottom) == f - 1:
				var x: int = sh.x
				for xx in range(x - 6, x + 7):
					if ceil.has(xx):
						ceil[xx] = f - head
				reserved.append([x - 6, x + 6])
		# Any other way up (an open ceiling door, a hole up to the row above): where steps of
		# rock up to it would fit, a straight shaft between two walls instead (no slanting
		# steps); where they wouldn't, planks up the shaft (below). Up to a door that needs
		# double jump, the steps of rock themselves, too far apart for one jump.
		for i in shafts.size():
			var sh: Dictionary = shafts[i]
			if sh.bare or int(sh.bottom) != f - 1:
				continue
			var x: int = sh.x
			var top: int = (lo.y + reach + 1) if int(sh.across) < 0 else int(sh.across) + 2
			var climb := int(sh.get("rise", -1)) if int(sh.get("rise", -1)) > 0 else reach
			var room_left := x - left_end
			var room_right := right_end - x
			var tries: Array = [-1, 1] if room_left >= room_right else [1, -1]
			for e: int in tries:
				var made := stair(x, top, f, e, climb, left_end, right_end, reserved)
				if made.is_empty():
					continue
				if int(sh.get("rise", -1)) > 0:
					stairs[i] = true
					for c: Vector2i in made.cells:
						bumps[c] = true
					var lim := lo.y + WALL if r == 0 else floors[r - 1] + 1
					for cx: int in made.ceil:
						if ceil.has(cx):
							ceil[cx] = mini(int(ceil[cx]), maxi(lim, int(made.ceil[cx])))
					reserved.append(made.span)
					break
				# The walls come down to a jump over the floor, as a wall-jump shaft's.
				sh["straight"] = true
				for xx in range(x - 6, x + 7):
					if ceil.has(xx):
						ceil[xx] = f - head
				reserved.append([x - 6, x + 6])
				break
		# The rest of the floor: now and then rock hanging from the ceiling, a step to hop or a
		# block of rock over the floor, so no two rooms come out the same.
		reserved.sort_custom(func(p: Array, q: Array) -> bool: return int(p[0]) < int(q[0]))
		var free: Array = []
		var at := left_end + 1
		for span: Array in reserved:
			if int(span[0]) - 1 - at >= 10:
				free.append([at, int(span[0]) - 2])
			at = maxi(at, int(span[1]) + 2)
		if right_end - 1 - at >= 10:
			free.append([at, right_end - 1])
		for span: Array in free:
			var s: int = span[0]
			var e: int = span[1]
			var pick := rng.randf()
			if pick < 0.25:
				continue
			var w := rng.randi_range(3, mini(8, e - s - 3))
			var x0 := rng.randi_range(s + 1, e - w)
			if pick < 0.55:
				# Rock hanging from the ceiling, room to walk under it.
				var low := f - head - rng.randi_range(2, 5)
				for x in range(x0, x0 + w):
					ceil[x] = maxi(int(ceil[x]), low)
			elif pick < 0.8:
				# A step of rock, one or two tiles high, to hop over.
				var h := rng.randi_range(1, 2)
				for x in range(x0, x0 + w):
					for y in range(f - h, f):
						bumps[Vector2i(x, y)] = true
			else:
				# A block of rock over the floor, two thick, room under it to walk.
				var y0 := f - head - rng.randi_range(2, 4)
				if y0 - 2 > cb + 1:
					for x in range(x0, x0 + w):
						bumps[Vector2i(x, y0)] = true
						bumps[Vector2i(x, y0 - 1)] = true
		for x: int in ceil:
			for y in range(int(ceil[x]), f):
				solid.erase(Vector2i(x, y))
		for bl: Dictionary in blocks:
			var cells: Array = bl.xs
			for i in cells.size():
				var x: int = cells[i]
				if bl.kind == "dash":
					solid.erase(Vector2i(x, f))
					spikes.append(Vector2i(x, f))
				else:
					for y in range(f - int(bl.wall), f):
						solid[Vector2i(x, y)] = true
	for c: Vector2i in bumps:
		solid[c] = true
	for i in shafts.size():
		var sh: Dictionary = shafts[i]
		var x: int = sh.x
		var stepped: bool = stairs.has(i)
		# A hole up to the row above opens three tiles wide; steps of rock come up under it.
		var y0 := int(sh.top)
		var y1 := int(sh.top) if stepped and int(sh.across) >= 0 else int(sh.bottom)
		for xx in range(x - 2, x + 3):
			for y in range(y0, y1 + 1):
				if not bumps.has(Vector2i(xx, y)):
					solid.erase(Vector2i(xx, y))
		if int(sh.across) >= 0:
			# The upper floor goes on past the hole as a lip each side.
			solid[Vector2i(x - 2, int(sh.across))] = true
			solid[Vector2i(x + 2, int(sh.across))] = true
		if sh.get("hook", false):
			var hy := int(sh.bottom) + 1 - 7
			while hy > int(sh.top) + 1:
				hooks.append(Vector2i(x, hy))
				hy -= 7
		if sh.get("straight", false):
			walls.append({"x": x, "top": int(sh.top), "bottom": int(sh.bottom)})
			continue
		if not sh.bare and not stepped:
			# No room for steps: planks across the shaft to jump up through.
			var gap_rows := int(sh.get("rise", -1))
			if gap_rows < 0:
				gap_rows = rise
			var y := int(sh.bottom) + 1 - gap_rows
			var on_left := true
			var stop := int(sh.top) + (1 if int(sh.across) < 0 else rise - 1)
			while y > stop:
				for xx in (range(x - 2, x + 1) if on_left else range(x, x + 3)):
					planks[Vector2i(xx, y)] = true
				on_left = not on_left
				y -= gap_rows
	for x: int in drops:
		var f: int = floors[floors.size() - 1]
		for xx in range(x - 2, x + 3):
			for y in range(f, hi.y + 1):
				solid.erase(Vector2i(xx, y))
			# Just above the doorway: the player comes up through it onto the plank, and from
			# the floor drops onto it, a step down.
			planks[Vector2i(xx, maxi(f, hi.y - 1))] = true
		# A lip of floor each side, as over a shaft between floors: stood on to climb a bare
		# shaft above.
		solid[Vector2i(x - 2, f)] = true
		solid[Vector2i(x + 2, f)] = true
	return solid

## Steps of rock up to a way up at column [param x]: the top one two tiles wide beside the
## column at row [param top], the others two wide and [param step] rows apart, going down
## toward [param e] (-1 left, 1 right) to a block two high on the floor (row [param f]) to hop
## onto, two tiles past the lowest step, every step high enough to walk under. Each step is climbed with a jump onto
## the next; nothing hangs over a step where the player jumps from it. {} when they don't fit
## between [param left] and [param right] or would cross [param reserved] ([[left x, right x,
## floor only, [left x, right x] kept clear of the block on the floor]]: a span kept clear on the
## floor alone takes steps over it).
## Otherwise {cells, span: [left x, right x], ceil: {x: the highest row the ceiling may start
## at for the climb}}.
static func stair(x: int, top: int, f: int, e: int, step: int, left: int, right: int, reserved: Array = []) -> Dictionary:
	var rows: Array[int] = [top]
	while rows[-1] + step <= f - 2 - step:
		rows.append(rows[-1] + step)
	if rows[-1] < f - 2 - step:
		rows.append(f - 2 - step)
	var cells: Array[Vector2i] = []
	var ceil: Dictionary = {}
	for cx in range(x - 3, x + 4):
		ceil[cx] = top - 1
	var lo_x := x
	var hi_x := x
	for j in rows.size() + 1:
		var cols: Array[int] = [x - e, x - 2 * e]
		if j == rows.size():
			# Two tiles clear of the lowest step, so the floor beside the block has head room
			# to jump onto it.
			cols = [x + e * (2 * j + 1), x + e * (2 * j + 2)]
		elif j > 0:
			cols = [x + e * (2 * j - 1), x + e * 2 * j]
		var ys: Array[int] = [f - 2, f - 1]
		if j < rows.size():
			ys = [rows[j]]
		for cx: int in cols:
			lo_x = mini(lo_x, cx)
			hi_x = maxi(hi_x, cx)
			for y: int in ys:
				cells.append(Vector2i(cx, y))
			if j > 0 and j < rows.size():
				# Room to stand on the step and jump from it.
				for nx in [cx, cx - e]:
					ceil[nx] = mini(int(ceil.get(nx, rows[j])), rows[j] - 3 - step)
	if lo_x < left or hi_x > right:
		return {}
	# Steps high over the floor may stand over a doorway's floor or a hole; the block on the
	# floor may not, nor anything over a way kept clear.
	var foot: Array[int] = [x + e * (2 * rows.size() + 1), x + e * (2 * rows.size() + 2)]
	for span: Array in reserved:
		var floor_only: bool = span.size() > 2 and span[2]
		var a := mini(foot[0], foot[1]) if floor_only else lo_x
		var b := maxi(foot[0], foot[1]) if floor_only else hi_x
		var gap := 0 if floor_only else 1
		if a - gap <= int(span[1]) and b + gap >= int(span[0]):
			return {}
	return {"cells": cells, "span": [lo_x - 1, hi_x + 1], "ceil": ceil}
