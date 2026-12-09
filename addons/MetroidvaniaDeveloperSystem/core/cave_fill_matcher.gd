@tool
class_name MDSCaveFillMatcher
extends RefCounted
## Picks what each layer of a cave made from a picture is painted with ([method pick]): the
## room's tileset fill whose tiles look most like the picture's rock for the Terrain, like its
## open space for the Background, like its foliage for the floors' decorations, and dark shapes
## in front when the picture has them. A fill's look is the mean color of its tiles
## ([method fill_color]). Where no tile looks close enough, tiles of the picture's own color are
## made (solid black rock for a black picture). Stamps come from the project's stamp sets: the
## category whose sprites look most like the picture's foliage.

## A Terrain or Background fill further than this from the picture's rock or open space
## ([method MDSMapImageImporter.color_distance]) gives way to tiles of the picture's own color.
const TERRAIN_MAX := 0.15
const BACKGROUND_MAX := 0.12
## A stamp category further than this from the picture's foliage isn't scattered.
const STAMPS_MAX := 0.3
## The least share of the picture its dark shapes in front, and its foliage, must cover to be
## painted.
const FOREGROUND_SHARE := 0.02
const FOLIAGE_SHARE := 0.004

## Tile and fill colors worked out: key -> Color.
static var _colors: Dictionary = {}
## Images of tile textures: texture instance id -> Image.
static var _images: Dictionary = {}
## The project's stamp sets (found once: [method stamp_sets]).
static var _stamp_sets: Array = []
static var _stamp_sets_found := false

## The mean color of a tile (its opaque pixels, tinted by its alternative's modulate), or a
## transparent color when it has no texture to read.
static func tile_color(ts: TileSet, sid: int, coords: Vector2i, alt := 0) -> Color:
	if not ts or sid < 0 or not ts.has_source(sid):
		return Color(0, 0, 0, 0)
	var key := [ts.get_instance_id(), sid, coords, alt]
	if _colors.has(key):
		return _colors[key]
	var col := Color(0, 0, 0, 0)
	var src := ts.get_source(sid) as TileSetAtlasSource
	if src and src.texture and src.has_tile(coords):
		var img := _image_of(src.texture)
		if img:
			var region := src.get_tile_texture_region(coords)
			var sum := Vector3.ZERO
			var weight := 0.0
			var step := maxi(1, maxi(region.size.x, region.size.y) / 12)
			for y in range(region.position.y, region.end.y, step):
				for x in range(region.position.x, region.end.x, step):
					if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
						continue
					var p := img.get_pixel(x, y)
					sum += Vector3(p.r, p.g, p.b) * p.a
					weight += p.a
			if weight > 0.0:
				var m := sum / weight
				col = Color(m.x, m.y, m.z)
				if src.has_alternative_tile(coords, alt):
					var mod := src.get_tile_data(coords, alt).modulate
					col = Color(col.r * mod.r, col.g * mod.g, col.b * mod.b)
	_colors[key] = col
	return col

static func _image_of(tex: Texture2D) -> Image:
	var id := tex.get_instance_id()
	if _images.has(id):
		return _images[id]
	var img := tex.get_image()
	if img:
		img = img.duplicate() as Image
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	_images[id] = img
	return img

## Forgets the colors worked out (a tileset's sheets changed).
static func clear_cache() -> void:
	_colors.clear()
	_images.clear()
	_stamp_sets.clear()
	_stamp_sets_found = false

## The project's stamp sets ([method MDSStampSet.find_in_project]), looked for once.
static func stamp_sets() -> Array:
	if not _stamp_sets_found:
		_stamp_sets = MDSStampSet.find_in_project()
		_stamp_sets_found = true
	return _stamp_sets

## The mean color of [param stamp_set]'s sprites in [param category] (a few of them).
static func stamp_color(stamp_set: MDSStampSet, category: String) -> Color:
	var key := [stamp_set.get_instance_id(), "stamps", category]
	if _colors.has(key):
		return _colors[key]
	var col := Color(0, 0, 0, 0)
	var img := _image_of(stamp_set.texture) if stamp_set.texture else null
	if img:
		var sum := Vector3.ZERO
		var weight := 0.0
		for i in stamp_set.indices(category).slice(0, 6):
			var region := Rect2i(stamp_set.regions[i])
			var step := maxi(1, maxi(region.size.x, region.size.y) / 16)
			for y in range(region.position.y, region.end.y, step):
				for x in range(region.position.x, region.end.x, step):
					if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
						continue
					var p := img.get_pixel(x, y)
					sum += Vector3(p.r, p.g, p.b) * p.a
					weight += p.a
		if weight > 0.0:
			var m := sum / weight
			col = Color(m.x, m.y, m.z)
	_colors[key] = col
	return col

## The stamps (as [method MDSRoomPainter.generate_cave]'s "stamps" fill) whose sprites look most
## like [param want], from [param sets] (default: the project's); empty when none is within
## [constant STAMPS_MAX].
static func nearest_stamps(want: Color, sets: Array = []) -> Dictionary:
	if sets.is_empty():
		sets = stamp_sets()
	var best: Dictionary = {}
	var best_d := STAMPS_MAX
	for st: MDSStampSet in sets:
		if not st or not st.texture:
			continue
		for cat in st.get_categories():
			var c := stamp_color(st, cat)
			if c.a <= 0.0:
				continue
			var d := MDSMapImageImporter.color_distance(c, want)
			if d <= best_d:
				best_d = d
				best = {"set": st, "category": cat, "group": "StampsFront", "scale": 1.0, "random": true}
	return best

