@tool
class_name MDS25DMeshCollision
extends RefCounted
## 2D collision made from a room's own 3D scene (the room value [code]scene_3d[/code], a model made
## in Blender or any 3D scene): the scene is cut at the play plane, and what it holds there becomes
## the ground the player walks on, as [CollisionPolygon2D]s under one [StaticBody2D] in the room's
## 2D scene ([method bake]). The 2D game still collides in 2D; this only draws its collision for you,
## to change by hand afterwards.
##
## What is cut ([param source]):
## - [code]collision[/code]: the scene's [CollisionShape3D]s, as Godot imports them from a Blender
##   file whose objects end in [code]-col[/code], [code]-colonly[/code] or [code]-convcol[/code]
##   (boxes, spheres, capsules, cylinders, convex and concave shapes);
## - [code]meshes[/code]: the scene's meshes as they are drawn;
## - [code]auto[/code] (the default): its collision shapes when it has any, else its meshes.
## A shape or mesh whose name (or an ancestor's) holds "platform", "oneway" or "one_way" becomes a
## one-way platform. Only what crosses the play plane ([param depth], 0 m) is ground: a wall far
## behind it is scenery. A mesh that is not closed (a single face, a floor with no thickness) can't
## be cut into a shape and is left out, and counted ([code]open[/code]).
##
## The scene's origin is the room's origin, and 1 m is [param ppm] px, as [MDS25DView] places it.

const SOURCES: PackedStringArray = ["auto", "collision", "meshes"]
## The name of the body [method bake] makes, and the meta that marks it.
const BODY_NAME := "MeshCollision"
const META := &"mds25d_mesh_collision"
## Words in a name that make a one-way platform.
const PLATFORM_WORDS: PackedStringArray = ["platform", "oneway", "one_way", "one-way"]
## Points closer than this (px) are one point.
const WELD := 0.05
## Shapes smaller than this (px²) are left out.
const MIN_AREA := 4.0

## The 2D collision of [param scene] (a [Node3D], not in the tree, or a [PackedScene]):
## [code]{solids, platforms, open, source}[/code], each polygon a [PackedVector2Array] in px from
## the scene's origin (y down), [code]open[/code] the pieces left out for not being closed, and
## [code]source[/code] what was cut ("collision" or "meshes").
static func polygons(scene: Variant, ppm := MDS25DSpace.DEFAULT_PPM, depth := 0.0, source := "auto") -> Dictionary:
	var root: Node3D = null
	var made := false
	if scene is PackedScene:
		var inst := (scene as PackedScene).instantiate()
		if inst is Node3D:
			root = inst
			made = true
		elif inst:
			inst.free()
	elif scene is Node3D:
		root = scene
	var out := {"solids": [] as Array[PackedVector2Array], "platforms": [] as Array[PackedVector2Array], "open": 0, "source": ""}
	if not root:
		return out
	var shapes := root.find_children("*", "CollisionShape3D", true, false).filter(func(c: Node) -> bool:
		return not (c as CollisionShape3D).disabled and (c as CollisionShape3D).shape != null)
	var use := source
	if use == "auto" or not use in SOURCES:
		use = "collision" if not shapes.is_empty() else "meshes"
	out.source = use
	var loops := {"solids": [] as Array[PackedVector2Array], "platforms": [] as Array[PackedVector2Array]}
	var open := 0
	if use == "collision":
		for c: Node in shapes:
			var cs := c as CollisionShape3D
			var key := "platforms" if _is_platform(cs, root) else "solids"
			var xf := _xf(cs, root)
			if cs.shape is ConcavePolygonShape3D:
				var got := _cut_triangles(xf, (cs.shape as ConcavePolygonShape3D).get_faces(), ppm, depth)
				loops[key].append_array(got.loops)
				open += got.open
			else:
				var hull := _cut_convex(xf, _shape_points(cs.shape), ppm, depth)
				if hull.size() >= 3:
					loops[key].append(hull)
	else:
		for c: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			if not mi.mesh or not mi.visible:
				continue
			var key := "platforms" if _is_platform(mi, root) else "solids"
			var got := _cut_triangles(_xf(mi, root), mi.mesh.get_faces(), ppm, depth)
			loops[key].append_array(got.loops)
			open += got.open
	out.solids = shapes_of(loops.solids)
	out.platforms = shapes_of(loops.platforms)
	out.open = open
	if made:
		root.free()
	return out

