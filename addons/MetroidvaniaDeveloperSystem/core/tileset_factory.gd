@tool
class_name MDSTilesetFactory
extends RefCounted
## Generates a starter pixel-art tileset so rooms can be painted before any art exists, in one of
## [constant PALETTES]: "cave" (a mossy cave, gray-blue stone in the dark: the default) or
## "daylight" (an open world's: brown earth under bright grass, green hills behind, see
## [constant DAYLIGHT_PATH]), "flooded" (blue-gray stone, teal weed) or "ruins" (warm sandstone).
## Pixels are drawn at 16 px and scaled 2x (32 px tiles).
##
## Atlas layout (32 px tiles, 8 columns):
## - rows 0-1: "Rock" terrain (terrain set 0), 16 tiles indexed by connected sides
##   (1 = right, 2 = bottom, 4 = left, 8 = top). Exposed tops get moss. Solid collision.
## - rows 2-3: "Cave wall" terrain (terrain set 1) for the Background layer.
## - row 4: foliage x4 (background), grass, fern, flower, mushroom.
## - row 5: vine top, vine middle, vine end, small stalactite, large stalactite, hanging moss.
## Decoration tiles carry an "mds_kind" custom data string used by auto-decorate.

## Where the starter tileset is made when a room has none.
const DEFAULT_PATH := "res://mds_tiles/mds_cave_tileset.tres"
## The daylight one ([method get_or_create] makes it there in the "daylight" palette): set it as
## the world's Room tileset (World settings) for bright outdoor rooms.
const DAYLIGHT_PATH := "res://mds_tiles/mds_daylight_tileset.tres"
## Name of the custom data layer (a String) that tags decoration tiles with their kind.
const KIND_LAYER := "mds_kind"

const PX := 16
const SCALE := 2
const TILE := PX * SCALE
const COLS := 8
const ROWS := 6

const TERRAIN_ROCK := Vector2i(0, 0) ## terrain set, terrain
const TERRAIN_WALL := Vector2i(1, 0)
const FOLIAGE: Array[Vector2i] = [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4)]
const DECOR := {
	"grass": Vector2i(4, 4), "fern": Vector2i(5, 4), "flower": Vector2i(6, 4), "mushroom": Vector2i(7, 4),
	"vine_top": Vector2i(0, 5), "vine_mid": Vector2i(1, 5), "vine_end": Vector2i(2, 5),
	"stalactite_small": Vector2i(3, 5), "stalactite_large": Vector2i(4, 5), "hanging_moss": Vector2i(5, 5),
}

# Palette (close to lush cave pixel art: gray-blue stone, bright moss, teal depths).
const ROCK_DARK := Color("#1b1d24")
const ROCK := Color("#2c3039")
const STONE := Color("#4d5361")
const STONE_LIGHT := Color("#7b8394")
const MOSS_DARK := Color("#1f4a16")
const MOSS := Color("#3f8a22")
const MOSS_LIGHT := Color("#79c43a")
const MOSS_TIP := Color("#c4ef62")
const WALL := Color("#0f2826")
const WALL_LIGHT := Color("#173a35")
const LEAF_DARK := Color("#0f2f2a")
const LEAF := Color("#1b4f43")
const LEAF_LIGHT := Color("#2c7560")

## The palettes the tileset is drawn in: name -> its colors.
const PALETTES := {
	"cave": {"rock_dark": ROCK_DARK, "rock": ROCK, "stone": STONE, "stone_light": STONE_LIGHT,
		"moss_dark": MOSS_DARK, "moss": MOSS, "moss_light": MOSS_LIGHT, "moss_tip": MOSS_TIP,
		"wall": WALL, "wall_light": WALL_LIGHT, "leaf_dark": LEAF_DARK, "leaf": LEAF, "leaf_light": LEAF_LIGHT},
	# Bright: an open world under the sky.
	"daylight": {"rock_dark": Color("#4a3220"), "rock": Color("#7a5434"), "stone": Color("#a07a52"), "stone_light": Color("#c9a273"),
		"moss_dark": Color("#2f7d23"), "moss": Color("#4fae2e"), "moss_light": Color("#8bd94a"), "moss_tip": Color("#d6f57a"),
		"wall": Color("#5f8a74"), "wall_light": Color("#76a28a"), "leaf_dark": Color("#2e6a3a"), "leaf": Color("#3f8f4a"), "leaf_light": Color("#66b85e")},
	# Wet: blue-gray stone under teal weed (the flooded biome).
	"flooded": {"rock_dark": Color("#1d2e3a"), "rock": Color("#2f4d5e"), "stone": Color("#4d7285"), "stone_light": Color("#7aa3b3"),
		"moss_dark": Color("#1f5a52"), "moss": Color("#2f8a7a"), "moss_light": Color("#5fc0a8"), "moss_tip": Color("#a8ecd8"),
		"wall": Color("#22404a"), "wall_light": Color("#2f5866"), "leaf_dark": Color("#1e4f4a"), "leaf": Color("#2b6e66"), "leaf_light": Color("#4f9a8c")},
	# Built: warm sandstone with dry moss (the ruined structure biome).
	"ruins": {"rock_dark": Color("#3a2e2a"), "rock": Color("#5e4a40"), "stone": Color("#8c7560"), "stone_light": Color("#b8a184"),
		"moss_dark": Color("#4a5a2a"), "moss": Color("#6e7f3a"), "moss_light": Color("#9aa85a"), "moss_tip": Color("#cfd38a"),
		"wall": Color("#4a3c36"), "wall_light": Color("#64524a"), "leaf_dark": Color("#3f4a26"), "leaf": Color("#586a34"), "leaf_light": Color("#7f9350")},
}

