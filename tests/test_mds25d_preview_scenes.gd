extends "res://tests/test_case.gd"
## MDS 2.5D's editor preview showing a room's own 3D scene (the world's scene_3d room value):
## - the scene in place of the ground built from collision, and the box to switch back;
## - the 2D collision drawn over it on the play plane, solid and one-way in their own colors;
## - a note when the file is missing or isn't a 3D scene;
## - MDS25DView.room_scene, shared with the running game;
## - Make collision: the room's collision made from its 3D scene, undoable.

const DIR := TMP + "/mds25d_preview_scenes"
const ROOM := DIR + "/hall.tscn"
const MODEL := DIR + "/hall_model.tscn"
const FLAT := DIR + "/flat.tscn"

## Stands in for an MDSWorld: one room, "Hall", whose 3D scene is [member scene].
class FakeWorld:
	var scene := ""
	func get_setting(_k: String, d: Variant = null) -> Variant: return d
	func find_room_by_scene(p: String) -> String: return "Hall" if p == ROOM else ""
	func get_room_value(_id: String, k: String, d: Variant = "") -> Variant: return scene if k == MDS25DView.ROOM_SCENE_KEY else d

## Stands in for the editor's EditorUndoRedoManager: does and undoes what it was given.
class FakeUndo:
	var name := ""
	var does: Array = []
	var undoes: Array = []
	var refs: Array = []
	func create_action(n: String) -> void:
		name = n
		does.clear()
		undoes.clear()
	func add_do_method(o: Object, m: StringName, ...args: Array) -> void:
		does.append([o, m, args])
	func add_undo_method(o: Object, m: StringName, ...args: Array) -> void:
		undoes.append([o, m, args])
	func add_do_reference(o: Object) -> void:
		refs.append(o)
	func add_undo_reference(o: Object) -> void:
		refs.append(o)
	func commit_action() -> void:
		for d: Array in does:
			(d[0] as Object).callv(d[1], d[2])
	func undo() -> void:
		for d: Array in undoes:
			(d[0] as Object).callv(d[1], d[2])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_save_files()
	_room_scene()
	_overlay()
	await _preview()

func _room2d() -> Node2D:
	var room := Node2D.new()
	room.name = "Hall"
	for r: Array in [[Rect2(0, 860, 1900, 220), false], [Rect2(0, 0, 60, 1080), false], [Rect2(420, 600, 420, 24), true]]:
		var b := StaticBody2D.new()
		var c := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = (r[0] as Rect2).size
		c.shape = sh
		c.position = (r[0] as Rect2).get_center()
		c.one_way_collision = r[1]
		b.add_child(c)
		room.add_child(b)
	return room

func _save_files() -> void:
	var room := _room2d()
	check(save_scene(room, ROOM) == OK, "a 2D room saved")
	room.free()
	var model := Node3D.new()
	model.name = "HallModel"
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	model.add_child(box)
	check(save_scene(model, MODEL) == OK, "its 3D model saved")
	model.free()
	var flat := Node2D.new()
	check(save_scene(flat, FLAT) == OK, "and a 2D scene that isn't a model")
	flat.free()

func _room_scene() -> void:
	var map := MDS25DMapping.new(64.0, 0.0)
	var room := Node2D.new()
	room.position = Vector2(128, 64)
	var n := MDS25DView.room_scene(MODEL, room, map)
	check(n != null and n.name == &"HallModel", "room_scene loads a room's own 3D scene")
	check(n and n.position.is_equal_approx(map.to_world(Vector2(128, 64))), "...placed at the room's corner")
	if n:
		n.free()
	check(MDS25DView.room_scene(FLAT, room, map) == null, "...not a 2D scene")
	check(MDS25DView.room_scene(DIR + "/missing.tscn", room, map) == null, "...nor a missing file")
	check(MDS25DView.room_scene("", room, map) == null, "...nor no file")
	room.free()

