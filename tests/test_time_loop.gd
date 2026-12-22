extends "res://tests/test_case.gd"
## MDSTimeLoop: its moment, its flags, its stages with and without hits, starting afresh and being kept;
## MDSPlatform.solid_when.

const Fixture := preload("res://tests/game_fixture.gd")
const FLOOR := 576.0

var game: MDSWorldGame
var kit: MDSGameplay

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	var placed := MDSRoomObjects.gameplay_object("time_loop", Vector2(300, 0), FLOOR)
	check(placed is MDSTimeLoop, "the Room view can place a time_loop")
	placed.free()
	Fixture.build()
	await _start()
	await _person()
	await _boss()
	await _platform()
	game.queue_free()
	await get_tree().process_frame

func _start() -> void:
	game = Fixture.make_game()
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	game.remove_child(game.player)
	game.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	game.add_child(pl)
	game.player = pl
	add_child(game)
	await game.room_loaded
	await physics_frames(3)

func _put(x: float) -> void:
	game.player.global_position = game.room_node.global_position + Vector2(x, FLOOR - 31.0)
	(game.player as MDSPlayer).velocity = Vector2.ZERO
	await physics_frames(3)

func _person() -> void:
	var l := MDSTimeLoop.new()
	l.loop_times = PackedFloat32Array([0.6])
	l.window = 0.25
	l.flag = "miller"
	l.moment_flag = "key_falls"
	l.end_flag = "key_lost"
	l.end_time = 0.1
	l.position = Vector2(500, FLOOR - 40)
	game.room_node.add_child(l)
	await _put(500)
	check(not l.can_rewind() and MDSRewindable.nearest(get_tree(), game.player.global_position) != l and not l.rewind(), "outside its moment it can't be rewound")
	await _until(func() -> bool: return l.is_in_window(), 60)
	await physics_frames(1)
	check(kit.get_flag("key_falls") == true and l.can_rewind() and MDSRewindable.nearest(get_tree(), game.player.global_position) == l, "in its moment it can, and its moment_flag is set")
	await _until(func() -> bool: return MDSGameplay.truthy(kit.get_flag("key_lost")), 60)
	check(not kit.get_flag("key_falls") and l.clock < 0.1, "left alone it starts again, its end_flag set for a moment")
	await physics_frames(12)
	check(not kit.get_flag("key_lost"), "...and cleared")
	await _until(func() -> bool: return l.can_rewind(), 60)
	check(l.rewind() and kit.get_flag("miller") == true and not kit.get_flag("key_falls"), "rewound in time it is free, and its flag set")
	await physics_frames(60)
	check(not kit.get_flag("key_falls") and not l.can_rewind(), "it doesn't loop any more")
	game.room_node.remove_child(l)
	l.request_ready()
	game.room_node.add_child(l)
	check(l.state == MDSRewindable.State.DONE, "it is free when its room loads again")
	kit.set_flag("miller", false)
	check(l.state == MDSRewindable.State.STILL, "its flag cleared, it is stuck again")
	l.free()

func _boss() -> void:
	var l := MDSTimeLoop.new()
	l.loop_times = PackedFloat32Array([0.3, 0.5])
	l.window = 0.15
	l.hits = 2
	l.open_time = 0.3
	l.flag = "golem"
	l.caught_flag = "golem_open"
	l.stage_flag = "golem_stage"
	l.position = Vector2(500, FLOOR - 40)
	game.room_node.add_child(l)
	var info := MDSDamageInfo.new()
	check(l.mds_take_hit(info) == 0, "hits do nothing while it loops")
	await _until(func() -> bool: return l.can_rewind(), 60)
	check(l.rewind() and kit.get_flag("golem_open") == true and not kit.get_flag("golem"), "rewound, it hangs open")
	check(l.mds_take_hit(info) == 1, "now a hit counts")
	await physics_frames(24)
	check(not l.is_caught() and not kit.get_flag("golem_open") and l.stage == 0, "not hit often enough, it starts again")
	for i in 2:
		await _until(func() -> bool: return l.can_rewind(), 90)
		l.rewind()
		l.mds_take_hit(info)
		l.mds_take_hit(info)
		check(l.stage == i + 1 and int(kit.get_flag("golem_stage")) == i + 1, "hit often enough, stage %d ends" % (i + 1))
	check(kit.get_flag("golem") == true and not kit.get_flag("golem_open") and l.state == MDSRewindable.State.DONE, "after the last it is free")
	l.free()

func _platform() -> void:
	var s := MDSPlatform.new()
	s.size = Vector2(96, 16)
	s.solid_when = PackedStringArray(["flag:hands", "flag:tide>=2"])
	s.position = Vector2(500, FLOOR - 40)
	game.room_node.add_child(s)
	check(not s.solid, "a platform with solid_when isn't there before")
	kit.set_flag("hands")
	check(not s.solid, "...nor with only one of its conditions")
	await _put(500)
	kit.set_flag("tide", 2)
	await physics_frames(5)
	check(not s.solid, "it waits while the player is in its way")
	await _put(800)
	await physics_frames(20)
	check(s.solid, "then it is there")
	kit.set_flag("tide", 1)
	check(not s.solid, "and goes with its condition")
	s.free()

func _until(done: Callable, most: int) -> void:
	for i in most:
		if done.call():
			return
		await physics_frames(1)
