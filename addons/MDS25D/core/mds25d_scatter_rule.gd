@tool
class_name MDS25DScatterRule
extends MDS25DRule
## A rule ([MDS25DRule]) that scatters pieces (built-in props or your own scenes) over a room's floors,
## walls or ceilings, or behind it: rocks, grass, crystals, a forest. No kit has it by itself: add it
## to [member MDS25DRoomKit.rules], after the built-in ones, once for each surface or kind of thing.
## [br][br]
## Pieces stay out of the player's way: behind where the player walks, unless [member in_front];
## inside the room; off doors, benches, hazards, pickups and other objects ([member keep_clear]); off the places other
## rules keep ([method MDS25DBuildContext.reserve]); and never poking into other ground.
## [br][br]
## Pieces made only of meshes are drawn many at once (a [MultiMesh] for each
## [member MDS25DRoomStyle.chunk_size] square), the others stay nodes of their own. The rule always
## picks from a generator of its own ([method MDS25DRule.make_rng]), so adding it moves nothing else.
## Two on the same surface pick alike until their [member MDS25DRule.seed_offset] differ.
## [br][br]
## Later rules find the pieces as the result [code]scatter[/code]: a list of {rect (px), depth (m, back
## to front), at (px), piece, transform}.

enum Surface { FLOOR, WALL, CEILING, BACKGROUND }

## On what [MDS25DArtStyle] styles: the meshes drawn many at once.
const META := &"mds25d_scatter"
## Places tried for each piece before it is left out.
const TRIES := 6

@export var pieces: Array[MDS25DScatterPiece] = []
## What they stand on. BACKGROUND: behind the ground, as if the floors ran on there.
@export var surface: Surface = Surface.FLOOR
## Pieces per 1000 px of floor, wall or ceiling (BACKGROUND: of the room's width). Fewer where there
## is no place for them.
@export_range(0.0, 500.0, 0.1) var density := 6.0
## The least distance between two pieces' middles (px).
@export_range(0.0, 2048.0, 1.0) var spacing := 24.0
## How far pieces keep from the ends of the floor, wall or ceiling they are on (px).
@export_range(0.0, 1024.0, 1.0) var edge_distance := 8.0
@export_group("Depth")
## The nearest and the furthest they stand behind the play plane (m); with BACKGROUND, behind the back
## of the ground. They stay on the ground, and leave the player [member MDS25DRoomKit.walk_room].
@export_range(-10.0, 200.0, 0.05) var depth_near := 0.35
@export_range(-10.0, 200.0, 0.05) var depth_far := 2.6
## Lets pieces stand where the player walks and in front of it ([member depth_near] below 0), up to
## the front of the ground.
@export var in_front := false
@export_group("Shape")
## They are made this much smaller or bigger, picked at random between the two.
@export_range(0.05, 10.0, 0.01) var scale_min := 0.8
@export_range(0.05, 10.0, 0.01) var scale_max := 1.2
## Turned about their own axis by up to this much either way (degrees).
@export_range(0.0, 180.0, 1.0) var turn := 180.0
## Leaning to either side by up to this much (degrees).
@export_range(0.0, 90.0, 1.0) var lean := 0.0
## On a slope: stands straight out from it. Off: straight up.
@export var follow_slope := false
## Sunk into the ground by this much (px).
@export_range(0.0, 512.0, 1.0) var sink := 0.0
@export var shadows := true
@export_group("Places")
## How far they keep from doors, benches, hazards, pickups and other objects (px); below 0: they
## don't. BACKGROUND pieces don't.
@export_range(-1.0, 1024.0, 1.0) var keep_clear := 24.0
## Later rules that ask ([method MDS25DBuildContext.is_free]) put nothing over these pieces.
@export var keep_place := false

func get_id() -> String:
	return "scatter_%s" % (Surface.keys()[surface] as String).to_lower()

