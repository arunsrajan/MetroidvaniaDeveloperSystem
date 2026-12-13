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
##
## A door that needs an ability ([code]requires[/code] in [param gates]) is got to with it. Up
## to a ceiling door: wall jump, a bare shaft, climbed up its walls; double jump, planks too far
## apart for one jump; grapple, a bare shaft with rings up it (cells added to [param hooks]).
## Inside a side door: dash, a pit of spikes too wide to jump (its cells added to
## [param spikes]); double jump, a wall too high for one jump; grapple, a higher wall with a
## ring over it.
## [param screens] as [method rock] takes it; [param gates]: [{cell, side, requires}];
## [param reach]: rows a jump climbs. Planks go in [param planks].
static func passage(inside: Dictionary, lo: Vector2i, hi: Vector2i, screens: Dictionary, gates: Array, rng: RandomNumberGenerator, tall := 3, reach := 2, step := 3, planks: Dictionary = {}, hooks: Array = [], spikes: Array = []) -> Dictionary:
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
		# Where a shaft already stands on one of the two floors, or in a screen column's middle.
		var picks: Array = []
		for x: int in anchors[a]:
			if anchors[a][x] == "shaft":
				picks.append(x)
		for x: int in anchors[b]:
			if anchors[b][x] == "shaft":
				picks.append(x)
		var x: int
		if not picks.is_empty() and rng.randf() < 0.5:
			x = picks[rng.randi_range(0, picks.size() - 1)]
		else:
			var col: Array = cols[rng.randi_range(0, cols.size() - 1)]
			x = clampi((int(col[0]) + int(col[1])) / 2, lo.x + WALL + 3, hi.x - WALL - 3)
		anchors[a][x] = "shaft"
		anchors[b][x] = "shaft"
		shafts.append({"x": x, "top": floors[a], "bottom": floors[b] - 1, "bare": false, "across": floors[a]})
	# Shafts left bare: one side of each keeps its wall low, to catch with a jump.
	var bare_x: Dictionary = {}
	for sh: Dictionary in shafts:
		if sh.bare:
			bare_x[sh.x] = true
	var notched: Dictionary = {} ## bare shaft x -> true once one side is higher beside it
	var bumps: Dictionary = {} ## steps of rock on corridor floors
	for r: int in ur:
		var f: int = floors[r]
		var xs: Array = anchors[r].keys()
		xs.sort()
		var left_end: int = lo.x if anchors[r].has(lo.x) else maxi(lo.x + WALL, mini(int(xs[0]) - 12, int(xs[-1]) - 16))
		var right_end: int = hi.x if anchors[r].has(hi.x) else mini(hi.x - WALL, maxi(int(xs[-1]) + 12, left_end + 16))
		var ceil: Dictionary = {}
		for x in range(left_end, right_end + 1):
			ceil[x] = f - head
		if anchors[r].has(lo.x):
			for x in range(lo.x, lo.x + 3):
				ceil[x] = f - high
		if anchors[r].has(hi.x):
			for x in range(hi.x - 2, hi.x + 1):
				ceil[x] = f - high
		# A side door that needs an ability: what it gets past, past the doorway's own floor
		# (DOOR_REACH): dash, a pit of spikes too wide to jump; double jump, a wall too high for
		# one jump; grapple, a higher wall with a ring over it.
		var blocks: Array = [] ## {kind, xs (door side first), wall}
		var zone: Dictionary = {} ## door x -> [left x, right x] of what stands inside it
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
			zone[edge] = [mini(edge, edge + inward * far), maxi(edge, edge + inward * far)]
			if kind != "dash":
				for i in range(DOOR_REACH - 3, DOOR_REACH + width + 3):
					var x := edge + inward * i
					ceil[x] = mini(int(ceil.get(x, f - head)), f - wall - head - (3 if kind == "grapple" else 0))
			if kind == "grapple":
				hooks.append(Vector2i(edge + inward * (DOOR_REACH + 1), f - wall - 3))
		# The stretches between doors and shafts: on a long one, higher beside one end, then
		# a block hanging down; or a hall, higher in its middle; or a step of rock to hop.
		var marks: Array = [] ## [left x, right x, what]
		for x: int in xs:
			if anchors[r][x] == "door":
				if zone.has(x):
					marks.append([zone[x][0], zone[x][1], "door"])
				else:
					marks.append([x, x + 2, "door"] if x == lo.x else [x - 2, x, "door"])
			else:
				marks.append([x - 3, x + 3, "shaft"])
		var ends := [[left_end - 1, left_end - 1, "end"]]
		ends.append_array(marks)
		ends.append([right_end + 1, right_end + 1, "end"])
		for k in ends.size() - 1:
			var s: int = int(ends[k][1]) + 1
			var e: int = int(ends[k + 1][0]) - 1
			if e - s + 1 < 12:
				continue
			var pick := rng.randf()
			if pick < 0.2:
				continue
			if pick < 0.4:
				# A hall: its middle higher, two tiles in from each end.
				var up := rng.randi_range(3, 6)
				for x in range(s + 2, e - 1):
					ceil[x] = mini(int(ceil[x]), f - head - up)
				continue
			if pick < 0.55:
				# A step of rock, one tile high, to hop over; as much room over it.
				var w := rng.randi_range(3, mini(6, e - s - 5))
				var at := rng.randi_range(s + 2, e - 2 - w)
				for x in range(at, at + w):
					bumps[Vector2i(x, f - 1)] = true
					ceil[x] = mini(int(ceil[x]), f - head - 1)
				continue
			var left_what: String = ends[k][2]
			var right_what: String = ends[k + 1][2]
			var left_x: int = int(ends[k][0]) + 3
			var right_x: int = int(ends[k + 1][0]) + 3
			var at_left := left_what == "shaft" if left_what != right_what else rng.randf() < 0.5
			# Not both sides of a bare shaft higher: its walls would start out of a jump's reach.
			if at_left and left_what == "shaft" and bare_x.has(left_x) and notched.has(left_x):
				at_left = false
			if not at_left and right_what == "shaft" and bare_x.has(right_x) and notched.has(right_x):
				at_left = true
				if left_what == "shaft" and bare_x.has(left_x) and notched.has(left_x):
					continue
			if at_left and left_what == "shaft":
				notched[left_x] = true
			if not at_left and right_what == "shaft":
				notched[right_x] = true
			var notch := rng.randi_range(2, 4)
			for x in range(s, e + 1):
				var from_notch := (x - s) if at_left else (e - x)
				ceil[x] = f - high if from_notch < notch else f - gap
		for x: int in ceil:
			for y in range(int(ceil[x]), f):
				solid.erase(Vector2i(x, y))
		for b: Dictionary in blocks:
			var cells: Array = b.xs
			for i in cells.size():
				var x: int = cells[i]
				if b.kind == "dash":
					solid.erase(Vector2i(x, f))
					spikes.append(Vector2i(x, f))
				else:
					for y in range(f - int(b.wall), f):
						solid[Vector2i(x, y)] = true
	for c: Vector2i in bumps:
		solid[c] = true
	for sh: Dictionary in shafts:
		var x: int = sh.x
		for xx in range(x - 2, x + 3):
			for y in range(int(sh.top), int(sh.bottom) + 1):
				solid.erase(Vector2i(xx, y))
		if int(sh.across) >= 0:
			# The upper floor goes on past the shaft's mouth as a lip each side: the player
			# drops down the middle and jumps across it.
			solid[Vector2i(x - 2, int(sh.across))] = true
			solid[Vector2i(x + 2, int(sh.across))] = true
		if sh.get("hook", false):
			var hy := int(sh.bottom) + 1 - 7
			while hy > int(sh.top) + 1:
				hooks.append(Vector2i(x, hy))
				hy -= 7
		if not sh.bare:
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
