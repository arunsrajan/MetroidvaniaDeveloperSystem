@tool
class_name MDS25DBuildContext
extends RefCounted
## The room a kit is dressing, as its rules see it ([method MDS25DRule.apply]).
## [method MDS25DRoomKit.dress] makes one for each room.
## [br][br]
## What a rule wants to know about the room ([method top_edges], [method wall_edges],
## [method ceiling_edges], [method borders], [method frames]) is found once, when first asked for,
## and kept for the rules after it: read these lists, don't change them. Rules can also tell later
## ones what they built ([method publish], [method result]) and keep room for it
## ([method reserve], [method is_free]).

## Edges shorter than this (px) are left out.
const MIN_EDGE := 4.0

## The kit whose rules run.
var kit: MDS25DRoomKit
## Where the pieces go.
var root: Node3D
## The room's 2D node, or null when only its [member solids] are known (a kit dressed on its own).
var room: Node
## What collides in the room (px): [method MDS25DRoomBuilder.collect]'s list.
var solids: Array = []
## The room (px).
var bounds := Rect2()
var style: MDS25DRoomStyle
## Where the 2D world is drawn in 3D.
var mapping: MDS25DMapping
## Where pieces are cut to follow a bending path (2D x, px, sorted; empty: nowhere), for
## [method MDS25DRoomBuilder.add_prism].
var cuts := PackedFloat64Array()
## The random generator to pick with: the rule's own in a kit with
## [member MDS25DRoomKit.separate_seeds] on, else one that all the rules share, from the kit's seed.
var rng: RandomNumberGenerator
## The kit's stone.
var stone_material: StandardMaterial3D
## The kit's stone for what stands far behind: it takes no shadows.
var far_material: StandardMaterial3D
## The kit's stone for what stands under the platforms: it takes no shadows.
var lit_material: StandardMaterial3D
## The kit's cave rock. It takes no shadows.
var rock_material: StandardMaterial3D
## How many pieces of each kind were built ({name: number}), kept on the room's "Kit" node as the
## metadata [code]mds25d_kit[/code].
var counts := {}

## What the rules so far have published ([method publish]).
var results := {}
## The places kept so far ([method reserve]): {rect (px), depth (m, back to front)}.
var reserved: Array = []

var _book: MDS25DPieceBook ## names the pieces, or null
var _found := {} ## what was asked for before: name -> list
var _ground: Array = [] ## the outlines of the solid ground

## Adds [param n] pieces of kind [param kind] to [member counts].
func add_count(kind: StringName, n: int) -> void:
	counts[String(kind)] = int(counts.get(String(kind), 0)) + n

# --- The room ---------------------------------------------------------------------------------------

## The tops of the floors and platforms: [method MDS25DRoomKit.top_edges]'s list. An edge that runs
## on under other ground is whole; [method open_parts] cuts that off.
func top_edges() -> Array:
	return _once(&"top_edges", func() -> Array: return MDS25DRoomKit.top_edges(solids, style))

## The sides of the ground and the platforms that face open space: {a, b (px), out (the way they
## face: a unit vector), z (their front, m), kind, node (the 2D node they are of)}.
func wall_edges() -> Array:
	return _once(&"wall_edges", func() -> Array: return _edges(func(out: Vector2) -> bool: return absf(out.y) <= 0.7))

## The undersides of the ground and the platforms that face open space, as [method wall_edges] has
## its sides.
func ceiling_edges() -> Array:
	return _once(&"ceiling_edges", func() -> Array: return _edges(func(out: Vector2) -> bool: return out.y > 0.7))

## The strips of dressed stone round the ground: [method MDS25DRoomKit.borders]'s list.
func borders() -> Array:
	return _once(&"borders", func() -> Array: return kit.borders(solids))

## The pillar frames of the platforms: [method MDS25DRoomKit.frames]'s list.
func frames() -> Array:
	return _once(&"frames", func() -> Array: return kit.frames(solids, style))

## The parts of the edge from [param a] to [param b] (px), facing [param out], that no other ground
## lies against: a list of PackedVector2Array of two points, from [param a] to [param b].
func open_parts(a: Vector2, b: Vector2, out: Vector2) -> Array:
	if _ground.is_empty():
		for s: Dictionary in solids:
			if s.kind == MDS25DRoomBuilder.SOLID:
				_ground.append(s.polygon)
	# Looked at a little out from the edge, where ground against it would be.
	var off := out * 3.0
	var parts: Array = [PackedVector2Array([a + off, b + off])]
	for poly: PackedVector2Array in _ground:
		var left: Array = []
		for part: PackedVector2Array in parts:
			left.append_array(Geometry2D.clip_polyline_with_polygon(part, poly))
		parts = left
	var along := (b - a).normalized()
	var open: Array = []
	for part: PackedVector2Array in parts:
		var p := part[0] - off
		var q := part[part.size() - 1] - off
		if p.distance_to(q) >= MIN_EDGE:
			open.append(PackedVector2Array([p, q]) if (q - p).dot(along) > 0.0 else PackedVector2Array([q, p]))
	open.sort_custom(func(m: PackedVector2Array, n: PackedVector2Array) -> bool: return (m[0] - a).dot(along) < (n[0] - a).dot(along))
	return open

## Whether any of [param shape] (px, convex) lies in the ground or a platform, as they are built.
func in_ground(shape: PackedVector2Array) -> bool:
	var box := MDS25DRoomBuilder._rect(shape)
	for g: Dictionary in _once(&"blocks", _blocks):
		if (g.box as Rect2).intersects(box) and not Geometry2D.intersect_polygons(shape, g.polygon).is_empty():
			return true
	return false

