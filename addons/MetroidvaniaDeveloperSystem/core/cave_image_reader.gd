@tool
class_name MDSCaveImageReader
extends RefCounted
## Reads a picture of a cave: which of its pixels are rock and which open space, and what they
## show (dark shapes in front, foliage on the rock), then lays it over a room's box on the map,
## a cell at a time ([method read]). [MDSCaveFromImage] makes a room's cave from what it reads:
## the same cave, or new ones with the same feel.
##
## A picture is one of two kinds ([method detect_kind]):
## - a sketch: a few flat colors, read as Trace drawing reads them ([MDSDrawingTracer]): black,
##   grey and brown are rock, red, orange and yellow platforms, green foliage, blue and purple
##   dark shapes in front, white (or transparent) open space. Each color's class can be changed
##   ([member class_overrides]).
## - painted art (a screenshot, concept art): shaded, many colors. Its brightness is split in
##   two ([member threshold], else Otsu's method): rock on one side, open space on the other.
##   Which side is rock is voted ([member rock_side]): rock covers more of the picture's edge,
##   and its texture shows more contrast. Very dark shapes joined to the edge, where rock is the
##   light side, are dark shapes in front; saturated green near rock is foliage.
##   It also looks for what else the picture shows ([method _find_features]): stone platforms
##   floating in the open (grey, textured, wider than tall), spikes (bright thin strokes along the
##   rock), fog (pale, smooth patches of the open space) and floating lights (tiny bright colored
##   dots). The open space's colors, the rock painted over, make a smooth field ([member field])
##   a room's background is colored from.

enum Kind { AUTO, SKETCH, PAINTED }
## What a cell shows: open space, rock, a thin ledge of rock, a dark shape in front (solid), or
## foliage (on rock or in the open: it doesn't change which cells are rock).
enum Class { OPEN, ROCK, PLATFORM, FOREGROUND, FOLIAGE }
## How the picture is laid over the room's box: all of it inside (rock around it), filling the
## box (cut at the sides), or stretched to the box.
enum Fit { CONTAIN, COVER, STRETCH }
enum RockSide { AUTO, DARK, LIGHT }

# l10n: text
const KIND_NAMES: PackedStringArray = ["Detect", "Sketch (flat colors)", "Painted (shaded art)"]
# l10n: text
const CLASS_NAMES: PackedStringArray = ["Open space", "Rock", "Ledge", "In front (dark)", "Foliage"]
# l10n: text
const FIT_NAMES: PackedStringArray = ["All of it, rock around", "Fill the room, cut at the sides", "Stretch over the room"]
# l10n: text
const SIDE_NAMES: PackedStringArray = ["Detect", "The darker part", "The lighter part"]
## Colors shown for the classes in previews.
const CLASS_COLORS := {Class.OPEN: Color("#1d2a33"), Class.ROCK: Color("#7d8b96"), Class.PLATFORM: Color("#e8913a"), Class.FOREGROUND: Color("#3a2f55"), Class.FOLIAGE: Color("#4fae6a")}
## The classes that are rock.
const SOLID: Array[int] = [Class.ROCK, Class.PLATFORM, Class.FOREGROUND]
## A picture whose neighbouring pixels differ a little this often (or more) is shaded: painted.
const SHADED_SHARE := 0.2
## The longest side of [member field] (px).
const FIELD_SIZE := 64
## The least share of the open space fog must cover, and the least floating lights, to count.
const FOG_SHARE := 0.03
const MOTES_MIN := 4

# --- Options -----------------------------------------------------------------------------------

## The longest side the picture is read at (px).
var resolution := 384
## How it is read: [enum Kind] (AUTO: [method detect_kind]).
var kind := Kind.AUTO
## Painted art: which side of its brightness is rock ([enum RockSide]).
var rock_side := RockSide.AUTO
## Painted art: the brightness (0..1) splitting rock from open space; below 0: Otsu's method.
var threshold := -1.0
## Sketches: color index (in [member sketch_colors]) -> [enum Class], for colors read otherwise.
var class_overrides: Dictionary = {}
## Pockets of rock or of open space smaller than this many cells are dropped.
var min_size := 6
## Smoothing passes over the cells (ragged single cells go).
var smooth := 2

# --- What it read ------------------------------------------------------------------------------

var image: Image
var source_path := ""
## The kind [method detect_kind] found, and the kind it was read as.
var detected := Kind.SKETCH
var used_kind := Kind.SKETCH
## Painted art: the brightness it split at, and whether rock was the darker part.
var used_threshold := 0.5
var rock_dark := true
## Sketches: its colors, most used first: [{color, share, class}].
var sketch_colors: Array = []
## Per pixel: its class, and 1 where it is rock.
var pixels := PackedByteArray()
var solid_px := PackedByteArray()
## Class -> the mean color of its pixels; class -> the share of the picture it covers.
var colors: Dictionary = {}
var shares: Dictionary = {}
## Per pixel: 1 where spikes are (painted art).
var spike_px := PackedByteArray()
## Per pixel: 1 on a floating light (left out of [member field]).
var mote_px := PackedByteArray()
## Fog the picture shows: {share (of its open space), color, density}; empty when none.
var fog: Dictionary = {}
## Floating lights it shows: {count, color, density}; empty when none.
var motes: Dictionary = {}
## The picture's open space, its rock painted over from around it, smoothed: a small image.
var field: Image
## Bumped each time the picture is read again (reads laid over a room are kept until then).
var version := 0
var _read_key: Array = []
var _read: MDSCaveImageRead