func apply(ctx: MDS25DBuildContext) -> void:
	var rng := make_rng(ctx.kit.seed)
	var kinds := _kinds()
	if kinds.is_empty() or density * ctx.kit.scatter_amount <= 0.0:
		return
	var placed: Array = []
	if surface == Surface.BACKGROUND:
		_scatter_background(ctx, kinds, rng, placed)
	else:
		for edge: Dictionary in _edges(ctx):
			_scatter_edge(ctx, edge, kinds, rng, placed)
	_build(ctx, _changed(ctx, placed) if ctx._book else placed)
	for k: Dictionary in kinds:
		for v: Variant in (k.models as Dictionary).values():
			(v.node as Node).free()
	ctx.add_count(&"scatter", placed.size())
	var told := placed.map(func(p: Dictionary) -> Dictionary:
		return {"rect": p.rect, "depth": p.depth, "at": p.at, "piece": p.piece, "transform": p.transform})
	ctx.publish(&"scatter", ctx.result(&"scatter", []) + told)
	if keep_place:
		for p: Dictionary in placed:
			ctx.reserve(p.rect, p.depth)

# --- Where --------------------------------------------------------------------------------------------

## The parts of the room's surface they stand on: {a, b, out (px), back, front (m)}.
func _edges(ctx: MDS25DBuildContext) -> Array:
	var list: Array = []
	match surface:
		Surface.WALL:
			list = ctx.wall_edges()
		Surface.CEILING:
			list = ctx.ceiling_edges()
		_:
			for e: Dictionary in ctx.top_edges():
				var d: Vector2 = e.b - e.a
				var out := Vector2(d.y, -d.x).normalized()
				for part: PackedVector2Array in ctx.open_parts(e.a, e.b, out):
					list.append({"a": part[0], "b": part[1], "out": out, "kind": e.kind, "node": e.get("node")})
	var half := MDS25DRoomBuilder.platform_depth(ctx.style) * 0.5
	return list.map(func(e: Dictionary) -> Dictionary:
		var thin: bool = e.kind == MDS25DRoomBuilder.PLATFORM
		return {"a": e.a, "b": e.b, "out": e.out, "back": -half if thin else -ctx.style.depth_back, "front": half if thin else ctx.style.depth_front, "node": e.get("node")})

func _how_many(length: float, amount: float, rng: RandomNumberGenerator) -> int:
	var n := length / 1000.0 * density * amount
	return floori(n) + (1 if rng.randf() < n - floorf(n) else 0)

func _scatter_edge(ctx: MDS25DBuildContext, edge: Dictionary, kinds: Array, rng: RandomNumberGenerator, placed: Array) -> void:
	var a: Vector2 = edge.a
	var along: Vector2 = edge.b - a
	var length := along.length()
	along /= length
	var up: Vector2 = edge.out if surface != Surface.FLOOR or follow_slope else Vector2.UP
	var ppm := ctx.mapping.ppm
	var here := {}
	for i in _how_many(length, ctx.kit.scatter_amount, rng):
		for t in TRIES:
			var p := _pick(kinds, rng)
			var at_x := rng.randf()
			var at_z := rng.randf()
			var margin: float = edge_distance + p.wide * ppm
			if length < margin * 2.0:
				continue
			var at := a + along * lerpf(margin, length - margin, at_x)
			var front: float = minf(-depth_near, edge.front)
			if not in_front:
				front = minf(front, -ctx.kit.walk_room - p.wide)
			var back: float = maxf(-maxf(depth_far, depth_near), edge.back)
			if front < back:
				continue
			_stand(ctx, p, at, up, lerpf(back, front, at_z))
			if _fits(ctx, p, here, edge.out):
				p.on = edge.node
				_note(p, here)
				placed.append(p)
				break

func _scatter_background(ctx: MDS25DBuildContext, kinds: Array, rng: RandomNumberGenerator, placed: Array) -> void:
	if not ctx.bounds.has_area():
		return
	var grid := {}
	for i in _how_many(ctx.bounds.size.x, ctx.kit.scatter_amount, rng):
		for t in TRIES:
			var p := _pick(kinds, rng)
			var x := lerpf(ctx.bounds.position.x, ctx.bounds.end.x, rng.randf())
			var deep := lerpf(depth_near, maxf(depth_far, depth_near), rng.randf())
			var which := rng.randf()
			var floors := ctx.top_edges().filter(func(e: Dictionary) -> bool:
				return e.kind == MDS25DRoomBuilder.SOLID and x >= e.a.x and x <= e.b.x and minf(e.a.y, e.b.y) > ctx.bounds.position.y + 4.0) # not on the ceiling
			var y := ctx.bounds.end.y
			if not floors.is_empty():
				var e: Dictionary = floors[mini(int(which * floors.size()), floors.size() - 1)]
				y = lerpf(e.a.y, e.b.y, (x - e.a.x) / (e.b.x - e.a.x))
			_stand(ctx, p, Vector2(x, y), Vector2.UP, -ctx.style.depth_back - maxf(deep, 0.0) - p.wide)
			if _apart(p, grid, ctx.mapping.ppm) and ctx.is_free(p.rect, p.depth):
				p.on = null
				_note(p, grid)
				placed.append(p)
				break

