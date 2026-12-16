@tool
class_name MDSRoomLooks
extends RefCounted
## Which tiles each generated room is painted with, from its area's Tiles (see
## [member MDSStyleProfile.looks]): a look picked for each room from the area's looks, by their
## weights, so the rooms of an area don't all look the same; rooms joined by a door get different
## looks where the area has enough of them. A room's own [code]look[/code] value (an index into
## the area's looks, see [method MDSWorld.set_room_value]) picks its look by hand.
##
## On top of the look, Generate cave paints an accent terrain on a share of the room's blocks and a
## frame terrain on its walls, ceiling and floor (see [method MDSRoomPainter.generate_cave]), and a
## few rules keep rooms from looking ugly: the frame is the same in every room of the area, the
## accent is never the room's own look, and the background behind the rock stays as the room's
## fills give it, darker than the rock.
##
## Plain data, no editor needed.
## [codeblock]
## var fills := MDSRoomLooks.fills_for(world, "Ruins_03", profile)
## # {terrain: {type, set, terrain}, room_looks: {accent, share, frame}, room_tileset: path}
## [/codeblock]

## The fills key [method fills_for] puts the accent and frame under, for Generate cave.
const KEY := "room_looks"
## The fills key of the tileset path new room scenes of the area paint with.
const TILESET_KEY := "room_tileset"
## The fills key that says the room's tiles are made solid ([method make_solid]).
const SOLID_KEY := "solid_tiles"
## The room value that picks a room's look by hand: an index into its area's looks.
const ROOM_VALUE := "look"

## The look of each room of [param area] ([param profile]'s [member MDSStyleProfile.looks]): room
## id -> index into the looks. The rooms are taken in order of their ids; each gets a look by the
## looks' weights, from a number of its id (the same world picks the same looks), leaving out the
## looks of rooms already picked that a door joins it to while any are left. A room's own
## [constant ROOM_VALUE] keeps its look. Empty when the profile has no looks.
static func pick(world: MDSWorld, area: String, profile: MDSStyleProfile) -> Dictionary:
	var out: Dictionary = {}
	var looks: Array = profile.looks if profile else []
	if looks.is_empty():
		return out
	var ids := world.get_area_rooms(area)
	ids.sort()
	# Hand-picked looks first, so the rooms beside them steer clear of them.
	for id in ids:
		var own: Variant = world.get_room_value(id, ROOM_VALUE, null)
		if (own is int or own is float) and int(own) >= 0 and int(own) < looks.size():
			out[id] = int(own)
	for id in ids:
		if out.has(id):
			continue
		var near: Dictionary = {}
		for other in neighbours(world, id):
			if out.has(other):
				near[out[other]] = true
		var allowed: Array[int] = []
		for i in looks.size():
			if not near.has(i):
				allowed.append(i)
		if allowed.is_empty():
			for i in looks.size():
				allowed.append(i)
		out[id] = _weighted(looks, allowed, int(hash("mds_room_look:%s:%s" % [area, id]) & 0x7fffffff))
	return out