## The palette being drawn.
static var _pal: Dictionary = PALETTES.cave

## Creates (or loads) the starter tileset at [param path] (.tres), in [param palette] (one of
## [constant PALETTES]; empty: "daylight" at [constant DAYLIGHT_PATH], else "cave"). Its atlas
## is the PNG next to it, for artists to repaint: linked in the editor, packed into the .tres
## (compressed, without loss) elsewhere. Never the image itself, which Godot would write out byte
## by byte.
static func get_or_create(path := DEFAULT_PATH, palette := "") -> TileSet:
	if palette.is_empty():
		palette = "daylight" if path == DAYLIGHT_PATH else "cave"
	if path == DEFAULT_PATH:
		path = MDSLegacy.tileset_path(path)
	if ResourceLoader.exists(path):
		var existing := load(path) as TileSet
		if existing:
			return existing
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var img := build_image(palette)
	var png := path.get_basename() + ".png"
	var atlas := MDSRoomPainter._file_texture(img, png)
	if atlas is PortableCompressedTexture2D:
		img.save_png(png)
	var ts := build_tileset(atlas, palette)
	ResourceSaver.save(ts, path)
	return load(path) as TileSet if ResourceLoader.exists(path) else ts

## The starter tileset, its atlas [param atlas] ([method build_image] of [param palette] in an
## [ImageTexture] when null).
static func build_tileset(atlas: Texture2D = null, palette := "cave") -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	ts.add_physics_layer()
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, KIND_LAYER)
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(0, TileSet.TERRAIN_MODE_MATCH_SIDES)
	ts.add_terrain(0)
	ts.set_terrain_name(0, 0, "Rock")
	ts.set_terrain_color(0, 0, (PALETTES.get(palette, PALETTES.cave) as Dictionary).moss)
	ts.add_terrain_set()
	ts.set_terrain_set_mode(1, TileSet.TERRAIN_MODE_MATCH_SIDES)
	ts.add_terrain(1)
	ts.set_terrain_name(1, 0, "Cave wall")
	ts.set_terrain_color(1, 0, (PALETTES.get(palette, PALETTES.cave) as Dictionary).wall_light)
	var src := TileSetAtlasSource.new()
	src.texture = atlas if atlas else ImageTexture.create_from_image(build_image(palette))
	src.texture_region_size = Vector2i(TILE, TILE)
	ts.add_source(src, 0)
	var sides := [TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_SIDE]
	var half := TILE / 2.0
	for m in 16:
		for terrain_set in 2:
			var coords := Vector2i(m % COLS, m / COLS + terrain_set * 2)
			src.create_tile(coords)
			var td := src.get_tile_data(coords, 0)
			td.terrain_set = terrain_set
			td.terrain = 0
			for i in 4:
				if m & (1 << i):
					td.set_terrain_peering_bit(sides[i], 0)
			td.set_custom_data(KIND_LAYER, "rock" if terrain_set == 0 else "wall")
			if terrain_set == 0:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]))
	for i in FOLIAGE.size():
		src.create_tile(FOLIAGE[i])
		src.get_tile_data(FOLIAGE[i], 0).set_custom_data(KIND_LAYER, "foliage")
	for kind in DECOR:
		src.create_tile(DECOR[kind])
		src.get_tile_data(DECOR[kind], 0).set_custom_data(KIND_LAYER, kind)
	return ts

# --- Pixel art ------------------------------------------------------------------------------

