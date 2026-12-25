extends "res://tests/test_case.gd"
## Puzzles: MDSPuzzle saves the game once it is solved and brings the player back to it with it done,
## and starts an unsolved one afresh; MDSSwitch CYCLE and `requires`; MDSRisingGround rises, lifts the
## player, waits under a ceiling and is kept in the save; MDSRewindable puts objects back.

const Fixture := preload("res://tests/game_fixture.gd")
const SAVE := "res://tests/tmp/puzzle_save.json"
const FLOOR := 576.0

var game: MDSWorldGame
var kit: MDSGameplay
var notices: PackedStringArray = []

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_static_checks()
	Fixture.build()
	_add_objects()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await _start()
	await _switches()
	await _rising_ground()
	await _rewind_placed()
	await _rewind_motion()
	await _autosave()
	await _stop()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func _static_checks() -> void:
	for q: Array in [["puzzle", MDSPuzzle], ["rising_ground", MDSRisingGround]]:
		var placed := MDSRoomObjects.gameplay_object(q[0], Vector2(300, 0), FLOOR)
		check(is_instance_of(placed, q[1]) and placed.position == Vector2(300, FLOOR), "the Room view can place a %s" % q[0])
		placed.free()
	var wheel := MDSSwitch.new()
	wheel.flag = "Water Level"
	wheel.mode = MDSSwitch.Mode.CYCLE
	check(wheel.get_meta(&"mds_grants") == PackedStringArray(["flag:water_level", "flag:water_level=0", "flag:water_level=1", "flag:water_level=2"]), "a CYCLE switch grants its flag at each value")
	wheel.free()
	var ground := MDSRisingGround.new()
	check(ground.room_check_floors().size() == 2, "the room check counts a floor at each height above 0")
	ground.free()
	check(MDSGameplaySetup.ACTIONS.has("rewind") and MDSInputBuffer.BUILT_IN.has("rewind"), "there is a rewind button")

func _node(n: String) -> Node:
	return game.room_node.get_node(n)

func _put(x: float, y := FLOOR - 31.0) -> void:
	game.player.global_position = game.room_node.global_position + Vector2(x, y)
	(game.player as MDSPlayer).velocity = Vector2.ZERO
	await physics_frames(6)

func _switches() -> void:
	var wheel := _node("Wheel") as MDSSwitch
	check(int(kit.get_flag("ground", -1)) == 0, "a CYCLE switch sets its first value")
	wheel.activate()
	check(int(kit.get_flag("ground")) == 0 and notices.has("Requires Crank"), "it does nothing without what it requires, and says so (%s)" % ", ".join(notices))
	kit.add_item("crank")
	var turned: Array = []
	wheel.turned.connect(func(v: int) -> void: turned.append(v))
	for i in 3:
		wheel.activate()
	check(turned == [1, 2, 0] and int(kit.get_flag("ground")) == 0, "with it, it counts round (%s)" % str(turned))
	kit.set_flag("n", 2)
	check(game.is_condition_met("flag:n=2") and not game.is_condition_met("flag:n=1") and game.is_condition_met("flag:n>=1") and not game.is_condition_met("flag:n>=3"), "flag:n=2 and flag:n>=2 compare a flag's value")
	check(not game.is_condition_met("flag:never=0") and game.is_condition_met("flag:n"), "a flag never set equals nothing; a plain one is as before")

func _rising_ground() -> void:
	var ground := _node("Ground") as MDSRisingGround
	var roofed := _node("Roofed") as MDSRisingGround
	var settled: Array = []
	ground.settled.connect(func(l: int) -> void: settled.append(l))
	await _put(800)
	var y := game.player.global_position.y
	kit.set_flag("ground", 2)
	var lowest := 0.0
	for i in 50:
		await physics_frames(1)
		lowest = maxf(lowest, MDSRisingGround.body_rect(game.player).end.y - (ground.global_position.y - ground.height))
	check(settled == [2] and is_equal_approx(ground.height, 160.0), "it rises to the level its flag says (%.0f)" % ground.height)
	check_near(y - game.player.global_position.y, 160.0, 2.0, "and lifts the player who stands on it (%.0f px)" % (y - game.player.global_position.y))
	check(lowest < 3.0, "never burying them on the way (%.1f px)" % lowest)
	check((game.player as MDSPlayer).is_on_floor(), "they stand on it")
	kit.set_flag("ground", 0)
	await physics_frames(60)
	check_near(game.player.global_position.y, y, 2.0, "it lets them down again")
	# A ceiling 100 px over the floor: a 60 px player has 40 px to be lifted.
	await _put(1000)
	kit.set_flag("ground", 1)
	await physics_frames(40)
	check(roofed.height > 20.0 and roofed.height < 41.0, "under a ceiling it waits rather than crush them (%.0f of 80)" % roofed.height)
	await _put(400)
	await physics_frames(30)
	check(is_equal_approx(roofed.height, 80.0), "and goes on once they leave")
	# Put inside it: onto its surface.
	kit.set_flag("ground", 2)
	await physics_frames(40)
	await _put(800)
	check_near(MDSRisingGround.body_rect(game.player).end.y, ground.global_position.y - 160.0, 2.0, "a player put inside it comes out on top")
	kit.set_flag("ground", 0)
	await physics_frames(60)