## Loops cut from closed pieces made into shapes: a loop inside an odd number of others is a hole
## (a cave carved into rock), pieces that overlap are joined, and holes are cut out of them, each
## shape with a hole split in two so a [CollisionPolygon2D] can hold it.
static func shapes_of(loops: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var clean: Array[PackedVector2Array] = []
	for l in loops:
		var c := _tidy(_snap(l))
		if c.size() >= 3 and absf(_area(c)) >= MIN_AREA:
			clean.append(c)
	var solids: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []
	for i in clean.size():
		var inside := 0
		for j in clean.size():
			# Inside: nothing of it is left once the other is cut away (loops of pieces that
			# overlap only in part don't count).
			if i != j and Geometry2D.clip_polygons(clean[i], clean[j]).is_empty():
				inside += 1
		if inside % 2 == 0:
			solids.append(clean[i])
		else:
			holes.append(clean[i])
	# Overlapping solids become one.
	var joined: Array[PackedVector2Array] = []
	for s in solids:
		var merged := s
		var i := 0
		while i < joined.size():
			# Pieces that overlap or touch along an edge become one: their union is one outline
			# (with any holes it closes in).
			var split := _outlines(Geometry2D.merge_polygons(merged, joined[i]))
			if (split[0] as Array).size() == 1:
				holes.append_array(split[1])
				merged = split[0][0]
				joined.remove_at(i)
				i = 0
			else:
				i += 1
		joined.append(merged)
	var pieces := joined
	for h in holes:
		var next: Array[PackedVector2Array] = []
		for p in pieces:
			next.append_array(_cut_hole(p, h))
		pieces = next
	var out: Array[PackedVector2Array] = []
	for p in pieces:
		var c := _tidy(p)
		if c.size() >= 3 and absf(_area(c)) >= MIN_AREA:
			out.append(c)
	return out

## Puts the collision of [param scene] (see [method polygons]) in [param room] as one
## [StaticBody2D] named [constant BODY_NAME], in place of one made before. Returns
## [code]{body, solids, platforms, open, source}[/code]; body is null when the scene has nothing
## on the play plane (any body made before is still taken away).
static func bake(room: Node2D, scene: Variant, ppm := MDS25DSpace.DEFAULT_PPM, depth := 0.0, source := "auto") -> Dictionary:
	var got := polygons(scene, ppm, depth, source)
	clear(room)
	var out := {"body": null, "solids": got.solids.size(), "platforms": got.platforms.size(), "open": got.open, "source": got.source}
	if got.solids.is_empty() and got.platforms.is_empty():
		return out
	var body := make_body(got.solids, got.platforms)
	room.add_child(body, true)
	_own(body, room.owner if room.owner else room)
	out.body = body
	return out

## A [StaticBody2D] on the world's collision layer holding [param solids] and [param platforms]
## (one-way) as [CollisionPolygon2D]s.
static func make_body(solids: Array[PackedVector2Array], platforms: Array[PackedVector2Array] = []) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = BODY_NAME
	body.collision_layer = MDSStampCollision.LAYER
	body.collision_mask = MDSStampCollision.MASK
	body.set_meta(META, true)
	for list: Array in [solids, platforms]:
		for poly: PackedVector2Array in list:
			var col := CollisionPolygon2D.new()
			col.name = "Platform" if list == platforms else "Solid"
			col.polygon = poly
			if Geometry2D.decompose_polygon_in_convex(poly).is_empty():
				col.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
			if list == platforms:
				col.one_way_collision = true
				col.one_way_collision_margin = MDSStampCollision.ONE_WAY_MARGIN
			body.add_child(col, true)
	return body

## Takes away the body [method bake] made in [param room]. Returns whether there was one.
static func clear(room: Node) -> bool:
	var found := false
	for c in room.get_children():
		if c is StaticBody2D and c.has_meta(META):
			room.remove_child(c)
			c.free()
			found = true
	return found

## The body [method bake] made in [param room], or null.
static func body_of(room: Node) -> StaticBody2D:
	for c in room.get_children():
		if c is StaticBody2D and c.has_meta(META):
			return c
	return null

# --- Cutting ---------------------------------------------------------------------------------------

static func _own(n: Node, owner: Node) -> void:
	n.owner = owner
	for c in n.get_children():
		_own(c, owner)

## [param n]'s transform from [param root] (the scene isn't in the tree).
static func _xf(n: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var at: Node = n
	while at and at != root:
		if at is Node3D:
			xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf

static func _is_platform(n: Node, root: Node) -> bool:
	var at: Node = n
	while at and at != root:
		var name := String(at.name).to_lower()
		for w in PLATFORM_WORDS:
			if w in name:
				return true
		at = at.get_parent()
	return false

static func _px(p: Vector3, ppm: float) -> Vector2:
	return MDS25DSpace.to_2d(p, ppm)

## Triangles ([param faces], three points each) cut at depth [param depth]: {loops, open}.
static func _cut_triangles(xf: Transform3D, faces: PackedVector3Array, ppm: float, depth: float) -> Dictionary:
	var segs: Array[PackedVector2Array] = []
	for i in range(0, faces.size() - 2, 3):
		var a := xf * faces[i]
		var b := xf * faces[i + 1]
		var c := xf * faces[i + 2]
		var da := _side(a.z - depth)
		var db := _side(b.z - depth)
		var dc := _side(c.z - depth)
		if (da > 0.0 and db > 0.0 and dc > 0.0) or (da < 0.0 and db < 0.0 and dc < 0.0):
			continue
		var pts := PackedVector2Array()
		for e: Array in [[a, b, da, db], [b, c, db, dc], [c, a, dc, da]]:
			if (e[2] > 0.0) != (e[3] > 0.0):
				var t: float = e[2] / (e[2] - e[3])
				pts.append(_px((e[0] as Vector3).lerp(e[1], t), ppm))
		if pts.size() == 2 and pts[0].distance_to(pts[1]) > WELD:
			segs.append(pts)
	return _join(segs)

## A distance from the plane, never exactly on it (a point on it counts as in front).
static func _side(d: float) -> float:
	return d if absf(d) > 1e-6 else 1e-6

## Segments joined end to end into closed loops: {loops, open} (open: chains that don't close).
## Ends closer than [constant WELD] meet, wherever they fall on the grid.
static func _join(segs: Array[PackedVector2Array]) -> Dictionary:
	var grid := {}
	for i in segs.size():
		for e in 2:
			var k := _key(segs[i][e])
			if not grid.has(k):
				grid[k] = []
			grid[k].append(i)
	var used := {}
	var loops: Array[PackedVector2Array] = []
	var open := 0
	for i in segs.size():
		if used.has(i):
			continue
		used[i] = true
		var start := segs[i][0]
		var end := segs[i][1]
		var loop := PackedVector2Array([start, end])
		var closed := false
		while true:
			if loop.size() > 2 and end.distance_to(start) <= WELD:
				closed = true
				break
			var next := -1
			var flip := false
			var k := _key(end)
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for j: int in grid.get(k + Vector2i(dx, dy), []):
						if used.has(j):
							continue
						if segs[j][0].distance_to(end) <= WELD:
							next = j
						elif segs[j][1].distance_to(end) <= WELD:
							next = j
							flip = true
						if next >= 0:
							break
					if next >= 0:
						break
				if next >= 0:
					break
			if next < 0:
				break
			used[next] = true
			end = segs[next][0] if flip else segs[next][1]
			loop.append(end)
		if closed:
			loop.remove_at(loop.size() - 1)
			loops.append(loop)
		else:
			open += 1
	return {"loops": loops, "open": open}

static func _key(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / WELD), floori(p.y / WELD))

## The points of a convex shape, for [method _cut_convex].
static func _shape_points(shape: Shape3D) -> PackedVector3Array:
	if shape is BoxShape3D:
		var h := (shape as BoxShape3D).size / 2.0
		var out := PackedVector3Array()
		for x in [-1, 1]:
			for y in [-1, 1]:
				for z in [-1, 1]:
					out.append(Vector3(h.x * x, h.y * y, h.z * z))
		return out
	if shape is ConvexPolygonShape3D:
		return (shape as ConvexPolygonShape3D).points
	# Spheres, capsules, cylinders: the points of their outline.
	var mesh := shape.get_debug_mesh()
	var pts := PackedVector3Array()
	if mesh:
		for s in mesh.get_surface_count():
			pts.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	return pts

## A convex shape (its [param points]) cut at depth [param depth]: the outline where it crosses.
static func _cut_convex(xf: Transform3D, points: PackedVector3Array, ppm: float, depth: float) -> PackedVector2Array:
	var p3 := PackedVector3Array()
	for p in points:
		p3.append(xf * p)
	var hits := PackedVector2Array()
	for i in p3.size():
		var di := _side(p3[i].z - depth)
		for j in range(i + 1, p3.size()):
			var dj := _side(p3[j].z - depth)
			if (di > 0.0) != (dj > 0.0):
				hits.append(_px(p3[i].lerp(p3[j], di / (di - dj)), ppm))
	if hits.size() < 3:
		return PackedVector2Array()
	var hull := Geometry2D.convex_hull(hits)
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	return hull

# --- Shapes ----------------------------------------------------------------------------------------

## [param poly] on a grid of [constant WELD] px, so pieces a hair apart touch.
static func _snap(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(p.snapped(Vector2(WELD, WELD)))
	return out

## [param poly] without repeated points and points on a straight line.
static func _tidy(poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		if out.is_empty() or out[out.size() - 1].distance_to(p) > WELD * 2.0:
			out.append(p)
	if out.size() > 1 and out[0].distance_to(out[out.size() - 1]) <= WELD * 2.0:
		out.remove_at(out.size() - 1)
	var changed := true
	while changed and out.size() > 3:
		changed = false
		var i := 0
		while i < out.size() and out.size() > 3:
			var a := out[(i - 1 + out.size()) % out.size()]
			var b := out[i]
			var c := out[(i + 1) % out.size()]
			var ab := b - a
			var bc := c - b
			if absf(ab.cross(bc)) <= 0.01 * maxf(ab.length() * bc.length(), 1e-6) and ab.dot(bc) >= 0.0:
				out.remove_at(i)
				changed = true
			else:
				i += 1
	return out

static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += poly[i].cross(poly[(i + 1) % poly.size()])
	return a / 2.0

## [param parts] (a clip's result) split into outlines and holes: [outlines, holes]. Clipping gives
## outlines one winding and holes the other; the largest part is an outline.
static func _outlines(parts: Array[PackedVector2Array]) -> Array:
	var outlines: Array[PackedVector2Array] = []
	var holes: Array[PackedVector2Array] = []
	if parts.is_empty():
		return [outlines, holes]
	var big: PackedVector2Array = parts[0]
	for p in parts:
		if absf(_area(p)) > absf(_area(big)):
			big = p
	var cw := Geometry2D.is_polygon_clockwise(big)
	for p in parts:
		if Geometry2D.is_polygon_clockwise(p) == cw:
			outlines.append(p)
		else:
			holes.append(p)
	return [outlines, holes]

## [param piece] with [param hole] cut out of it, as shapes without holes.
static func _cut_hole(piece: PackedVector2Array, hole: PackedVector2Array, tries := 3) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if Geometry2D.intersect_polygons(piece, hole).is_empty():
		out.append(piece)
		return out
	var split := _outlines(Geometry2D.clip_polygons(piece, hole))
	if (split[1] as Array).is_empty():
		out.append_array(split[0])
		return out
	if tries <= 0:
		out.append(piece)
		return out
	# The hole is inside: split the piece through the hole's middle, then cut each half.
	var box := Rect2(piece[0], Vector2.ZERO)
	for p in piece:
		box = box.expand(p)
	box = box.grow(10.0)
	var mid := 0.0
	for p in hole:
		mid += p.x
	mid /= hole.size()
	var left := PackedVector2Array([box.position, Vector2(mid, box.position.y), Vector2(mid, box.end.y), Vector2(box.position.x, box.end.y)])
	var right := PackedVector2Array([Vector2(mid, box.position.y), Vector2(box.end.x, box.position.y), box.end, Vector2(mid, box.end.y)])
	for half in [left, right]:
		for p: PackedVector2Array in _outlines(Geometry2D.intersect_polygons(piece, half))[0]:
			out.append_array(_cut_hole(p, hole, tries - 1))
	return out