## The rooms a door of room [param id] leads to.
static func neighbours(world: MDSWorld, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var gates: Dictionary = world.get_gates(id)
	for g: String in gates:
		var to := str((gates[g] as Dictionary).get("to", ""))
		if not to.is_empty() and to != id and not to in out:
			out.append(to)
	return out

## The fills for room [param id] that paint it in its look ([param profile] its area's): {terrain:
## {type "terrain", set, terrain}, [constant KEY]: {accent, share, frame}, [constant TILESET_KEY]:
## path, background: the back wall's terrain}, the parts the profile has. Empty when the profile has no Tiles.
static func fills_for(world: MDSWorld, id: String, profile: MDSStyleProfile) -> Dictionary:
	var out: Dictionary = {}
	if not profile:
		return out
	if not profile.room_tileset.is_empty():
		out[TILESET_KEY] = profile.room_tileset
	var look: Dictionary = {}
	if not profile.looks.is_empty():
		var picks := pick(world, world.get_room_area(id), profile)
		look = profile.looks[int(picks.get(id, 0))]
		out["terrain"] = {"type": "terrain", "set": int(look.get("set", 0)), "terrain": int(look.get("terrain", 0))}
	var extra: Dictionary = {}
	if not profile.accent.is_empty() and profile.accent_share > 0.0 and not same(profile.accent, look):
		extra["accent"] = terrain_of(profile.accent)
		extra["share"] = profile.accent_share
	if not profile.frame.is_empty():
		extra["frame"] = terrain_of(profile.frame)
	if not extra.is_empty():
		out[KEY] = extra
	if not profile.back.is_empty():
		out["background"] = {"type": "terrain", "set": int(profile.back.get("set", 0)), "terrain": int(profile.back.get("terrain", 0))}
	if profile.solid_tiles and (out.has("terrain") or out.has(KEY)):
		out[SOLID_KEY] = true
	return out

## The terrains ({set, terrain}) the fills [param fills] ([method fills_for]) paint the rock with:
## the look, the accent and the frame.
static func rock_terrains(fills: Dictionary) -> Array:
	var out: Array = []
	if fills.get("terrain") is Dictionary:
		out.append(terrain_of(fills.terrain))
	var extra: Dictionary = fills.get(KEY, {}) if fills.get(KEY) is Dictionary else {}
	for k in ["accent", "frame"]:
		if extra.get(k) is Dictionary and not (extra[k] as Dictionary).is_empty():
			var t := terrain_of(extra[k])
			if not t in out:
				out.append(t)
	return out

## Gives every tile of [param tile_set] whose terrain is one of [param terrains] ({set, terrain})
## a full-tile collision shape when it has none, on the tileset's first physics layer (made when
## there is none). Tiles with a shape of their own keep it. Returns how many tiles got one.
static func make_solid(tile_set: TileSet, terrains: Array) -> int:
	if not tile_set or terrains.is_empty():
		return 0
	var changed := 0
	for i in tile_set.get_source_count():
		var src := tile_set.get_source(tile_set.get_source_id(i)) as TileSetAtlasSource
		if not src:
			continue
		for t in src.get_tiles_count():
			var c := src.get_tile_id(t)
			for ai in src.get_alternative_tiles_count(c):
				var td := src.get_tile_data(c, src.get_alternative_tile_id(c, ai))
				if td.terrain_set < 0 or td.terrain < 0 or not {"set": td.terrain_set, "terrain": td.terrain} in terrains:
					continue
				if tile_set.get_physics_layers_count() == 0:
					tile_set.add_physics_layer()
				if td.get_collision_polygons_count(0) > 0:
					continue
				var half := Vector2(src.texture_region_size * src.get_tile_size_in_atlas(c)) / 2.0
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]))
				changed += 1
	return changed

## Sets [param profile]'s Tiles from [param tiles] ({room_tileset, looks, accent, accent_share,
## frame}; the keys it has).
static func apply(profile: MDSStyleProfile, tiles: Dictionary) -> void:
	if tiles.has("room_tileset"):
		profile.room_tileset = str(tiles.room_tileset)
	if tiles.get("looks") is Array:
		profile.looks = (tiles.looks as Array).duplicate(true)
	if tiles.get("accent") is Dictionary:
		profile.accent = (tiles.accent as Dictionary).duplicate(true)
	if tiles.has("accent_share"):
		profile.accent_share = clampf(float(tiles.accent_share), 0.0, 1.0)
	if tiles.get("frame") is Dictionary:
		profile.frame = (tiles.frame as Dictionary).duplicate(true)
	if tiles.get("back") is Dictionary:
		profile.back = (tiles.back as Dictionary).duplicate(true)
	if tiles.has("solid"):
		profile.solid_tiles = bool(tiles.solid)

## [param profile]'s Tiles as [method apply] takes them.
static func tiles_of(profile: MDSStyleProfile) -> Dictionary:
	return {"room_tileset": profile.room_tileset, "looks": profile.looks.duplicate(true), "accent": profile.accent.duplicate(true),
		"accent_share": profile.accent_share, "frame": profile.frame.duplicate(true), "back": profile.back.duplicate(true), "solid": profile.solid_tiles}

