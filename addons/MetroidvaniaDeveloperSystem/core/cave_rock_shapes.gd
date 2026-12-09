@tool
class_name MDSCaveRockShapes
extends RefCounted
## The rock of a cave made from a picture ([MDSCaveFromImage]) as rock, not square tiles: the
## Terrain's cells are traced into smooth freeform shapes ([MDSFreeform], solid), their edges
## where the picture's rock is inside each cell (Match the picture) or rounded and roughened
## (New variation). The dark shapes in front are traced the same way, and the Background
## becomes one smooth picture of the picture's open-space colors.
##
## The cave's paths stay as they were made: rock gives way to the picture's open space by at
## most half a cell ([constant ERODE]) and reaches into an open cell by at most a quarter
## ([constant INTRUDE]), and the cells given as exact (doorways, ladders, the floors under
## spikes) keep their square edges. A picture whose rock is blocky (straight sides, square
## corners: [method is_square]) keeps its tiles.

## Mask samples across a cell.
const SUB := 4
## Cells of rock traced past the room's box, out of the camera's sight.
const MARGIN := 3
## How far, in cells, rock may give way to open space, and reach into an open cell.
const ERODE := 0.5
const INTRUDE := 0.25
## The least share of the outline of a picture's rock along straight, square edges for it to
## be blocky.
const SQUARE_SHARE := 0.8
## How the rock is made ([code]cave.image_rock[/code]): blocky pictures as tiles, others as
## shapes; always shapes; always tiles.
const ROCK_AS: PackedStringArray = ["auto", "shapes", "tiles"]
const ROCK_AS_NAMES: PackedStringArray = ["Detect (shapes, tiles for a blocky picture)", "Rock shapes", "Tiles"]
## Pixels of the Background's picture per cell.
const BACK_PX := 2

## Whether the rock of a picture (its solid pixels, [param solid] of [param w] by [param h]) is
## blocky: most of its outline straight and square to the picture's sides.
static func is_square(solid: PackedByteArray, w: int, h: int) -> bool:
	if solid.size() != w * h or w < 4 or h < 4:
		return false
	var bm := BitMap.new()
	bm.create(Vector2i(w, h))
	for i in solid.size():
		if solid[i] == 1:
			@warning_ignore("integer_division")
			bm.set_bit(i % w, i / w, true)
	var total := 0.0
	var straight := 0.0
	for poly: PackedVector2Array in bm.opaque_to_polygons(Rect2i(0, 0, w, h), 1.5):
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			# Along the picture's own edge doesn't count.
			if (a.x <= 0.5 and b.x <= 0.5) or (a.y <= 0.5 and b.y <= 0.5) or (a.x >= w - 0.5 and b.x >= w - 0.5) or (a.y >= h - 0.5 and b.y >= h - 0.5):
				continue
			var d := b - a
			var length := d.length()
			total += length
			if length >= 6.0 and (absf(d.x) <= length * 0.05 or absf(d.y) <= length * 0.05):
				straight += length
	return total > 0.0 and straight / total >= SQUARE_SHARE

## Whether a cave made from [param read] with [param cave]'s settings gets rock shapes.
static func wanted(cave: Dictionary, read: MDSCaveImageRead) -> bool:
	match str(cave.get("image_rock", "auto")):
		"shapes":
			return true
		"tiles":
			return false
	return read != null and not read.square

## Traces [param painter]'s Terrain (and Foreground) into shapes and takes their tiles out (see
## the class). [param exact]: cells whose edges stay square. Returns {rock, front} (shapes made).
static func make(painter: MDSRoomPainter, read: MDSCaveImageRead, cave: Dictionary, lo: Vector2i, hi: Vector2i, exact: Dictionary, fills: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"rock": 0, "front": 0}
	var match_it := not MDSCaveFromImage.is_variation(cave)
	var rough := float(cave.get("roughness", 0.0))
	var amount := 0.3 if not match_it else rough * 0.5
	var terrain: TileMapLayer = painter.layers["Terrain"]
	var rock: Dictionary = {}
	for c in terrain.get_used_cells():
		rock[c] = true
	if not rock.is_empty():
		var picture := func(p: Vector2) -> bool: return read.solid_at(p)
		var mask := _mask(rock, read, lo, hi, exact, picture if match_it else Callable(), amount, rng.randi())
		var style := rock_style(painter, read, fills)
		for d: Dictionary in _trace(painter, mask, lo):
			var f := painter.add_freeform(d.points, style, "Freeform", true)
			_mark(f, "PictureRock%d" % (out.rock + 1), d, rng)
			out.rock += 1
		_reground_stamps(painter, mask, lo)
		terrain.clear()
		painter.layers["Decor"].clear()
	var front_layer: TileMapLayer = painter.layers["Foreground"]
	var front: Dictionary = {}
	for c in front_layer.get_used_cells():
		front[c] = true
	if not front.is_empty():
		var in_front := func(p: Vector2) -> bool: return read.pixel_at(p) == MDSCaveImageReader.Class.FOREGROUND
		var mask := _mask(front, read, lo, hi, {}, in_front if match_it else Callable(), amount, rng.randi())
		var color: Color = read.colors.get(MDSCaveImageReader.Class.FOREGROUND, Color("#03070a"))
		var fill: Dictionary = fills.get("foreground", {})
		if str(fill.get("type", "")) == "color":
			color = fill.color
		var style := MDSDrawingTracer.solid_style(color, MDSDrawingTracer.Layer.FOREGROUND)
		for d: Dictionary in _trace(painter, mask, lo):
			var f := painter.add_freeform(d.points, style, "FreeformFront", false)
			_mark(f, "PictureFront%d" % (out.front + 1), d, rng)
			out.front += 1
		front_layer.clear()
	painter.dirty = true
	return out