## The mean color of [param fill]'s tiles in [param painter]'s tileset (see
## [method MDSRoomPainter.paint_fill]): a terrain's, a kind's, a solid color. Transparent when
## it has no tiles to look at.
static func fill_color(painter: MDSRoomPainter, fill: Dictionary) -> Color:
	var ts := painter.tile_set
	match str(fill.get("type", "")):
		"color":
			return fill.get("color", Color.BLACK)
		"terrain":
			var key := [ts.get_instance_id(), "terrain", int(fill.get("set", 0)), int(fill.get("terrain", 0))]
			if _colors.has(key):
				return _colors[key]
			var tiles: Array = []
			for i in ts.get_source_count():
				var sid := ts.get_source_id(i)
				var src := ts.get_source(sid) as TileSetAtlasSource
				if not src:
					continue
				for t in src.get_tiles_count():
					var coords := src.get_tile_id(t)
					var td := src.get_tile_data(coords, 0)
					if td.terrain_set == int(fill.get("set", 0)) and td.terrain == int(fill.get("terrain", 0)):
						tiles.append([sid, coords])
					if tiles.size() >= 16:
						break
			var col := _mean(ts, tiles)
			_colors[key] = col
			return col
		"kind":
			return _mean(ts, painter.get_decor_tiles().get(str(fill.get("kind", "")), []).slice(0, 8))
	return Color(0, 0, 0, 0)

static func _mean(ts: TileSet, tiles: Array) -> Color:
	var sum := Vector3.ZERO
	var n := 0
	for t: Array in tiles:
		var c := tile_color(ts, t[0], t[1])
		if c.a > 0.0:
			sum += Vector3(c.r, c.g, c.b)
			n += 1
	if n == 0:
		return Color(0, 0, 0, 0)
	var m := sum / n
	return Color(m.x, m.y, m.z)

## The fill of [param candidates] nearest in color to [param want]: [fill, distance] ([null, INF]
## when none has tiles to look at).
static func nearest(painter: MDSRoomPainter, candidates: Array, want: Color) -> Array:
	var best: Variant = null
	var best_d := INF
	for f: Dictionary in candidates:
		var c := fill_color(painter, f)
		if c.a <= 0.0:
			continue
		var d := MDSMapImageImporter.color_distance(c, want)
		if d < best_d:
			best = f
			best_d = d
	return [best, best_d]

## What each layer of a cave made from [param read] is painted with, from [param painter]'s
## tileset: {fills (as [method MDSRoomPainter.generate_cave] takes them), options (background,
## decor, foreground, stamps, paths, parts: on or off), distances (layer -> how far its fill's
## color is from the picture's)}. Stamps are scattered when the picture has foliage: the
## project's category that looks most like it, else [param stamps] ({set, category...}).
static func pick(read: MDSCaveImageRead, painter: MDSRoomPainter, stamps: Dictionary = {}) -> Dictionary:
	var C := MDSCaveImageReader.Class
	var rock_color: Color = read.colors.get(C.ROCK, read.colors.get(C.FOREGROUND, Color(0.42, 0.44, 0.48)))
	var open_color: Color = read.colors.get(C.OPEN, Color(0.1, 0.12, 0.14))
	var fills := {"paths": true, "parts": true}
	var options := {"background": true, "decor": false, "foreground": false, "stamps": false, "paths": true, "parts": true}
	var distances: Dictionary = {}
	var terrains: Array = []
	for t: Array in painter.get_terrains():
		terrains.append({"type": "terrain", "set": t[0], "terrain": t[1]})
	var kinds: Array = []
	for k in painter.get_decor_tiles():
		kinds.append({"type": "kind", "kind": k})
	# Terrain: a terrain (its edges autotile), else tiles of the rock's own color.
	var t_pick := nearest(painter, terrains, rock_color)
	if t_pick[0] != null and float(t_pick[1]) <= TERRAIN_MAX:
		fills.terrain = t_pick[0]
		distances.terrain = t_pick[1]
	else:
		fills.terrain = {"type": "color", "color": rock_color}
		distances.terrain = 0.0
	# Background: the closest kind or other terrain, else the open space's own color.
	var back: Array = kinds.duplicate()
	for f: Dictionary in terrains:
		if f != fills.terrain:
			back.append(f)
	var b_pick := nearest(painter, back, open_color)
	if b_pick[0] != null and float(b_pick[1]) <= BACKGROUND_MAX:
		fills.background = b_pick[0]
		distances.background = b_pick[1]
	else:
		fills.background = {"type": "color", "color": open_color}
		distances.background = 0.0
	# Dark shapes in front.
	if float(read.shares.get(C.FOREGROUND, 0.0)) >= FOREGROUND_SHARE:
		fills.foreground = {"type": "color", "color": read.colors.get(C.FOREGROUND, Color("#03070a"))}
		options.foreground = true
		distances.foreground = 0.0
	# Foliage: the floors' decorations of the kind closest to it, and stamps along them.
	if float(read.shares.get(C.FOLIAGE, 0.0)) >= FOLIAGE_SHARE:
		var plants := kinds.filter(func(f: Dictionary) -> bool: return f.kind != "foliage")
		var d_pick := nearest(painter, plants if not plants.is_empty() else kinds, read.colors.get(C.FOLIAGE, Color(0.3, 0.6, 0.35)))
		if d_pick[0] != null:
			fills.decor = d_pick[0]
			distances.decor = d_pick[1]
			options.decor = true
		var by_color := nearest_stamps(read.colors.get(C.FOLIAGE, Color(0.3, 0.6, 0.35)))
		if not by_color.is_empty():
			fills.stamps = by_color
			options.stamps = true
		elif stamps.get("set") is MDSStampSet:
			fills.stamps = stamps
			options.stamps = true
	return {"fills": fills, "options": options, "distances": distances}