## Loads the picture from a file (res:// or anywhere on disk) and reads it. Returns the error.
func load_image(path: String) -> Error:
	var img := Image.new()
	var err := img.load(ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path)
	if err != OK:
		return err
	set_image(img)
	source_path = path
	return OK

## Uses [param img] (copied, scaled to [member resolution]) and reads it.
func set_image(img: Image) -> void:
	source_path = ""
	image = img.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var longest := maxi(image.get_width(), image.get_height())
	if longest > resolution:
		var k := float(resolution) / longest
		image.resize(maxi(1, roundi(image.get_width() * k)), maxi(1, roundi(image.get_height() * k)), Image.INTERPOLATE_BILINEAR)
	detected = detect_kind(image)
	classify()

func has_image() -> bool:
	return image != null and not image.is_empty()

## A sketch when its 8 most used colors (4 bits a channel) cover 85% of it or more; painted art
## (gradients, shading, texture) otherwise.
static func detect_kind(img: Image) -> Kind:
	if not img or img.is_empty():
		return Kind.SKETCH
	var data := img.get_data()
	var counts := PackedInt32Array()
	counts.resize(4096)
	var opaque := 0
	for i in img.get_width() * img.get_height():
		var o := i * 4
		if data[o + 3] < 128:
			continue
		counts[((data[o] >> 4) << 8) | ((data[o + 1] >> 4) << 4) | (data[o + 2] >> 4)] += 1
		opaque += 1
	if opaque == 0:
		return Kind.SKETCH
	counts.sort()
	var top := 0
	for k in 8:
		top += counts[4095 - k]
	# Shading: neighbours a little different (not the same flat color, not across an edge).
	var w := img.get_width()
	var soft := 0
	var pairs := 0
	for y in img.get_height():
		for x in w - 1:
			var o := (y * w + x) * 4
			if data[o + 3] < 128 or data[o + 7] < 128:
				continue
			var d := absi(data[o] - data[o + 4]) + absi(data[o + 1] - data[o + 5]) + absi(data[o + 2] - data[o + 6])
			pairs += 1
			if d > 3 and d <= 90:
				soft += 1
	var shaded := pairs > 0 and float(soft) / pairs >= SHADED_SHARE
	return Kind.SKETCH if float(top) >= 0.85 * opaque and not shaded else Kind.PAINTED

## Reads the picture again with the options as they are now: each pixel's class and rock.
func classify() -> void:
	version += 1
	_read = null
	_read_key = []
	pixels = PackedByteArray()
	solid_px = PackedByteArray()
	colors.clear()
	shares.clear()
	fog = {}
	motes = {}
	field = null
	spike_px = PackedByteArray()
	mote_px = PackedByteArray()
	if not has_image():
		return
	used_kind = kind if kind != Kind.AUTO else detected
	if used_kind == Kind.SKETCH:
		_classify_sketch()
	else:
		_classify_painted()
	var n := image.get_width() * image.get_height()
	var sums: Dictionary = {}
	var counts: Dictionary = {}
	var data := image.get_data()
	for i in n:
		var k := pixels[i]
		var o := i * 4
		if not sums.has(k):
			sums[k] = Vector3.ZERO
			counts[k] = 0
		sums[k] += Vector3(data[o], data[o + 1], data[o + 2])
		counts[k] += 1
	for k: int in sums:
		var m: Vector3 = sums[k] / float(counts[k]) / 255.0
		colors[k] = Color(m.x, m.y, m.z)
		shares[k] = float(counts[k]) / n
	if spike_px.size() != n:
		spike_px.resize(n)
		spike_px.fill(0)
	if mote_px.size() != n:
		mote_px.resize(n)
		mote_px.fill(0)
	field = _make_field()

## The class a sketch's color of [param layer] ([enum MDSDrawingTracer.Layer]) is.
static func class_of_layer(layer: int, c: Color) -> Class:
	match layer:
		MDSDrawingTracer.Layer.TERRAIN:
			return Class.ROCK
		MDSDrawingTracer.Layer.PLATFORM:
			return Class.PLATFORM
		MDSDrawingTracer.Layer.FOREGROUND:
			return Class.FOREGROUND
		MDSDrawingTracer.Layer.BACKGROUND:
			return Class.FOLIAGE if c.s > 0.3 and c.h * 360.0 >= 70.0 and c.h * 360.0 < 170.0 else Class.OPEN
	return Class.OPEN

func _classify_sketch() -> void:
	var tracer := MDSDrawingTracer.new()
	tracer.resolution = resolution
	tracer.set_image(image)
	sketch_colors.clear()
	for k in tracer.colors.size():
		var c: Dictionary = tracer.colors[k]
		var cl: int = class_overrides.get(k, class_of_layer(c.layer, c.color))
		sketch_colors.append({"color": c.color, "share": c.share, "class": cl})
	var labels := tracer.label_array()
	var n := image.get_width() * image.get_height()
	pixels.resize(n)
	solid_px.resize(n)
	for i in n:
		var l := labels[i] if i < labels.size() else -1
		var cl: int = sketch_colors[l]["class"] if l >= 0 else Class.OPEN
		pixels[i] = cl
		solid_px[i] = 1 if cl in SOLID else 0