static func _mark(f: MDSFreeform, shape_name: String, d: Dictionary, rng: RandomNumberGenerator) -> void:
	f.smooth = d.smooth
	f.seed_value = rng.randi() % 100000
	f.name = shape_name
	f.set_meta(MDSCaveFromImage.PICTURE_META, true)
	f.set_meta(MDSRoomPainter.GENERATED_META, true)
	if not (d.seams as PackedFloat32Array).is_empty():
		f.set_meta(&"mds_seams", d.seams)

## A mask of [param cells] ({Vector2i: true}) at [constant SUB] samples a cell over the box
## [param lo] to [param hi] and [constant MARGIN] cells around: {bits (PackedByteArray), w, h,
## from (the first cell)}. Where the picture ([param picture](point in cells from lo) -> bool,
## empty for none) agrees with a cell, the edge follows it; elsewhere the cells are rounded and
## roughened by [param amount] of noise.
static func _mask(cells: Dictionary, read: MDSCaveImageRead, lo: Vector2i, hi: Vector2i, exact: Dictionary, picture: Callable, amount: float, noise_seed: int) -> Dictionary:
	var from := lo - Vector2i(MARGIN, MARGIN)
	var to := hi + Vector2i(MARGIN, MARGIN)
	var cw := to.x - from.x + 1
	var ch := to.y - from.y + 1
	var mw := cw * SUB
	var mh := ch * SUB
	# The cells, the box's edge cells carried on past it.
	var on := PackedByteArray()
	on.resize(cw * ch)
	for y in ch:
		for x in cw:
			var c := Vector2i(clampi(from.x + x, lo.x, hi.x), clampi(from.y + y, lo.y, hi.y))
			on[y * cw + x] = 1 if cells.has(c) else 0
	# Rounded: the cells' samples blurred.
	var base := PackedFloat32Array()
	base.resize(mw * mh)
	for y in mh:
		for x in mw:
			@warning_ignore("integer_division")
			base[y * mw + x] = float(on[(y / SUB) * cw + x / SUB])
	var round_it := MDSCaveImageReader._box(base, mw, mh, SUB - 1)
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.frequency = 1.0 / (SUB * 1.6)
	# What the edge wants: the picture where it agrees with the cells, else the cells rounded
	# (and roughened); smoothed, so the picture's specks and pixel steps go.
	var want := PackedFloat32Array()
	want.resize(mw * mh)
	for y in mh:
		@warning_ignore("integer_division")
		var cy := y / SUB
		for x in mw:
			@warning_ignore("integer_division")
			var cx := x / SUB
			var i := y * mw + x
			var cell := from + Vector2i(cx, cy)
			var inside_box := cell.x >= lo.x and cell.y >= lo.y and cell.x <= hi.x and cell.y <= hi.y
			var v := round_it[i]
			if picture.is_valid() and inside_box and read.solid.has(cell) == (on[cy * cw + cx] == 1):
				var p := Vector2((x + 0.5) / SUB + from.x - lo.x, (y + 0.5) / SUB + from.y - lo.y)
				v = 1.0 if picture.call(p) else 0.0
			if amount > 0.0:
				v += noise.get_noise_2d(x, y) * amount
			want[i] = v
	want = MDSCaveImageReader._box(want, mw, mh, 2)
	# Within reach of the cells: rock gives way by at most ERODE, reaches into open space by at
	# most INTRUDE; then rounded once more, and the open cells' limit kept.
	var erode := ERODE * SUB
	var intrude := INTRUDE * SUB
	var near_other := PackedFloat32Array()
	near_other.resize(mw * mh)
	for y in mh:
		@warning_ignore("integer_division")
		var cy := y / SUB
		var ly := (y % SUB) + 0.5
		for x in mw:
			@warning_ignore("integer_division")
			var cx := x / SUB
			var lx := (x % SUB) + 0.5
			var i := y * mw + x
			var solid := on[cy * cw + cx] == 1
			var near := INF
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx: int = cx + dx
					var ny: int = cy + dy
					if nx < 0 or ny < 0 or nx >= cw or ny >= ch or (on[ny * cw + nx] == 1) == solid:
						continue
					var ax := 0.0 if dx == 0 else (lx if dx < 0 else SUB - lx)
					var ay := 0.0 if dy == 0 else (ly if dy < 0 else SUB - ly)
					near = minf(near, Vector2(ax, ay).length())
			near_other[i] = near
			if solid:
				want[i] = maxf(want[i], clampf((near - erode * 0.5) / (erode * 0.5), 0.0, 1.0))
			else:
				want[i] = minf(want[i], clampf(1.0 - near / intrude, 0.0, 1.0) * 2.0)
	want = MDSCaveImageReader._box(want, mw, mh, 1)
	var bits := PackedByteArray()
	bits.resize(mw * mh)
	for y in mh:
		@warning_ignore("integer_division")
		var cy := y / SUB
		for x in mw:
			@warning_ignore("integer_division")
			var cx := x / SUB
			var i := y * mw + x
			var cell := from + Vector2i(cx, cy)
			var solid := on[cy * cw + cx] == 1
			if exact.has(cell):
				bits[i] = 1 if solid else 0
			elif solid:
				bits[i] = 1 if want[i] >= 0.5 or near_other[i] >= erode else 0
			else:
				bits[i] = 1 if want[i] >= 0.5 and near_other[i] < intrude and not _next_to_exact(cell, exact) else 0
	return {"bits": bits, "w": mw, "h": mh, "from": from}

