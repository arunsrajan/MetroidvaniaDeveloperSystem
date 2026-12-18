@tool
class_name MDS25DRoomKit
extends Resource
## A kit of 3D pieces that dresses every room built from its collision, so rooms look built from
## stone rather than plain blocks: the ground gets sandstone edges around carved cave rock, the
## one-way platforms become deep stone slabs held up by pillars at their edges (with room to walk
## inside, under and above them), ledges run along every floor's front edge, an arcade of arches
## stands behind the play plane and broken ruins fade into the haze far behind it. Each piece is
## built in (shaped from the room's 2D outlines) or your own 3D scene ([member ledge_scene],
## [member support_scene], [member arch_scene], [member ruin_scenes]), fitted to the size it fills.
## Nothing here collides: the 2D room still does all the physics.
## Set it on [member MDS25DRoomStyle.kit]; [MDS25DRoomBuilder] calls [method dress] for each room.

## The built-in looks, for [method preset].
const PRESETS := ["sandstone", "castle", "temple"]

@export_group("Stone")
## The texture on the ground, the platforms and the built-in pieces, projected from the side, front
## and top (it repeats every [member texture_metres]). Empty: built-in stone blocks.
@export var stone_texture: Texture2D
## Metres the stone texture repeats over.
@export_range(0.25, 32.0, 0.05) var texture_metres := 2.5
## The sides and fronts of the ground and platforms.
@export var stone_color := Color("#b39878")
## The tops of the ground and platforms.
@export var top_color := Color("#d2bf9f")
@export_group("Cave")
## Thick ground and walls show rough cave rock inside, framed by a border of dressed stone; the
## walls at the back of the rooms under platforms are cave rock too.
@export var cave_inside := true
## Your rock texture. Empty: built-in rough rock.
@export var rock_texture: Texture2D
## Metres the rock texture repeats over.
@export_range(0.25, 32.0, 0.05) var rock_metres := 4.5
@export var rock_color := Color("#7d6b5a")
## How wide the dressed stone border around the rock is (px).
@export_range(0.0, 512.0, 1.0) var border_width := 44.0
## How far the border stands out in front of the rock (m).
@export_range(0.0, 2.0, 0.01) var border_out := 0.14
@export_group("Platforms")
## Builds one-way platforms as deep, thick stone floors ([member platform_depth],
## [member platform_height]) in place of [member MDS25DRoomStyle.platform_depth] and
## [member MDS25DRoomStyle.platform_thickness]. Their collision is unchanged.
@export var deep_platforms := true
## How deep a platform is built (m).
@export_range(0.05, 20.0, 0.05) var platform_depth := 2.6
## How thick a platform is built (px).
@export_range(2.0, 256.0, 1.0) var platform_height := 40.0
@export_group("Ledges")
## A ledge along the front edge of every floor and platform top.
@export var ledges := true
## Your ledge piece, repeated along each edge. Empty: a built-in stone ledge with blocks under it.
@export var ledge_scene: PackedScene
## How tall a ledge is (px).
@export_range(2.0, 128.0, 1.0) var ledge_height := 14.0
## How far a ledge stands out in front of the ground (m).
@export_range(0.0, 2.0, 0.01) var ledge_out := 0.2
@export var ledge_color := Color("#8d7559")
## A second color stripe under the ledge (the painted band of a temple). Transparent: none.
@export var band_color := Color(0, 0, 0, 0)
@export_group("Pillars")
## Pillars at the left and right edges of every one-way platform, under it down to what it stands
## over, and above it up to a lintel and an arch: each platform becomes a room to walk inside.
@export var supports := true
## Your pillar piece, stretched to each pillar's height. Empty: a built-in pillar.
@export var support_scene: PackedScene
## How wide a pillar is (px).
@export_range(4.0, 256.0, 1.0) var support_width := 34.0
## More pillars under a platform between the two at its edges, wherever they stand further apart
## than this (px).
@export_range(32.0, 8192.0, 1.0) var support_spacing := 640.0
## The tallest pillar under a platform (px); with nothing nearer under it, it gets none.
@export_range(16.0, 8192.0, 1.0) var support_max := 720.0
## Pillars above each platform too, up to a lintel with an arch under it; not where something lies
## over the platform nearer than [member above_height].
@export var pillars_above := true
## How tall the pillars above a platform stand (px).
@export_range(32.0, 4096.0, 1.0) var above_height := 224.0
## A wall behind the room under each platform, between its edge pillars.
@export var inner_walls := true
@export var inner_color := Color("#6a5848")
## The room (m) the pillars and walls leave in front of them for the player to walk through.
@export_range(0.0, 5.0, 0.01) var walk_room := 0.35
@export_group("Arcade")
## Rows of arches behind the play plane, filling the room from its bottom to its top.
@export var arcade := true
## Your arch piece, fitted to each arch. Empty: a built-in arch with its piers.
@export var arch_scene: PackedScene
## How wide one arch is, pier included (px).
@export_range(32.0, 4096.0, 1.0) var arch_width := 288.0
## How tall one row of arches is (px).
@export_range(32.0, 4096.0, 1.0) var arch_height := 352.0
## How wide a pier between arches is (px).
@export_range(4.0, 1024.0, 1.0) var pier_width := 56.0
## How far behind the play plane the arcade stands (m), past [member MDS25DRoomStyle.depth_back].
@export_range(0.0, 60.0, 0.1) var arcade_depth := 4.5
## How thick the arcade is (m).
@export_range(0.05, 10.0, 0.05) var arcade_thickness := 0.8
@export var arcade_color := Color("#9d8366")
@export_group("Ruins")
## Broken columns, blocks and arches scattered far behind the arcade.
@export var ruins := true
## Your ruin pieces, picked at random. Empty: built-in broken stone.
@export var ruin_scenes: Array[PackedScene] = []
## Ruins per 1000 px of room width.
@export_range(0.0, 64.0, 0.1) var ruin_density := 6.0
## The nearest (m behind the play plane) and furthest ruins.
@export_range(0.0, 200.0, 0.1) var ruin_depth := 9.0
@export_range(0.0, 200.0, 0.1) var ruin_depth_far := 16.0
@export var ruin_color := Color("#bdb4a8")
@export_group("Haze")
## The color far things fade into, and the wall at the very back.
@export var haze_color := Color("#aaa397")
## How much the arcade (half) and the ruins (most) fade into [member haze_color].
@export_range(0.0, 1.0, 0.01) var haze := 0.4
## How far behind the play plane the back wall stands (m), in [member haze_color].
@export_range(0.5, 400.0, 0.1) var back_depth := 22.0
## Picks the ruins and the ledge blocks; the same seed builds the same room.
@export var seed := 1