func _blocks() -> Array:
	return solids.map(func(s: Dictionary) -> Dictionary:
		var poly: PackedVector2Array = s.polygon
		if s.kind == MDS25DRoomBuilder.PLATFORM:
			poly = MDS25DRoomBuilder._platform_slab(poly, MDS25DRoomBuilder.platform_thickness(style))
		return {"polygon": poly, "box": MDS25DRoomBuilder._rect(poly)})

## The places (Rect2, px) of the room's doors, gates, benches, hazards, pickups and other objects
## ([method MDS25DObject.kind_of]), a hazard's with where it travels: what to keep pieces off.
## Empty without a [member room].
func objects() -> Array:
	return _once(&"objects", func() -> Array:
		var out: Array = []
		if not room:
			return out
		for n: Node2D in room.find_children("*", "Node2D", true, false):
			var kind := MDS25DObject.kind_of(n)
			if (kind.is_empty() and not n is MDSGate and not n is MDSHazard) or kind in ["current", "shadow", "blade"]:
				continue
			out.append(_place_of(n, kind))
		return out)

func _place_of(n: Node2D, kind: String) -> Rect2:
	var box := Rect2()
	if not n.get(&"size") is Vector2 and not n.get(&"radius") is float:
		for c in n.get_children():
			if c is CollisionShape2D and (c as CollisionShape2D).shape:
				var r := (c as Node2D).transform * (c as CollisionShape2D).shape.get_rect()
				box = box.merge(r) if box.has_area() else r
	if not box.has_area():
		var size := MDS25DObject.size_of(n)
		# A bench's origin is at its foot, the others' in their middle.
		box = Rect2(-size * (Vector2(0.5, 1.0) if kind == "bench" else Vector2(0.5, 0.5)), size)
	box = MDS25DRoomBuilder._xf(n, room) * box
	if n is MDSHazard:
		box = box.merge(Rect2(box.position + (n as MDSHazard).travel, box.size))
	return box

func _edges(wanted: Callable) -> Array:
	var list: Array = []
	for s: Dictionary in solids:
		var poly: PackedVector2Array = s.polygon
		var z := style.depth_front
		if s.kind == MDS25DRoomBuilder.PLATFORM:
			# As it is built: a slab, not the whole of what collides.
			poly = MDS25DRoomBuilder._platform_slab(poly, MDS25DRoomBuilder.platform_thickness(style))
			z = MDS25DRoomBuilder.platform_depth(style) * 0.5
		var sgn := 1.0 if MDSGeometry.signed_area(poly) > 0.0 else -1.0
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			if a.distance_to(b) < MIN_EDGE:
				continue
			var out := Vector2(b.y - a.y, a.x - b.x).normalized() * sgn
			if wanted.call(out):
				for part: PackedVector2Array in open_parts(a, b, out):
					list.append({"a": part[0], "b": part[1], "out": out, "z": z, "kind": s.kind, "node": s.get("node")})
	return list

func _once(what: StringName, find: Callable) -> Array:
	if not _found.has(what):
		_found[what] = find.call()
	return _found[what]

# --- Pieces -----------------------------------------------------------------------------------------

## Names a piece the rule is about to build, so that it can be picked in the 2.5D dock and changed by
## hand, and the change found again when the room is built anew. [param what]: the rule and which of
## its pieces ([code]supports/pillar[/code]); [param on]: the 2D node it stands on (null: the room);
## [param stand]: where on that (px, in the 2D world: a point that stays put when other ground is
## painted); [param foot] and [param z]: the middle of its foot (px, and m deep), which it turns about;
## [param rect] (px) and [param span] (m, back to front): how big it is. [param by_depth]: several can
## stand on one point, at different depths. Give the answer to [method tool] or [method keep]; it is
## empty when nothing is to be changed.
func piece(what: String, on: Node, stand: Vector2, foot: Vector2, z: float, rect: Rect2, span: Vector2, by_depth := false, label := "") -> Dictionary:
	return _book.piece(what, on, stand, foot, z, rect, span, by_depth, label) if _book else {}

## What to build the piece [param p] with ([method piece]): [param shared], the one all of the rule's
## pieces go in, or one of its own when it was changed by hand. [param mat] and [param shadows]: how that is drawn.
func tool(p: Dictionary, shared: SurfaceTool, mat: Material, shadows := true) -> SurfaceTool:
	return _book._tool(p, shared, mat, shadows) if _book else shared

## For a piece made of nodes: the children of [member root] from number [param first] on are the piece
## [param p] ([method piece]).
func keep(p: Dictionary, first: int) -> void:
	if _book and not p.is_empty():
		for i in range(first, root.get_child_count()):
			_book._keep(p, root.get_child(i) as Node3D)

# --- Between rules ----------------------------------------------------------------------------------

## Leaves [param value] for later rules, under [param name] (replacing what was there). The supports
## publish [code]pillars[/code]: a list of {rect (px), depth (m, back to front)}.
func publish(name: StringName, value: Variant) -> void:
	results[name] = value

## What an earlier rule published as [param name], or [param default] when none did.
func result(name: StringName, default: Variant = null) -> Variant:
	return results.get(name, default)

## Asks later rules to place nothing over [param rect] (px) between the depths [param depth] (m, back
## to front; by default all of them). The supports keep the place of their pillars.
func reserve(rect: Rect2, depth := Vector2(-INF, INF)) -> void:
	reserved.append({"rect": rect, "depth": depth})

## Whether no earlier rule has reserved any of [param rect] (px) between the depths [param depth]
## (m). The built-in rules don't ask: they build what they always have.
func is_free(rect: Rect2, depth := Vector2(-INF, INF)) -> bool:
	for r: Dictionary in reserved:
		if (r.rect as Rect2).intersects(rect) and depth.x < r.depth.y and r.depth.x < depth.y:
			return false
	return true
