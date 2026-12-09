@tool
class_name MDSCaveFromImage
extends RefCounted
## A room's cave made from a picture of a cave ([MDSCaveImageReader]), as a style of
## [method MDSRoomPainter.generate_cave]: the picture's rock in the room ("match"), or new caves
## with its feel ("variation": [MDSCaveSkeleton] rooms made to fit a profile of the picture's
## cave, [method MDSCaveImageRead.profile]). Everything Generate cave does after the rock
## (doorways, paths between the gates, ledges up them, fills, decorations, stamps, hazards) is
## done to it as to any cave, so the room stays playable.
##
## [param cave] keys:
## - [code]image[/code]: an [MDSCaveImageReader] holding the picture, or
## - [code]image_path[/code]: the picture's file, read with [code]image_options[/code]
##   ({kind, rock_side, threshold, overrides (color index -> class)}): kept between rooms;
## - [code]image_mode[/code]: "match" (default) or "variation";
## - [code]image_fit[/code]: [enum MDSCaveImageReader.Fit] (default CONTAIN);
## - [code]roughness[/code]: match: 0 to 1, how much the rock's edges are roughened (0: as read);
## - [code]tries[/code]: variation: rooms made to find the closest to the picture (default 8).

const MODES: PackedStringArray = ["match", "variation"]
# l10n: text
const MODE_NAMES: PackedStringArray = ["Match the picture", "New variation (same feel)"]

## Pictures read from files: key (path, options) -> {time (the file's modified time), reader}.
static var _cache: Dictionary = {}

static func wanted(cave: Dictionary) -> bool:
	return cave.get("image") is MDSCaveImageReader or not str(cave.get("image_path", "")).is_empty()

## The reader of [param cave]'s picture (null when it can't be read).
static func reader_for(cave: Dictionary) -> MDSCaveImageReader:
	if cave.get("image") is MDSCaveImageReader:
		return cave.image
	var path := str(cave.get("image_path", ""))
	if path.is_empty():
		return null
	var options: Dictionary = cave.get("image_options", {})
	var key := "%s|%s" % [path, var_to_str(options)]
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path
	if not FileAccess.file_exists(abs_path):
		return null
	var time := FileAccess.get_modified_time(abs_path)
	var hit: Variant = _cache.get(key)
	if hit is Dictionary and int(hit.time) == time:
		return hit.reader
	var reader := MDSCaveImageReader.new()
	apply_options(reader, options)
	if reader.load_image(path) != OK:
		return null
	_cache[key] = {"time": time, "reader": reader}
	return reader

## Sets [param reader]'s options from [param options] ({kind, rock_side, threshold, overrides}).
static func apply_options(reader: MDSCaveImageReader, options: Dictionary) -> void:
	reader.kind = int(options.get("kind", MDSCaveImageReader.Kind.AUTO)) as MDSCaveImageReader.Kind
	reader.rock_side = int(options.get("rock_side", MDSCaveImageReader.RockSide.AUTO)) as MDSCaveImageReader.RockSide
	reader.threshold = float(options.get("threshold", -1.0))
	reader.class_overrides = {}
	var overrides: Variant = options.get("overrides", {})
	if overrides is Dictionary:
		for k in overrides:
			reader.class_overrides[int(k)] = int(overrides[k])

## [param reader]'s options, as [method apply_options] takes them.
static func options_of(reader: MDSCaveImageReader) -> Dictionary:
	return {"kind": reader.kind, "rock_side": reader.rock_side, "threshold": reader.threshold, "overrides": reader.class_overrides.duplicate()}

## The picture of [param cave] laid over the box [param lo] to [param hi].
static func read_for(cave: Dictionary, inside: Dictionary, lo: Vector2i, hi: Vector2i) -> MDSCaveImageRead:
	var reader := reader_for(cave)
	if not reader:
		return null
	return reader.read(inside, lo, hi, int(cave.get("image_fit", MDSCaveImageReader.Fit.CONTAIN)) as MDSCaveImageReader.Fit)