## Puts [param p] on the point [param at] (px), [param z] m deep, its axis along [param up] (2D).
func _stand(ctx: MDS25DBuildContext, p: Dictionary, at: Vector2, up: Vector2, z: float) -> void:
	var map := ctx.mapping
	var y := Vector3(up.x, -up.y, 0.0)
	var stand := Basis(y.cross(Vector3.BACK), y, Vector3.BACK)
	var own := Basis(Vector3.BACK, p.lean) * Basis(Vector3.UP, p.turn) * Basis.from_scale(Vector3.ONE * p.scale)
	var foot := at - up * sink
	p.at = at
	p.z = z
	p.up = up
	p.transform = Transform3D(map.basis_at(at.x) * stand * own, map.to_world(foot, z))
	p.depth = Vector2(z - p.wide, z + p.wide)
	var side: Vector2 = Vector2(-up.y, up.x) * p.wide * map.ppm
	var top: Vector2 = up * p.tall * map.ppm
	p.shape = PackedVector2Array([at - side, at + side, at + side + top, at - side + top])
	p.rect = MDS25DRoomBuilder._rect(p.shape)

## Whether [param p] is far enough from the pieces in [param grid] ([method _note]'s).
func _apart(p: Dictionary, grid: Dictionary, ppm: float) -> bool:
	if spacing <= 0.0:
		return true
	var cell := Vector2i((p.at / spacing).floor())
	for x in range(cell.x - 1, cell.x + 2):
		for y in range(cell.y - 1, cell.y + 2):
			for o: Dictionary in grid.get(Vector2i(x, y), []):
				var d: Vector2 = p.at - o.at
				if Vector3(d.x, d.y, (p.z - o.z) * ppm).length() < spacing:
					return false
	return true

## Puts [param p] in [param grid]: the pieces in each square as wide as the spacing.
func _note(p: Dictionary, grid: Dictionary) -> void:
	if spacing > 0.0:
		grid.get_or_add(Vector2i((p.at / spacing).floor()), []).append(p)

func _fits(ctx: MDS25DBuildContext, p: Dictionary, here: Dictionary, out: Vector2) -> bool:
	# Not on top of the ceiling or under the lowest ground, outside the room.
	if ctx.bounds.has_area() and not ctx.bounds.has_point(p.at + p.up * 4.0):
		return false
	if not _apart(p, here, ctx.mapping.ppm) or not ctx.is_free(p.rect, p.depth):
		return false
	if keep_clear >= 0.0:
		var near := (p.rect as Rect2).grow(keep_clear)
		for r: Rect2 in ctx.objects():
			if near.intersects(r):
				return false
	# A little off its own ground, which on a slope rises beside it.
	var up: Vector2 = p.up
	var off: float = 4.0 + absf(up.cross(out)) / maxf(up.dot(out), 0.1) * p.wide * ctx.mapping.ppm
	if off >= p.tall * ctx.mapping.ppm:
		return true
	return not ctx.in_ground(PackedVector2Array([p.shape[0] + up * off, p.shape[1] + up * off, p.shape[2], p.shape[3]]))

# --- What ---------------------------------------------------------------------------------------------

## The pieces that can be picked: {piece, until (the weights so far), models: variant -> model}.
func _kinds() -> Array:
	var out: Array = []
	var sum := 0.0
	for piece in pieces:
		if piece and piece.weight > 0.0:
			sum += piece.weight
			out.append({"piece": piece, "until": sum, "models": {}})
	return out

