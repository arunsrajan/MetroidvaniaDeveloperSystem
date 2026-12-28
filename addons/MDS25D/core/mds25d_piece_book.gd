@tool
class_name MDS25DPieceBook
extends RefCounted
## Knows each piece a room kit makes by name while a room is built ([method MDS25DRoomBuilder.build]'s
## last argument): lists them ([member pieces]) and does the changes made by hand
## ([MDS25DRoomEdits]) again. A change whose piece isn't made any more is told of in
## [member orphans], never dropped.
## [br][br]
## A piece's name is made of the rule, the 2D node it stands on and where on that node, not of its
## number: what is added or taken away elsewhere in the room changes no name. Rules of your own give
## their pieces names with [method MDS25DBuildContext.piece].
## [br][br]
## Pieces nobody changed are built as ever, many in one mesh; a changed one becomes a node of its own.

## On the node of a changed piece: its name.
const META := &"mds25d_piece"
## A piece is the one that was changed when it stands within this (px) of where that did, and this deep (m).
const NEAR := 1.5
const NEAR_DEPTH := 0.02

var edits: MDS25DRoomEdits
## Fill [member pieces].
var listing := false
## The piece to make as a node of its own, unchanged, for [member captured].
var capture := ""

## The pieces made, with [member listing]: {id, what, label, on, point, nth, place (its foot in the
## room, px), depth (m), size (px), rect (px, in the 2D world), span (m, back to front), foot, delta (where
## its change moves it in 3D), edit (or null)}.
var pieces: Array = []
## The changes that found no piece: {edit, why}.
var orphans: Array = []
## The nodes of the piece [member capture] names, and where its foot is.
var captured: Array[Node3D] = []
var captured_at := Transform3D.IDENTITY

var _room: Node
var _map: MDS25DMapping
var _inverse := {} ## 2D node (null: the room) -> from the 2D world into it
var _wanted := {} ## what -> its changes
var _claimed := {} ## change -> true
var _missing := {} ## change -> the thing to put in its place that can't be loaded
var _same := {} ## name -> how many had it
var _open: Array = []

func _init(p_edits: MDS25DRoomEdits = null) -> void:
	edits = p_edits

func _begin(room: Node, map: MDS25DMapping) -> void:
	_room = room
	_map = map
	_inverse[null] = MDS25DRoomBuilder._xf(room as Node2D, room).affine_inverse() if room is Node2D else Transform2D.IDENTITY
	if edits:
		for e in edits.edits:
			if e:
				(_wanted.get_or_add(e.what, []) as Array).append(e)

## Names a piece ([method MDS25DBuildContext.piece]).
func piece(what: String, on: Node, stand: Vector2, foot: Vector2, z: float, rect: Rect2, span: Vector2, by_depth := false, label := "") -> Dictionary:
	if not listing and capture.is_empty() and not _wanted.has(what):
		return {}
	var path := ""
	if on is Node2D and _room and (on == _room or _room.is_ancestor_of(on)):
		path = str(_room.get_path_to(on))
	else:
		on = null
	if not _inverse.has(on):
		_inverse[on] = MDS25DRoomBuilder._xf(on as Node2D, _room).affine_inverse()
	var point: Vector2 = _inverse[on] * stand
	var id := "%s:%s@%d,%d" % [what, path, roundi(point.x), roundi(point.y)]
	if by_depth:
		id += ",%d" % roundi(z * 100.0)
	_same[id] = int(_same.get(id, 0)) + 1
	var nth: int = _same[id]
	if nth > 1:
		id += "#%d" % nth
	var edit: MDS25DPieceEdit
	var best := NEAR
	for e: MDS25DPieceEdit in _wanted.get(what, []):
		if e.on == path and e.nth == nth and not _claimed.has(e) and e.point.distance_to(point) <= best and (not by_depth or absf(e.depth - z) <= NEAR_DEPTH):
			edit = e
			best = e.point.distance_to(point)
	if edit:
		_claimed[edit] = true
	var out := {"id": id, "what": what, "label": label, "on": path, "point": point, "nth": nth, "place": _inverse[null] * foot, "depth": z, "size": rect.size,
		"rect": rect, "span": span, "foot": foot, "delta": Transform3D.IDENTITY, "edit": edit, "own": edit != null}
	if not capture.is_empty() and (id == capture or (edit and edit.id == capture)):
		out.capture = true
		out.own = true
		captured_at = _map.place_at(foot, z)
	elif edit:
		out.delta = edit.target(_map, foot, z) * _map.place_at(foot, z).affine_inverse()
	if listing:
		pieces.append(out)
	return out