func _press_rewind() -> void:
	(game.player as MDSPlayer).buffer.press("rewind")
	await physics_frames(2)

func _rewind_placed() -> void:
	var arch := _node("Arch") as Node2D
	var back := _node("Arch/Back") as MDSRewindable
	var at := arch.position
	await _put(400)
	await _press_rewind()
	check(back.state == MDSRewindable.State.STILL, "nothing is rewound before the ability")
	(game.player as MDSPlayer).buffer.clear()
	game.grant_ability("rewind")
	await _put(1100)
	await _press_rewind()
	check(back.state == MDSRewindable.State.STILL, "nor out of reach")
	(game.player as MDSPlayer).buffer.clear()
	await _put(400)
	check(game.player.test_move(game.player.global_transform, Vector2(-160, 0)), "the fallen arch is in the way")
	await _press_rewind()
	check(back.state == MDSRewindable.State.REWINDING, "the rewind button rewinds it")
	await physics_frames(20)
	check(back.state == MDSRewindable.State.DONE and arch.position.distance_to(at + Vector2(0, -200)) < 0.5, "it goes back to where it was")
	check(MDSGameplay.truthy(kit.get_flag("arch")), "and sets its flag")
	check(not game.player.test_move(game.player.global_transform, Vector2(-160, 0)), "the way is free")
	kit.set_flag("arch", false)
	await physics_frames(2)
	check(arch.position.distance_to(at) < 0.5 and back.state == MDSRewindable.State.STILL, "its flag cleared, it lies as it was found")
	# One that holds only for a moment.
	back.hold_time = 0.2
	back.holds_when = PackedStringArray(["flag:hook"])
	back.rewind()
	await physics_frames(16)
	check(back.state == MDSRewindable.State.HOLDING and not MDSGameplay.truthy(kit.get_flag("arch")), "with a hold time it only holds")
	await _put(300)
	await physics_frames(20)
	check(back.state == MDSRewindable.State.HOLDING, "and waits while the player is under it")
	await _put(400)
	await physics_frames(25)
	check(back.state == MDSRewindable.State.STILL and arch.position.distance_to(at) < 0.5, "then it falls again")
	kit.set_flag("hook")
	back.rewind()
	await physics_frames(16)
	check(back.state == MDSRewindable.State.DONE and MDSGameplay.truthy(kit.get_flag("arch")), "caught, it stays for good")
	await _falls_behind()

## One that stands until a flag brings it down.
func _falls_behind() -> void:
	var vault := MDSPlatform.new()
	vault.one_way = false
	vault.size = Vector2(64, 200)
	vault.position = Vector2(600, FLOOR - 100)
	var r := MDSRewindable.new()
	r.flag = "vault_mended"
	r.moving_flag = "vault_rising"
	r.past_offset = Vector2(0, -20)
	r.past_solid = false
	r.falls_when = PackedStringArray(["flag:quake"])
	r.hold_time = 0.0
	r.rewind_time = 0.1
	vault.add_child(r)
	game.room_node.add_child(vault)
	var fell: Array = []
	r.fell.connect(func() -> void: fell.append(true))
	await _put(600)
	check(r.state == MDSRewindable.State.STANDING and is_equal_approx(vault.position.y, FLOOR - 120) and not vault.solid and not r.can_rewind(), "with falls_when it stands where it was, in nobody's way")
	kit.set_flag("quake")
	await physics_frames(30)
	check(r.state == MDSRewindable.State.STANDING, "it doesn't come down on the player")
	await _put(500)
	await physics_frames(30)
	check(r.state == MDSRewindable.State.STILL and fell.size() == 1 and vault.solid and is_equal_approx(vault.position.y, FLOOR - 100), "it falls once they are out from under it")
	check(game.player.test_move(game.player.global_transform, Vector2(160, 0)), "...and is in the way")
	check(not kit.get_flag("vault_rising"), "its moving_flag is clear while it lies there")
	r.rewind()
	check(kit.get_flag("vault_rising") and not kit.get_flag("vault_mended"), "moving_flag is set as soon as it goes back, flag not yet")
	await physics_frames(15)
	check(kit.get_flag("vault_rising") and kit.get_flag("vault_mended"), "...and both are once it is there")
	check(r.state == MDSRewindable.State.DONE and not game.player.test_move(game.player.global_transform, Vector2(160, 0)), "rewound, the way is free")
	kit.set_flag("vault_mended", false)
	kit.set_flag("quake", false)
	await physics_frames(3)
	check(vault.solid and not kit.get_flag("vault_rising"), "its flag cleared, it lies there again")
	r.rewind()
	vault.remove_child(r)
	r.request_ready()
	vault.position = Vector2(600, FLOOR - 100)
	vault.add_child(r)
	check(not kit.get_flag("vault_rising"), "left while it was going back, its moving_flag is cleared")
	vault.free()

