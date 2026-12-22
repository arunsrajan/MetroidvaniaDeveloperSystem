extends "res://tests/test_case.gd"
## An open world (MDSWorldGame.stream_rooms): the rooms around the player stay loaded beside the
## room it is in, so the camera looks across them and walking on into one makes it the current
## room in place, nothing reloaded, the player never moved (a gate at the shared side is walked
## through, not taken). Rooms far behind are freed; a node in a room loaded around the player
## knows its own room's object id, and with 2.5D on each has its depth. Walking into one never
## holds the player, not even a frame. Files an add-on names for a room (add_stream_files, as MDS
## 2.5D names its 3D scene) are loaded before the room is put in, and kept while it is around.
##
## Room_A, Room_B and Room_C lie in a row, 1152 px wide each, a floor along their bottoms;
## right1 of Room_A leads to left1 of Room_B. Room_Far is far away. Room_B has a Gem.

const DIR := TMP + "/open_world"
const WORLD := DIR + "/open.mdsworld.json"
const W := 1152.0

var game: MDSWorldGame
var player: CharacterBody2D
var world: MDSWorld

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	world = _world()
	game = MDSWorldGame.new()
	game.world_file = WORLD
	game.save_file = ""
	game.exploration_file = ""
	game.load_on_start = false
	game.gate_cooldown = 0.0
	game.fade_time = 0.0
	game.stream_rooms = true
	game.depth_25d = 1
	game.starting_room = "Room_A"
	player = CharacterBody2D.new()
	player.name = "Player"
	player.add_to_group(&"player", true)
	var cs := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(32, 64)
	cs.shape = box
	player.add_child(cs)
	var script := GDScript.new()
	script.source_code = "extends CharacterBody2D\nvar run := 0.0\nfunc _physics_process(delta: float) -> void:\n\tvelocity.x = run\n\tvelocity.y = minf(velocity.y + 980.0 * delta, 900.0)\n\tmove_and_slide()\n"
	script.reload()
	player.set_script(script)
	var cam := Camera2D.new()
	player.add_child(cam)
	game.add_child(player)
	game.player = player
	game.camera = cam
	var rc := MDSRoomCamera.new()
	rc.camera = cam
	rc.target = player
	game.add_child(rc)
	game.room_camera = rc
	var loads: Array[String] = []
	game.room_loaded.connect(func(id: String) -> void: loads.append(id))
	var asked: Array[String] = []
	game.add_stream_files(func(id: String) -> PackedStringArray:
		asked.append(id)
		return PackedStringArray([_extra(id)]))
	add_child(game)
	await _until_loaded()
	await _until_streamed()
	check(game.current_room == "Room_A" and game.streamed.keys() == ["Room_B"], "in Room_A, Room_B is loaded beside it, Room_C and Room_Far aren't (%s)" % [game.streamed.keys()])
	var b: Node2D = game.streamed.get("Room_B")
	check(b and b.is_inside_tree() and b.position.is_equal_approx(world.get_origin("Room_B")), "in place on the map")
	check(b and b.get_node_or_null(^"Depth25D") is MDSDepth25D, "with its 2.5D")
	check(asked.has("Room_B") and ResourceLoader.has_cached(_extra("Room_B")), "the file named for it loaded with it, and is kept while it is around")
	check(not ResourceLoader.has_cached(_extra("Room_Far")), "none for a room not around")
	var gem := b.get_node_or_null(^"Gem") if b else null
	check(gem and str(gem.get_meta(&"id", "")) == "Room_B/Gem", "a node in it has its own room's object id (%s)" % [gem.get_meta(&"id", "") if gem else ""])
	var a_and_b := world.get_room_bounds("Room_A").merge(world.get_room_bounds("Room_B"))
	check(game.get_camera_bounds() == a_and_b and _limits(cam).is_equal_approx(a_and_b), "the camera looks across both (%s)" % _limits(cam))

	# Walk right, through right1, into Room_B.
	var a: Node2D = game.room_node
	player.global_position = Vector2(W - 200, 560)
	player.velocity = Vector2.ZERO
	player.set(&"run", 500.0)
	var last_x := player.global_position.x
	var jumped := false
	var changes: Array = []
	game.room_changed.connect(func(from: String, to: String) -> void: changes.append([from, to]))
	var held := 0
	for i in 120:
		await get_tree().physics_frame
		held += int(game.changing_room)
		if player.global_position.x < last_x - 1.0 or player.global_position.x > last_x + 40.0:
			jumped = true
		last_x = player.global_position.x
		if player.global_position.x > W + 200:
			break
	player.set(&"run", 0.0)
	await _until_loaded()
	check(game.current_room == "Room_B" and changes == [["Room_A", "Room_B"]], "walked on into Room_B (%s)" % [changes])
	check(game.room_node == b, "the room loaded beside it, not loaded again")
	check(not jumped, "the player walked on, never moved by the gate")
	check(held == 0, "and never held, not even a frame (%d)" % held)
	check(game.streamed.get("Room_A") == a and is_instance_valid(a), "Room_A stays loaded, beside it now")
	await _until_streamed()
	check(game.streamed.has("Room_C") and not game.streamed.has("Room_Far"), "and Room_C comes in (%s)" % [game.streamed.keys()])
	check(_limits(cam).is_equal_approx(game.get_camera_bounds()) and game.get_camera_bounds().size.x == 3 * W, "the camera looks across all three")
	var gate := MDSGate.find_gate(a, "right1")
	check(gate and not gate.player_entered.is_connected(game._on_gate_entered), "Room_A's gates lead nowhere now")

	# On into Room_C: Room_A, far behind, goes.
	player.global_position = Vector2(2 * W + 300, 560)
	await _until_loaded()
	await get_tree().physics_frame
	await _until_loaded()
	check(game.current_room == "Room_C", "into Room_C")
	await get_tree().process_frame
	check(game.streamed.keys() == ["Room_B"] and not is_instance_valid(a), "Room_A, far behind, is freed (%s)" % [game.streamed.keys()])
	check(loads.count("Room_A") == 1, "nothing loaded again on the way")

	# Back to the save point in the same room, as after dying: the rooms around come again.
	game.respawn = {"room": "Room_C", "position": [2 * W + 300, 560], "save_point": ""}
	await game.return_to_save_point()
	await _until_streamed()
	check(game.streamed.keys() == ["Room_B"], "after dying, the rooms around come back (%s)" % [game.streamed.keys()])

	# Off: one room at a time, as before.
	game.stream_rooms = false
	game.load_room("Room_A", "", Vector2(300, 560))
	await _until_loaded()
	check(game.streamed.is_empty() and game.get_camera_bounds() == world.get_room_bounds("Room_A"), "without stream_rooms, only the room the player is in")
	check(game._stream_held.is_empty(), "and the files named for rooms are let go (%s)" % [game._stream_held.keys()])
	# The fade back in ends first.
	await get_tree().create_timer(0.5).timeout
	# The room beyond isn't there yet (a slow disk).
	game.stream_rooms = true
	await _until_streamed()
	game.clear_streamed()
	# A gate walked into is told of while the physics server refuses changes to shapes: the room
	# is put in after that, so what its nodes set up is taken.
	var refused := Refused.new()
	OS.add_logger(refused)
	var ledge := StaticBody2D.new()
	game.child_entered_tree.connect(func(n: Node) -> void:
		if n is Node2D and not ledge.is_inside_tree():
			n.add_child(ledge)
			var edge := CollisionShape2D.new()
			edge.shape = RectangleShape2D.new()
			edge.one_way_collision = true
			ledge.add_child(edge))
	game.room_camera.room_transition = MDSRoomCamera.Transition.CUT
	player.global_position = MDSGate.find_gate(game.room_node, "right1").global_position - Vector2(24, 0)
	for i in 60:
		if game.current_room == "Room_B" and not game.changing_room:
			break
		await get_tree().physics_frame
	OS.remove_logger(refused)
	check(game.current_room == "Room_B" and ledge.is_inside_tree() and refused.count == 0, "a room walked into is put in when its shapes can be set up (%s, %d refused)" % [game.current_room, refused.count])
	game.queue_free()
	await get_tree().process_frame