## The atlas, drawn in [param palette] (see [constant PALETTES]).
static func build_image(palette := "cave") -> Image:
	_pal = PALETTES.get(palette, PALETTES.cave)
	var img := Image.create(COLS * PX, ROWS * PX, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	for m in 16:
		_rock_tile(img, Vector2i(m % COLS, m / COLS) * PX, m, 100 + m)
		_wall_tile(img, Vector2i(m % COLS, m / COLS + 2) * PX, m, 200 + m)
	for i in 4:
		_foliage_tile(img, FOLIAGE[i] * PX, 300 + i)
	_grass(img, DECOR.grass * PX, 401)
	_fern(img, DECOR.fern * PX, 402)
	_flower(img, DECOR.flower * PX, 403)
	_mushroom(img, DECOR.mushroom * PX, 404)
	_vine(img, DECOR.vine_top * PX, 0, 405)
	_vine(img, DECOR.vine_mid * PX, 1, 406)
	_vine(img, DECOR.vine_end * PX, 2, 407)
	_stalactite(img, DECOR.stalactite_small * PX, 7, 408)
	_stalactite(img, DECOR.stalactite_large * PX, 14, 409)
	_hanging_moss(img, DECOR.hanging_moss * PX, 410)
	img.resize(COLS * TILE, ROWS * TILE, Image.INTERPOLATE_NEAREST)
	_pal = PALETTES.cave
	return img

static func _px(img: Image, o: Vector2i, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < PX and y < PX:
		img.set_pixel(o.x + x, o.y + y, c)

static func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r

## Stone-filled rock. [param m] bits: 1 right, 2 bottom, 4 left, 8 top = connected.
static func _rock_tile(img: Image, o: Vector2i, m: int, s: int) -> void:
	var r := _rng(s)
	for y in PX:
		for x in PX:
			_px(img, o, x, y, _pal.rock)
	# Stones.
	for i in 5:
		var cx := r.randi_range(1, PX - 2)
		var cy := r.randi_range(1, PX - 2)
		var rx := r.randi_range(2, 3)
		var ry := r.randi_range(1, 2)
		for y in range(-ry - 1, ry + 2):
			for x in range(-rx - 1, rx + 2):
				var d := pow(float(x) / (rx + 0.5), 2) + pow(float(y) / (ry + 0.5), 2)
				if d <= 1.0:
					_px(img, o, cx + x, cy + y, _pal.stone if d > 0.35 or y > 0 else _pal.stone_light)
				elif d <= 1.5:
					_px(img, o, cx + x, cy + y, _pal.rock_dark)
	var top := m & 8 == 0
	var bottom := m & 2 == 0
	var left := m & 4 == 0
	var right := m & 1 == 0
	if left:
		for y in PX:
			_px(img, o, 0, y, _pal.rock_dark)
			if r.randf() < 0.5:
				_px(img, o, 1, y, _pal.rock_dark)
	if right:
		for y in PX:
			_px(img, o, PX - 1, y, _pal.rock_dark)
			if r.randf() < 0.5:
				_px(img, o, PX - 2, y, _pal.rock_dark)
	if bottom:
		for x in PX:
			_px(img, o, x, PX - 1, _pal.rock_dark)
			if r.randf() < 0.35:
				# Small moss drips under ledges.
				_px(img, o, x, PX - 2, _pal.moss_dark)
	if top:
		# Moss cap with a bumpy lower edge.
		for x in PX:
			var h := 3 + int(2.5 * (0.5 + 0.5 * sin(x * 1.3 + s))) + r.randi_range(0, 1)
			for y in h:
				var c: Color = _pal.moss
				if y == 0:
					c = _pal.moss_light if r.randf() < 0.75 else _pal.moss_tip
				elif y == h - 1:
					c = _pal.moss_dark
				_px(img, o, x, y, c)
		for i in 3:
			_px(img, o, r.randi_range(1, PX - 2), r.randi_range(1, 2), _pal.moss_tip)
		# Moss creeping down exposed sides from the top.
		if left:
			for y in r.randi_range(4, 8):
				_px(img, o, 0, y, _pal.moss if y % 3 else _pal.moss_light)
		if right:
			for y in r.randi_range(4, 8):
				_px(img, o, PX - 1, y, _pal.moss if y % 3 else _pal.moss_light)

static func _wall_tile(img: Image, o: Vector2i, m: int, s: int) -> void:
	var r := _rng(s)
	for y in PX:
		for x in PX:
			var c: Color = _pal.wall if r.randf() < 0.85 else _pal.wall_light
			_px(img, o, x, y, c)
	var edge := Color(_pal.wall, 0.0)
	if m & 8 == 0:
		for x in PX:
			_px(img, o, x, 0, edge)
			if r.randf() < 0.6:
				_px(img, o, x, 1, edge)
	if m & 2 == 0:
		for x in PX:
			_px(img, o, x, PX - 1, edge)
	if m & 4 == 0:
		for y in PX:
			_px(img, o, 0, y, edge)
	if m & 1 == 0:
		for y in PX:
			_px(img, o, PX - 1, y, edge)

## Soft overlapping leaf bubbles, like dense background jungle.
static func _foliage_tile(img: Image, o: Vector2i, s: int) -> void:
	var r := _rng(s)
	for y in PX:
		for x in PX:
			_px(img, o, x, y, _pal.leaf_dark)
	for i in 6:
		var cx := r.randi_range(-2, PX + 1)
		var cy := r.randi_range(-2, PX + 1)
		var rad := r.randf_range(3.0, 5.5)
		for y in range(-6, 7):
			for x in range(-6, 7):
				var d := Vector2(x, y).length()
				if d <= rad:
					var c: Color = _pal.leaf
					if d <= rad * 0.45 and y < 0:
						c = _pal.leaf_light
					elif d > rad - 1.0:
						c = _pal.leaf_dark
					# Wrap so tiles repeat seamlessly.
					_px(img, o, posmod(cx + x, PX), posmod(cy + y, PX), c)

static func _grass(img: Image, o: Vector2i, s: int) -> void:
	var r := _rng(s)
	for x in range(1, PX - 1):
		var h := r.randi_range(2, 7)
		for y in h:
			_px(img, o, x, PX - 1 - y, _pal.moss_light if y < h - 1 else _pal.moss_tip)
		if r.randf() < 0.3:
			_px(img, o, x, PX - 1 - h, _pal.moss)

static func _fern(img: Image, o: Vector2i, _s: int) -> void:
	for y in range(4, PX):
		_px(img, o, 8, y, _pal.moss_dark)
	for i in 5:
		var y := 5 + i * 2
		for k in range(1, 6 - i / 2):
			_px(img, o, 8 - k, y - k / 2, _pal.moss if k % 2 else _pal.moss_light)
			_px(img, o, 8 + k, y - k / 2, _pal.moss if k % 2 else _pal.moss_light)

static func _flower(img: Image, o: Vector2i, s: int) -> void:
	_grass(img, o, s)
	for p in [Vector2i(5, 8), Vector2i(10, 6)]:
		_px(img, o, p.x, p.y, Color("#f2e36b"))
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			_px(img, o, p.x + d.x, p.y + d.y, Color("#e8f6ff"))

static func _mushroom(img: Image, o: Vector2i, _s: int) -> void:
	for y in range(10, PX):
		_px(img, o, 7, y, Color("#d8d2b8"))
		_px(img, o, 8, y, Color("#d8d2b8"))
	for y in range(6, 10):
		for x in range(3 + (9 - y), 13 - (9 - y)):
			_px(img, o, x, y, Color("#5fd6c0") if y > 6 else Color("#a8f5e6"))

## Vines: 0 = top (attaches to a ceiling), 1 = middle, 2 = end.
static func _vine(img: Image, o: Vector2i, part: int, s: int) -> void:
	var r := _rng(s)
	for y in PX:
		if part == 2 and y > 11:
			break
		var x := 7 + int(round(sin(y * 0.6) * 1.5))
		_px(img, o, x, y, _pal.moss_dark)
		_px(img, o, x + 1, y, _pal.moss)
		if y % 4 == 1:
			_px(img, o, x - 1, y, _pal.moss_light)
			_px(img, o, x + 2, y + 1, _pal.moss_light)
	if part == 0:
		for x in range(4, 12):
			_px(img, o, x, 0, _pal.moss)
			if r.randf() < 0.5:
				_px(img, o, x, 1, _pal.moss_dark)

static func _stalactite(img: Image, o: Vector2i, length: int, _s: int) -> void:
	for y in length:
		var w := int(round(4.0 * (1.0 - float(y) / length)))
		for x in range(8 - w, 8 + w + 1):
			var c: Color = _pal.stone if x < 8 else _pal.rock
			if x == 8 - w or x == 8 + w:
				c = _pal.rock_dark
			_px(img, o, x, y, c)

static func _hanging_moss(img: Image, o: Vector2i, s: int) -> void:
	var r := _rng(s)
	for x in range(1, PX - 1):
		var h := r.randi_range(2, 9)
		for y in h:
			_px(img, o, x, y, _pal.moss if y < h - 1 else _pal.moss_light)
