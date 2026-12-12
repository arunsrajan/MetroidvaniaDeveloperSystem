extends "res://tests/test_case.gd"
## MDSShortcutDoor: a barrier with a switch on one side, in one node. It blocks the way, opens only
## from its switch's side, stays open after leaving the room and after a save and load, names its
## own flag and writes the metadata the analysis reads.

const Fixture := preload("res://tests/game_fixture.gd")

var game: MDSWorldGame
var kit: MDSGameplay
var opened := [0]

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	check(MDSShortcutDoor.flag_for("garden_01_Shortcut Door") == "shortcut_garden_01_shortcut_door", "flag_for names a flag from the scene and node")
	var placed := MDSRoomObjects.gameplay_object("shortcut_door", Vector2(300, 0), 576)
	check(placed is MDSShortcutDoor and placed.position == Vector2(300, 576), "the Room view can place one, standing on the floor")
	placed.free()
	Fixture.build()
	_add_door()
	game = _game()
	add_child(game)
	await game.room_loaded
	await physics_frames(5)
	var door := game.room_node.get_node_or_null("Shortcut") as MDSShortcutDoor
	check(door != null, "the room has the door")
	if not door:
		return
	door.opened.connect(func() -> void: opened[0] += 1)
	check(door.flag.begins_with("shortcut_"), "with no flag set, it names one (%s)" % door.flag)
	var f := PackedStringArray(["flag:test_shortcut"])
	var saved: Node = (load(Fixture.DIR + "/garden_01.tscn") as PackedScene).instantiate()
	var named := saved.get_node("Named") as MDSShortcutDoor
	check(named.get_meta(&"mds_grants") == f and named.get_meta(&"mds_requires") == f, "it carries mds_grants and mds_requires for its flag")
	saved.free()
	check(door.barrier is MDSGateBarrier and door.switch is MDSSwitch, "it makes a barrier and a switch")
	check(door.switch.global_position.x < door.global_position.x, "the switch stands on its side (left)")
	var p := game.player
	# From the far side: the barrier is in the way and the switch out of reach.
	p.global_position = door.global_position + Vector2(60, -40)
	p.velocity = Vector2.ZERO
	await physics_frames(4)
	check(p.test_move(p.global_transform, Vector2(-120, 0)), "from the far side, the barrier blocks the way")
	await _interact()
	check(not door.is_open() and not MDSGameplay.truthy(kit.get_flag(door.flag)), "interact from the far side does nothing")
	# From the switch's side.
	p.global_position = door.switch.global_position + Vector2(0, -8)
	await physics_frames(4)
	await _interact()
	await physics_frames(3)
	check(MDSGameplay.truthy(kit.get_flag(door.flag)) and door.is_open(), "interact at the switch sets its flag and opens it")
	check(opened[0] == 1, "opened is emitted once")
	p.global_position = door.global_position + Vector2(60, -40)
	await physics_frames(3)
	check(not p.test_move(p.global_transform, Vector2(-120, 0)), "the way through is clear both ways")
	# Out of the room and back.
	game.load_room("Garden_02", "left1")
	await game.room_loaded
	game.load_room("Garden_01", "right1")
	await game.room_loaded
	await physics_frames(3)
	_check_open("after leaving the room and coming back")
	var save := game.get_save_data()
	game.queue_free()
	await get_tree().process_frame
	game = _game()
	add_child(game)
	await game.room_loaded
	game.set_save_data(save)
	await game.room_loaded
	await physics_frames(3)
	_check_open("after a save and a load")
	game.queue_free()
	await get_tree().process_frame

func _check_open(when: String) -> void:
	var door := game.room_node.get_node_or_null("Shortcut") as MDSShortcutDoor
	check(door != null and door.is_open(), "it stays open %s" % when)
	check(door != null and door.switch.is_on, "its switch stays on %s" % when)

func _interact() -> void:
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = &"interact"
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame

func _game() -> MDSWorldGame:
	var g := Fixture.make_game()
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	g.add_child(kit)
	g.remove_child(g.player)
	g.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	g.add_child(pl)
	g.player = pl
	return g

## Garden_01 gets a door with no flag (switch on the left) and one with a flag.
func _add_door() -> void:
	var path := Fixture.DIR + "/garden_01.tscn"
	var root: Node = (load(path) as PackedScene).instantiate()
	var door := MDSShortcutDoor.new()
	door.name = "Shortcut"
	door.open_time = 0.01
	door.position = Vector2(700, 576)
	root.add_child(door)
	var named := MDSShortcutDoor.new()
	named.name = "Named"
	named.flag = "test_shortcut"
	named.position = Vector2(1000, 576)
	named.switch_side = MDSShortcutDoor.SwitchSide.RIGHT
	root.add_child(named)
	check(save_scene(root, path) == OK, "Garden_01 saved with its doors")
	root.free()
	load_fresh(path)