func _classify_painted() -> void:
	sketch_colors.clear()
	var w := image.get_width()
	var h := image.get_height()
	var n := w * h
	var data := image.get_data()
	var lum := PackedFloat32Array()
	lum.resize(n)
	var clear := PackedByteArray()
	clear.resize(n)
	for i in n:
		var o := i * 4
		lum[i] = (0.299 * data[o] + 0.587 * data[o + 1] + 0.114 * data[o + 2]) / 255.0
		clear[i] = 1 if data[o + 3] < 128 else 0
	# Brightness smoothed over 3x3 pixels: texture and noise don't split the rock.
	var soft := PackedFloat32Array()
	soft.resize(n)
	for y in h:
		for x in w:
			var s := 0.0
			var k := 0
			for dy in range(-1, 2):
				var yy := y + dy
				if yy < 0 or yy >= h:
					continue
				for dx in range(-1, 2):
					var xx := x + dx
					if xx >= 0 and xx < w:
						s += lum[yy * w + xx]
						k += 1
			soft[y * w + x] = s / k
	used_threshold = threshold if threshold >= 0.0 else otsu(soft, clear)
	# Which side is rock: it covers more of the picture's edge, and its texture shows more contrast.
	var dark_edge := 0
	var edge := 0
	for i in n:
		var x := i % w
		@warning_ignore("integer_division")
		var y := i / w
		if clear[i] == 1 or (x != 0 and y != 0 and x != w - 1 and y != h - 1):
			continue
		edge += 1
		if soft[i] < used_threshold:
			dark_edge += 1
	var grad := [0.0, 0.0]
	var cnt := [0, 0]
	for y in range(0, h - 1):
		for x in range(0, w - 1):
			var i := y * w + x
			if clear[i] == 1:
				continue
			var side := 0 if soft[i] < used_threshold else 1
			grad[side] += absf(lum[i] - lum[i + 1]) + absf(lum[i] - lum[i + w])
			cnt[side] += 1
	match rock_side:
		RockSide.DARK:
			rock_dark = true
		RockSide.LIGHT:
			rock_dark = false
		_:
			var vote := 0
			var share := float(dark_edge) / maxf(edge, 1)
			if share > 0.6:
				vote += 1
			elif share < 0.4:
				vote -= 1
			var gd: float = grad[0] / maxf(cnt[0], 1)
			var gl: float = grad[1] / maxf(cnt[1], 1)
			if gd > gl * 1.15:
				vote += 1
			elif gl > gd * 1.15:
				vote -= 1
			# A tie: rock is the dark part (a silhouette over a lit background).
			rock_dark = vote >= 0
	pixels.resize(n)
	solid_px.resize(n)
	for i in n:
		var rock := clear[i] == 0 and (soft[i] < used_threshold) == rock_dark
		solid_px[i] = 1 if rock else 0
		pixels[i] = Class.ROCK if rock else Class.OPEN
	# Dark shapes in front: very dark, grey, in big patches joined to the edge (rock is light).
	if not rock_dark:
		var cand := PackedByteArray()
		cand.resize(n)
		for i in n:
			var o := i * 4
			var c := Color8(data[o], data[o + 1], data[o + 2])
			cand[i] = 1 if clear[i] == 0 and c.v < 0.1 and c.s < 0.35 else 0
		for comp in _components(cand, w, h):
			if comp.size() >= maxi(16, int(n * 0.005)) and _touches_edge(comp, w, h):
				for i: int in comp:
					pixels[i] = Class.FOREGROUND
					solid_px[i] = 1
	# Foliage: saturated green near rock (moss, leaves); it leaves the rock as it is.
	var near := _grow(solid_px, w, h, 3)
	for i in n:
		if near[i] == 0 or clear[i] == 1:
			continue
		var o := i * 4
		var c := Color8(data[o], data[o + 1], data[o + 2])
		var hue := c.h * 360.0
		if hue >= 70.0 and hue < 200.0 and c.s > 0.3 and c.v > 0.2:
			pixels[i] = Class.FOLIAGE
	_find_features(data, lum, clear, w, h)

