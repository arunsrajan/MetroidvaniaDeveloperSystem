extends "res://tests/test_case.gd"
## MDSCurrent carries the player up, holds them at its top, lets them sink and stops with its
## conditions; MDSPlane and the layer_shift ability: two planes in one room; MDSPour measures;
## MDSRisingGround as a raft that counts conditions; an MDSBoss with a guard something else opens.

const Fixture := preload("res://tests/game_fixture.gd")
const SAVE := "res://tests/tmp/planes_save.json"
const FLOOR := 576.0

var game: MDSWorldGame
var kit: MDSGameplay
var p: MDSPlayer

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_static_checks()
	Fixture.build()
	_add_objects()
	await _start()
	await _current()
	await _planes()
	await _pour()
	await _raft()
	await _boss()
	await _follow()
	await _choir()
	await _stop()

func _static_checks() -> void:
	var shift := load("res://addons/MetroidvaniaDeveloperSystem/gameplay/data/layer_shift.tres") as MDSAbilityData
	check(shift and shift.id == "layer_shift" and shift.input_action == &"shift", "the kit has the layer_shift ability, on the shift button")
	for q: Array in [["current", MDSCurrent], ["pour", MDSPour], ["plane", MDSPlane]]:
		var placed := MDSRoomObjects.gameplay_object(q[0], Vector2(300, 0), FLOOR)
		check(is_instance_of(placed, q[1]), "the Room view can place a %s" % q[0])
		placed.free()
	check(MDSGameplaySetup.ACTIONS.has("shift") and MDSInputBuffer.BUILT_IN.has("shift"), "there is a shift button")
	var jar := MDSPour.new()
	jar.flag = "Jar"
	jar.capacity = 3
	check(jar.get_meta(&"mds_grants") == PackedStringArray(["flag:jar", "flag:jar=0", "flag:jar=1", "flag:jar=2", "flag:jar=3"]), "a vessel grants its flag at each amount (%s)" % jar.get_meta(&"mds_grants"))
	jar.free()
	# In 2.5D: running water from where it comes in, along its flow; a raft is a slab that moves.
	var c := MDSCurrent.new()
	c.size = Vector2(128, 640)
	check(MDS25DObject.kind_of(c) == "current", "MDS 2.5D knows a current")
	var shape := MDS25DObject.make_shape("current", c, 64.0)
	var run := shape.get_node("Moving") as Node3D
	check(run.position.is_equal_approx(Vector3(0, -5, 0)) and is_zero_approx(run.rotation.z), "one that runs up starts at its foot (%s, %.2f)" % [run.position, run.rotation.z])
	var box := (run.get_child(0).get_node("Front") as MeshInstance3D).mesh.get_aabb()
	check(absf(box.size.y - 10.0) < 0.01 and box.size.x >= 2.0 and box.size.x < 2.4, "and is as long and as wide as it is (%s)" % box.size)
	shape.free()
	c.flow = Vector2(300, 0)
	shape = MDS25DObject.make_shape("current", c, 64.0)
	run = shape.get_node("Moving") as Node3D
	check(run.position.is_equal_approx(Vector3(-1, 0, 0)) and is_equal_approx(run.rotation.z, -PI * 0.5), "one to the right starts on its left (%s)" % run.position)
	shape.free()
	c.free()
	var raft := MDSRisingGround.new()
	raft.thickness = 32
	shape = MDS25DObject.make_shape("rising_ground", raft, 64.0)
	check(absf((shape.get_node("Moving").get_child(0) as MeshInstance3D).get_aabb().size.y - 0.5) < 0.01, "a raft is as thick as it says")
	shape.free()
	raft.free()

func _place(root: Node, parent: Node, n: Node, n_name: String) -> Node:
	n.name = n_name
	parent.add_child(n)
	n.owner = root
	return n