func _overlay() -> void:
	var map := MDS25DMapping.new(64.0, 0.0)
	var room := _room2d()
	add_child(room)
	var mi := MDS25DPreview.collision_overlay(room, map)
	check(mi != null and mi.name == &"Collision", "the collision is drawn as one mesh")
	var mesh := mi.mesh as ArrayMesh if mi else null
	check(mesh and mesh.get_surface_count() == 2, "...a see-through fill and outlines")
	if mesh and mesh.get_surface_count() == 2:
		check(mesh.surface_get_primitive_type(1) == Mesh.PRIMITIVE_LINES, "...the outlines as lines")
		var cols: PackedColorArray = mesh.surface_get_arrays(1)[Mesh.ARRAY_COLOR]
		var has := func(c: Color) -> bool: return Array(cols).any(func(x: Color) -> bool: return absf(x.r - c.r) < 0.01 and absf(x.g - c.g) < 0.01 and absf(x.b - c.b) < 0.01)
		check(has.call(MDS25DPreview.SOLID_COLOR) and has.call(MDS25DPreview.PLATFORM_COLOR), "...solid ground and one-way platforms in their own colors")
		var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		check(Array(verts).all(func(v: Vector3) -> bool: return is_equal_approx(v.z, 0.05)), "...on the play plane, a hair in front")
		var a := mesh.get_aabb()
		check_near(a.size.x, 1900.0 / 64.0, 0.01, "...as wide as the room")
	var mat := mi.material_override as StandardMaterial3D if mi else null
	check(mat and mat.no_depth_test and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "...drawn over the model")
	if mi:
		mi.free()
	var empty := Node2D.new()
	check(MDS25DPreview.collision_overlay(empty, map) == null, "a room with nothing that collides draws nothing")
	empty.free()
	room.free()

func _preview() -> void:
	var pv := MDS25DPreview.new()
	add_child(pv)
	var world := FakeWorld.new()
	world.scene = MODEL
	pv.read_world(world)
	var room := (load(ROOM) as PackedScene).instantiate() as Node2D
	add_child(room)
	pv.show_room(room)
	pv.rebuild()
	check(pv.scene_of_room() == MODEL, "the preview finds the room's 3D scene in the world")
	check(pv._content.get_node_or_null(^"RoomScene") != null, "...and shows it")
	check(pv._content.get_node_or_null(^"Collision") is MeshInstance3D, "...with the collision drawn over it")
	check(pv._info.text.begins_with("hall_model.tscn's own 3D scene"), "...and says so (%s)" % pv._info.text)
	check(pv._bounds.size.is_equal_approx(Vector2(1900, 1080)), "...framed on the room's collision (%s)" % pv._bounds)
	check(pv._make.visible, "Make collision is offered for a room with its own 3D scene")
	var bodies := room.get_child_count()
	var made := pv.make_collision()
	var body := MDS25DMeshCollision.body_of(room)
	check(made.solids == 1 and body != null and body.owner == room, "it makes the room's collision from the model, saved with the room (%s)" % made)
	check(room.get_child_count() == bodies + 1, "...one body added")
	check(pv._info.text.begins_with("Made collision from hall_model.tscn"), "...and says so (%s)" % pv._info.text)
	var undo := FakeUndo.new()
	pv.make_collision(undo)
	var again := MDS25DMeshCollision.body_of(room)
	check(undo.name != "" and again != null and again != body and room.get_child_count() == bodies + 1, "made again in the editor: one undoable action, in place of the last")
	undo.undo()
	check(MDS25DMeshCollision.body_of(room) == body and room.get_child_count() == bodies + 1, "...and undoing it puts the one before back")
	for c in room.get_children():
		if c is StaticBody2D and c.has_meta(MDS25DMeshCollision.META):
			room.remove_child(c)
			c.free()
	pv.set_room_scene_shown(true, false)
	check(pv._content.get_node_or_null(^"RoomScene") != null and pv._content.get_node_or_null(^"Collision") == null, "the collision can be switched off")
	pv.set_room_scene_shown(false)
	check(pv._content.get_node_or_null(^"RoomScene") == null and pv._info.text.contains("pieces of ground"), "...and the scene, for the ground built from collision")
	pv.set_room_scene_shown(true)
	pv.art_style = MDS25DArtStyle.new()
	pv.rebuild()
	var mi := pv._content.get_node_or_null(^"Collision") as MeshInstance3D
	check(mi and (mi.material_override as StandardMaterial3D) and mi.material_override.no_depth_test, "the art style leaves the collision see-through")
	pv.art_style = null
	world.scene = DIR + "/missing.tscn"
	pv.rebuild()
	check(pv._content.get_node_or_null(^"RoomScene") == null and pv._info.text.contains("pieces of ground"), "a missing file falls back to the ground built from collision")
	check(pv._info.text.contains("missing.tscn"), "...and names the file (%s)" % pv._info.text)
	world.scene = FLAT
	pv.rebuild()
	check(pv._content.get_node_or_null(^"RoomScene") == null and pv._info.text.contains("flat.tscn"), "a 2D scene falls back too, with a note (%s)" % pv._info.text)
	world.scene = ""
	pv.rebuild()
	check(pv._content.get_node_or_null(^"RoomScene") == null and pv._content.get_node_or_null(^"Collision") == null, "with no scene set, the ground is built from collision as before")
	check(not pv._make.visible and pv.make_collision().is_empty(), "with no 3D scene there's nothing to make collision from")
	pv.read_world(null)
	pv.rebuild()
	check(pv.scene_of_room() == "", "with no world, no scene")
	room.queue_free()
	pv.queue_free()
	await get_tree().process_frame