## A kit with a built-in look: sandstone (warm ruins in a pale haze), castle (grey stone in a blue
## dusk) or temple (sandstone with blue bands and tiles).
static func preset(name: String) -> MDS25DRoomKit:
	var k := MDS25DRoomKit.new()
	match name:
		"castle":
			k.stone_color = Color("#6f7276")
			k.top_color = Color("#8f9396")
			k.ledge_color = Color("#55585c")
			k.arcade_color = Color("#5d636b")
			k.ruin_color = Color("#6d7885")
			k.haze_color = Color("#66748a")
			k.haze = 0.5
			k.inner_color = Color("#46494e")
			k.rock_color = Color("#4f5257")
		"temple":
			k.stone_color = Color("#bda07c")
			k.top_color = Color("#d8c4a2")
			k.ledge_color = Color("#a08462")
			k.band_color = Color("#5d86a6")
			k.arcade_color = Color("#a88c6c")
			k.ruin_color = Color("#c4bcb2")
			k.haze_color = Color("#aeaaa2")
			k.inner_color = Color("#8a7254")
			k.rock_color = Color("#80695a")
	return k

## The room's dressing: one Node3D with the ledges, pillars, arcade and ruins, each kind one mesh
## (its own scenes, where given, as children). [param solids]: [method MDS25DRoomBuilder.collect]'s
## list; [param bounds]: the room (px).
func dress(solids: Array, bounds: Rect2, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts := PackedFloat64Array()) -> Node3D:
	var root := Node3D.new()
	root.name = "Kit"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var mat := material(style)
	# The arcade and ruins stand far behind: the ground's shadows on them would only darken them.
	var far_mat := mat.duplicate() as StandardMaterial3D
	far_mat.disable_receive_shadows = true
	var counts := {}
	var rock_mat := rock_material(style)
	rock_mat.disable_receive_shadows = true
	if cave_inside and border_width > 0.0:
		counts.borders = _borders(root, solids, style, mapping, cuts, mat)
	if ledges:
		counts.ledges = _ledges(root, solids, style, mapping, cuts, mat, rng)
	if supports:
		# Under the platforms the pillars and arches would sit in the platforms' shadow, too dark.
		var lit_mat := mat.duplicate() as StandardMaterial3D
		lit_mat.disable_receive_shadows = true
		counts.supports = _supports(root, solids, style, mapping, cuts, lit_mat, rock_mat if cave_inside else far_mat)
	if arcade and bounds.has_area():
		counts.arches = _arcade(root, bounds, style, mapping, cuts, far_mat)
	if ruins and bounds.has_area():
		counts.ruins = _ruins(root, bounds, style, mapping, cuts, far_mat, rng)
	root.set_meta(&"mds25d_kit", counts)
	return root