## The rock of the room, as [method MDSCaveShapes.rock] returns it. A picture that can't be read
## leaves the room open (rock only outside its shape), with a warning.
static func rock(inside: Dictionary, lo: Vector2i, hi: Vector2i, cave: Dictionary, rng: RandomNumberGenerator, tall := 4, step := 4) -> Dictionary:
	var read := read_for(cave, inside, lo, hi)
	if not read:
		push_warning("MDS: the cave's picture %s can't be read; the room is left open." % str(cave.get("image_path", "")))
		var out: Dictionary = {}
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				if not inside.has(Vector2i(x, y)):
					out[Vector2i(x, y)] = true
		return out
	if str(cave.get("image_mode", "match")) == "variation":
		var sk := {"shape": "skeleton", "style": "cave", "profile": read.profile(), "tries": clampi(int(cave.get("tries", 8)), 1, 64),
			"variance": float(cave.get("variance", 1.0))}
		if cave.has("parts"):
			sk["parts"] = cave.parts
		return MDSCaveSkeleton.rock(inside, lo, hi, sk, rng, tall, step)
	var solid := read.to_solid()
	var rough := clampf(float(cave.get("roughness", 0.0)), 0.0, 1.0)
	if rough > 0.0:
		roughen(solid, inside, rough, rng)
	return solid

## Roughens the rock's edges in [param inside]: cells on an edge turn (rock to open, open to
## rock) where seeded noise says, more of them with [param amount] (0 to 1).
static func roughen(solid: Dictionary, inside: Dictionary, amount: float, rng: RandomNumberGenerator) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.25
	var flips: Array[Vector2i] = []
	for c: Vector2i in inside:
		var rock := solid.has(c)
		var edge := false
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if solid.has(c + d) != rock:
				edge = true
				break
		if edge and (nz.get_noise_2d(c.x, c.y) * 0.5 + 0.5) < amount * 0.6:
			flips.append(c)
	for c in flips:
		if solid.has(c):
			solid.erase(c)
		else:
			solid[c] = true

# --- What else the picture shows -----------------------------------------------------------------

## What else a cave made from a picture takes from it, each on unless [code]image_layers[/code]
## turns it off ({key: false}):
## - "blend": the Background colored as the picture's open space is where each cell is (its
##   colors smoothed, a few shades: [method MDSCaveImageReader.field_color]),
## - "platforms": the platforms floating in the open made round shapes in the rock's color
##   (match only),
## - "hazards": spikes where the picture shows them (match), or as many as it shows (variation),
## - "fog": fog in the picture's smoke and haze (Background effects),
## - "motes": its floating lights: embers, or fireflies (Foreground effects),
## - "parallax": a parallax background in its colors: its open space's top and bottom, cave rock
##   in its shades, its fog.
const LAYERS: PackedStringArray = ["blend", "platforms", "hazards", "fog", "motes", "parallax"]
# l10n: text
const LAYER_NAMES: PackedStringArray = ["Blended background", "Round platforms", "Spikes", "Fog", "Floating lights", "Parallax background"]
## The metadata of what a picture put in a room (round platforms, effects, parallax): made again
## each time, the rest left alone.
const PICTURE_META := &"mds_from_picture"
## The most shades a blended background is painted in.
const BLEND_SHADES := 20
## How see-through a blended background is over a parallax background (1: not at all).
const BLEND_ALPHA_OVER_PARALLAX := 0.8

## What [param read] shows of [constant LAYERS] (key -> bool): a blended background and a
## parallax always, the rest when the picture has them (round platforms only for its own cave).
static func detected_layers(read: MDSCaveImageRead, variation := false) -> Dictionary:
	return {
		"blend": true,
		"platforms": read != null and not read.platforms.is_empty() and not variation,
		"hazards": read != null and read.spike_share >= 0.005,
		"fog": read != null and not read.fog.is_empty(),
		"motes": read != null and not read.motes.is_empty(),
		"parallax": true,
	}

static func is_variation(cave: Dictionary) -> bool:
	return str(cave.get("image_mode", "match")) == "variation"

