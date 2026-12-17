@tool
class_name MDS25DRoomBuilder
extends RefCounted
## Turns a flat MDS room into 3D, made only from what already collides in it: solid freeform shapes
## (Terrain and Platform roles), the collision of tile layers, and static bodies. Each becomes a
## block running from behind the play plane to a little in front of it ([MDS25DRoomStyle]), with
## its top faces lighter than its sides, and a wall stands behind the room. Nothing here collides:
## the 2D room still does all the physics, so movement, combat and the room check are unchanged.
## [MDS25DView] calls [method build] for every room it shows.

const SOLID := "solid"
const PLATFORM := "platform"

## What collides in [param room], in the 2D world's pixels (global): a list of
## {node, polygon: PackedVector2Array, kind: SOLID or PLATFORM, side: Color, top: Color, texture}.
## A room outside the tree is read with its own transform.
static func collect(room: Node, style: MDS25DRoomStyle = null) -> Array:
	if not style:
		style = MDS25DRoomStyle.new()
	var out: Array = []
	_scan(room, room, style, out)
	return out

static func _xf(n: Node2D, room: Node) -> Transform2D:
	if n.is_inside_tree():
		return n.global_transform
	var xf := Transform2D.IDENTITY
	var at: Node = n
	while at:
		if at is Node2D:
			xf = (at as Node2D).transform * xf
		if at == room:
			break
		at = at.get_parent()
	return xf

static func _scan(n: Node, room: Node, style: MDS25DRoomStyle, out: Array) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is MDSFreeform:
		var f := n as MDSFreeform
		if f.is_collider() and f.points.size() >= 3:
			var st := f.get_style()
			var poly := MDSGeometry.simplify_closed(_xf(f, room) * f.get_outline(), 1.0)
			if poly.size() >= 3:
				var fill := st.fill_color if not st.fill_texture else MDSDepth25D.average_color(st.fill_texture, st.fill_color)
				var side := st.depth_side_color if st.depth_side_color.a > 0.0 else fill
				var top := st.depth_top_color if st.depth_top_color.a > 0.0 else (st.top_color if st.top_width > 0.0 or st.top_texture else fill.lightened(style.top_lighten))
				var one_way := f.get_role() == MDSFreeformStyle.Role.PLATFORM
				out.append({"node": f, "polygon": poly, "kind": PLATFORM if one_way else SOLID,
					"side": side, "top": top, "texture": st.fill_texture})
		return
	if n is TileMapLayer:
		var layer := n as TileMapLayer
		if layer.enabled and layer.collision_enabled and layer.tile_set:
			_tiles(layer, room, style, out)
		return
	if (n is StaticBody2D or n is AnimatableBody2D) and n.process_mode != Node.PROCESS_MODE_DISABLED:
		var xf := _xf(n as Node2D, room)
		for c in n.get_children():
			var poly := PackedVector2Array()
			var one_way := false
			if c is CollisionPolygon2D and not c.disabled and c.build_mode == CollisionPolygon2D.BUILD_SOLIDS:
				poly = (c as CollisionPolygon2D).polygon
				one_way = (c as CollisionPolygon2D).one_way_collision
			elif c is CollisionShape2D and not c.disabled and c.shape is RectangleShape2D:
				poly = MDSGeometry.rect_polygon((c.shape as RectangleShape2D).get_rect())
				one_way = (c as CollisionShape2D).one_way_collision
			if poly.size() >= 3:
				out.append({"node": n, "polygon": xf * ((c as Node2D).transform * poly), "kind": PLATFORM if one_way else SOLID,
					"side": style.plain_side, "top": style.plain_top, "texture": null})
	for c in n.get_children():
		_scan(c, room, style, out)

## A tile layer's colliding cells, merged into as few rectangles as it takes.
static func _tiles(layer: TileMapLayer, room: Node, style: MDS25DRoomStyle, out: Array) -> void:
	var ts := layer.tile_set
	if ts.get_physics_layers_count() == 0:
		return
	var cells := {SOLID: {}, PLATFORM: {}}
	var tex: Texture2D = null
	for c in layer.get_used_cells():
		var td := layer.get_cell_tile_data(c)
		if not td or td.get_collision_polygons_count(0) == 0:
			continue
		var kind := PLATFORM if td.is_collision_polygon_one_way(0, 0) else SOLID
		cells[kind][c] = true
		if not tex:
			var src := ts.get_source(layer.get_cell_source_id(c)) as TileSetAtlasSource
			tex = src.texture if src else null
	var side := MDSDepth25D.average_color(tex, style.plain_side) if tex else style.plain_side
	var top := side.lightened(style.top_lighten) if tex else style.plain_top
	var xf := _xf(layer, room)
	var size := Vector2(ts.tile_size)
	var origin := layer.map_to_local(Vector2i.ZERO) - size / 2.0
	for kind: String in cells:
		for r: Rect2i in merge_cells(cells[kind]):
			var px := Rect2(origin + Vector2(r.position) * size, Vector2(r.size) * size)
			out.append({"node": layer, "polygon": xf * MDSGeometry.rect_polygon(px), "kind": kind,
				"side": side, "top": top, "texture": null})