func _wall(root: Node, parent: Node, n_name: String, at: Vector2, size: Vector2) -> void:
	var b := MDSPlatform.new()
	b.size = size
	b.one_way = false
	b.position = at
	_place(root, parent, b, n_name)

func _add_objects() -> void:
	var path := Fixture.DIR + "/garden_01.tscn"
	var root := (load(path) as PackedScene).instantiate() as Node2D
	root.get_node("Guard").free()
	var c := MDSCurrent.new()
	c.size = Vector2(96, 300)
	c.position = Vector2(200, FLOOR - 150)
	c.runs_when = PackedStringArray(["flag:valve"])
	_place(root, root, c, "Fall")
	var front := MDSPlane.new()
	front.plane = 0
	_place(root, root, front, "Front")
	var back := MDSPlane.new()
	back.plane = 1
	back.depth = -2.5
	_place(root, root, back, "Back")
	_wall(root, front, "WallFront", Vector2(520, FLOOR - 80), Vector2(64, 160))
	_wall(root, back, "WallBack", Vector2(680, FLOOR - 80), Vector2(64, 160))
	var lever := MDSSwitch.new()
	lever.flag = "behind"
	lever.trigger = MDSSwitch.Trigger.STEP
	lever.position = Vector2(600, FLOOR - 24)
	_place(root, back, lever, "Lever")
	for q: Array in [["Fill5", "", "five", 5], ["FiveToThree", "five", "three", 3], ["EmptyThree", "three", "", 3]]:
		var j := MDSPour.new()
		j.source = q[1]
		j.flag = q[2]
		j.capacity = q[3]
		j.position = Vector2(60, FLOOR - 24)
		_place(root, root, j, q[0])
	var raft := MDSRisingGround.new()
	raft.heights = PackedFloat32Array([24, 80, 140])
	raft.counts = PackedStringArray(["flag:hole_a", "flag:hole_b"])
	raft.width = 120
	raft.thickness = 16
	raft.speed = 240
	raft.position = Vector2(360, FLOOR)
	_place(root, root, raft, "Raft")
	var weir := MDSSwitch.new()
	weir.flag = "weir"
	weir.mode = MDSSwitch.Mode.SET
	weir.value = 0
	weir.at_start = true
	weir.position = Vector2(60, FLOOR - 300)
	_place(root, root, weir, "Weir")
	var choir := MDSSequence.new()
	choir.order = PackedInt32Array([1, 3, 2])
	choir.flag = "choir"
	_place(root, root, choir, "Choir")
	for q: Array in [["Near", 0, 2], ["Far", 1, 1]]:
		var side := MDSPlane.new()
		side.plane = q[1]
		_place(root, choir, side, q[0])
		for i in int(q[2]):
			var bowl := MDSSwitch.new()
			bowl.mode = MDSSwitch.Mode.TIMED
			bowl.time = 0.2
			bowl.position = Vector2(760 + 40 * i, FLOOR - 300)
			_place(root, side, bowl, "Bowl%d" % i)
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, path)
	root.free()

func _start() -> void:
	game = Fixture.make_game("", SAVE)
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	game.remove_child(game.player)
	game.player.free()
	p = load(MDSPlayer.SCENE).instantiate()
	game.add_child(p)
	game.player = p
	add_child(game)
	await game.room_loaded
	await physics_frames(3)

func _stop() -> void:
	game.queue_free()
	await get_tree().process_frame

func _node(n: String) -> Node:
	return game.room_node.get_node(n)

func _put(x: float, y := FLOOR - 31.0) -> void:
	p.global_position = game.room_node.global_position + Vector2(x, y)
	p.velocity = Vector2.ZERO
	await physics_frames(6)

## Room x and height of the feet above the floor.
func _height() -> float:
	return game.room_node.global_position.y + FLOOR - (p.global_position.y + p.body_size.y * 0.5)

func _press(action: String, seconds := 0.05) -> void:
	Input.action_press(action)
	await physics_frames(maxi(2, int(seconds * 60)))
	Input.action_release(action)
	await physics_frames(2)