## The stone material of the kit's pieces and the ground it dresses.
func material(style: MDS25DRoomStyle) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	# The colors are picked as on screen (sRGB); read as linear they would wash out pale.
	m.vertex_color_is_srgb = true
	m.roughness = style.roughness if style else 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = stone_texture if stone_texture else builtin_stone()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / maxf(texture_metres, 0.01)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The texture is grey around 0.62: this brings the stone back to its colors.
	m.albedo_color = Color(1.6, 1.6, 1.6)
	return m

## The rough rock material of the cave inside the ground and the walls behind the rooms.
func rock_material(style: MDS25DRoomStyle) -> StandardMaterial3D:
	var m := material(style)
	m.albedo_texture = rock_texture if rock_texture else builtin_rock()
	m.uv1_scale = Vector3.ONE / maxf(rock_metres, 0.01)
	return m

# --- Borders ----------------------------------------------------------------------------------------

## The dressed stone strips (px) along the edges of the ground in [param solids], each lying
## [member border_width] in from its edge: {polygon, top (true: a floor's top edge, built the
## ground's whole depth so the floor is dressed stone; false: built only at the front, so the
## ground's sides show cave rock behind a rim)}. Edges against other ground are left bare.
func borders(solids: Array) -> Array:
	var out: Array = []
	var ground: Array = []
	for s: Dictionary in solids:
		if s.kind == MDS25DRoomBuilder.SOLID:
			ground.append(s.polygon)
	for poly: PackedVector2Array in ground:
		var sgn := 1.0 if MDSGeometry.signed_area(poly) > 0.0 else -1.0
		# Each strip is cut to the ground, so a thin or curved piece gets no spikes out of it.
		var grown := Geometry2D.offset_polygon(poly, 1.5)
		var clip: PackedVector2Array = grown[0] if not grown.is_empty() else poly
		# One band round the outline: neighbouring strips share their corners (mitred), so a
		# curved edge's band has no gaps between its short pieces.
		var n := poly.size()
		var normals := PackedVector2Array()
		for i in n:
			var d := poly[(i + 1) % n] - poly[i]
			normals.append(Vector2(d.y, -d.x).normalized() * sgn if d.length() > 0.001 else Vector2.ZERO)
		var r := MDS25DRoomBuilder._rect(poly)
		var w := minf(border_width, minf(r.size.x, r.size.y) * 0.5)
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for i in n:
			var na := normals[(i - 1 + n) % n]
			var nb := normals[i]
			var m := (na + nb).normalized() if (na + nb).length() > 0.001 else nb
			var k := 1.0 / maxf(m.dot(nb if nb != Vector2.ZERO else na), 0.5)
			inner.append(poly[i] - m * (w + 1.0) * k)
			outer.append(poly[i] + m * k)
		for i in n:
			var j := (i + 1) % n
			var n_out := normals[i]
			if n_out == Vector2.ZERO or _covered(ground, (poly[i] + poly[j]) * 0.5 + n_out * 3.0, poly):
				continue
			var strip := PackedVector2Array([outer[i], outer[j], inner[j], inner[i]])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(strip, clip):
				if piece.size() >= 3 and absf(MDSGeometry.signed_area(piece)) > 1.0:
					out.append({"polygon": piece, "top": n_out.y < -0.5})
	return out

func _borders(root: Node3D, solids: Array, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material) -> int:
	var st := _tool()
	var list := borders(solids)
	var front := style.depth_front + border_out
	# The rim on the ground's sides reaches as far back as the border is wide.
	var rim := minf(border_width / mapping.ppm, style.depth_back + style.depth_front)
	for b: Dictionary in list:
		var z0 := -style.depth_back if b.top else style.depth_front - rim
		MDS25DRoomBuilder.add_prism(st, b.polygon, mapping, z0, front, stone_color, top_color, true, cuts)
	_commit(root, st, "Borders", mat)
	return list.size()

# --- Ledges -----------------------------------------------------------------------------------------