## Whether [param cave] takes [param key] ([constant LAYERS]) from its picture.
static func layer_on(cave: Dictionary, key: String) -> bool:
	var layers: Variant = cave.get("image_layers", {})
	return not (layers is Dictionary) or bool(layers.get(key, true))

## How many spikes new caves get for a picture: "none", "few", "some" or "many" (see
## [constant MDSRoomHazards.LEVELS]), by how much of its open space shows spikes.
static func hazard_level(read: MDSCaveImageRead) -> String:
	if read.spike_share < 0.005:
		return "none"
	if read.spike_share < 0.03:
		return "few"
	return "some" if read.spike_share < 0.08 else "many"

## The standing cells (open, rock under them) the picture shows spikes on or just over.
static func spike_floors(read: MDSCaveImageRead, solid: Dictionary, inside: Dictionary) -> Array:
	var out: Array = []
	if read.spikes.is_empty():
		return out
	for c: Vector2i in inside:
		if solid.has(c) or not solid.has(c + Vector2i.DOWN):
			continue
		if read.spiked(c) or read.spiked(c + Vector2i.UP):
			out.append(c)
	return out

## Puts in what else the picture shows (see [constant LAYERS]), after
## [method MDSRoomPainter.generate_cave] made the cave: [param solid] its rock, [param inside]
## its cells, [param lo] to [param hi] its box. What an earlier picture put in is taken out
## first; with [code]image_replace[/code], the room's stamps and effects too.
static func dress(painter: MDSRoomPainter, read: MDSCaveImageRead, cave: Dictionary, inside: Dictionary, solid: Dictionary, lo: Vector2i, hi: Vector2i, fills: Dictionary, rng: RandomNumberGenerator) -> void:
	clear_items(painter, bool(cave.get("image_replace", false)))
	var room := painter.cell_rect("Terrain", lo).merge(painter.cell_rect("Terrain", hi))
	var parallax := layer_on(cave, "parallax")
	if layer_on(cave, "blend"):
		if MDSCaveRockShapes.wanted(cave, read):
			# One smooth picture, no square tiles.
			MDSCaveRockShapes.background(painter, read, lo, hi, BLEND_ALPHA_OVER_PARALLAX if parallax else 1.0)
		else:
			blend_background(painter, read, BLEND_ALPHA_OVER_PARALLAX if parallax else 1.0)
	if layer_on(cave, "platforms") and not is_variation(cave):
		round_platforms(painter, read, solid, rock_color(painter, read, fills), rng)
	if layer_on(cave, "fog") and not read.fog.is_empty():
		var fx := painter.add_effect("fog", room.get_center(), {"color": read.fog.color, "density": float(read.fog.density)})
		_place_effect(fx, room, MDSEnvironmentEffect.Depth.BACKGROUND)
	if layer_on(cave, "motes") and not read.motes.is_empty():
		var fx := painter.add_effect(motes_effect(read.motes.color), room.get_center(), motes_settings(read.motes))
		_place_effect(fx, room, MDSEnvironmentEffect.Depth.FOREGROUND)
	if parallax:
		var bg := MDSEnvironment.create("parallax") as MDSParallaxBackground
		if bg:
			bg.name = "PictureParallax"
			bg.layers_solid = false
			bg.foreground = MDSParallaxBackground.Foreground.NONE
			bg.preset = MDSParallaxBackground.Preset.CUSTOM
			bg.layers = parallax_layers(read)
			painter.add_item(bg, MDSRoomPainter.EFFECTS_GROUP)
			_place_effect(bg, room, -1)

## Takes out what a picture put in a room before; with [param everything], its stamps and
## effects too. Stamps a generation scattered stay: the generation itself replaces them (and
## they may be the ones just scattered).
static func clear_items(painter: MDSRoomPainter, everything := false) -> void:
	for g in ["Freeform", "FreeformFront", MDSRoomPainter.EFFECTS_GROUP, MDSRoomPainter.PICTURES_GROUP]:
		for node in painter.items(g):
			if node.has_meta(PICTURE_META) or (everything and g == MDSRoomPainter.EFFECTS_GROUP and node is MDSEnvironmentEffect):
				painter.remove_item(node)
	if everything:
		for g in MDSRoomPainter.STAMP_GROUPS:
			for node in painter.items(g):
				if not node.has_meta(MDSRoomPainter.GENERATED_META):
					painter.remove_item(node)