## Painted art: what else the picture shows, after its rock is split from its open space.
## - Stone platforms: grey, textured patches of the open space (their dark outlines taken in),
##   wider than tall, with open space under them and around them: rock, class PLATFORM.
## - Spikes: bright, pale, thin strokes crowded along the rock's edge ([member spike_px]).
## - Foliage: green more saturated than the open space around it, textured, near rock.
## - Fog: pale, smooth patches of the open space ([member fog]).
## - Floating lights: tiny bright colored dots in the open ([member motes], [member mote_px]).
func _find_features(data: PackedByteArray, lum: PackedFloat32Array, clear: PackedByteArray, w: int, h: int) -> void:
	var n := w * h
	spike_px.resize(n)
	spike_px.fill(0)
	mote_px.resize(n)
	mote_px.fill(0)
	var sat := PackedFloat32Array()
	sat.resize(n)
	var hue := PackedFloat32Array()
	hue.resize(n)
	for i in n:
		var o := i * 4
		var c := Color8(data[o], data[o + 1], data[o + 2])
		sat[i] = c.s
		hue[i] = c.h * 360.0
	# Texture: how much each pixel differs from its neighbours, averaged around it.
	var grad := PackedFloat32Array()
	grad.resize(n)
	for y in h - 1:
		for x in w - 1:
			var i := y * w + x
			grad[i] = absf(lum[i] - lum[i + 1]) + absf(lum[i] - lum[i + w])
	var tex := _box(grad, w, h, 2)
	var rock := solid_px.duplicate()
	# The open space's usual look.
	var open_s: Array[float] = []
	var open_l: Array[float] = []
	var open_t: Array[float] = []
	for i in range(0, n, 3):
		if rock[i] == 0 and clear[i] == 0:
			open_s.append(sat[i])
			open_l.append(lum[i])
			open_t.append(tex[i])
	if open_s.size() < 16:
		return
	open_s.sort()
	open_l.sort()
	open_t.sort()
	var med_s: float = open_s[open_s.size() / 2]
	var med_l: float = open_l[open_l.size() / 2]
	var med_t: float = open_t[open_t.size() / 2]
	if rock_dark:
		_find_platforms(lum, sat, tex, clear, rock, w, h, med_s, med_t)
		_find_spikes(lum, sat, tex, clear, rock, w, h, med_s, med_l, med_t)
	# Foliage: green, more saturated than the open space, textured, near the rock.
	var near := _grow(rock, w, h, 10)
	for i in n:
		if near[i] == 0 or clear[i] == 1 or pixels[i] != Class.OPEN or spike_px[i] == 1:
			continue
		if hue[i] >= 70.0 and hue[i] < 200.0 and sat[i] > maxf(0.25, med_s + 0.06) and lum[i] > 0.1 and tex[i] > med_t:
			pixels[i] = Class.FOLIAGE
	# Fog: paler than the open space, brighter, smooth.
	var fog_n := 0
	var open_n := 0
	var fog_sum := Vector3.ZERO
	for i in n:
		if rock[i] == 1 or clear[i] == 1 or spike_px[i] == 1:
			continue
		open_n += 1
		if sat[i] < med_s * 0.8 + 0.02 and lum[i] > med_l + 0.1 and tex[i] < maxf(med_t * 1.5, 0.06):
			fog_n += 1
			var o := i * 4
			fog_sum += Vector3(data[o], data[o + 1], data[o + 2])
	if open_n > 0 and float(fog_n) / open_n >= FOG_SHARE:
		var share := float(fog_n) / open_n
		var m := fog_sum / float(fog_n) / 255.0
		fog = {"share": share, "color": Color(m.x, m.y, m.z), "density": clampf(0.15 + share * 1.5, 0.2, 0.85)}
	# Floating lights: tiny, bright, saturated dots in the open.
	var dots := PackedByteArray()
	dots.resize(n)
	for i in n:
		if rock[i] == 0 and clear[i] == 0 and sat[i] > 0.45 and lum[i] > 0.42:
			dots[i] = 1
	var biggest := maxi(16, int(n * 0.0002))
	var count := 0
	var dot_sum := Vector3.ZERO
	var dot_px := 0
	for comp in _components(dots, w, h):
		if comp.size() > biggest:
			continue
		var b := _bounds(comp, w)
		if b.size.x > 6 or b.size.y > 6:
			continue
		count += 1
		for i: int in comp:
			mote_px[i] = 1
			var o := i * 4
			dot_sum += Vector3(data[o], data[o + 1], data[o + 2])
			dot_px += 1
	if count >= MOTES_MIN:
		var m := dot_sum / float(dot_px) / 255.0
		motes = {"count": count, "color": Color(m.x, m.y, m.z), "density": clampf(float(count) / maxf(open_n, 1) * 4000.0, 0.15, 0.8)}

## Stone platforms in the open: see [method _find_features]. A platform is grey, textured stone
## inside its dark outline (rock): the two together make a patch apart from the rock's walls.
func _find_platforms(lum: PackedFloat32Array, sat: PackedFloat32Array, tex: PackedFloat32Array, clear: PackedByteArray, rock: PackedByteArray, w: int, h: int, med_s: float, med_t: float) -> void:
	var n := w * h
	# The open space around each pixel: its mean brightness and saturation (rock left out).
	var open_f := PackedFloat32Array()
	open_f.resize(n)
	var lum_o := PackedFloat32Array()
	lum_o.resize(n)
	var sat_o := PackedFloat32Array()
	sat_o.resize(n)
	for i in n:
		var o := 1.0 if rock[i] == 0 and clear[i] == 0 else 0.0
		open_f[i] = o
		lum_o[i] = lum[i] * o
		sat_o[i] = sat[i] * o
	var r_open := _box(open_f, w, h, 10)
	var r_lum := _box(lum_o, w, h, 10)
	var r_sat := _box(sat_o, w, h, 10)
	var stone := PackedByteArray()
	stone.resize(n)
	var both := PackedByteArray()
	both.resize(n)
	for i in n:
		if rock[i] == 0 and clear[i] == 0 and r_open[i] > 0.05:
			var around_l := r_lum[i] / r_open[i]
			var around_s := r_sat[i] / r_open[i]
			# Stone: clearly darker than the open space around it, not more colorful.
			if lum[i] < around_l * 0.72 and sat[i] < around_s + 0.12:
				stone[i] = 1
		both[i] = 1 if rock[i] == 1 or stone[i] == 1 else 0
	# Smoothed (half of the 5x5 pixels around): texture holes close, and strands a pixel or two
	# wide don't join a platform to the walls.
	var dens_in := PackedFloat32Array()
	dens_in.resize(n)
	for i in n:
		dens_in[i] = float(both[i])
	var dens := _box(dens_in, w, h, 2)
	var solidish := PackedByteArray()
	solidish.resize(n)
	for i in n:
		solidish[i] = 1 if dens[i] > 0.5 else 0
	both = solidish
	for comp in _components(both, w, h):
		if comp.size() < maxi(24, int(n * 0.0005)) or comp.size() > int(n * 0.03) or _touches_edge(comp, w, h):
			continue
		var b := _bounds(comp, w)
		if b.size.x < b.size.y * 1.3:
			continue
		# Open space under it and around it.
		var under := 0
		var under_open := 0
		for y in range(b.end.y, mini(h, b.end.y + maxi(3, b.size.y))):
			for x in range(b.position.x, b.end.x):
				under += 1
				under_open += 1 - both[y * w + x]
		if under == 0 or float(under_open) / under < 0.5:
			continue
		var over := 0
		var over_open := 0
		for y in range(maxi(0, b.position.y - maxi(3, b.size.y)), b.position.y):
			for x in range(b.position.x, b.end.x):
				over += 1
				over_open += 1 - both[y * w + x]
		if over == 0 or float(over_open) / over < 0.5:
			continue
		var ring := 0
		var ring_open := 0
		for y in range(maxi(0, b.position.y - 3), mini(h, b.end.y + 3)):
			for x in range(maxi(0, b.position.x - 3), mini(w, b.end.x + 3)):
				if b.has_point(Vector2i(x, y)):
					continue
				ring += 1
				ring_open += 1 - both[y * w + x]
		if ring == 0 or float(ring_open) / ring < 0.5:
			continue
		# Solid from its top to its bottom in each column (its texture leaves holes).
		var top: Dictionary = {}
		var bottom: Dictionary = {}
		for i: int in comp:
			var x := i % w
			@warning_ignore("integer_division")
			var y := i / w
			top[x] = mini(int(top.get(x, y)), y)
			bottom[x] = maxi(int(bottom.get(x, y)), y)
		for x: int in top:
			for y in range(int(top[x]), int(bottom[x]) + 1):
				pixels[y * w + x] = Class.PLATFORM
				solid_px[y * w + x] = 1