func _rewind_motion() -> void:
	var crate := RigidBody2D.new()
	var cs := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(30, 30)
	cs.shape = box
	crate.add_child(cs)
	var back := MDSRewindable.new()
	back.mode = MDSRewindable.Mode.MOTION
	back.rewind_time = 0.2
	crate.add_child(back)
	crate.position = Vector2(560, 300)
	game.room_node.add_child(crate)
	var from := crate.global_position
	await physics_frames(70)
	check(crate.global_position.y > from.y + 100.0, "a crate falls (%.0f px)" % (crate.global_position.y - from.y))
	var here := crate.global_position
	check(back.rewind(), "it can be rewound")
	await physics_frames(10)
	check(crate.global_position.y < here.y - 20.0 and crate.global_position.y > from.y + 1.0, "it goes back the way it came")
	await physics_frames(5)
	check(crate.global_position.distance_to(from) < 12.0, "to where it began (%.0f px off)" % crate.global_position.distance_to(from))
	await physics_frames(40)
	check(crate.global_position.y > from.y + 50.0, "and moves by itself again")
	crate.queue_free()

func _autosave() -> void:
	var one := _node("PuzzleOne") as MDSPuzzle
	var two := _node("PuzzleTwo") as MDSPuzzle
	var solved := [0]
	one.solved.connect(func() -> void: solved[0] += 1)
	check(not one.is_solved() and not game.has_save_game(), "nothing is saved before a puzzle is solved")
	kit.set_flag("lever_a")
	await physics_frames(2)
	check(not one.is_solved(), "one of its two conditions doesn't solve it")
	kit.set_flag("ground", 1)
	await physics_frames(2)
	check(one.is_solved() and solved[0] == 1, "both do, once")
	check(game.has_save_game() and notices.has("Progress saved"), "the game saved itself, and says so")
	check(MDSGameplay.truthy(kit.get_flag("one_done")), "its own flag is set")
	# Half way into the next puzzle, which can't be finished any more, the player dies.
	kit.set_flag("lever_b")
	await _put(1050)
	(game.player as MDSPlayer).health.take_damage(999)
	await game.room_loaded
	await physics_frames(10)
	one = _node("PuzzleOne")
	two = _node("PuzzleTwo")
	check(absf(game.player.global_position.x - one.global_position.x) < 4.0, "dying brings the player back to the last puzzle solved")
	check(one.is_solved() and MDSGameplay.truthy(kit.get_flag("lever_a")) and int(kit.get_flag("ground")) == 1, "it is still solved, as it was left")
	check(not two.is_solved() and not MDSGameplay.truthy(kit.get_flag("lever_b")), "the unsolved one starts afresh")
	check((_node("Arch/Back") as MDSRewindable).state == MDSRewindable.State.DONE and (_node("Ground") as MDSRisingGround).height == 80.0, "what was rewound and the ground's level are as they were")
	# The game is closed and opened again.
	await _stop()
	await _start()
	await physics_frames(10)
	one = _node("PuzzleOne")
	check(one.is_solved() and int(kit.get_flag("ground")) == 1, "loading the save finds it solved")
	check(absf(game.player.global_position.x - one.global_position.x) < 4.0, "and the player at it")
	check((_node("Ground") as MDSRisingGround).height == 80.0 and (_node("Arch") as Node2D).position.y < 400.0, "with the room as it was")
	# One that is solved by something broken for good.
	var three := MDSPuzzle.new()
	three.solved_when = PackedStringArray(["object:Garden_01/Pot"])
	three.save_when_solved = false
	three.position = Vector2(620, FLOOR)
	var pot := MDSBreakable.new()
	pot.name = "Pot"
	pot.position = Vector2(100, FLOOR - 200)
	game.room_node.add_child(pot)
	game.room_node.add_child(three)
	await physics_frames(3)
	check(not three.is_solved(), "a puzzle waits for what is to be broken")
	pot.break_now()
	await physics_frames(3)
	check(three.is_solved(), "and is solved as it breaks")
	# Who steps on a plate while still coming in stands on it as the room is entered, and as an unsolved
	# puzzle there puts its flags off.
	var plate := MDSSwitch.new()
	plate.flag = "lever_c"
	plate.trigger = MDSSwitch.Trigger.STEP
	plate.size = Vector2(120, 80)
	plate.position = Vector2(860, FLOOR - 40)
	var flip := plate.duplicate() as MDSSwitch
	flip.flag = "flips"
	flip.mode = MDSSwitch.Mode.TOGGLE
	game.room_node.add_child(plate)
	game.room_node.add_child(flip)
	await _put(860)
	await physics_frames(5)
	check(MDSGameplay.truthy(kit.get_flag("lever_c")) and MDSGameplay.truthy(kit.get_flag("flips")), "stepped on")
	var saw := [false]
	var watch := func(f: String, v: Variant) -> void: saw[0] = saw[0] or f == "lever_c" and not MDSGameplay.truthy(v)
	kit.flag_changed.connect(watch)
	game.room_loaded.emit(game.current_room)
	await physics_frames(3)
	kit.flag_changed.disconnect(watch)
	check(saw[0] and MDSGameplay.truthy(kit.get_flag("lever_c")) and plate.is_on, "it is put off as the room is entered, and on again by who stands on it")
	check(MDSGameplay.truthy(kit.get_flag("flips")), "one that turns on and off doesn't turn twice")
	check(game.has_ability("rewind") and game.is_condition_met("flag:ground=1"), "abilities and the level's condition too")