func _current() -> void:
	var c := _node("Fall") as MDSCurrent
	var told: Array = []
	c.entered.connect(func(_b: Node2D) -> void: told.append("in"))
	c.started.connect(func() -> void: told.append("on"))
	c.stopped.connect(func() -> void: told.append("off"))
	await _put(200)
	check(not c.running and _height() < 4.0 and told == ["in"], "a current whose condition isn't met does nothing (%s)" % [told])
	kit.set_flag("valve", true)
	await physics_frames(20)
	check(c.running and _height() > 60.0, "running, it lifts the player off the ground (%.0f px)" % _height())
	await physics_frames(70)
	var high := _height()
	await physics_frames(20)
	check(absf(high - 300.0) < 40.0 and absf(_height() - high) < 24.0, "and holds them at its top (%.0f, %.0f px of 300)" % [high, _height()])
	Input.action_press("move_down")
	await physics_frames(40)
	check(_height() < high - 60.0 and _height() > 20.0, "holding down sinks through it slowly (%.0f px)" % _height())
	Input.action_release("move_down")
	await physics_frames(40)
	Input.action_press("move_right")
	await physics_frames(24)
	Input.action_release("move_right")
	check(p.global_position.x - game.room_node.global_position.x > 250.0, "the player steers out of it")
	await _put(200)
	kit.set_flag("valve", false)
	await physics_frames(60)
	check(not c.running and _height() < 4.0 and told.slice(1, 2) == ["on"] and told.has("off"), "its condition gone, it lets the player down (%s)" % [told])

func _planes() -> void:
	var powers := p.powers as MDSPlayerPowers
	var seen: Array = []
	powers.shifted.connect(func(i: int) -> void: seen.append(i))
	powers.shift_refused.connect(func() -> void: seen.append("no"))
	check(MDSPlane.planes_of(game.room_node) == PackedInt32Array([0, 1]) and powers.get_plane() == 0, "the room has two planes, and the player is in the front one")
	await _put(600)
	check(not kit.get_flag("behind", false), "what is one plane back isn't there")
	check(p.test_move(p.global_transform, Vector2(-80, 0)) and not p.test_move(p.global_transform, Vector2(80, 0)), "the front wall is solid, the back one isn't")
	await _press("shift")
	check(powers.get_plane() == 0 and seen.is_empty(), "nobody steps between planes without the ability")
	game.grant_ability("layer_shift")
	await _press("shift")
	check(powers.get_plane() == 1 and seen == [1] and kit.are_met(PackedStringArray(["flag:plane=1"])), "the shift button steps into the back plane")
	await physics_frames(4)
	check(kit.get_flag("behind") == true, "and what stands there works")
	check(not p.test_move(p.global_transform, Vector2(-80, 0)) and p.test_move(p.global_transform, Vector2(80, 0)), "now the back wall is solid, and the front one isn't")
	check(MDSPlane.depth_of(game.room_node, 1) == -2.5 and MDSPlane.depth_of(game.room_node, 0) == 0.0, "each plane has its depth")
	await _put(520)
	await _press("shift", 0.3)
	check(powers.get_plane() == 1 and seen == [1, "no"], "she can't step back into a wall (%s)" % [seen])
	await _put(560)
	await physics_frames(16)
	await _press("shift")
	var x := p.global_position.x - game.room_node.global_position.x
	check(powers.get_plane() == 0 and x > 560.0 and x < 576.0, "beside it, she is moved just enough to fit (%.0f)" % x)
	await physics_frames(16)
	await _press("shift")
	await go_to("Garden_02", "left1")
	await physics_frames(3)
	check(powers.get_plane() == 0, "in a room with one plane she is in the front one")
	await go_to("Garden_01", "right1")
	await physics_frames(3)

func go_to(room: String, gate: String) -> void:
	await game.load_room(room, gate)
	await physics_frames(3)