## Top edges (px) of the floors in [param solids]: {a, b, z (front, m), kind}.
static func top_edges(solids: Array, style: MDS25DRoomStyle) -> Array:
	var out: Array = []
	var ground: Array = []
	for s: Dictionary in solids:
		if s.kind == MDS25DRoomBuilder.SOLID:
			ground.append(s.polygon)
	for s: Dictionary in solids:
		var poly: PackedVector2Array = s.polygon
		if poly.size() < 3:
			continue
		var sgn := 1.0 if MDSGeometry.signed_area(poly) > 0.0 else -1.0
		var z: float = MDS25DRoomBuilder.platform_depth(style) * 0.5 if s.kind == MDS25DRoomBuilder.PLATFORM else style.depth_front
		# In front of the dressed stone border, where the kit frames the ground with one.
		if s.kind == MDS25DRoomBuilder.SOLID and style.kit and style.kit.cave_inside and style.kit.border_width > 0.0:
			z += style.kit.border_out
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var d := b - a
			if d.length() < 4.0:
				continue
			var out2 := Vector2(d.y, -d.x).normalized() * sgn
			if out2.y < -0.7:
				if a.x > b.x:
					var t := a
					a = b
					b = t
				# Not an edge under more ground (tile layers are merged into stacked rectangles).
				if _covered(ground, (a + b) * 0.5 + Vector2(0.0, -3.0), poly):
					continue
				out.append({"a": a, "b": b, "z": z, "kind": s.kind})
	return out

static func _covered(ground: Array, p: Vector2, own: PackedVector2Array) -> bool:
	for poly: PackedVector2Array in ground:
		if poly != own and Geometry2D.is_point_in_polygon(p, poly):
			return true
	return false

func _ledges(root: Node3D, solids: Array, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material, rng: RandomNumberGenerator) -> int:
	var st := _tool()
	var n := 0
	for e: Dictionary in top_edges(solids, style):
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		var z: float = e.z
		if ledge_scene:
			var length := ledge_height * 6.0
			var count := maxi(1, roundi(a.distance_to(b) / length))
			for i in count:
				var p0 := a.lerp(b, float(i) / count)
				var p1 := a.lerp(b, float(i + 1) / count)
				_place(root, ledge_scene, Rect2(p0.x, minf(p0.y, p1.y), p1.x - p0.x, ledge_height), z - 0.3, z + ledge_out, mapping, atan2(p1.y - p0.y, p1.x - p0.x))
				n += 1
			continue
		var down := Vector2(0.0, ledge_height)
		# The ledge: a strip under the edge, standing out in front, its top just over the floor.
		var lip := Vector2(0.0, -2.0)
		MDS25DRoomBuilder.add_prism(st, PackedVector2Array([a + lip, b + lip, b + down, a + down]), mapping, z - 0.35, z + ledge_out, ledge_color, ledge_color.lightened(0.15), true, cuts)
		var under := ledge_height * 0.55
		if band_color.a > 0.0:
			MDS25DRoomBuilder.add_prism(st, PackedVector2Array([a + down, b + down, b + down + Vector2(0, under), a + down + Vector2(0, under)]), mapping, z - 0.3, z + ledge_out * 0.5, band_color, band_color, true, cuts)
		# Blocks under the ledge, like the ends of beams.
		var block := maxf(6.0, ledge_height * 0.7)
		var gap := block * 2.2
		var length := a.distance_to(b)
		var t := gap * 0.5 + rng.randf() * gap * 0.3
		while t + block < length - 2.0:
			var p := a.lerp(b, t / length) + down + (Vector2(0, under) if band_color.a > 0.0 else Vector2.ZERO)
			MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(p, Vector2(block, under))), mapping, z - 0.25, z + ledge_out * 0.7, ledge_color.darkened(0.12), ledge_color, true, cuts)
			t += gap
		n += 1
	_commit(root, st, "Ledges", mat)
	return n

# --- Supports ---------------------------------------------------------------------------------------

## The pillar frames of the one-way platforms in [param solids], one for each platform wide enough:
## {rect: the platform's slab (px), xs: where its pillars stand, bottoms: what each stands on (y, px;
## -INF: nothing within [member support_max]), top: the lintel's top above it (y; -INF: no pillars
## above, as something lies over it)}.
func frames(solids: Array, style: MDS25DRoomStyle) -> Array:
	var out: Array = []
	var slabs: Array = []
	for s: Dictionary in solids:
		var poly: PackedVector2Array = s.polygon
		if s.kind == MDS25DRoomBuilder.PLATFORM:
			poly = MDS25DRoomBuilder._platform_slab(poly, MDS25DRoomBuilder.platform_thickness(style))
		slabs.append(poly)
	var w := support_width
	for i in solids.size():
		if (solids[i] as Dictionary).kind != MDS25DRoomBuilder.PLATFORM:
			continue
		var r := MDS25DRoomBuilder._rect(slabs[i])
		var span := r.size.x - w - 4.0
		if span < w * 2.0:
			continue
		var others: Array = slabs.duplicate()
		others.remove_at(i)
		var gaps := maxi(1, ceili(span / support_spacing))
		var xs := PackedFloat64Array()
		var bottoms := PackedFloat64Array()
		for k in gaps + 1:
			var x := r.position.x + w * 0.5 + 2.0 + span * float(k) / gaps
			xs.append(x)
			bottoms.append(_ground_below(others, x, r.end.y, support_max))
		# Above: up to a lintel, unless something lies over the platform nearer than that.
		var top := -INF
		if pillars_above:
			var room := Rect2(r.position.x + w, r.position.y - above_height, r.size.x - w * 2.0, above_height - 1.0)
			var clear := true
			for o: PackedVector2Array in others:
				if MDS25DRoomBuilder._rect(o).intersects(room, true):
					clear = false
					break
			if clear:
				top = r.position.y - above_height
		out.append({"rect": r, "xs": xs, "bottoms": bottoms, "top": top})
	return out