## Cells (keys of [param cells]) merged into rectangles: runs along each row, then runs of rows
## with the same span.
static func merge_cells(cells: Dictionary) -> Array[Rect2i]:
	var rows := {}
	for c: Vector2i in cells:
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	var ys := rows.keys()
	ys.sort()
	var open := {} ## Vector2i(x0, x1) -> Rect2i still growing down
	var done: Array[Rect2i] = []
	var last_y := -2147483647
	for y: int in ys:
		var xs: Array = rows[y]
		xs.sort()
		var spans: Array[Vector2i] = []
		var start: int = xs[0]
		for i in range(1, xs.size() + 1):
			if i < xs.size() and xs[i] == xs[i - 1] + 1:
				continue
			spans.append(Vector2i(start, xs[i - 1]))
			if i < xs.size():
				start = xs[i]
		var next := {}
		for s in spans:
			if y == last_y + 1 and open.has(s):
				var r: Rect2i = open[s]
				r.size.y += 1
				next[s] = r
				open.erase(s)
			else:
				next[s] = Rect2i(s.x, y, s.y - s.x + 1, 1)
		for s in open:
			done.append(open[s])
		open = next
		last_y = y
	for s in open:
		done.append(open[s])
	return done

## The room in 3D, a Node3D holding one mesh per piece of ground and the back wall.
## [param bounds]: the room's rectangle in the 2D world (px), for the back wall; empty: the ground's.
static func build(room: Node, style: MDS25DRoomStyle = null, ppm := MDS25DSpace.DEFAULT_PPM, bounds := Rect2()) -> Node3D:
	if not style:
		style = MDS25DRoomStyle.new()
	var root := Node3D.new()
	root.name = "Room3D"
	var solids := collect(room, style)
	var all := Rect2()
	var first := true
	var i := 0
	for s: Dictionary in solids:
		var poly: PackedVector2Array = s.polygon
		var r := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			r = r.expand(p)
		all = r if first else all.merge(r)
		first = false
		var z0 := -style.depth_back
		var z1 := style.depth_front
		if s.kind == PLATFORM:
			z0 = -style.platform_depth * 0.5
			z1 = style.platform_depth * 0.5
			poly = _platform_slab(poly, style.platform_thickness)
		var mi := MeshInstance3D.new()
		mi.name = "Ground%d" % i
		i += 1
		mi.mesh = prism(poly, ppm, z0, z1, s.side, s.top)
		mi.material_override = _material(style, s.texture, ppm)
		root.add_child(mi)
	if style.back_wall:
		var wall := bounds if bounds.has_area() else all
		if wall.has_area():
			wall = wall.grow(style.back_wall_margin)
			var mi := MeshInstance3D.new()
			mi.name = "BackWall"
			mi.mesh = prism(MDSGeometry.rect_polygon(wall), ppm, -style.back_wall_depth - 0.1, -style.back_wall_depth, style.back_wall_color, style.back_wall_color, false)
			var m := _material(style, null, ppm)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	root.set_meta(&"mds25d_pieces", solids.size())
	return root

## A one-way platform's outline cut to its top [param thickness] px (a thin slab, not a block).
static func _platform_slab(poly: PackedVector2Array, thickness: float) -> PackedVector2Array:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	if r.size.y <= thickness:
		return poly
	var cut := Geometry2D.intersect_polygons(poly, MDSGeometry.rect_polygon(Rect2(r.position, Vector2(r.size.x, thickness))))
	return cut[0] if not cut.is_empty() else poly

static func _material(style: MDS25DRoomStyle, texture: Texture2D, ppm: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = style.roughness
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if texture and style.use_textures:
		m.albedo_texture = texture
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / maxf(style.texture_metres, 0.01)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# The texture brings the color: faces keep only the top/side shading from their colors.
		m.albedo_color = Color(1.6, 1.6, 1.6)
	return m

## A block made from a 2D outline (px): its front face at [param z1], its sides back to [param z0]
## (m). Sides facing up are [param top], the rest [param side]; the front face is [param side].
static func prism(poly: PackedVector2Array, ppm: float, z0: float, z1: float, side: Color, top: Color, front_face := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := poly.size()
	if n < 3:
		return ArrayMesh.new()
	var sgn := 1.0 if MDSGeometry.signed_area(poly) > 0.0 else -1.0
	# Sides.
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var d := b - a
		if d.length_squared() < 0.0001:
			continue
		var out2 := Vector2(d.y, -d.x).normalized() * sgn
		var normal := Vector3(out2.x, -out2.y, 0.0)
		var c := top if out2.y < -0.5 else side
		var a0 := MDS25DSpace.to_3d(a, ppm, z0)
		var a1 := MDS25DSpace.to_3d(a, ppm, z1)
		var b0 := MDS25DSpace.to_3d(b, ppm, z0)
		var b1 := MDS25DSpace.to_3d(b, ppm, z1)
		for v in [a0, b0, b1, a0, b1, a1]:
			st.set_color(c)
			st.set_normal(normal)
			st.add_vertex(v)
	# Front face.
	if front_face:
		var tris := triangulate(poly)
		for k in range(0, tris.size(), 3):
			for j in 3:
				st.set_color(side)
				st.set_normal(Vector3.BACK)
				st.add_vertex(MDS25DSpace.to_3d(poly[tris[k + j]], ppm, z1))
	return st.commit()

## Triangles of a 2D outline (indices); outlines that cross themselves are cut by a Delaunay
## triangulation of their points, keeping the triangles inside.
static func triangulate(poly: PackedVector2Array) -> PackedInt32Array:
	var tris := Geometry2D.triangulate_polygon(poly)
	if not tris.is_empty():
		return tris
	var out := PackedInt32Array()
	var d := Geometry2D.triangulate_delaunay(poly)
	for k in range(0, d.size(), 3):
		var centre := (poly[d[k]] + poly[d[k + 1]] + poly[d[k + 2]]) / 3.0
		if Geometry2D.is_point_in_polygon(centre, poly):
			out.append_array([d[k], d[k + 1], d[k + 2]])
	return out