func _pour() -> void:
	var fill := _node("Fill5") as MDSPour
	var over := _node("FiveToThree") as MDSPour
	var drain := _node("EmptyThree") as MDSPour
	var told: Array = []
	over.poured.connect(func(n: int) -> void: told.append(n))
	over.refused.connect(func() -> void: told.append("no"))
	over.activate()
	check(told == ["no"], "nothing pours from an empty jar")
	for j: MDSPour in [fill, over, drain, over, fill, over]:
		j.activate()
	check(told == ["no", 3, 2, 1] and kit.get_flag("five") == 4 and kit.get_flag("three") == 3, "a jar of five and one of three measure four (%s, %s and %s)" % [told, kit.get_flag("five"), kit.get_flag("three")])
	check(kit.are_met(PackedStringArray(["flag:five=4"])), "which a requirement can ask for")

func _raft() -> void:
	var raft := _node("Raft") as MDSRisingGround
	await _put(360, FLOOR - 24 - 31)
	check(is_equal_approx(raft.height, 24.0) and absf(_height() - 24.0) < 3.0, "the raft lies low, the player on it (%.0f)" % _height())
	kit.set_flag("hole_b", true)
	await physics_frames(30)
	check(raft.get_level() == 1 and absf(_height() - 80.0) < 3.0, "one leak stopped, in any order, lifts it a level, and the player with it (%.0f)" % _height())
	await _put(360, FLOOR - 31)
	check(_height() < 4.0, "there is room under a raft (%.0f)" % _height())
	kit.set_flag("hole_a", true)
	await physics_frames(30)
	check(absf(raft.height - 140.0) < 1.0 and _height() < 4.0, "and it leaves who is under it behind")
	kit.set_flag("hole_a", false)
	kit.set_flag("hole_b", false)
	await physics_frames(50)
	check(is_equal_approx(raft.height, 24.0) and not raft.is_moving(), "it sinks again when they leak")

## A sequence whose switches stand in two planes, and a switch whose flag stands from the start.
func _choir() -> void:
	check(kit.are_met(PackedStringArray(["flag:weir=0"])) and not kit.are_met(PackedStringArray(["flag:weir=1"])), "a switch set at the start has its flag before anyone touches it")
	var choir := _node("Choir") as MDSSequence
	check(choir.get_switches().size() == 3, "a sequence counts the switches in the planes under it")
	for at: String in ["Near/Bowl0", "Far/Bowl0", "Near/Bowl1"]:
		(choir.get_node(at) as MDSSwitch).activate()
		await physics_frames(2)
	await physics_frames(5)
	check(bool(kit.get_flag("choir")), "solved across the planes")

func _boss() -> void:
	var b := MDSBoss.new()
	b.boss_name = "Sleeper"
	b.open_when = PackedStringArray(["flag:struck"])
	b.phase_flag = "sleeper_phase"
	b.phase_clears = PackedStringArray(["struck", "never_set"])
	b.phase_pause = 0.2
	b.position = Vector2(700, FLOOR - 40)
	game.room_node.add_child(b)
	await physics_frames(3)
	var told: Array = []
	b.opened.connect(func() -> void: told.append("open"))
	b.closed.connect(func() -> void: told.append("shut"))
	b.start_fight()
	await physics_frames(3)
	var full := b.health.current
	b.health.apply_damage(MDSDamageInfo.make(3))
	check(b.health.current == full and not b.is_open, "with its guard shut it can't be hurt")
	kit.set_flag("struck", true)
	await physics_frames(3)
	check(b.is_open and b.machine.is_in(&"Stagger"), "what opens its guard makes it reel")
	b.health.apply_damage(MDSDamageInfo.make(3))
	check(b.health.current < full, "and it can be hurt")
	await physics_frames(80)
	check(b.machine.is_in(&"Stagger"), "for as long as it is open")
	b.health.apply_damage(MDSDamageInfo.make(ceili(full * 0.5)))
	check(int(kit.get_flag("sleeper_phase")) == 1, "its phase is a flag others can ask for")
	check(not b.is_open and not bool(kit.get_flag("struck")) and not kit.flags.has("never_set"), "and what opened its guard went off with the phase")
	await physics_frames(30)
	check(not b.is_open and not b.machine.is_in(&"Stagger") and told == ["open", "shut"], "then its guard shuts and it goes on (%s)" % [told])
	b.queue_free()