## The file named for room [param id] (add_stream_files).
func _extra(id: String) -> String:
	return "%s/extra_%s.tres" % [DIR, id.to_lower()]

func _limits(cam: Camera2D) -> Rect2:
	return Rect2(cam.limit_left, cam.limit_top, cam.limit_right - cam.limit_left, cam.limit_bottom - cam.limit_top)

func _world() -> MDSWorld:
	var w := MDSWorld.new()
	w.path = WORLD
	w.data.areas["Plains"] = {"color": "#81b853"}
	for i in 3:
		w.add_room("Room_%s" % "ABC"[i], Rect2(i * W, 0, W, 648), 0, "Plains")
	w.add_room("Room_Far", Rect2(20 * W, 0, W, 648), 0, "Plains")
	w.get_gates("Room_A")["right1"] = {"pos": [W, 560], "side": "right"}
	w.get_gates("Room_B")["left1"] = {"pos": [0, 560], "side": "left"}
	w.connect_gates("Room_A", "right1", "Room_B", "left1")
	var gem_script := GDScript.new()
	gem_script.source_code = "extends Node2D\nfunc _ready() -> void:\n\tset_meta(&\"id\", MDSWorldGame.instance.object_id(self))\n"
	gem_script.reload()
	var gem_path := DIR + "/gem.gd"
	ResourceSaver.save(gem_script, gem_path)
	for id in w.get_room_ids():
		var root := Node2D.new()
		root.name = id
		var floor_body := StaticBody2D.new()
		floor_body.name = "Floor"
		var fs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(W, 48)
		fs.shape = shape
		fs.position = Vector2(W / 2.0, 624)
		floor_body.add_child(fs)
		root.add_child(floor_body)
		for g in w.get_gates(id):
			var gate := MDSWorldSceneTools.new_gate_node(w, id, g)
			gate.position = Vector2(w.get_gate_local_pos(id, g))
			gate.collision_mask = 1
			root.add_child(gate)
		if id == "Room_B":
			var gem := Node2D.new()
			gem.name = "Gem"
			gem.set_script(load(gem_path))
			root.add_child(gem)
		var path := "%s/%s.tscn" % [DIR, id.to_lower()]
		save_scene(root, path)
		var extra := Gradient.new()
		extra.add_point(0.5, Color.RED)
		ResourceSaver.save(extra, _extra(id))
		root.free()
		w.set_room_scene(id, path)
	w.save()
	MDSWorld._cache.erase(WORLD)
	return w

func _until_loaded() -> void:
	for i in 600:
		if not game.current_room.is_empty() and not game.changing_room:
			return
		await get_tree().physics_frame

func _until_streamed() -> void:
	for i in 600:
		if game.is_stream_ready() and not game.changing_room:
			return
		await get_tree().physics_frame

## Counts what the physics server refuses while it tells who touches what.
class Refused extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if (code + rationale).contains("flushing queries"):
			count += 1