## Spikes along the rock: see [method _find_features].
func _find_spikes(lum: PackedFloat32Array, sat: PackedFloat32Array, tex: PackedFloat32Array, clear: PackedByteArray, rock: PackedByteArray, w: int, h: int, med_s: float, med_l: float, med_t: float) -> void:
	var n := w * h
	var bright := PackedFloat32Array()
	bright.resize(n)
	var is_bright := PackedByteArray()
	is_bright.resize(n)
	# Pale, brighter than the open space, and sharp-edged (smoke is pale too, but smooth).
	for i in n:
		if rock[i] == 0 and clear[i] == 0 and pixels[i] != Class.PLATFORM and lum[i] > maxf(0.3, med_l + 0.15) and sat[i] < maxf(0.3, med_s - 0.15) and tex[i] > med_t * 1.5:
			bright[i] = 1.0
			is_bright[i] = 1
	var dens := _box(bright, w, h, 4)
	var near := _grow(rock, w, h, 8)
	var cand := PackedByteArray()
	cand.resize(n)
	for i in n:
		if near[i] == 1 and rock[i] == 0 and (dens[i] > 0.3 or (is_bright[i] == 1 and dens[i] > 0.15)):
			cand[i] = 1
	for comp in _components(cand, w, h):
		if comp.size() < int(n * 0.003):
			continue
		# Standing on rock: under most of its columns, rock comes soon after it.
		var low: Dictionary = {}
		for i: int in comp:
			var x := i % w
			@warning_ignore("integer_division")
			var y := i / w
			low[x] = maxi(int(low.get(x, -1)), y)
		var stood := 0
		for x: int in low:
			for y in range(int(low[x]) + 1, mini(h, int(low[x]) + 8)):
				if rock[y * w + x] == 1:
					stood += 1
					break
		if float(stood) / low.size() < 0.5:
			continue
		# Thin strokes: bright pixels with a darker one beside them.
		var lit := 0
		var edged := 0
		for i: int in comp:
			if is_bright[i] == 0:
				continue
			lit += 1
			var x := i % w
			if (x > 0 and is_bright[i - 1] == 0) or (x < w - 1 and is_bright[i + 1] == 0):
				edged += 1
		if lit == 0 or float(edged) / lit < 0.3:
			continue
		# Between the rock and the open space (not shapes inside the rock, like a game's HUD).
		var b := _bounds(comp, w).grow(2).intersection(Rect2i(0, 0, w, h))
		var mine := PackedByteArray()
		mine.resize(n)
		for i: int in comp:
			mine[i] = 1
		var ring := 0
		var ring_rock := 0
		var ring_open := 0
		for y in range(b.position.y, b.end.y):
			for x in range(b.position.x, b.end.x):
				var i := y * w + x
				if mine[i] == 1:
					continue
				var by_it := false
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						var xx := x + dx
						var yy := y + dy
						if xx >= 0 and yy >= 0 and xx < w and yy < h and mine[yy * w + xx] == 1:
							by_it = true
				if not by_it:
					continue
				ring += 1
				if rock[i] == 1:
					ring_rock += 1
				elif is_bright[i] == 0:
					ring_open += 1
		if ring == 0 or float(ring_rock) / ring < 0.1 or float(ring_open) / ring < 0.1:
			continue
		for i: int in comp:
			spike_px[i] = 1

## The bounds (in pixels) of [param comp] (indices in a picture [param w] wide).
static func _bounds(comp: PackedInt32Array, w: int) -> Rect2i:
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-1, -1)
	for i in comp:
		var x := i % w
		@warning_ignore("integer_division")
		var y := i / w
		lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
		hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE)

