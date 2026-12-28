extends "res://tests/test_case.gd"
## Changes made by hand to the pieces a room kit makes (MDS25DPieceBook, MDS25DRoomEdits) and rooms
## baked to a scene (MDS25DRoomBake), with the 2.5D dock's part for both (MDS25DPiecePanel):
## - pieces have names from what they stand on, not from their number; naming them changes nothing;
## - each kind of change, for pieces in a mesh, drawn many at once and of your own scenes; they last when
##   the room changes elsewhere, and are told of when their ground goes;
## - a locked piece outlives Shuffle;
## - a baked room is the live one, where it stands, with a tilt, a ring or a depth path; the
##   view builds it anew where it doesn't fit; files made or edited by you are never written.

const DIR := TMP + "/mds25d_pieces"
const WORLD := DIR + "/Tale.mdsworld.json"
const Fake := preload("res://tests/test_mds25d_biomes.gd").FakeUndo
const BOUNDS := Rect2(0, 0, 1280, 720)

func _run() -> void:
	_clean()
	DirAccess.make_dir_recursive_absolute(DIR)
	_names()
	_changes()
	_lost()
	_locked()
	_own_rule()
	await _baked()
	await _dock()
	_clean()

func _clean() -> void:
	for d: String in [DIR + "/biomes", DIR + "/pieces", DIR + "/baked", DIR]:
		for f in DirAccess.get_files_at(d) if DirAccess.dir_exists_absolute(d) else PackedStringArray():
			DirAccess.remove_absolute(d.path_join(f))
		if d != DIR:
			DirAccess.remove_absolute(d)

## [name, rect, one-way] each.
static func _room(ground: Array) -> Node2D:
	var room := Node2D.new()
	room.name = "Room"
	for g: Array in ground:
		var body := StaticBody2D.new()
		body.name = g[0]
		body.position = (g[1] as Rect2).get_center()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = (g[1] as Rect2).size
		cs.shape = shape
		cs.one_way_collision = g[2]
		body.add_child(cs)
		room.add_child(body)
		body.owner = room
		cs.owner = room
	return room

const FLOOR := ["Floor", Rect2(0, 560, 1280, 160), false]
const SHELF := ["Shelf", Rect2(300, 380, 340, 20), true]
const TOP := ["Top", Rect2(0, 0, 1280, 60), false]

static func _style(biome: String) -> MDS25DRoomStyle:
	return MDS25DBiome.make(biome)

static func _list(room: Node, style: MDS25DRoomStyle, edits: MDS25DRoomEdits = null) -> MDS25DPieceBook:
	var book := MDS25DPieceBook.new(edits)
	book.listing = true
	MDS25DRoomBuilder.build(room, style, 64.0, BOUNDS, null, book).free()
	return book

static func _build(room: Node, style: MDS25DRoomStyle, edits: MDS25DRoomEdits = null) -> Node3D:
	return MDS25DRoomBuilder.build(room, style, 64.0, BOUNDS, null, MDS25DPieceBook.new(edits) if edits else null)

static func _first(book: MDS25DPieceBook, what: String) -> Dictionary:
	for p: Dictionary in book.pieces:
		if str(p.what).begins_with(what):
			return p
	return {}

## The changed piece [param id] in [param built], or null.
static func _node(built: Node, id: String) -> Node3D:
	for n in built.find_children("*", "Node3D", true, false):
		if str(n.get_meta(MDS25DPieceBook.META, "")) == id:
			return n
	return null