## A piece picked at random, not yet anywhere: {piece, model, scale, turn, lean, wide (how far it
## reaches round its axis, m), tall (m)}.
func _pick(kinds: Array, rng: RandomNumberGenerator) -> Dictionary:
	var w: float = rng.randf() * kinds[-1].until
	var kind: Dictionary = kinds[-1]
	for k: Dictionary in kinds:
		if w < k.until:
			kind = k
			break
	var piece: MDS25DScatterPiece = kind.piece
	var variant := int(rng.randf() * piece.variants) if not piece.scene else 0
	if not kind.models.has(variant):
		kind.models[variant] = _model(piece, variant)
	var m: Dictionary = kind.models[variant]
	var s: float = lerpf(scale_min, maxf(scale_max, scale_min), rng.randf()) * m.scale
	var leaning := deg_to_rad(rng.randf_range(-lean, lean))
	return {"piece": piece, "model": m, "scale": s, "turn": deg_to_rad(rng.randf_range(-turn, turn)), "lean": leaning,
		"wide": (m.wide * cos(leaning) + m.tall * absf(sin(leaning))) * s, "tall": m.tall * s}

## What [param piece] is made of: {node (a copy to measure and copy from), scale, wide, tall (m, as made),
## parts: what can be drawn many at once (empty: it can't)}.
static func _model(piece: MDS25DScatterPiece, variant: int) -> Dictionary:
	var node: Node
	if piece.scene:
		node = piece.scene.instantiate()
		if not node is Node3D:
			push_warning("MDS25DScatterRule: %s is not a 3D scene." % piece.scene.resource_path)
			node.free()
			node = Node3D.new()
	else:
		node = MDS25DShapes.prop(piece.prop, piece.size if piece.size > 0.0 else 1.0, piece.color, variant)
	# Its own place and turn are kept, as in a scene it is put in.
	var box := (node as Node3D).transform * MDS25DRoomKit._bounds(node as Node3D)
	var wide := Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))).length()
	var tall := maxf(box.end.y, 0.01)
	var parts := _parts(node as Node3D)
	if not piece.scene:
		parts = _merged(parts)
	return {"node": node, "scale": piece.size / tall if piece.scene and piece.size > 0.0 else 1.0, "wide": wide, "tall": tall, "parts": parts}

## The meshes of [param root] with where they are ({mesh, at, from: the node, over: the
## material over all of it}), or none when anything in it
## is more than a plain mesh.
static func _parts(root: Node3D) -> Array:
	var out: Array = []
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var top: Array = stack.pop_back()
		var n: Node = top[0]
		if n.get_script() or not n.get_class() in ["Node3D", "MeshInstance3D"] or not n.get_groups().is_empty():
			return []
		var n3 := n as Node3D
		if not n3.visible:
			continue
		var at: Transform3D = n3.transform if n3.top_level else top[1] * n3.transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			if mi.skin or mi.get_blend_shape_count() > 0:
				return []
			out.append({"mesh": _dressed(mi), "at": at, "from": mi, "over": mi.material_override})
		for c in n.get_children():
			stack.append([c, at])
	return out

## The mesh of [param mi] with the materials it shows there.
static func _dressed(mi: MeshInstance3D) -> Mesh:
	var mesh := mi.mesh
	for i in mesh.get_surface_count():
		if mi.get_surface_override_material(i):
			mesh = mi.mesh.duplicate() as Mesh
			for k in mesh.get_surface_count():
				mesh.surface_set_material(k, mi.get_active_material(k))
			break
	return mesh