static func _next_to_exact(c: Vector2i, exact: Dictionary) -> bool:
	if exact.is_empty():
		return false
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if exact.has(c + d):
			return true
	return false

## The shapes of [param mask] ([method _mask]) in [param painter]'s room: [{points, smooth,
## seams}], as [method MDSDrawingTracer.trace] makes them.
static func _trace(painter: MDSRoomPainter, mask: Dictionary, lo: Vector2i) -> Array:
	var mw: int = mask.w
	var mh: int = mask.h
	var bits: PackedByteArray = mask.bits
	var cell := painter.cell_rect("Terrain", lo)
	var step := cell.size / SUB
	var origin := painter.cell_rect("Terrain", mask.from).position
	var bm := BitMap.new()
	bm.create(Vector2i(mw + 2, mh + 2))
	var inv := BitMap.new()
	inv.create(Vector2i(mw + 2, mh + 2))
	inv.set_bit_rect(Rect2i(0, 0, mw + 2, mh + 2), true)
	for y in mh:
		for x in mw:
			if bits[y * mw + x] == 1:
				bm.set_bit(x + 1, y + 1, true)
				inv.set_bit(x + 1, y + 1, false)
	var all := Rect2i(0, 0, mw + 2, mh + 2)
	var place := func(poly: PackedVector2Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in poly:
			out.append(origin + (q - Vector2.ONE) * step)
		return out
	var outers: Array[PackedVector2Array] = []
	for poly: PackedVector2Array in bm.opaque_to_polygons(all, 0.8):
		outers.append(place.call(poly))
	var holes: Array[PackedVector2Array] = []
	for poly: PackedVector2Array in inv.opaque_to_polygons(all, 0.8):
		var b := MDSGeometry.bounds(poly)
		if b.position.x > 0.5 and b.position.y > 0.5 and b.end.x < mw + 1.5 and b.end.y < mh + 1.5:
			holes.append(place.call(poly))
	var min_size := cell.size.x * 0.5
	var min_area := min_size * min_size
	var pieces := MDSDrawingTracer.assemble(outers, holes, min_area)
	var cuts := MDSDrawingTracer.seam_lines(pieces)
	var tolerance := step.x * 0.6
	var out: Array = []
	for piece in pieces:
		var seams := PackedFloat32Array()
		for x in cuts:
			if MDSDrawingTracer._has_vertical_edge(piece, x):
				seams.append(x)
		var simple := MDSGeometry.simplify_closed(piece, tolerance)
		simple = MDSDrawingTracer.sharpen_at(MDSDrawingTracer.densify(simple, maxf(tolerance * 4.0, cell.size.x * 0.75)), seams)
		for part in MDSFreeform.repair_points(simple, true):
			var pts: PackedVector2Array = part.points
			var bb := MDSGeometry.bounds(pts)
			if pts.size() >= 3 and maxf(bb.size.x, bb.size.y) >= min_size and absf(MDSGeometry.signed_area(pts)) >= min_area:
				out.append({"points": pts, "smooth": part.smooth, "seams": seams})
	return out

## Puts the stamps a generation scattered on the floors back on the rock where it now is.
static func _reground_stamps(painter: MDSRoomPainter, mask: Dictionary, lo: Vector2i) -> void:
	var mw: int = mask.w
	var mh: int = mask.h
	var bits: PackedByteArray = mask.bits
	var step := painter.cell_rect("Terrain", lo).size / SUB
	var origin := painter.cell_rect("Terrain", mask.from).position
	for g in MDSRoomPainter.STAMP_GROUPS:
		for node in painter.items(g):
			if not node.has_meta(MDSRoomPainter.GENERATED_META) or not node is Node2D:
				continue
			var s := node as Node2D
			var x := int(floor((s.position.x - origin.x) / step.x))
			var y := int(round((s.position.y - origin.y) / step.y))
			if x < 0 or x >= mw:
				continue
			# The first rock under it, from a quarter cell above to half a cell under.
			for yy in range(maxi(0, y - SUB / 4), mini(mh, y + SUB / 2 + 1)):
				if bits[yy * mw + x] == 1:
					s.position.y = origin.y + yy * step.y
					break

## The style of the rock shapes: the Terrain's own tiles when its fill is a terrain of the
## tileset (one of its middle tiles, repeated), else a solid fill of the rock's color.
static func rock_style(painter: MDSRoomPainter, read: MDSCaveImageRead, fills: Dictionary) -> MDSFreeformStyle:
	var f: Dictionary = fills.get("terrain", {})
	var color := MDSCaveFromImage.rock_color(painter, read, fills)
	var st := MDSDrawingTracer.solid_style(color, MDSDrawingTracer.Layer.TERRAIN)
	st.display_name = "Picture rock #%s" % color.to_html(false)
	if str(f.get("type", "")) == "terrain":
		var tex := _terrain_texture(painter.tile_set, int(f.get("set", 0)), int(f.get("terrain", 0)))
		if tex:
			st.fill_texture = tex
			st.fill_color = Color.WHITE
			st.display_name = "Picture rock (terrain tiles)"
	return st

## A middle tile of terrain [param terrain] of set [param terrain_set] (every side of it the
## terrain), as a texture of its own; null when there is none.
static func _terrain_texture(ts: TileSet, terrain_set: int, terrain: int) -> Texture2D:
	if not ts:
		return null
	var best_src: TileSetAtlasSource = null
	var best_coords := Vector2i(-1, -1)
	var best_n := -1
	for i in ts.get_source_count():
		var src := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if not src or not src.texture:
			continue
		for t in src.get_tiles_count():
			var coords := src.get_tile_id(t)
			var td := src.get_tile_data(coords, 0)
			if td.terrain_set != terrain_set or td.terrain != terrain:
				continue
			var n := 0
			for side in TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER + 1:
				if td.is_valid_terrain_peering_bit(side) and td.get_terrain_peering_bit(side) == terrain:
					n += 1
			if n > best_n:
				best_n = n
				best_src = src
				best_coords = coords
	if not best_src:
		return null
	var img := MDSCaveFillMatcher._image_of(best_src.texture)
	if not img:
		return null
	return ImageTexture.create_from_image(img.get_region(best_src.get_tile_texture_region(best_coords)))

## The Background as one smooth picture of [param read]'s open-space colors over the box
## [param lo] to [param hi] (its tiles taken out), [param alpha] see-through. Returns it.
static func background(painter: MDSRoomPainter, read: MDSCaveImageRead, lo: Vector2i, hi: Vector2i, alpha := 1.0) -> MDSDrawing:
	var w := hi.x - lo.x + 1
	var h := hi.y - lo.y + 1
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fallback: Color = read.colors.get(MDSCaveImageReader.Class.OPEN, Color(0.1, 0.12, 0.14))
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(read.color_at(lo + Vector2i(x, y), fallback), alpha))
	img.resize(w * BACK_PX, h * BACK_PX, Image.INTERPOLATE_BILINEAR)
	var r := painter.cell_rect("Terrain", lo).merge(painter.cell_rect("Terrain", hi))
	var xform := Transform2D(0.0, r.size / Vector2(img.get_size()), 0.0, r.position)
	painter.layers["Background"].clear()
	var d := painter.add_drawing(ImageTexture.create_from_image(img), Rect2(), xform, "Background")
	d.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	d.name = "PictureBackground"
	d.set_meta(MDSCaveFromImage.PICTURE_META, true)
	d.set_meta(MDSRoomPainter.GENERATED_META, true)
	return d