## [param values] averaged over a square (2 [param r] + 1 across) around each pixel.
static func _box(values: PackedFloat32Array, w: int, h: int, r: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(values.size())
	for y in h:
		var s := 0.0
		var k := 0
		for x in range(0, mini(r, w - 1) + 1):
			s += values[y * w + x]
			k += 1
		for x in w:
			tmp[y * w + x] = s / k
			var add := x + r + 1
			var drop := x - r
			if add < w:
				s += values[y * w + add]
				k += 1
			if drop >= 0:
				s -= values[y * w + drop]
				k -= 1
	var out := PackedFloat32Array()
	out.resize(values.size())
	for x in w:
		var s := 0.0
		var k := 0
		for y in range(0, mini(r, h - 1) + 1):
			s += tmp[y * w + x]
			k += 1
		for y in h:
			out[y * w + x] = s / k
			var add := y + r + 1
			var drop := y - r
			if add < h:
				s += tmp[add * w + x]
				k += 1
			if drop >= 0:
				s -= tmp[drop * w + x]
				k -= 1
	return out

## The open space's colors in a small image ([constant FIELD_SIZE]): each of its pixels the mean
## of the open picture pixels in it (spikes and floating lights left out), the rest (rock) filled
## from around it, then smoothed. A room's background is colored from it.
func _make_field() -> Image:
	if not has_image():
		return null
	var iw := image.get_width()
	var ih := image.get_height()
	var k := float(FIELD_SIZE) / maxi(iw, ih)
	var fw := maxi(2, roundi(iw * k))
	var fh := maxi(2, roundi(ih * k))
	var fn := fw * fh
	var sums := PackedVector3Array()
	sums.resize(fn)
	var cnt := PackedFloat32Array()
	cnt.resize(fn)
	var data := image.get_data()
	for y in ih:
		var fy := mini(fh - 1, int(y * k))
		for x in iw:
			var i := y * iw + x
			if solid_px[i] == 1 or spike_px[i] == 1 or mote_px[i] == 1 or data[i * 4 + 3] < 128:
				continue
			var f := fy * fw + mini(fw - 1, int(x * k))
			sums[f] += Vector3(data[i * 4], data[i * 4 + 1], data[i * 4 + 2]) / 255.0
			cnt[f] += 1.0
	var col := PackedVector3Array()
	col.resize(fn)
	var known := PackedByteArray()
	known.resize(fn)
	var any := false
	for f in fn:
		if cnt[f] > 0.0:
			col[f] = sums[f] / cnt[f]
			known[f] = 1
			any = true
	if not any:
		var c: Color = colors.get(Class.OPEN, Color(0.1, 0.12, 0.14))
		col.fill(Vector3(c.r, c.g, c.b))
		known.fill(1)
	# Rock filled from the open space around it, a ring at a time.
	for it in fw + fh:
		var next := known.duplicate()
		var changed := false
		for y in fh:
			for x in fw:
				var f := y * fw + x
				if known[f] == 1:
					continue
				var s := Vector3.ZERO
				var m := 0
				for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1)]:
					var xx := x + d.x
					var yy := y + d.y
					if xx >= 0 and yy >= 0 and xx < fw and yy < fh and known[yy * fw + xx] == 1:
						s += col[yy * fw + xx]
						m += 1
				if m > 0:
					col[f] = s / m
					next[f] = 1
					changed = true
		known = next
		if not changed:
			break
	var out := Image.create(fw, fh, false, Image.FORMAT_RGBF)
	for y in fh:
		for x in fw:
			var v := col[y * fw + x]
			out.set_pixel(x, y, Color(v.x, v.y, v.z))
	# Smoothed: soft color changes, no blocks.
	for pass_i in 2:
		var src := out.duplicate() as Image
		for y in fh:
			for x in fw:
				var s := Vector3.ZERO
				var m := 0.0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var p := src.get_pixel(clampi(x + dx, 0, fw - 1), clampi(y + dy, 0, fh - 1))
						var wgt := 2.0 if dx == 0 and dy == 0 else 1.0
						s += Vector3(p.r, p.g, p.b) * wgt
						m += wgt
				s /= m
				out.set_pixel(x, y, Color(s.x, s.y, s.z))
	return out

## The color of [member field] at picture pixel [param p] (fractional, bilinear).
func field_color(p: Vector2) -> Color:
	if not field:
		return colors.get(Class.OPEN, Color(0.1, 0.12, 0.14))
	var fw := field.get_width()
	var fh := field.get_height()
	var u := clampf(p.x / maxf(image.get_width(), 1) * fw - 0.5, 0.0, fw - 1.0)
	var v := clampf(p.y / maxf(image.get_height(), 1) * fh - 0.5, 0.0, fh - 1.0)
	var x0 := int(u)
	var y0 := int(v)
	var x1 := mini(x0 + 1, fw - 1)
	var y1 := mini(y0 + 1, fh - 1)
	var top := field.get_pixel(x0, y0).lerp(field.get_pixel(x1, y0), u - x0)
	var bottom := field.get_pixel(x0, y1).lerp(field.get_pixel(x1, y1), u - x0)
	return top.lerp(bottom, v - y0)

## The mean of [member field]'s rows from [param from] to [param to] (0 top, 1 bottom).
func field_band(from: float, to: float) -> Color:
	if not field:
		return colors.get(Class.OPEN, Color(0.1, 0.12, 0.14))
	var fh := field.get_height()
	var s := Vector3.ZERO
	var m := 0
	for y in range(int(from * fh), maxi(int(from * fh) + 1, int(to * fh))):
		for x in field.get_width():
			var c := field.get_pixel(x, clampi(y, 0, fh - 1))
			s += Vector3(c.r, c.g, c.b)
			m += 1
	s /= maxf(m, 1)
	return Color(s.x, s.y, s.z)

