extends "res://tests/test_case.gd"
## MDS 2.5D's room styles by place (the value room_style_3d), on a copy of the 3.7.0 project's world
## (Hall and Gallery in the area Ruins, Vault in Vaults):
## - a room's wins over its area's, that over the world's, that over the view's;
## - two areas show different kits, in the game and in the preview dock, and the dock builds a room
##   as the game does;
## - a room's water reaches as deep as its own style says, and the back wall goes for a 3D background;
## - a file that isn't a room style is passed over; a world without the value has the view's style.

const FIXTURE := "res://tests/fixtures/mds25d_3_7_0/"
const DIR := TMP + "/mds25d_place_styles"
const Key := MDS25DView.ROOM_STYLE_KEY

var ruins_path := DIR + "/ruins.tres"
var vaults_path := DIR + "/vaults.tres"
var room_path := DIR + "/room.tres"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_save_style(ruins_path, "sandstone", 4.0)
	_save_style(vaults_path, "castle", 5.0)
	_save_style(room_path, "temple", 6.0)
	_order()
	await _in_game()

func _save_style(path: String, kit: String, deep: float) -> void:
	var style := MDS25DRoomStyle.new()
	style.kit = MDS25DRoomKit.preset(kit)
	style.depth_back = deep
	check(ResourceSaver.save(style, path) == OK, "%s saved" % path.get_file())

func _world() -> MDSWorld:
	var w := MDSWorld.load_world(FIXTURE + "old.mdsworld.json")
	# The Vault built from its collision, as the others are.
	w.set_room_value("Vault", MDS25DView.ROOM_SCENE_KEY, null)
	return w

func _order() -> void:
	var w := _world()
	var file := func(id: String) -> String:
		var s := MDS25DView.place_style(w, id)
		return s.resource_path if s else ""
	check(file.call("Hall") == "", "a world without the value names no style")
	w.set_setting(Key, room_path)
	check(file.call("Hall") == room_path and file.call("Vault") == room_path, "the world's goes for every room")
	w.set_area_value("Ruins", Key, ruins_path)
	check(file.call("Hall") == ruins_path and file.call("Vault") == room_path, "an area's wins over it")
	w.set_room_value("Hall", Key, vaults_path)
	check(file.call("Hall") == vaults_path and file.call("Gallery") == ruins_path, "and a room's over that")
	var bad: Array = []
	w.set_room_value("Hall", Key, DIR + "/missing.tres")
	check(MDS25DView.place_style(w, "Hall", bad).resource_path == ruins_path and bad == [DIR + "/missing.tres"], "a missing file is passed over, and told of")
	w.set_room_value("Hall", Key, FIXTURE + "custom_kit.tres")
	check(file.call("Hall") == ruins_path, "...and so is a file that isn't a room style")
	check(MDS25DView.place_style(null, "Hall") == null, "no world, no style")

## The corners of what [param room3d] is made of, and its colors.
func _made(room3d: Node3D) -> Dictionary:
	var out := {}
	for mi: MeshInstance3D in room3d.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0 and mi.name != &"BackWall":
			var a: Array = mi.mesh.surface_get_arrays(0)
			out[String(mi.name)] = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_COLOR]]
	return out

func _in_game() -> void:
	var w := _world()
	w.set_area_value("Ruins", Key, ruins_path)
	w.set_area_value("Vaults", Key, vaults_path)
	var game: MDSWorldGame = (load(FIXTURE + "game.tscn") as PackedScene).instantiate()
	var view: MDS25DView = game.get_node(^"View25D")
	var own := view.room_style
	add_child(game)
	await game.room_loaded
	var old := game.world
	check(view.room_style_of("Hall") == own, "a world without the value: the view's own style")
	game.world = w
	check(view.room_style_of("Hall").resource_path == ruins_path and view.room_style_of("Vault").resource_path == vaults_path, "two areas have two styles in the game")
	check(view._stream_files_of("Vault").has(vaults_path), "...loaded ahead when rooms stream in")
	var made := {}
	for id: String in ["Hall", "Vault"]:
		var room := (load(w.get_scene_path(id)) as PackedScene).instantiate() as Node2D
		add_child(room)
		var room3d := view.build_room(id, room)
		made[id] = _made(room3d)
		room3d.free()
		_dock(w, id, room, made[id])
		room.free()
	check(made.Hall.Borders[1][0] != made.Vault.Borders[1][0], "their stone is of another color")

	# The back wall, taken out for a 3D background: each style's own copy.
	view.background_preset = "hills"
	view.background_3d = true
	for id: String in ["Hall", "Vault", "Hall"]:
		var built := view.build_room(id, game.room_node)
		check(built.get_node_or_null(^"BackWall") == null, "no back wall before a 3D background (%s)" % id)
		built.free()
	check(is_equal_approx(view._open_styles[view.room_style_of("Hall")].depth_back, 4.0) and is_equal_approx(view._open_styles[view.room_style_of("Vault")].depth_back, 5.0), "...with each room's own style otherwise")

	# Water.
	var pool := MDSWater.new()
	pool.size = Vector2(300, 120)
	pool.position = Vector2(600, 700)
	game.room_node.add_child(pool)
	var deep := func() -> float:
		var holder := Node3D.new()
		add_child(holder)
		view._add_water(game.room_node, holder)
		var box := AABB()
		for mi: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			box = box.merge(mi.transform * mi.get_aabb())
		holder.free()
		return -box.position.z
	var shallow: float = deep.call()
	w.set_room_value("Hall", Key, room_path)
	check_near(deep.call() - shallow, 2.0, 0.3, "a room's water is as deep as its own style")

	# Changed while the game runs, and a bad path.
	view.rebuild_rooms()
	check(view.rooms.has("Hall") and view.room_style_of("Hall").resource_path == room_path, "rebuild_rooms shows a style changed in the game")
	w.set_room_value("Hall", Key, DIR + "/missing.tres")
	w.set_area_value("Ruins", Key, null)
	check(view.room_style_of("Hall") == own and view._bad_styles.size() == 1, "a bad path falls back to the view's, with a warning")
	game.world = old
	game.queue_free()
	await get_tree().process_frame

## The preview dock shows [param room] as the game built it ([param game_made]).
func _dock(w: MDSWorld, id: String, room: Node2D, game_made: Dictionary) -> void:
	var pv := MDS25DPreview.new()
	add_child(pv)
	pv.read_world(w)
	pv.show_room(room)
	pv.rebuild()
	var file := MDS25DView.place_style(w, id).resource_path.get_file()
	check(pv._info.text.contains("style " + file), "the dock names %s's style (%s)" % [id, pv._info.text])
	# The game builds a room where it stands in the world, and here both are at the same place.
	var shown := _made(pv._content.get_child(0))
	var same := shown.keys() == game_made.keys()
	for k: String in shown:
		same = same and shown[k][1] == game_made[k][1] and (shown[k][0] as PackedVector3Array).size() == (game_made[k][0] as PackedVector3Array).size()
	check(same, "...and shows its kit as the game does")
	var game_kit := MDS25DView.place_style(w, id).kit
	w.set_area_value(w.get_room_area(id), Key, DIR + "/missing.tres")
	pv.rebuild()
	check(pv._info.text.contains("missing.tres is not a room style"), "...a bad file is told of")
	check(pv._content.get_child(0).find_child("Borders", true, false) == null and game_kit != null, "...and the room is plain")
	w.set_area_value(w.get_room_area(id), Key, ruins_path if id == "Hall" else vaults_path)
	pv.free()