## The nearest top of [param ground] under ([param x], [param y]) within [param reach] px, or -INF.
static func _ground_below(ground: Array, x: float, y: float, reach: float) -> float:
	var best := INF
	var line := PackedVector2Array([Vector2(x, y + 1.0), Vector2(x, y + reach)])
	for poly: PackedVector2Array in ground:
		for piece in Geometry2D.intersect_polyline_with_polygon(line, poly):
			for p in piece:
				best = minf(best, p.y)
	return best if best < INF else -INF

## The depths (m) the pillars stand between: behind the play plane, leaving [member walk_room].
func pillar_depths(style: MDS25DRoomStyle) -> Vector2:
	var z1 := -walk_room
	return Vector2(minf(-MDS25DRoomBuilder.platform_depth(style) * 0.5 - 0.3, z1 - 0.3), z1)

func _supports(root: Node3D, solids: Array, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material, wall_mat: Material) -> int:
	var st := _tool()
	var walls := _tool()
	var count := 0
	var z := pillar_depths(style)
	var w := support_width
	var band := clampf(w * 0.6, 8.0, 28.0)
	for f: Dictionary in frames(solids, style):
		var r: Rect2 = f.rect
		var xs: PackedFloat64Array = f.xs
		var bottoms: PackedFloat64Array = f.bottoms
		var under := r.end.y + (ledge_height if ledges else 0.0)
		for k in xs.size():
			if bottoms[k] > under + 4.0:
				_pillar(root, st, xs[k], under, bottoms[k], z, mapping, cuts)
				count += 1
		# The wall at the back of the room under the platform.
		var xl := xs[0]
		var xr := xs[xs.size() - 1]
		# Only where both edge pillars stand on the same floor: a room, not a slanted sheet.
		if inner_walls and bottoms[0] > under and bottoms[xs.size() - 1] > under and absf(bottoms[0] - bottoms[xs.size() - 1]) <= support_width:
			var wall := PackedVector2Array([Vector2(xl, under), Vector2(xr, under), Vector2(xr, bottoms[xs.size() - 1]), Vector2(xl, bottoms[0])])
			MDS25DRoomBuilder.add_prism(walls, wall, mapping, z.x - 0.15, z.x, inner_color, inner_color, true, cuts)
		# Arches between the pillars under the platform, as an arcade holding it up.
		for k in xs.size() - 1:
			if bottoms[k] <= under or bottoms[k + 1] <= under:
				continue
			var ua := Rect2(xs[k] + w * 0.5, under, xs[k + 1] - xs[k] - w, minf(bottoms[k], bottoms[k + 1]) - under)
			if ua.size.x > w and ua.size.y > w * 2.0:
				_arch(st, ua, z, mapping, cuts)
		# Above: the two edge pillars, a lintel across them and an arch under it.
		var top: float = f.top
		if top == -INF:
			continue
		var lintel := Rect2(xl - w * 0.8, top, xr - xl + w * 1.6, band)
		_pillar(root, st, xl, lintel.end.y, r.position.y, z, mapping, cuts)
		_pillar(root, st, xr, lintel.end.y, r.position.y, z, mapping, cuts)
		count += 2
		MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(lintel), mapping, z.x - 0.05, z.y + 0.05, ledge_color, top_color, true, cuts)
		_arch(st, Rect2(xl + w * 0.5, lintel.end.y, xr - xl - w, r.position.y - lintel.end.y), z, mapping, cuts)
	_commit(root, st, "Supports", mat)
	_commit(root, walls, "InnerWalls", wall_mat)
	return count