static func _place_effect(fx: MDSEnvironmentEffect, room: Rect2, depth: int) -> void:
	if not fx:
		return
	fx.fit_room = true
	fx.fit_to(room.grow(MDSEnvironment.ROOM_MARGIN))
	if depth >= 0:
		fx.depth = depth as MDSEnvironmentEffect.Depth
	fx.set_meta(PICTURE_META, true)
	fx.set_meta(MDSRoomPainter.GENERATED_META, true)

## The rock's color: the Terrain fill's ([method MDSCaveFillMatcher.fill_color]), else the picture's.
static func rock_color(painter: MDSRoomPainter, read: MDSCaveImageRead, fills: Dictionary) -> Color:
	var f: Dictionary = fills.get("terrain", {})
	var c := MDSCaveFillMatcher.fill_color(painter, f) if not f.is_empty() else Color(0, 0, 0, 0)
	if c.a <= 0.0:
		c = read.colors.get(MDSCaveImageReader.Class.ROCK, Color(0.05, 0.06, 0.06))
	return Color(c, 1.0)

## Repaints the Background's tiles in the picture's open-space colors where each is (a few
## shades, [constant BLEND_SHADES], so the tileset gets few new tiles), [param alpha] see-through.
static func blend_background(painter: MDSRoomPainter, read: MDSCaveImageRead, alpha := 1.0) -> void:
	var layer: TileMapLayer = painter.layers["Background"]
	var cells := layer.get_used_cells()
	if cells.is_empty():
		return
	var want: Array[Color] = []
	for c in cells:
		want.append(read.color_at(c, read.colors.get(MDSCaveImageReader.Class.OPEN, Color(0.1, 0.12, 0.14))))
	var shades := shades_of(want, BLEND_SHADES)
	var tiles: Array = []
	for sh: Color in shades:
		tiles.append(painter.color_tile(Color(sh, alpha)))
	for k in cells.size():
		var t: Array = tiles[nearest_shade(shades, want[k])]
		layer.set_cell(cells[k], t[0], t[1], t[2])
	painter.dirty = true

## Up to [param count] colors standing for [param colors] (k-means, started from colors spread
## by brightness), each rounded to 8 bits.
static func shades_of(colors: Array[Color], count: int) -> Array[Color]:
	var sorted := colors.duplicate()
	sorted.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var centers: Array[Color] = []
	var k := mini(count, sorted.size())
	for i in k:
		centers.append(sorted[int((i + 0.5) * sorted.size() / k)])
	for it in 6:
		var sums: Array[Vector3] = []
		var counts: Array[int] = []
		for i in k:
			sums.append(Vector3.ZERO)
			counts.append(0)
		for c: Color in colors:
			var j := nearest_shade(centers, c)
			sums[j] += Vector3(c.r, c.g, c.b)
			counts[j] += 1
		for i in k:
			if counts[i] > 0:
				var m := sums[i] / counts[i]
				centers[i] = Color(m.x, m.y, m.z)
	var out: Array[Color] = []
	for c in centers:
		var q := Color8(roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0))
		if not q in out:
			out.append(q)
	return out

static func nearest_shade(shades: Array[Color], c: Color) -> int:
	var best := 0
	var best_d := INF
	for i in shades.size():
		var d := Vector3(shades[i].r - c.r, shades[i].g - c.g, shades[i].b - c.b).length_squared()
		if d < best_d:
			best = i
			best_d = d
	return best