## Whether [param p] is only moved, turned or made bigger, so its rule can build it as it does the others.
static func only_moved(p: Dictionary) -> bool:
	var e: MDS25DPieceEdit = p.edit
	return e != null and not p.has("capture") and not e.hidden and not e.locked and e.swap.is_empty()

func _tool(p: Dictionary, shared: SurfaceTool, mat: Material, shadows: bool) -> SurfaceTool:
	if p.is_empty() or not p.own:
		return shared
	if not p.has("tools"):
		p.tools = []
		_open_one(p)
	for t: Dictionary in p.tools:
		if t.mat == mat:
			return t.tool
	var st := MDS25DRoomKit._tool()
	p.tools.append({"tool": st, "mat": mat, "shadows": shadows})
	return st

func _keep(p: Dictionary, node: Node3D) -> void:
	if p.is_empty() or not p.own:
		return
	(p.get_or_add("nodes", []) as Array).append(node)
	_open_one(p)

func _open_one(p: Dictionary) -> void:
	if not _open.has(p):
		_open.append(p)

## After a rule: its changed pieces are put in [param root] as their changes say.
func _finish(root: Node3D) -> void:
	for p: Dictionary in _open:
		var nodes: Array = p.get("nodes", [])
		for t: Dictionary in p.get("tools", []):
			var mesh: ArrayMesh = (t.tool as SurfaceTool).commit()
			if mesh.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Piece"
			mi.mesh = mesh
			mi.material_override = t.mat
			if not t.shadows:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi, true)
			nodes.append(mi)
		p.erase("nodes")
		p.erase("tools")
		var e: MDS25DPieceEdit = p.edit
		if p.has("capture"):
			captured.assign(nodes)
			continue
		var other: Node3D
		if not e.hidden and not e.swap.is_empty():
			other = _other(e, p.foot, p.depth)
		if e.hidden or other or (e.locked and e.kept):
			for n: Node3D in nodes:
				root.remove_child(n)
				n.free()
			if other and e.locked:
				other.free() # made where it was locked, at the end
			elif other:
				root.add_child(other, true)
			continue
		for n: Node3D in nodes:
			n.transform = p.delta * n.transform
			n.set_meta(META, e.id)
	_open.clear()

## What [param e] puts in its piece's place, standing at [param foot] (px), [param z] (m); null when it
## can't be loaded.
func _other(e: MDS25DPieceEdit, foot: Vector2, z: float) -> Node3D:
	var node: Node
	if e.swap.begins_with("prop:"):
		var kind := e.swap.trim_prefix("prop:")
		node = MDS25DShapes.prop(kind) if MDS25DShapes.PROPS.has(kind) else null
	elif ResourceLoader.exists(e.swap):
		var scene := load(e.swap) as PackedScene
		node = scene.instantiate() if scene else null
	if not node is Node3D:
		if node:
			node.free()
		_missing[e] = true
		return null
	var n3 := node as Node3D
	var holder := Node3D.new()
	holder.name = "Piece"
	holder.set_meta(META, e.id)
	holder.add_child(n3)
	n3.transform = Transform3D.IDENTITY
	var box := MDS25DRoomKit._bounds(n3)
	if n3 is VisualInstance3D:
		var own := (n3 as VisualInstance3D).get_aabb()
		box = box.merge(own) if box.has_surface() else own
	# As big as fits where the piece was.
	var k := minf(e.size.x / _map.ppm / maxf(box.size.x, 0.0001), e.size.y / _map.ppm / maxf(box.size.y, 0.0001))
	n3.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k)
	holder.transform = e.target(_map, foot, z)
	return holder