## The stone over an arch filling the top of [param o] (px), its round opening below.
func _arch(st: SurfaceTool, o: Rect2, z: Vector2, mapping: MDS25DMapping, cuts: PackedFloat64Array) -> void:
	var rise := minf(o.size.x * 0.5, o.size.y * 0.45)
	var spring := o.position.y + rise
	var over := PackedVector2Array([Vector2(o.position.x, spring), Vector2(o.position.x, o.position.y), Vector2(o.end.x, o.position.y), Vector2(o.end.x, spring)])
	for i in range(1, 24):
		var t := PI * float(i) / 24.0
		over.append(Vector2(o.get_center().x + cos(t) * o.size.x * 0.5, spring - sin(t) * rise))
	MDS25DRoomBuilder.add_prism(st, over, mapping, z.x, z.y - 0.05, stone_color, top_color, true, cuts)

## One pillar at [param x] from [param top] down to [param bottom] (px): a shaft with a capital and
## a base, or the user's [member support_scene].
func _pillar(root: Node3D, st: SurfaceTool, x: float, top: float, bottom: float, z: Vector2, mapping: MDS25DMapping, cuts: PackedFloat64Array) -> void:
	var w := support_width
	if support_scene:
		_place(root, support_scene, Rect2(x - w * 0.5, top, w, bottom - top), z.x, z.y, mapping, 0.0, true)
		return
	var cap := minf(w * 0.5, (bottom - top) * 0.2)
	MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(x - w * 0.8, top, w * 1.6, cap)), mapping, z.x - 0.06, z.y + 0.06, ledge_color, ledge_color, true, cuts)
	MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(x - w * 0.5, top + cap, w, bottom - top - cap * 2.0)), mapping, z.x, z.y, stone_color, top_color, true, cuts)
	MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(x - w * 0.75, bottom - cap, w * 1.5, cap)), mapping, z.x - 0.05, z.y + 0.05, ledge_color, ledge_color, true, cuts)

# --- Arcade -----------------------------------------------------------------------------------------

## The arches (px) filling [param bounds], row by row: {rect, opening (the arched hole's rect)}.
func arches(bounds: Rect2) -> Array:
	var out: Array = []
	var cols := maxi(1, ceili(bounds.size.x / arch_width))
	var rows := maxi(1, ceili(bounds.size.y / arch_height))
	var x0 := bounds.position.x + (bounds.size.x - cols * arch_width) * 0.5
	var y1 := bounds.end.y
	for row in rows:
		for col in cols:
			var r := Rect2(x0 + col * arch_width, y1 - (row + 1) * arch_height, arch_width, arch_height)
			var ow := maxf(arch_width - pier_width, 4.0)
			out.append({"rect": r, "opening": Rect2(r.position.x + pier_width, r.position.y, ow, arch_height)})
	return out

func _arcade(root: Node3D, bounds: Rect2, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material) -> int:
	var st := _tool()
	var z1 := -style.depth_back - arcade_depth
	var z0 := z1 - arcade_thickness
	var color := arcade_color.lerp(haze_color, haze * 0.5)
	var trim := color.darkened(0.15)
	var list := arches(bounds)
	for a: Dictionary in list:
		var r: Rect2 = a.rect
		if arch_scene:
			_place(root, arch_scene, r, z0, z1, mapping)
			continue
		var band := clampf(arch_height * 0.08, 6.0, 40.0)
		var o: Rect2 = a.opening
		var radius := minf(o.size.x * 0.5, r.size.y - band * 2.0)
		var spring := r.position.y + band + radius
		# The pier on the left, its capital, and the wall over the arch.
		MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(r.position.x, r.position.y, pier_width, r.size.y)), mapping, z0, z1, color, color, true, cuts)
		MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(r.position.x - band * 0.3, spring - band * 0.6, pier_width + band * 0.6, band * 0.6)), mapping, z0, z1 + 0.12, trim, trim, true, cuts)
		var cx := o.position.x + o.size.x * 0.5
		var over := PackedVector2Array([Vector2(o.position.x, spring), Vector2(o.position.x, r.position.y), Vector2(o.end.x, r.position.y), Vector2(o.end.x, spring)])
		for i in range(1, 16):
			var t := PI * float(i) / 16.0
			over.append(Vector2(cx + cos(t) * o.size.x * 0.5, spring - sin(t) * radius))
		MDS25DRoomBuilder.add_prism(st, over, mapping, z0, z1, color, color, true, cuts)
		# The band along the top of the row.
		MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(r.position.x, r.position.y, r.size.x, band)), mapping, z0, z1 + 0.18, trim, trim.lightened(0.1), true, cuts)
	# The last pier, on the right of the last arch of each row.
	if not arch_scene:
		var right := 0.0
		for a: Dictionary in list:
			right = maxf(right, (a.rect as Rect2).end.x)
		for a: Dictionary in list:
			var r: Rect2 = a.rect
			if is_equal_approx(r.end.x, right):
				MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(Rect2(r.end.x, r.position.y, pier_width, r.size.y)), mapping, z0, z1, color, color, true, cuts)
	_commit(root, st, "Arcade", mat, false)
	return list.size()