## Otsu's threshold (0..1) of [param values] (0..1), the [param skip] ones left out.
static func otsu(values: PackedFloat32Array, skip := PackedByteArray()) -> float:
	var hist := PackedInt32Array()
	hist.resize(256)
	var total := 0
	for i in values.size():
		if not skip.is_empty() and skip[i] == 1:
			continue
		hist[clampi(int(values[i] * 255.0), 0, 255)] += 1
		total += 1
	if total == 0:
		return 0.5
	var sum := 0.0
	for t in 256:
		sum += t * hist[t]
	var sum_b := 0.0
	var w_b := 0
	var best := 0.0
	var at := 127
	var at_end := 127
	for t in 256:
		w_b += hist[t]
		if w_b == 0:
			continue
		var w_f := total - w_b
		if w_f == 0:
			break
		sum_b += t * hist[t]
		var m_b := sum_b / w_b
		var m_f := (sum - sum_b) / w_f
		var between := float(w_b) * float(w_f) * (m_b - m_f) * (m_b - m_f)
		if between > best * (1.0 + 1e-9):
			best = between
			at = t
			at_end = t
		elif between >= best * (1.0 - 1e-9):
			# As good: an empty stretch between the two groups, split in its middle.
			at_end = t
	return ((at + at_end) * 0.5 + 0.5) / 255.0

## 4-connected patches of the set cells of [param mask]: arrays of indices.
static func _components(mask: PackedByteArray, w: int, h: int) -> Array:
	var seen := PackedByteArray()
	seen.resize(mask.size())
	var out: Array = []
	var stack := PackedInt32Array()
	for start in mask.size():
		if mask[start] == 0 or seen[start] == 1:
			continue
		var comp := PackedInt32Array()
		seen[start] = 1
		stack.clear()
		stack.append(start)
		while not stack.is_empty():
			var i: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			comp.append(i)
			var x := i % w
			for j in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
				if j >= 0 and j < mask.size() and mask[j] == 1 and seen[j] == 0:
					seen[j] = 1
					stack.append(j)
		out.append(comp)
	return out

static func _touches_edge(comp: PackedInt32Array, w: int, h: int) -> bool:
	for i in comp:
		var x := i % w
		@warning_ignore("integer_division")
		var y := i / w
		if x == 0 or y == 0 or x == w - 1 or y == h - 1:
			return true
	return false

## [param mask] grown by [param r] pixels (a square around each set one).
static func _grow(mask: PackedByteArray, w: int, h: int, r: int) -> PackedByteArray:
	var across := PackedByteArray()
	across.resize(mask.size())
	for y in h:
		var run := -1000000
		for x in w:
			if mask[y * w + x] == 1:
				run = x
			if x - run <= r:
				across[y * w + x] = 1
		run = 1000000
		for x in range(w - 1, -1, -1):
			if mask[y * w + x] == 1:
				run = x
			if run - x <= r:
				across[y * w + x] = 1
	var out := PackedByteArray()
	out.resize(mask.size())
	for x in w:
		var run := -1000000
		for y in h:
			if across[y * w + x] == 1:
				run = y
			if y - run <= r:
				out[y * w + x] = 1
		run = 1000000
		for y in range(h - 1, -1, -1):
			if across[y * w + x] == 1:
				run = y
			if run - y <= r:
				out[y * w + x] = 1
	return out