func _start() -> void:
	game = Fixture.make_game("", SAVE)
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	kit.death_delay = 0.05
	game.add_child(kit)
	kit.notice.connect(func(t: String) -> void: notices.append(t))
	game.remove_child(game.player)
	game.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	game.add_child(pl)
	game.player = pl
	add_child(game)
	await game.room_loaded
	await physics_frames(3)

func _stop() -> void:
	game.queue_free()
	await get_tree().process_frame

func _add_objects() -> void:
	var path := Fixture.DIR + "/garden_01.tscn"
	var root: Node = (load(path) as PackedScene).instantiate()
	root.get_node("Guard").free()
	var wheel := MDSSwitch.new()
	wheel.name = "Wheel"
	wheel.flag = "ground"
	wheel.mode = MDSSwitch.Mode.CYCLE
	wheel.trigger = MDSSwitch.Trigger.INTERACT
	wheel.requires = PackedStringArray(["item:crank"])
	wheel.position = Vector2(100, FLOOR - 24)
	root.add_child(wheel)
	for q: Array in [["Ground", 800.0, 160.0], ["Roofed", 1000.0, 100.0]]:
		var ground := MDSRisingGround.new()
		ground.name = q[0]
		ground.flag = "ground"
		ground.heights = PackedFloat32Array([0, 80, 160])
		ground.width = q[2]
		ground.speed = 300.0
		ground.position = Vector2(q[1], FLOOR)
		root.add_child(ground)
	var roof := StaticBody2D.new()
	roof.name = "Roof"
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(110, 20)
	cs.shape = r
	roof.position = Vector2(1000, FLOOR - 110)
	roof.add_child(cs)
	root.add_child(roof)
	var arch := MDSPlatform.new()
	arch.name = "Arch"
	arch.one_way = false
	arch.size = Vector2(60, 120)
	arch.position = Vector2(300, FLOOR - 60)
	root.add_child(arch)
	var back := MDSRewindable.new()
	back.name = "Back"
	back.flag = "arch"
	back.past_offset = Vector2(0, -200)
	back.rewind_time = 0.2
	arch.add_child(back)
	var one := MDSPuzzle.new()
	one.name = "PuzzleOne"
	one.solved_when = PackedStringArray(["flag:lever_a", "flag:ground=1"])
	one.flag = "one_done"
	one.position = Vector2(620, FLOOR)
	root.add_child(one)
	var two := MDSPuzzle.new()
	two.name = "PuzzleTwo"
	two.solved_when = PackedStringArray(["flag:lever_b", "flag:lever_c"])
	two.reset_flags = PackedStringArray(["lever_b", "lever_c"])
	two.position = Vector2(1100, FLOOR)
	root.add_child(two)
	check(save_scene(root, path) == OK, "Garden_01 saved with its puzzles")
	root.free()
	load_fresh(path)