# --- Ruins ------------------------------------------------------------------------------------------

func _ruins(root: Node3D, bounds: Rect2, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material, rng: RandomNumberGenerator) -> int:
	var st := _tool()
	var count := roundi(bounds.size.x / 1000.0 * ruin_density)
	var near := -style.depth_back - arcade_depth - arcade_thickness - ruin_depth
	var span := maxf(ruin_depth_far - ruin_depth, 0.0)
	for i in count:
		var depth := near - rng.randf() * span
		var far := (span > 0.0) and (near - depth) / span > 0.5
		var color := ruin_color.lerp(haze_color, haze * (0.75 if far else 0.55))
		var x := bounds.position.x + rng.randf() * bounds.size.x
		var size := Vector2(rng.randf_range(80.0, 220.0), rng.randf_range(160.0, 640.0))
		var y := bounds.end.y - rng.randf() * bounds.size.y * 0.6
		var thick := rng.randf_range(0.8, 2.4)
		if not ruin_scenes.is_empty():
			var scene: PackedScene = ruin_scenes[rng.randi() % ruin_scenes.size()]
			if scene:
				_place(root, scene, Rect2(x - size.x * 0.5, y - size.y, size.x, size.y), depth - thick, depth, mapping, rng.randf_range(-0.4, 0.4))
			continue
		var poly: PackedVector2Array
		match rng.randi() % 3:
			0: # A broken column: its top snapped off at a slant.
				var w := size.x * 0.45
				var cut := rng.randf_range(0.1, 0.3) * size.y
				poly = PackedVector2Array([Vector2(x - w, y), Vector2(x + w, y), Vector2(x + w, y - size.y + cut), Vector2(x + w * 0.2, y - size.y + cut * 0.4), Vector2(x - w * 0.3, y - size.y), Vector2(x - w, y - size.y + cut * 0.7)])
			1: # A big block, tumbled.
				var b := Rect2(-size.x * 0.6, -size.x * 0.45, size.x * 1.2, size.x * 0.9)
				poly = Transform2D(rng.randf_range(-0.6, 0.6), Vector2(x, y - size.y * 0.4)) * MDSGeometry.rect_polygon(b)
			_: # A piece of arch, hanging in the air.
				poly = PackedVector2Array()
				var r := size.x * 0.9
				var c := Vector2(x, y - size.y * 0.5)
				var turn := rng.randf_range(-0.8, 0.8)
				for k in 9:
					var t := turn + PI * k / 8.0 * 0.6
					poly.append(c + Vector2(cos(t), -sin(t)) * r)
				for k in range(8, -1, -1):
					var t := turn + PI * k / 8.0 * 0.6
					poly.append(c + Vector2(cos(t), -sin(t)) * r * 0.62)
		MDS25DRoomBuilder.add_prism(st, poly, mapping, depth - thick, depth, color, color.lightened(0.08), true, cuts)
	_commit(root, st, "Ruins", mat, false)
	return count

# --- Pieces -----------------------------------------------------------------------------------------

## Puts an instance of [param scene] into [param rect] (px) between depths [param z0] and
## [param z1] (m): scaled so its bounds fill the rect's width and height ([param stretch]: each on
## its own; otherwise by the width, keeping its shape), turned by [param angle] (radians).
func _place(root: Node3D, scene: PackedScene, rect: Rect2, z0: float, z1: float, mapping: MDS25DMapping, angle := 0.0, stretch := false) -> Node3D:
	var inst := scene.instantiate()
	if not inst is Node3D:
		inst.free()
		return null
	var piece := inst as Node3D
	var box := _bounds(piece)
	var target := Vector3(rect.size.x / mapping.ppm, rect.size.y / mapping.ppm, maxf(z1 - z0, 0.01))
	var s := Vector3.ONE
	if box.size.x > 0.0001 and box.size.y > 0.0001:
		s = Vector3(target.x / box.size.x, target.y / box.size.y, target.z / maxf(box.size.z, 0.0001))
		if not stretch:
			s = Vector3.ONE * s.x
	var holder := Node3D.new()
	holder.name = "Piece%d" % root.get_child_count()
	root.add_child(holder)
	holder.add_child(piece)
	# The piece's bottom middle sits on the rect's bottom middle, its back at z0.
	piece.scale = s
	piece.position = -Vector3((box.position.x + box.size.x * 0.5) * s.x, box.position.y * s.y, box.position.z * s.z)
	var foot := Vector2(rect.get_center().x, rect.end.y)
	holder.transform = Transform3D(mapping.basis_at(foot.x) * Basis(Vector3.BACK, -angle), mapping.to_world(foot, z0))
	return holder