## All the triangles under [param n], where they are.
static func _points(n: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for v: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var up: Node = v
		while up:
			if up is Node3D:
				at = (up as Node3D).transform * at
			if up == n:
				break
			up = up.get_parent()
		if v is MeshInstance3D and (v as MeshInstance3D).mesh:
			out.append_array(at * (v as MeshInstance3D).mesh.get_faces())
		elif v is MultiMeshInstance3D:
			var mm := (v as MultiMeshInstance3D).multimesh
			var b := mm.buffer
			for i in mm.instance_count:
				var k := i * 12
				var t := Transform3D(Basis(Vector3(b[k], b[k + 4], b[k + 8]), Vector3(b[k + 1], b[k + 5], b[k + 9]), Vector3(b[k + 2], b[k + 6], b[k + 10])), Vector3(b[k + 3], b[k + 7], b[k + 11]))
				out.append_array((at * t) * mm.mesh.get_faces())
	return out

static func _far(a: PackedVector3Array, b: PackedVector3Array) -> float:
	if a.size() != b.size() or a.is_empty():
		return INF
	var far := 0.0
	for i in a.size():
		far = maxf(far, a[i].distance_to(b[i]))
	return far

func _names() -> void:
	for biome: String in MDS25DBiome.NAMES:
		var room := _room([FLOOR, TOP, SHELF])
		var style := _style(biome)
		var plain := _build(room, style)
		var book := MDS25DPieceBook.new()
		book.listing = true
		var named := MDS25DRoomBuilder.build(room, style, 64.0, BOUNDS, null, book)
		check(_points(plain) == _points(named) and plain.find_children("*", "", true, false).size() == named.find_children("*", "", true, false).size(), "%s: naming its pieces changes nothing" % biome)
		var ids := {}
		for p: Dictionary in book.pieces:
			ids[p.id] = true
		check(ids.size() == book.pieces.size() and ids.size() > 5, "...%d pieces, each its own name" % ids.size())
		plain.free()
		named.free()
		# More ground first in the room, and the shelf moved: its pillars are the same pillars.
		var before := book.pieces.filter(func(p: Dictionary) -> bool: return p.on == "Shelf" and not str(p.what).begins_with("scatter")).map(func(p: Dictionary) -> String: return p.id)
		var other := _room([["New", Rect2(900, 300, 200, 20), true], FLOOR, TOP, SHELF])
		(other.get_node(^"Shelf") as Node2D).position.x += 40.0
		var after := _list(other, style).pieces.filter(func(p: Dictionary) -> bool: return p.on == "Shelf" and not str(p.what).begins_with("scatter")).map(func(p: Dictionary) -> String: return p.id)
		check(before == after and (not before.is_empty() or not style.kit.supports), "...%d on the shelf keep theirs when it moves and other ground is added" % before.size())
		room.free()
		other.free()

func _edit(book: MDS25DPieceBook, what: String, set: Dictionary) -> MDS25DRoomEdits:
	var edits := MDS25DRoomEdits.new()
	var e := edits.edit_for(_first(book, what))
	for k: String in set:
		e.set(k, set[k])
	return edits

func _changes() -> void:
	var room := _room([FLOOR, TOP, SHELF])
	for c: Array in [["sandstone", "supports/pillar"], ["sandstone", "ledges"], ["sandstone", "borders"], ["sandstone", "supports/wall"], ["sandstone", "supports/lintel"], ["sandstone", "arcade/arch"], ["sandstone", "arcade/pier"], ["sandstone", "ruins"], ["forest", "scatter_floor"], ["cave", "scatter_ceiling"]]:
		var style := _style(c[0])
		var book := _list(room, style)
		var p := _first(book, c[1])
		var whole := _build(room, style)
		var all := _points(whole).size()
		var edits := _edit(book, c[1], {"hidden": true})
		var built := _build(room, style, edits)
		var gone := all - _points(built).size()
		check(gone > 0 and _node(built, p.id) == null, "%s %s: hidden (%d corners fewer)" % [c[0], c[1], gone])
		built.free()
		edits = _edit(book, c[1], {"move": Vector2(64, -128), "move_depth": 1.0})
		built = _build(room, style, edits)
		check(_points(built).size() == all, "...moved, nothing is lost")
		var a := _sum(_points(whole))
		var b := _sum(_points(built))
		check((b - a).distance_to(Vector3(1, 2, 1) * gone) < 0.02 * gone, "...it alone, by as much as asked (%s)" % ((b - a) / gone))
		built.free()
		edits = _edit(book, c[1], {"swap": "prop:rock", "scale": 2.0})
		built = _build(room, style, edits)
		var node := _node(built, p.id)
		check(node != null and node.find_children("*", "MeshInstance3D", true, false).size() > 0 and node.position.distance_to(MDS25DMapping.new(64.0).to_world(p.foot, p.depth)) < 0.001, "...or a rock stands in its place")
		built.free()
		whole.free()
	# Your own scenes.
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	var packed := PackedScene.new()
	packed.pack(ball)
	ball.free()
	ResourceSaver.save(packed, DIR + "/ball.tscn")
	var kit := MDS25DRoomStyle.new()
	kit.kit = MDS25DRoomKit.preset("castle")
	kit.kit.support_scene = _holder()
	kit.kit.ruin_scenes.assign([_holder()])
	kit.kit.ledge_scene = _holder()
	kit.kit.arch_scene = _holder()
	for what: String in ["supports/pillar", "ruins", "ledges", "arcade/arch"]:
		var whole := _build(room, kit)
		var n := whole.get_node(^"Kit").get_child_count()
		var built := _build(room, kit, _edit(_list(room, kit), what, {"hidden": true}))
		check(built.get_node(^"Kit").get_child_count() == n - 1, "a scene of your own as %s can be hidden" % what)
		whole.free()
		built.free()
	var lost := _list(room, kit, _edit(_list(room, kit), "ruins", {"swap": "res://nowhere.glb"}))
	check(lost.orphans.size() == 1 and str(lost.orphans[0].why).contains("nowhere.glb"), "a missing thing to put there is told of")
	room.free()

static func _holder() -> PackedScene:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	root.add_child(mi)
	mi.owner = root
	var out := PackedScene.new()
	out.pack(root)
	root.free()
	return out

static func _sum(points: PackedVector3Array) -> Vector3:
	var s := Vector3.ZERO
	for p in points:
		s += p
	return s

func _lost() -> void:
	var room := _room([FLOOR, TOP, SHELF])
	var style := _style("sandstone")
	var edits := _edit(_list(room, style), "supports/pillar", {"turn": 30.0})
	check(_list(room, style, edits).orphans.is_empty(), "a change that finds its piece")
	var shelf := room.get_node(^"Shelf")
	room.remove_child(shelf)
	var book := _list(room, style, edits)
	check(book.orphans.size() == 1 and book.orphans[0].why == "the ground it stood on has gone" and edits.edits.size() == 1, "its platform gone, the change is told of and kept")
	shelf.owner = null
	room.add_child(shelf)
	check(_list(room, style, edits).orphans.is_empty(), "...and used again when the platform is back")
	style.kit.supports = false
	book = _list(room, style, edits)
	check(book.orphans.size() == 1 and str(book.orphans[0].why).begins_with("the biome"), "pillars switched off: told of too, for another reason")
	check(_list(room, MDS25DRoomStyle.new(), edits).orphans.size() == 1, "...as in a room with no kit")
	room.free()

func _locked() -> void:
	var room := _room([FLOOR, TOP, SHELF])
	var style := _style("forest")
	var book := _list(room, style)
	var p := _first(book, "scatter_floor")
	var edits := _edit(book, "scatter_floor", {"locked": true})
	var e := edits.edits[0]
	e.kept = MDS25DPieceBook.snapshot(p.id, room, style, BOUNDS, MDS25DMapping.new(64.0), edits)
	check(e.kept != null, "a piece is kept as it is")
	var plain := _build(room, style)
	var built := _build(room, style, edits)
	check(_points(built).size() == _points(plain).size() and _node(built, p.id) != null, "locked, the room looks the same")
	var was := _points(_node(built, p.id))
	var off := (_sum(_points(built)) - _sum(_points(plain))).length() / _points(plain).size()
	check(off < 0.0001, "...to the corner (%s)" % off)
	plain.free()
	built.free()
	var ids := book.pieces.map(func(q: Dictionary) -> String: return q.id)
	MDS25DBiome.shuffle(style)
	var after := _list(room, style, edits)
	built = _build(room, style, edits)
	check(after.pieces.map(func(q: Dictionary) -> String: return q.id) != ids and after.orphans.is_empty(), "Shuffle moves the others")
	check(_far(_points(_node(built, p.id)), was) < 0.001, "...the locked one stays where it was")
	built.free()
	DirAccess.make_dir_recursive_absolute(DIR)
	ResourceSaver.save(edits, DIR + "/edits.tres")
	var read := ResourceLoader.load(DIR + "/edits.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as MDS25DRoomEdits
	built = _build(room, style, read)
	check(_far(_points(_node(built, p.id)), was) < 0.001, "...from its file too")
	built.free()
	room.get_node(^"Floor").free()
	after = _list(room, style, edits)
	built = _build(room, style, edits)
	check(after.orphans.size() == int(p.on == "Floor") and (_node(built, p.id) == null) == (p.on == "Floor"), "with its ground gone it is told of, and doesn't float")
	built.free()
	room.free()

func _own_rule() -> void:
	var style := MDS25DRoomStyle.new()
	style.kit = MDS25DRoomKit.preset("castle")
	var script := GDScript.new()
	script.source_code = """@tool
extends MDS25DRule
func get_id() -> String:
	return "posts"
func apply(ctx: MDS25DBuildContext) -> void:
	var st := MDS25DRoomKit._tool()
	for e in ctx.top_edges():
		var r := Rect2(e.a, Vector2(20, 20))
		var p := ctx.piece("posts", e.node, e.a, Vector2(r.get_center().x, r.end.y), 0.0, r, Vector2(-0.2, 0.2))
		MDS25DRoomBuilder.add_prism(ctx.tool(p, st, ctx.stone_material), MDSGeometry.rect_polygon(r), ctx.mapping, -0.2, 0.2, Color.RED, Color.RED)
	MDS25DRoomKit._commit(ctx.root, st, "Posts", ctx.stone_material)
"""
	script.reload()
	style.kit.rules = MDS25DRoomKit.built_in_rules()
	style.kit.rules.append(script.new())
	var room := _room([FLOOR, SHELF])
	var book := _list(room, style)
	var p := _first(book, "posts")
	var built := _build(room, style, _edit(book, "posts", {"turn": 45.0}))
	check(not p.is_empty() and _node(built, p.id) != null and built.get_node(^"Kit/Posts") != null, "a rule of your own can have its pieces changed as well")
	built.free()
	room.free()

# --- Baking -------------------------------------------------------------------------------------------

func _world(style: String, ids := ["Glade", "Den"]) -> MDSWorld:
	var w := MDSWorld.new()
	w.path = WORLD
	w.data.areas["Woods"] = {}
	for i in ids.size():
		var root := _room([FLOOR, TOP, SHELF])
		var p := PackedScene.new()
		p.pack(root)
		root.free()
		var path := DIR + "/%s.tscn" % str(ids[i]).to_lower()
		ResourceSaver.save(p, path)
		w.add_room(ids[i], Rect2(1280 * i, 0, 1280, 720), 0, "Woods")
		w.set_room_scene(ids[i], path)
	MDS25DBiomePlaces.give(w, MDS25DBiomePlaces.area("Woods"), _style(style))
	MDSMcpHost.write_world_file(w)
	return w

func _live(w: MDSWorld, id: String, room: Node2D, map: MDS25DMapping) -> Node3D:
	return MDS25DRoomBuilder.build(room, MDS25DView.place_style(w, id), map.ppm, MDS25DRoomBake.bounds_of(w, id, room), map, MDS25DPieceBook.new(MDS25DView.edits_in(w, id)))

func _baked() -> void:
	var w := _world("ruins")
	var room := (load(w.get_scene_path("Den")) as PackedScene).instantiate() as Node2D
	add_child(room)
	var edits := _edit(_list(room, MDS25DView.place_style(w, "Den")), "ledges", {"move": Vector2(0, -50), "lean": 5.0})
	check(not MDS25DRoomFiles.give_edits(w, "Den", edits).is_empty() and FileAccess.file_exists(DIR + "/pieces/Tale_den.tres"), "changes are saved in a file of the room's")
	check(MDS25DRoomBake.refusal(w, "Den", room).is_empty(), "the room can be baked")
	var step := MDS25DRoomFiles.bake(w, "Den", room)
	var file := DIR + "/baked/Tale_den.tscn"
	check(step.file == file and w.get_room_value("Den", MDS25DView.ROOM_SCENE_KEY, "") == file, "...to a file of its own, which the room shows")
	check(MDS25DRoomBake.is_baked(file) and MDS25DRoomBake.is_untouched(file) and not MDS25DRoomBake.status(w, "Den", room).old, "...up to date")
	check(not FileAccess.get_file_as_string(file).contains("ImageTexture"), "the kit's built-in textures aren't in it")

	# As the game has it: the room where the map has it, with a tilt, baked with none.
	room.position = w.get_origin("Den")
	for tilt: float in [0.0, 35.0]:
		var map := MDS25DRoomBake.mapping_of(w, "Den", room)
		map.tilt = tilt
		var live := _live(w, "Den", room, map)
		var baked := MDS25DView.room_scene(file, room, map) as MDS25DBakedRoom
		var far := _far(_points_in(live), _points_in(baked))
		check(baked != null and MDS25DRoomBake.fits(baked, map, room.position) and far < 0.005, "baked and live are the same, tilt %d (%.4f m apart)" % [tilt, far])
		var mats := baked.get_node(^"Ground0") as MeshInstance3D
		check((mats.material_override as StandardMaterial3D).albedo_texture != null, "...with the stone on it")
		check(baked.find_children("*", "CollisionObject3D", true, false).is_empty(), "...and nothing in it collides")
		baked.free()
		live.free()
	check(not MDS25DRoomBake.status(w, "Den", room).old, "where the room is on the map makes no difference")

	# Out of date.
	var olds := func(what: String) -> void:
		check(MDS25DRoomBake.status(w, "Den", room).old, "%s: out of date" % what)
	(room.get_node(^"Shelf") as Node2D).position.y -= 32.0
	olds.call("a platform moved")
	(room.get_node(^"Shelf") as Node2D).position.y += 32.0
	check(not MDS25DRoomBake.status(w, "Den", room).old, "...and back")
	w.set_setting(MDS25DView.SETTING_PPM, 48.0)
	olds.call("other pixels per metre")
	var map48 := MDS25DRoomBake.mapping_of(w, "Den", room)
	var other := MDS25DView.room_scene(file, room, map48) as MDS25DBakedRoom
	check(not MDS25DRoomBake.fits(other, map48, room.position), "...which the view doesn't show")
	other.free()
	w.data.settings.erase(MDS25DView.SETTING_PPM)
	var style := MDS25DBiome.copy(MDS25DView.place_style(w, "Den"))
	style.kit.haze = 0.05
	var redo := MDS25DBiomePlaces.give(w, MDS25DBiomePlaces.area("Woods"), style)
	olds.call("another haze")
	MDS25DBiomePlaces.run(w, redo, false)
	check(not MDS25DRoomBake.status(w, "Den", room).old, "...and taken back")
	edits.edits[0].turn = 9.0
	redo = MDS25DRoomFiles.give_edits(w, "Den", edits)
	olds.call("another change by hand")
	MDS25DBiomePlaces.run(w, redo, false)

	# On a ring, and along a depth path.
	w.set_area_value("Woods", "ring", {"x": 0, "width": 5120})
	olds.call("the area made a ring")
	step = MDS25DRoomFiles.bake(w, "Den", room)
	check(step.file == file, "baked again, to the same file")
	_same_as_live(w, "Den", room, "on a ring")
	var straight := MDS25DMapping.new(MDS25DRoomBake.ppm_of(w))
	other = MDS25DView.room_scene(file, room, straight) as MDS25DBakedRoom
	check(not MDS25DRoomBake.fits(other, straight, room.position), "...it doesn't fit where the ring isn't")
	other.free()
	w.set_area_value("Woods", "ring", null)
	var path := MDS25DPath.new()
	path.name = "Path"
	path.add_bend(640.0, 60.0)
	room.add_child(path)
	path.owner = room
	MDS25DRoomFiles.bake(w, "Den", room)
	_same_as_live(w, "Den", room, "along a depth path")
	path.free()

	# Files that aren't ours to write.
	var hand := FileAccess.open(file, FileAccess.READ_WRITE)
	hand.seek_end()
	hand.store_string("\n")
	hand.close()
	check(not MDS25DRoomBake.is_untouched(file) and MDS25DRoomFiles.bake_file(w, "Den") == DIR + "/baked/Tale_den_2.tscn", "a baked file you edited is left alone: the next goes beside it")
	var mine := PackedScene.new()
	var n3 := Node3D.new()
	mine.pack(n3)
	n3.free()
	ResourceSaver.save(mine, DIR + "/baked/Tale_glade.tscn")
	check(not MDS25DRoomBake.is_baked(DIR + "/baked/Tale_glade.tscn") and MDS25DRoomFiles.bake_file(w, "Glade") == DIR + "/baked/Tale_glade_2.tscn", "...and so is a scene of your own with the name it would take")
	w.set_room_value("Glade", MDS25DView.ROOM_SCENE_KEY, DIR + "/baked/Tale_glade.tscn")
	check(MDS25DRoomBake.refusal(w, "Glade", room).contains("of its own") and MDS25DRoomFiles.unbake(w, "Glade").is_empty(), "a room with a scene of your own isn't baked, nor unbaked")
	w.set_room_value("Glade", MDS25DView.ROOM_SCENE_KEY, null)
	w.set_area_value("Woods", MDS25DView.ROOM_STYLE_KEY, null)
	check(MDS25DRoomBake.refusal(w, "Glade", room).begins_with("Give this room"), "...nor one with no biome")
	check(MDS25DRoomBake.refusal(w, "Nowhere", room).begins_with("The room isn't in the world"), "...nor one not in the world")
	room.queue_free()
	await get_tree().process_frame
	await _in_game()

func _same_as_live(w: MDSWorld, id: String, room: Node2D, where: String) -> void:
	var map := MDS25DRoomBake.mapping_of(w, id, room)
	var live := _live(w, id, room, map)
	var baked := MDS25DView.room_scene(str(w.get_room_value(id, MDS25DView.ROOM_SCENE_KEY, "")), room, map) as MDS25DBakedRoom
	var far := _far(_points_in(live), _points_in(baked))
	check(MDS25DRoomBake.fits(baked, map, room.global_position) and far < 0.01, "%s, baked and live are the same (%.4f m apart)" % [where, far])
	live.free()
	baked.free()

## Things drawn many at once are grouped by where they are on the map, so their order isn't compared.
static func _points_in(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var many: Array = []
	for v: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var at := root.transform
		var up := v.get_parent()
		while up != root:
			at = root.transform * (up as Node3D).transform * root.transform.affine_inverse() * at
			up = up.get_parent()
		if v is MultiMeshInstance3D:
			var pts := at * _points(v as Node3D)
			var size := (v as MultiMeshInstance3D).multimesh.mesh.get_faces().size()
			for i in range(0, pts.size(), size):
				many.append(pts.slice(i, i + size))
		else:
			out.append_array(at * _points(v as Node3D))
	many.sort_custom(func(a: PackedVector3Array, b: PackedVector3Array) -> bool:
		if a.size() != b.size():
			return a.size() < b.size()
		return snappedf(a[0].x, 0.01) < snappedf(b[0].x, 0.01) if absf(a[0].x - b[0].x) > 0.02 else a[0].z < b[0].z)
	for m: PackedVector3Array in many:
		out.append_array(m)
	return out

## The 3.7.0 project's hall, given a biome and baked, in its game.
func _in_game() -> void:
	const OLD := "res://tests/fixtures/mds25d_3_7_0/"
	var counts: Array = []
	var walls: Array = []
	for baked: bool in [false, true]:
		var game: MDSWorldGame = (load(OLD + "game.tscn") as PackedScene).instantiate()
		var view := game.get_node(^"View25D") as MDS25DView
		add_child(game)
		if game.current_room.is_empty():
			await game.room_loaded
		var w := game.world
		var had := w.data.duplicate(true)
		var path := w.path
		w.path = WORLD
		MDS25DBiomePlaces.give(w, MDS25DBiomePlaces.room("Hall"), _style("castle"))
		if baked:
			check(not MDS25DRoomFiles.bake(w, "Hall", game.room_node).is_empty(), "a room is baked")
		w.path = path
		view.rebuild_rooms()
		await get_tree().process_frame
		var shown := view.rooms["Hall"] as Node3D
		check((shown is MDS25DBakedRoom) == baked, "the game %s" % ("loads the baked room" if baked else "builds the room"))
		counts.append(shown.get_children().map(func(n: Node) -> String: return n.name))
		counts[-1].sort()
		view.background_preset = "hills"
		view.rebuild_rooms()
		await get_tree().process_frame
		walls.append((view.rooms["Hall"] as Node3D).has_node(^"BackWall"))
		view.background_preset = "auto"
		view.mapping.ppm = 40.0
		var again := view.build_room("Hall", game.room_node)
		check(not again is MDS25DBakedRoom, "...at other pixels per metre it is built")
		again.free()
		w.data = had
		game.queue_free()
		await get_tree().process_frame
	check(counts[0] == counts[1], "nothing is there twice, and nothing is missing (%s)" % [counts[1]])
	check(walls == [false, false], "behind a 3D background neither has its back wall")

# --- The dock -----------------------------------------------------------------------------------------

func _on_disk() -> MDSWorld:
	return MDSWorld.load_world(WORLD)

func _dock() -> void:
	_clean()
	_world("forest")
	var before := FileAccess.get_file_as_string(WORLD)
	var glade := (load(DIR + "/glade.tscn") as PackedScene).instantiate()
	add_child(glade)
	var dock := MDS25DPreview.new()
	add_child(dock)
	var undo := Fake.new()
	dock.biomes.undo = undo
	dock.read_world(_on_disk())
	dock._room = glade
	dock.rebuild()
	var panel := dock.biomes.pieces
	check(panel.visible and not panel._tools.visible and panel._bake.text == "Bake" and panel._unbake.disabled, "the dock can bake; no piece is picked")
	dock._follow.button_pressed = false
	dock.viewport.size = Vector2i(640, 360)
	dock._place_camera()
	var tree := {}
	for p: Dictionary in dock.pieces:
		if p.label in ["tree", "pine"]:
			tree = p
	var c := Vector3.ZERO
	for q in dock.piece_corners(tree):
		c += q / 8.0
	var hit := dock.piece_at(dock.camera.unproject_position(c))
	check(not hit.is_empty(), "a click in the picture finds a piece (%s)" % hit.get("id", ""))
	panel.pick(tree.id)
	check(panel._tools.visible and dock._mark != null and panel._reset.disabled, "it is picked, with its controls and a frame round it")
	(panel._numbers.right as SpinBox).value = 40.0
	dock.rebuild()
	var edits := MDS25DView.edits_in(_on_disk(), "Glade")
	check(edits != null and edits.edits.size() == 1 and edits.edits[0].move == Vector2(40, 0) and panel.piece().id == tree.id, "moved by 40 px, saved")
	(panel._numbers.turn as SpinBox).value = 90.0
	panel._lock.button_pressed = true
	dock.rebuild()
	check(MDS25DView.edits_in(_on_disk(), "Glade").edits[0].kept != null, "locked")
	dock.biomes.shuffle()
	dock.rebuild()
	check(dock.orphans.is_empty() and panel.edit() != null and panel._lock.button_pressed and not panel.piece().is_empty(), "after Shuffle it is there still, picked")
	undo.undo()
	undo.undo()
	undo.undo()
	check(MDS25DView.edits_in(_on_disk(), "Glade").edits[0].move == Vector2(40, 0) and is_zero_approx(MDS25DView.edits_in(_on_disk(), "Glade").edits[0].turn), "Ctrl+Z takes back the shuffle, the lock and the turn")
	dock.rebuild()
	panel._reset.pressed.emit()
	check(MDS25DView.edits_in(_on_disk(), "Glade").edits.is_empty(), "Reset piece")
	undo.undo()
	check(MDS25DView.edits_in(_on_disk(), "Glade").edits.size() == 1, "...can be undone")
	dock.rebuild()
	panel._bake.pressed.emit()
	dock.rebuild()
	check(dock.shown_baked and panel._bake.disabled and not panel._unbake.disabled and panel._state.text.begins_with("Baked:") and not panel._tools.visible, "baked: the dock shows the bake (%s)" % panel._state.text)
	dock.biomes.set_control("haze", 0.9)
	dock.rebuild()
	check(panel._bake.text == "Bake again" and not panel._bake.disabled and dock.biomes._checks.text.contains("was baked before it was last changed"), "a change to the biome: out of date, it says so")
	undo.undo()
	dock.rebuild()
	check(panel._bake.disabled, "...undone: up to date")
	var file := str(_on_disk().get_room_value("Glade", MDS25DView.ROOM_SCENE_KEY, ""))
	panel._unbake.pressed.emit()
	dock.rebuild()
	check(not dock.shown_baked and FileAccess.file_exists(file) and _on_disk().get_room_value("Glade", MDS25DView.ROOM_SCENE_KEY, null) == null, "Unbake keeps the file")
	while undo.at > 0:
		undo.undo()
	check(not FileAccess.file_exists(file) and JSON.parse_string(FileAccess.get_file_as_string(WORLD)) == JSON.parse_string(before), "undone all the way: no files, the world as it was")
	while undo.at < undo.steps.size():
		undo.redo()
	check(FileAccess.file_exists(file) and MDS25DView.edits_in(_on_disk(), "Glade").edits.size() == 1, "...and done again")
	glade.get_node(^"Floor").free()
	glade.get_node(^"Shelf").free()
	dock.rebuild()
	check(dock.orphans.size() == 1 and dock.biomes._checks.text.contains("is kept but not used: the ground it stood on has gone"), "ground deleted: the dock tells of the change it carried")
	dock.queue_free()
	glade.queue_free()
	await get_tree().process_frame