## The picture laid over a room's box ([param lo] to [param hi], [param inside]: the room's
## cells in it) as [param fit] says: each cell is rock when most of 9 points of the picture in it
## are; then smoothed, and pockets smaller than [member min_size] dropped. Cells outside the
## room, and where the picture doesn't reach, are rock. Kept until the picture is read again.
func read(inside: Dictionary, lo: Vector2i, hi: Vector2i, fit := Fit.CONTAIN) -> MDSCaveImageRead:
	if not has_image() or pixels.is_empty():
		return null
	var key := [version, lo, hi, fit, inside.size(), min_size, smooth]
	if _read and key == _read_key:
		return _read
	var r := MDSCaveImageRead.new()
	r.lo = lo
	r.w = hi.x - lo.x + 1
	r.h = hi.y - lo.y + 1
	r.kind = used_kind
	r.colors = colors.duplicate()
	r.shares = shares.duplicate()
	r.fog = fog.duplicate()
	r.motes = motes.duplicate()
	r.sky_top = field_band(0.0, 0.3)
	r.sky_bottom = field_band(0.7, 1.0)
	var w := r.w
	var h := r.h
	var n := w * h
	var iw := image.get_width()
	var ih := image.get_height()
	# Picture pixels per cell (sx, sy) and the cell where the picture starts (ox, oy).
	var sx := float(iw) / w
	var sy := float(ih) / h
	var ox := 0.0
	var oy := 0.0
	if fit != Fit.STRETCH:
		var s := maxf(sx, sy) if fit == Fit.CONTAIN else minf(sx, sy)
		sx = s
		sy = s
		ox = (w - iw / s) * 0.5
		oy = (h - ih / s) * 0.5
	var room := PackedByteArray()
	room.resize(n)
	for c: Vector2i in inside:
		if c.x >= lo.x and c.y >= lo.y and c.x <= hi.x and c.y <= hi.y:
			room[(c.y - lo.y) * w + (c.x - lo.x)] = 1
			r.area += 1
	var rock := PackedByteArray()
	rock.resize(n)
	r.cls.resize(n)
	r.spikes.resize(n)
	r.cell_colors.resize(n)
	var at := [1.0 / 6.0, 0.5, 5.0 / 6.0]
	for y in h:
		for x in w:
			var i := y * w + x
			r.cell_colors[i] = field_color(Vector2((x + 0.5 - ox) * sx, (y + 0.5 - oy) * sy))
			if room[i] == 0:
				rock[i] = 1
				r.cls[i] = Class.ROCK
				continue
			var votes := PackedInt32Array()
			votes.resize(Class.size())
			var solid_votes := 0
			var spike_votes := 0
			for fy: float in at:
				var py := int(floor((y + fy - oy) * sy))
				for fx: float in at:
					var px := int(floor((x + fx - ox) * sx))
					if px < 0 or py < 0 or px >= iw or py >= ih:
						solid_votes += 1
						votes[Class.ROCK] += 1
						continue
					var p := py * iw + px
					solid_votes += solid_px[p]
					spike_votes += spike_px[p]
					votes[pixels[p]] += 1
			if spike_votes >= 2:
				r.spikes[i] = 1
			if solid_votes >= 5 or votes[Class.PLATFORM] >= 3:
				rock[i] = 1
				var best := Class.ROCK
				for k in [Class.PLATFORM, Class.FOREGROUND]:
					if votes[k] > votes[best]:
						best = k
				r.cls[i] = best
			else:
				r.cls[i] = Class.FOLIAGE if votes[Class.FOLIAGE] > votes[Class.OPEN] else Class.OPEN
	# Smoothed: lone cells of rock open, lone holes in rock filled.
	for it in smooth:
		var next := rock.duplicate()
		for y in h:
			for x in w:
				var i := y * w + x
				if room[i] == 0:
					continue
				var k := 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var xx := x + dx
						var yy := y + dy
						if xx < 0 or yy < 0 or xx >= w or yy >= h or rock[yy * w + xx] == 1:
							k += 1
				if k >= 6:
					next[i] = 1
				elif k <= 1 and r.cls[i] != Class.PLATFORM:
					next[i] = 0
		rock = next
	# Pockets: open ones too small to stand in filled, rock too small to matter (not joined to
	# the walls) opened.
	var open_mask := PackedByteArray()
	open_mask.resize(n)
	for i in n:
		open_mask[i] = 1 if room[i] == 1 and rock[i] == 0 else 0
	for comp in _components(open_mask, w, h):
		if comp.size() < min_size:
			for i: int in comp:
				rock[i] = 1
	var rock_in := PackedByteArray()
	rock_in.resize(n)
	for i in n:
		rock_in[i] = 1 if room[i] == 1 and rock[i] == 1 else 0
	for comp in _components(rock_in, w, h):
		if comp.size() >= min_size or _touches_edge(comp, w, h) or _touches_outside(comp, room, w, h):
			continue
		# A platform the picture shows stays, however small.
		var platform := 0
		for i: int in comp:
			if r.cls[i] == Class.PLATFORM:
				platform += 1
		if platform >= 2:
			continue
		for i: int in comp:
			rock[i] = 0
	# The classes follow the cells' rock: open cells are open space (or foliage), rock cells rock
	# (or a dark shape in front); thin rock with space over and under it is a ledge.
	for y in h:
		for x in w:
			var i := y * w + x
			if rock[i] == 1:
				if not r.cls[i] in SOLID:
					r.cls[i] = Class.ROCK
			elif r.cls[i] != Class.FOLIAGE:
				r.cls[i] = Class.OPEN
	for y in range(1, h - 1):
		var x := 0
		while x < w:
			var start := x
			while x < w and _is_ledge(rock, room, w, h, x, y):
				x += 1
			if x - start >= 3:
				for k in range(start, x):
					if r.cls[y * w + k] == Class.ROCK:
						r.cls[y * w + k] = Class.PLATFORM
			x = maxi(x, start + 1)
	r.air.resize(n)
	var spiked := 0
	for y in h:
		for x in w:
			var i := y * w + x
			if rock[i] == 1:
				r.solid[lo + Vector2i(x, y)] = true
				r.spikes[i] = 0
			else:
				r.air[i] = 1
				spiked += r.spikes[i]
	r.spike_share = float(spiked) / maxf(r.area, 1)
	# Platforms standing free in the open (no other rock touching them).
	var plat := PackedByteArray()
	plat.resize(n)
	for i in n:
		plat[i] = 1 if rock[i] == 1 and r.cls[i] == Class.PLATFORM else 0
	for comp in _components(plat, w, h):
		var free := true
		for i: int in comp:
			var x := i % w
			@warning_ignore("integer_division")
			var y := i / w
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var xx := x + dx
					var yy := y + dy
					if xx < 0 or yy < 0 or xx >= w or yy >= h:
						free = false
					elif rock[yy * w + xx] == 1 and plat[yy * w + xx] == 0:
						free = false
		if free:
			var cells: Array[Vector2i] = []
			for i: int in comp:
				@warning_ignore("integer_division")
				cells.append(lo + Vector2i(i % w, i / w))
			r.platforms.append(cells)
	r.stats = MDSCaveStats.measure(r.air, w, h, r.area)
	r.px_class = pixels
	r.px_solid = solid_px
	r.px_w = iw
	r.px_h = ih
	r.px_scale = Vector2(sx, sy)
	r.px_origin = Vector2(ox, oy)
	r.square = MDSCaveRockShapes.is_square(solid_px, iw, ih)
	_read = r
	_read_key = key
	return r

static func _touches_outside(comp: PackedInt32Array, room: PackedByteArray, w: int, h: int) -> bool:
	for i in comp:
		var x := i % w
		for j in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
			if j >= 0 and j < room.size() and room[j] == 0:
				return true
	return false

## Rock at (x, y) with open space above it and below its slab (1 or 2 cells thick).
static func _is_ledge(rock: PackedByteArray, room: PackedByteArray, w: int, h: int, x: int, y: int) -> bool:
	var i := y * w + x
	if rock[i] == 0 or room[i] == 0 or rock[i - w] == 1:
		return false
	if rock[i + w] == 0:
		return true
	return y + 2 < h and rock[i + 2 * w] == 0