## The platforms floating in the open: their Terrain tiles made a round shape each (an
## [MDSFreeform], solid, in [param color]). Their cells stay rock for the paths' checks.
static func round_platforms(painter: MDSRoomPainter, read: MDSCaveImageRead, solid: Dictionary, color: Color, rng: RandomNumberGenerator) -> int:
	var terrain: TileMapLayer = painter.layers["Terrain"]
	var style := MDSDrawingTracer.solid_style(color, MDSDrawingTracer.Layer.TERRAIN)
	style.display_name = "Picture rock #%s" % color.to_html(false)
	var made := 0
	for cells: Array in read.platforms:
		var mine: Array[Vector2i] = []
		for c: Vector2i in cells:
			if solid.has(c) and terrain.get_cell_source_id(c) != -1:
				mine.append(c)
		if mine.is_empty():
			continue
		var r := painter.cell_rect("Terrain", mine[0])
		for c in mine:
			r = r.merge(painter.cell_rect("Terrain", c))
			terrain.erase_cell(c)
			painter.layers["Decor"].erase_cell(c)
		var f := painter.add_freeform(platform_outline(r), style)
		f.smooth = true
		f.edge_clumps = false
		f.seed_value = rng.randi() % 100000
		f.name = "PicturePlatform%d" % (made + 1)
		f.set_meta(PICTURE_META, true)
		f.set_meta(MDSRoomPainter.GENERATED_META, true)
		made += 1
	if made > 0:
		painter.dirty = true
	return made

## A platform's outline in box [param r]: a flat top, rounded ends, its underside tapering.
static func platform_outline(r: Rect2) -> PackedVector2Array:
	var inset := minf(r.size.x * 0.18, r.size.y * 0.6)
	var mid := r.position.y + r.size.y * 0.45
	return PackedVector2Array([
		Vector2(r.position.x + inset * 0.5, r.position.y),
		Vector2(r.end.x - inset * 0.5, r.position.y),
		Vector2(r.end.x, mid),
		Vector2(r.end.x - inset, r.end.y),
		Vector2(r.position.x + inset, r.end.y),
		Vector2(r.position.x, mid),
	])

## The effect id for floating lights of [param color]: warm ones are embers, the rest fireflies.
static func motes_effect(color: Color) -> String:
	var hue := color.h * 360.0
	return "embers" if color.s > 0.25 and (hue < 55.0 or hue >= 330.0) else "fireflies"

## The settings of [method motes_effect]'s effect for [param motes] ({color, density}).
static func motes_settings(motes: Dictionary) -> Dictionary:
	var c: Color = motes.color
	var density := float(motes.density)
	if motes_effect(c) == "embers":
		return {"hot_color": c.lightened(0.35), "cool_color": c.darkened(0.25), "density": density, "rise_speed": 18.0, "drift": 10.0, "wobble": 22.0}
	return {"color": c.lightened(0.2), "color_b": c, "density": density}

## Parallax layers in the picture's colors, farthest first: a sky from its open space's top to
## its bottom, cave rock in two darker shades of it, and its fog between them.
static func parallax_layers(read: MDSCaveImageRead) -> Array[MDSParallaxLayer]:
	var K := MDSParallaxLayer.Kind
	var top := read.sky_top
	var bottom := read.sky_bottom
	var mid := top.lerp(bottom, 0.5)
	var out: Array[MDSParallaxLayer] = []
	out.append(MDSParallaxLayer.make(K.SKY, {"color_top": top, "color_bottom": bottom, "scroll_scale": Vector2.ZERO}))
	out.append(MDSParallaxLayer.make(K.CAVE, {"color": mid.darkened(0.35), "color_bottom": mid.darkened(0.2), "horizon": 0.85, "height": 230.0, "feature_size": 900.0, "haze": 0.5, "scroll_scale": Vector2(0.1, 0.08)}))
	if not read.fog.is_empty():
		out.append(MDSParallaxLayer.make(K.FOG, {"color": read.fog.color, "alpha": 0.35, "horizon": 0.7, "height": 260.0, "autoscroll": 6.0, "scroll_scale": Vector2(0.15, 0.1)}))
	out.append(MDSParallaxLayer.make(K.CAVE, {"color": mid.darkened(0.6), "color_bottom": mid.darkened(0.45), "horizon": 0.95, "height": 300.0, "feature_size": 700.0, "haze": 0.25, "scroll_scale": Vector2(0.28, 0.2), "seed_value": 7}))
	return out