## The places (px) and depths of the locked pieces of kind [param what] that no rule makes any more, for new
## ones to keep off.
func _locked_alone(what: String) -> Array:
	return (_wanted.get(what, []) as Array).filter(func(e: MDS25DPieceEdit) -> bool:
		return e.locked and not e.hidden and not _claimed.has(e)).map(func(e: MDS25DPieceEdit) -> Dictionary:
			return {"at": (_inverse[null] as Transform2D).affine_inverse() * e.place, "z": e.depth})

## After the last rule: the locked pieces, and what became of the changes that found none.
func _end(root: Node3D, solids: Array) -> void:
	if not edits:
		return
	var out: Transform2D = (_inverse[null] as Transform2D).affine_inverse()
	for e in edits.edits:
		if not e:
			continue
		if _missing.has(e):
			orphans.append({"edit": e, "why": "%s, put in its place, can't be found" % e.swap.get_file()})
		var there: bool = _claimed.has(e) or _stands(e, solids)
		if e.locked and there and not e.hidden and e.id != capture:
			var foot := out * e.place
			var node: Node3D = _other(e, foot, e.depth) if not e.swap.is_empty() else null
			if not node and e.kept:
				node = e.kept.instantiate() as Node3D
				if node:
					MDS25DBakedRoom.give_textures(node)
					node.transform = e.target(_map, foot, e.depth)
			if node:
				node.name = "Piece"
				node.set_meta(META, e.id)
				root.add_child(node, true)
				if not _claimed.has(e) and listing:
					var rect := Rect2(foot - Vector2(e.size.x * 0.5, e.size.y), e.size)
					var half := e.size.x * 0.5 / _map.ppm
					pieces.append({"id": e.id, "what": e.what, "label": e.label, "on": e.on, "point": e.point, "nth": e.nth, "place": e.place, "depth": e.depth, "size": e.size,
						"rect": rect, "span": Vector2(e.depth - half, e.depth + half), "foot": foot, "delta": e.target(_map, foot, e.depth) * _map.place_at(foot, e.depth).affine_inverse(), "edit": e, "own": true})
				continue
		if not _claimed.has(e):
			orphans.append({"edit": e, "why": "the ground it stood on has gone" if not there else "the biome, its settings or its seed make no such piece there now"})

## Whether what the piece of [param e] stood on is there still.
func _stands(e: MDS25DPieceEdit, solids: Array) -> bool:
	if e.on.is_empty():
		return true
	var node := _room.get_node_or_null(NodePath(e.on)) as Node2D if _room else null
	if not node:
		return false
	var at := MDS25DRoomBuilder._xf(node, _room) * e.point
	for s: Dictionary in solids:
		if s.node != node:
			continue
		var poly: PackedVector2Array = s.polygon
		for i in poly.size():
			if Geometry2D.get_closest_point_to_segment(at, poly[i], poly[(i + 1) % poly.size()]).distance_to(at) <= 3.0:
				return true
	return false

## Piece [param id] of the room, as it is made without its change, to keep ([member
## MDS25DPieceEdit.kept]); null when there is none. The rest as [method MDS25DRoomBuilder.build] takes it.
static func snapshot(id: String, room: Node, style: MDS25DRoomStyle, bounds: Rect2, mapping: MDS25DMapping, p_edits: MDS25DRoomEdits = null) -> PackedScene:
	var book := MDS25DPieceBook.new(p_edits)
	book.capture = id
	var built := MDS25DRoomBuilder.build(room, style, mapping.ppm, bounds, mapping, book)
	var out: PackedScene
	if not book.captured.is_empty():
		var holder := Node3D.new()
		holder.name = "Piece"
		var back := book.captured_at.affine_inverse()
		for n in book.captured:
			n.get_parent().remove_child(n)
			n.owner = null
			n.transform = back * n.transform
			holder.add_child(n, true)
		MDS25DBakedRoom.take_textures(holder)
		MDS25DBakedRoom.own_all(holder)
		out = PackedScene.new()
		out.pack(holder)
		holder.free()
	built.free()
	return out