## {set, terrain} of a look or terrain entry, as ints.
static func terrain_of(entry: Dictionary) -> Dictionary:
	return {"set": int(entry.get("set", 0)), "terrain": int(entry.get("terrain", 0))}

## Whether two looks or terrain entries are the same terrain.
static func same(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	return int(a.get("set", 0)) == int(b.get("set", 0)) and int(a.get("terrain", 0)) == int(b.get("terrain", 0))

## A short line for [param tiles] ({room_tileset, looks, accent, frame}): "3 looks, accent Pale
## shell, frame Mossy stone"; "World's tiles" when it picks no looks.
static func summary(tiles: Dictionary) -> String:
	var looks: Array = tiles.get("looks", [])
	if looks.is_empty():
		return "World's tiles"
	var parts: PackedStringArray = ["%d look%s" % [looks.size(), "" if looks.size() == 1 else "s"]]
	var accent: Dictionary = tiles.get("accent", {})
	var frame: Dictionary = tiles.get("frame", {})
	if not accent.is_empty():
		parts.append("accent %s" % str(accent.get("name", "")))
	if not frame.is_empty():
		parts.append("frame %s" % str(frame.get("name", "")))
	if not bool(tiles.get("solid", true)):
		parts.append("collision as the tileset says")
	return ", ".join(parts)

## The cells Generate cave paints with the accent and the frame, of a room's rock [param solid]
## in its box [param lo] to [param hi]: {frame: cells within [param wall] tiles of the box's edge
## (or outside [param inside]), accent: the cells of a share of [param blocks] (each an Array of
## cells; none given: the pieces of rock that stand free of the frame, not touching it)}. [param share] of the blocks, picked
## with [param rng], at least one when there are blocks and the share isn't 0.
static func cells(solid: Dictionary, inside: Dictionary, lo: Vector2i, hi: Vector2i, blocks: Array, share: float, rng: RandomNumberGenerator, wall := 2) -> Dictionary:
	var frame: Array[Vector2i] = []
	var in_frame: Dictionary = {}
	var rest: Dictionary = {}
	for c: Vector2i in solid:
		if c.x < lo.x + wall or c.x > hi.x - wall or c.y < lo.y + wall or c.y > hi.y - wall or not inside.has(c):
			frame.append(c)
			in_frame[c] = true
		else:
			rest[c] = true
	var pieces: Array = blocks
	if pieces.is_empty():
		pieces = _pieces(rest).filter(func(piece: Array) -> bool:
			for c: Vector2i in piece:
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if in_frame.has(c + d):
						return false
			return true)
	var accent: Array[Vector2i] = []
	if share > 0.0 and not pieces.is_empty():
		var order: Array = range(pieces.size())
		for i in range(order.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t: Variant = order[i]
			order[i] = order[j]
			order[j] = t
		var count := clampi(roundi(pieces.size() * share), 1, pieces.size())
		for k in count:
			for c: Vector2i in pieces[order[k]]:
				if rest.has(c):
					accent.append(c)
	return {"frame": frame, "accent": accent}

## The 4-connected pieces of [param cells].
static func _pieces(cells_left: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for start: Vector2i in cells_left:
		if seen.has(start):
			continue
		var piece: Array[Vector2i] = []
		var queue: Array[Vector2i] = [start]
		seen[start] = true
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			piece.append(c)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n := c + d
				if cells_left.has(n) and not seen.has(n):
					seen[n] = true
					queue.append(n)
		out.append(piece)
	return out

static func _weighted(looks: Array, allowed: Array[int], number: int) -> int:
	var total := 0
	for i in allowed:
		total += clampi(int((looks[i] as Dictionary).get("weight", 1)), 1, 5)
	var roll := number % maxi(total, 1)
	for i in allowed:
		roll -= clampi(int((looks[i] as Dictionary).get("weight", 1)), 1, 5)
		if roll < 0:
			return i
	return allowed[0]