## A built-in prop's [param parts] as one mesh, with a surface for each of its materials, so it takes
## that many draw calls and not one for each part.
static func _merged(parts: Array) -> Array:
	if parts.size() < 2:
		return parts
	var tools := {}
	for p: Dictionary in parts:
		var m := (p.from as MeshInstance3D).get_active_material(0)
		if not tools.has(m):
			tools[m] = SurfaceTool.new()
			(tools[m] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		(tools[m] as SurfaceTool).append_from(p.mesh, 0, p.at)
	var mesh := ArrayMesh.new()
	for m: Material in tools:
		(tools[m] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	return [{"mesh": mesh, "at": Transform3D.IDENTITY, "from": parts[0].from, "over": null}]

## [param placed] as it was changed by hand: pieces only moved are drawn with the others, those put in another way
## are made nodes of their own here and left out.
func _changed(ctx: MDS25DBuildContext, placed: Array) -> Array:
	# Two rules on one surface are told apart as their picks are.
	var what := get_id() + ("~%d" % seed_offset if seed_offset != 0 else "")
	var out: Array = []
	for p: Dictionary in placed:
		var piece: MDS25DScatterPiece = p.piece
		var label := piece.scene.resource_path.get_file().get_basename().replace("_", " ") if piece.scene else piece.prop.replace("_", " ")
		var made := ctx.piece(what, p.on, p.at, p.at, p.z, p.rect, p.depth, true, label)
		if made.is_empty() or not made.own:
			out.append(p)
		elif MDS25DPieceBook.only_moved(made):
			out.append(p.merged({"transform": made.delta * p.transform, "own": true}, true))
		else:
			var had := ctx.root.get_child_count()
			ctx.root.add_child(_single(p), true)
			ctx.keep(made, had)
	# What Shuffle puts where a locked piece stayed would grow into it.
	var kept := ctx._book._locked_alone(what)
	if not kept.is_empty():
		out = out.filter(func(p: Dictionary) -> bool:
			return p.has("own") or not kept.any(func(k: Dictionary) -> bool:
				var d: Vector2 = p.at - k.at
				return Vector3(d.x, d.y, (p.z - k.z) * ctx.mapping.ppm).length() < maxf(spacing, 24.0)))
	return out

## The piece [param p] as a node of its own.
func _single(p: Dictionary) -> Node3D:
	var model: Dictionary = p.model
	if (model.parts as Array).is_empty():
		var own := (p.piece as MDS25DScatterPiece).scene.instantiate() as Node3D if (p.piece as MDS25DScatterPiece).scene else (model.node as Node3D).duplicate() as Node3D
		if not own:
			own = Node3D.new()
		own.transform = p.transform * own.transform
		return own
	var holder := Node3D.new()
	holder.name = "Piece"
	holder.transform = p.transform
	for part: Dictionary in model.parts:
		var from: MeshInstance3D = part.from
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = part.mesh
		mi.transform = part.at
		mi.material_override = part.over
		mi.material_overlay = from.material_overlay
		mi.layers = from.layers
		mi.cast_shadow = from.cast_shadow if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi, true)
	return holder

# --- Building -----------------------------------------------------------------------------------------

func _build(ctx: MDS25DBuildContext, placed: Array) -> void:
	if placed.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Scatter"
	ctx.root.add_child(holder, true)
	var groups := {} ## [the model's number, chunk] -> {model, at: [Transform3D]}
	var numbers := {}
	for p: Dictionary in placed:
		var model: Dictionary = p.model
		if (model.parts as Array).is_empty():
			holder.add_child(_single(p), true)
			continue
		var id: int = (model.node as Node).get_instance_id()
		if not numbers.has(id):
			numbers[id] = numbers.size()
		var key := [numbers[id], MDS25DRoomBuilder._chunk(p.at, ctx.style.chunk_size)]
		if not groups.has(key):
			groups[key] = {"model": model, "at": []}
		groups[key].at.append(p.transform)
	for g: Dictionary in groups.values():
		for part: Dictionary in g.model.parts:
			holder.add_child(_many(part, g.at), true)

## The mesh of [param part] drawn at every place of [param places].
func _many(part: Dictionary, places: Array) -> MultiMeshInstance3D:
	var from: MeshInstance3D = part.from
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = part.mesh
	mm.instance_count = places.size()
	# Set as one buffer: without a window (--headless) nothing else is kept.
	var rows := PackedFloat32Array()
	for at: Transform3D in places:
		var t: Transform3D = at * part.at
		for r in 3:
			rows.append_array([t.basis.x[r], t.basis.y[r], t.basis.z[r], t.origin[r]])
	mm.buffer = rows
	var node := MultiMeshInstance3D.new()
	node.name = "Pieces"
	node.multimesh = mm
	node.material_override = part.over
	node.material_overlay = from.material_overlay
	node.layers = from.layers
	node.cast_shadow = from.cast_shadow if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.set_meta(META, true)
	return node