func _follow() -> void:
	await _put(300)
	var foe := MDSWalker.new()
	foe.name = "Hunter"
	foe.follows_planes = 0.5
	foe.position = Vector2(440, FLOOR - 40)
	_node("Front").add_child(foe)
	var stays := MDSWalker.new()
	stays.position = Vector2(120, FLOOR - 40)
	_node("Front").add_child(stays)
	var seals: Array[MDSSwitch] = []
	for i in 2:
		var s := MDSSwitch.new()
		s.mode = MDSSwitch.Mode.TIMED
		s.flag = "guard_down"
		s.time = 0.6 + 0.5 * i
		s.position = Vector2(800 + 60 * i, FLOOR - 24)
		_node("Back").add_child(s)
		seals.append(s)
	await physics_frames(3)
	var told: Array = []
	foe.went_to_plane.connect(func(i: int) -> void: told.append(i))
	kit.set_flag(MDSPlane.FLAG, 1)
	await physics_frames(15)
	check(MDSPlane.of(foe) == _node("Front") and not foe.can_process(), "an enemy waits in its plane when the player leaves it")
	await physics_frames(35)
	check(MDSPlane.of(foe) == _node("Back") and foe.can_process() and told == [1], "one that follows comes after them, a moment later")
	check(MDSPlane.of(stays) == _node("Front") and not stays.can_process(), "another doesn't")
	seals[0].activate()
	seals[1].activate()
	kit.set_flag(MDSPlane.FLAG, 0)
	await physics_frames(3)
	check(not seals[0].can_process() and bool(kit.get_flag("guard_down")), "a timed switch is on, and its plane is out of the world")
	await physics_frames(42)
	check(not seals[0].is_on and seals[1].is_on and bool(kit.get_flag("guard_down")), "its time runs on there; another on the same flag holds it still")
	await physics_frames(30)
	check(not seals[1].is_on and not bool(kit.get_flag("guard_down")), "until that one's time is up too")
	seals[1].activate()
	kit.set_flag("guard_down", false)
	seals[1].activate()
	check(bool(kit.get_flag("guard_down")), "put off by something else, it can be set again at once")
	for n: Node in [foe, stays, seals[0], seals[1]]:
		n.queue_free()
	# One under no plane has its own, and never stops.
	var free_foe := MDSWalker.new()
	free_foe.follows_planes = 0.5
	free_foe.position = Vector2(330, FLOOR - 40)
	game.room_node.add_child(free_foe)
	await physics_frames(3)
	check(free_foe.own_plane == 0 and not MDSPlane.apart(free_foe, p), "under no plane, it is in the player's when it starts")
	var box := MDSHitbox.make(MDSHitbox.Team.ENEMY, Vector2(400, 200), MDSAttackData.make("test", 1, []))
	box.source = free_foe
	kit.set_flag(MDSPlane.FLAG, 1)
	var hb := p.find_children("*", "MDSHurtbox", true, false)[0] as MDSHurtbox
	check(free_foe.can_process() and MDSPlane.apart(free_foe, p) and box.try_hit(hb) == 0, "it goes on while the player is one plane back, and can't touch them")
	await physics_frames(50)
	check(free_foe.own_plane == 1 and not MDSPlane.apart(free_foe, p), "until it comes too")
	kit.set_flag(MDSPlane.FLAG, 0)
	box.free()
	free_foe.queue_free()