## The bounds of every mesh under [param n], in its own space.
static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[n, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var node: Node = top[0]
		var xf: Transform3D = top[1]
		if node is VisualInstance3D and node != n:
			var b := xf * (node as VisualInstance3D).get_aabb()
			out = b if first else out.merge(b)
			first = false
		for c in node.get_children():
			if c is Node3D:
				stack.append([c, xf * (c as Node3D).transform])
	return out

static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _commit(root: Node3D, st: SurfaceTool, name: String, mat: Material, shadows := true) -> void:
	var mesh := st.commit()
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

# --- The built-in stone -----------------------------------------------------------------------------

static var _stone: Texture2D

## Grey stone blocks in rows, each block its own shade, with mortar between: tinted by the vertex
## colors, so one texture serves every kit.
static func builtin_stone() -> Texture2D:
	if _stone:
		return _stone
	var size := 256
	var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2501
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.08
	var row_h := 32
	var mortar := 3
	for row in size / row_h:
		var y0 := row * row_h
		# Blocks of 1 to 3 units across, wrapping round so the texture tiles.
		var edges: Array[int] = []
		var x := (row % 2) * 24
		while x < size + (row % 2) * 24:
			edges.append(x % size)
			x += [32, 48, 64, 64, 96][rng.randi() % 5]
		edges.sort()
		var shades := {}
		for e in edges:
			shades[e] = rng.randf_range(0.52, 0.72)
		for yy in row_h:
			for xx in size:
				var start := edges[edges.size() - 1]
				for e in edges:
					if e <= xx:
						start = e
				var in_mortar := yy < mortar or xx - start < mortar or (start > xx and xx + size - start < mortar)
				var v: float = 0.36 if in_mortar else shades[start]
				v += noise.get_noise_2d(xx, y0 + yy) * 0.07 + rng.randf_range(-0.03, 0.03)
				# A worn top edge on each block.
				if not in_mortar and yy < mortar + 3:
					v += 0.06
				img.set_pixel(xx, y0 + yy, Color(v, v, v))
	img.generate_mipmaps()
	_stone = ImageTexture.create_from_image(img)
	return _stone

static var _rock: Texture2D

## Rough cave rock: big uneven stones with dark cracks between them, tinted by the vertex colors.
static func builtin_rock() -> Texture2D:
	if _rock:
		return _rock
	var size := 256
	var img := Image.create(size, size, true, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var noise := FastNoiseLite.new()
	noise.seed = 13
	noise.frequency = 0.05
	noise.fractal_octaves = 4
	var grain := noise.get_seamless_image(size, size)
	# Stones on a jittered grid, so each pixel only looks at its nine nearest cells; the grid
	# wraps round, so the texture tiles.
	var cells := 5
	var step := float(size) / cells
	var pts: Array[Vector2] = []
	var shade := PackedFloat32Array()
	for cy in cells:
		for cx in cells:
			pts.append(Vector2((cx + rng.randf_range(0.15, 0.85)) * step, (cy + rng.randf_range(0.15, 0.85)) * step))
			shade.append(rng.randf_range(0.48, 0.74))
	for y in size:
		for x in size:
			var p := Vector2(x, y)
			var gx := int(x / step)
			var gy := int(y / step)
			var d1 := INF
			var d2 := INF
			var best := 0
			var best_q := Vector2.ZERO
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var cx := posmod(gx + ox, cells)
					var cy := posmod(gy + oy, cells)
					var q := pts[cy * cells + cx] + Vector2(floorf(float(gx + ox) / cells) * size, floorf(float(gy + oy) / cells) * size)
					var d := p.distance_to(q)
					if d < d1:
						d2 = d1
						d1 = d
						best = cy * cells + cx
						best_q = q
					elif d < d2:
						d2 = d
			var n := grain.get_pixel(x, y).r * 2.0 - 1.0
			var gap := d2 - d1 + n * 6.0
			# Each stone lit from the top left and worn rough, its edges rounded off into the cracks.
			var lit := (p - best_q).dot(Vector2(-0.55, -0.8)) / step
			var v: float = shade[best] + n * 0.16 + lit * 0.1 + rng.randf_range(-0.03, 0.03)
			if gap < 2.5:
				v = 0.22 + maxf(gap, 0.0) * 0.03
			elif gap < 12.0:
				v -= (12.0 - gap) * 0.018
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_rock = ImageTexture.create_from_image(img)
	return _rock
