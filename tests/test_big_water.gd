extends "res://tests/test_case.gd"
## Big things that water moves: [MDSWheel] carries who stands on its buckets up and over; an
## [MDSTippingBasin] tips when it is full or struck, and its [MDSWave] knocks enemies over and carries the
## player; a float ([MDSRisingGround] that drops) falls on who is under it; an [MDSSwingGate] is struck from
## one plane of the room into the other; an [MDSPendulum] carries the player between two planes.

const Fixture := preload("res://tests/game_fixture.gd")
const FLOOR := 576.0

var game: MDSWorldGame
var kit: MDSGameplay
var p: MDSPlayer
var room: Node2D

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_static_checks()
	Fixture.build()
	var path := Fixture.DIR + "/garden_01.tscn"
	var root := (load(path) as PackedScene).instantiate() as Node2D
	root.get_node("Guard").free()
	save_scene(root, path)
	root.free()
	load_fresh(path)
	game = Fixture.make_game()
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
	room = game.room_node
	await _wheel()
	await _basin()
	await _float()
	await _gate()
	await _carried_over()
	game.queue_free()
	await get_tree().process_frame

func _static_checks() -> void:
	for q: Array in [["wheel", MDSWheel], ["tipping_basin", MDSTippingBasin], ["wave", MDSWave], ["swing_gate", MDSSwingGate], ["float", MDSRisingGround]]:
		var n := MDSRoomObjects.gameplay_object(q[0], Vector2(200, 300), FLOOR)
		check(n != null and is_instance_of(n, q[1]), "the Room view places a %s" % q[0])
		if n:
			n.free()
	for e: StringName in [&"wheel", &"basin_tips", &"wave", &"gate_swings", &"gate_shuts"]:
		check(MDSSoundBank.DEFAULT_EVENTS.has(e), "there is a sound event %s" % e)

func _put(x: float, y := FLOOR - 31.0) -> void:
	p.global_position = Vector2(x, y)
	p.velocity = Vector2.ZERO
	await physics_frames(3)

func _blow(at: Vector2) -> MDSDamageInfo:
	var info := MDSDamageInfo.make(1, "physical", p)
	info.origin = at
	return info

func _foe(x: float, under: Node = null) -> MDSWalker:
	var foe := MDSWalker.new()
	foe.patrol_speed = 0.0
	foe.position = Vector2(x, FLOOR - 30.0)
	(under if under else room).add_child(foe)
	foe.health.current = 40
	return foe

func _gone(n: Node) -> void:
	n.queue_free()
	await physics_frames(3)

func _wheel() -> void:
	var w := MDSWheel.new()
	w.turn_time = 4.0
	w.run_up = 0.2
	w.turns_when = PackedStringArray(["flag:stream"])
	w.position = Vector2(360, FLOOR - 150.0)
	var rim := Node2D.new()
	w.add_child(rim)
	var b := MDSPlatform.new()
	b.size = Vector2(80, 14)
	b.position = Vector2(-100, 0)
	w.add_child(b)
	room.add_child(w)
	var said := [0, 0, 0]
	w.started.connect(func() -> void: said[0] += 1)
	w.stopped.connect(func() -> void: said[1] += 1)
	w.stepped.connect(func() -> void: said[2] += 1)
	await _put(260, FLOOR - 150.0 - 7.0 - 31.0)
	await physics_frames(20)
	check(not w.is_turning() and b.position.is_equal_approx(Vector2(-100, 0)) and p.is_on_floor(), "a wheel stands still until its stream runs, and is a step")
	kit.set_flag("stream", true)
	await physics_frames(60)
	check(said[0] == 1 and rim.rotation > 1.0 and is_zero_approx(b.rotation), "then it turns, and its buckets stay level")
	check(p.global_position.y < FLOOR - 220.0 and p.is_on_floor() and absf(p.global_position.x - b.global_position.x) < 24.0, "a bucket carries the player up")
	await physics_frames(60)
	check(p.global_position.x > 360.0, "and over to the other side")
	check(said[2] >= 3, "it says when it has turned by a bucket")
	kit.set_flag("stream", false)
	await physics_frames(20)
	var at := b.position
	await physics_frames(20)
	check(not w.is_turning() and said[1] == 1 and b.position == at, "without its stream it comes to rest")
	await _gone(w)

func _basin() -> void:
	var b := MDSTippingBasin.new()
	b.fill_time = 0.5
	b.starts_at = 0.0
	b.full_time = 0.1
	b.tip_time = 0.1
	b.pour_time = 0.2
	b.position = Vector2(300, FLOOR - 184.0)
	var w := MDSWave.new()
	w.run = 300.0
	b.add_child(w)
	var water := Node2D.new()
	water.name = "Water"
	b.add_child(water)
	b.water = NodePath("Water")
	room.add_child(b)
	var hb := b.get_node("Struck") as MDSHurtbox
	var said: Array = [[], 0]
	b.tipped.connect(func(s: int) -> void: said[0].append(s))
	b.righted.connect(func() -> void: said[1] += 1)
	await _put(300, FLOOR - 184.0 - 8.0 - 31.0)
	check(p.is_on_floor() and hb.receive(_blow(Vector2(200, 400))) == 0, "a basin's rim is a step, and a blow doesn't tip it empty")
	var foe := _foe(480)
	var life := foe.health.current
	var mine := p.health.current
	await physics_frames(22)
	check(b.full > 0.6 and water.visible and water.position.y < b.water_rise, "water rises in it")
	check(hb.receive(_blow(Vector2(200, 400))) == 1 and b.state == MDSTippingBasin.State.TIPPING and not b.is_there(), "a blow tips it early")
	b.fill_time = 2.0
	await physics_frames(10)
	check(w.running and w.visible and said[0] == [1], "away from who struck it, and its wave sets off")
	await physics_frames(30)
	check(foe.health.current < life and foe.stunned_left > 0.0 and foe.global_position.x > 490.0, "the wave knocks an enemy over and takes it along")
	await _gone(foe)
	await physics_frames(60)
	check(not w.running and not w.visible and said[1] == 1, "it runs out, and the basin is upright again")
	# By itself.
	await _put(420)
	b.fill_time = 0.1
	while not w.running:
		await physics_frames(1)
	var x := p.global_position.x
	b.fill_time = 9.0
	await physics_frames(50)
	check(said[0] == [1, 1] and p.global_position.x > x + 90.0 and p.health.current == mine, "full, it tips by itself, and the wave carries the player unhurt")
	b.tips = MDSTippingBasin.Tips.LEFT
	await _gone(b)

func _float() -> void:
	var g := MDSRisingGround.new()
	g.heights = PackedFloat32Array([10.0, 260.0])
	g.counts = PackedStringArray(["flag:runs"])
	g.thickness = 20.0
	g.width = 128.0
	g.speed = 400.0
	g.drops = true
	g.position = Vector2(400, FLOOR)
	room.add_child(g)
	var said := [0]
	g.dropped.connect(func() -> void: said[0] += 1)
	await _put(400, FLOOR - 10.0 - 31.0)
	kit.set_flag("runs", true)
	await physics_frames(50)
	check(is_equal_approx(g.height, 260.0) and p.is_on_floor() and p.global_position.y < FLOOR - 250.0, "a float carries the player up")
	var foe := _foe(400)
	var life := foe.health.current
	kit.set_flag("runs", false)
	await physics_frames(12)
	check(g.height < 240.0 and p.is_on_floor(), "its water turned off, it falls, and the player with it")
	await physics_frames(40)
	check(is_equal_approx(g.height, 10.0) and said[0] == 1 and foe.health.current <= life - 5, "onto who is under it")
	life = foe.health.current
	await physics_frames(80)
	check(foe.health.current == life, "and hurts nobody once it lies there")
	await _gone(foe)
	await _gone(g)

func _gate() -> void:
	var back := MDSPlane.new()
	back.plane = 1
	back.depth = -2.9
	room.add_child(back)
	var g := MDSSwingGate.new()
	g.swing_time = 0.3
	g.position = Vector2(400, FLOOR)
	room.add_child(g)
	var hb := g.get_node("Struck") as MDSHurtbox
	await physics_frames(2)
	await _put(340)
	check(p.test_move(p.global_transform, Vector2(80, 0)), "a gate shuts the front plane")
	check(MDSPlane.is_blocked(room, 0, p, Vector2(60, 0)) and not MDSPlane.is_blocked(room, 1, p, Vector2(60, 0)), "and leaves the back one open")
	var foe := _foe(470)
	var life := foe.health.current
	var said: Array = []
	g.shut.connect(func(i: int) -> void: said.append(i))
	check(hb.receive(_blow(Vector2(340, FLOOR - 40.0))) == 1 and g.swinging, "a blow swings it")
	await physics_frames(8)
	check(MDSInDepth.turn_of(g) > 0.5, "round its post, away from who struck it")
	await physics_frames(20)
	check(said == [1] and foe.health.current < life and foe.global_position.x > 480.0, "it knocks an enemy aside and shuts the other plane")
	check(not p.test_move(p.global_transform, Vector2(80, 0)) and MDSPlane.is_blocked(room, 1, p, Vector2(60, 0)), "what was shut is open")
	# From behind, and from the right.
	foe.queue_free()
	kit.set_flag("plane", 1)
	await _put(460)
	check(p.test_move(p.global_transform, Vector2(-80, 0)), "in the back plane it is in the way now")
	hb.receive(_blow(Vector2(460, FLOOR - 40.0)))
	await physics_frames(10)
	check(MDSInDepth.turn_of(g) < PI, "struck from the right it goes by the left")
	await physics_frames(20)
	check(not p.test_move(p.global_transform, Vector2(-80, 0)) and is_equal_approx(p.global_position.x, 460.0), "and never comes by who struck it")
	# Somebody where it shuts.
	await _put(400)
	g.swing(1.0)
	await physics_frames(40)
	check(absf(p.global_position.x - 400.0) > 30.0 and not (g._shapes[1] as CollisionShape2D).disabled, "who stands where it shuts is pushed out first")
	# What charges runs into it.
	kit.set_flag("plane", 0)
	hb.receive(_blow(Vector2(300, FLOOR - 40.0)))
	await physics_frames(30)
	await _put(250)
	var c := MDSCharger.new()
	c.position = Vector2(560, FLOOR - 30.0)
	c.windup_time = 0.1
	c.facing = -1
	room.add_child(c)
	var near := 9999.0
	var dazed := false
	for i in 150:
		await physics_frames(1)
		near = minf(near, c.global_position.x)
		dazed = dazed or c.stunned_left > 0.0
	check(near > 400.0, "nobody charges through it (%d)" % near)
	c.queue_free()
	await _gone(g)
	await _gone(back)
	kit.set_flag("plane", 0)

func _carried_over() -> void:
	var back := MDSPlane.new()
	back.plane = 1
	back.depth = -2.9
	room.add_child(back)
	var b := MDSPendulum.new()
	b.swing = MDSPendulum.Swing.DEPTH
	b.between_planes = true
	b.angle = 30.0
	b.period = 4.0
	b.reach = 60.0
	b.phase = 0.5 # from the middle, in
	b.position = Vector2(400, FLOOR - 480.0)
	var top := MDSPlatform.new()
	top.size = Vector2(120, 16)
	top.position = Vector2(0, 380)
	b.add_child(top)
	room.add_child(b)
	await _put(400, FLOOR - 100.0 - 8.0 - 31.0)
	var said: Array = []
	b.carried_over.connect(func(i: int) -> void: said.append(i))
	await physics_frames(56) # a quarter of its swing: right in
	check(p.is_on_floor() and MDSInDepth.depth_of(top) < -170.0 and MDSPlane.current(kit) == 0, "it takes the player in to the back plane")
	p.global_position.x += 130.0
	await physics_frames(3)
	check(MDSPlane.current(kit) == 1 and said == [1] and MDSInDepth.carrier_of(p) == 0, "where they get off")
	check(top.is_there(), "it is within reach there")
	await _put(520)
	await physics_frames(57)
	check(not top.is_there(), "and out of it as it goes by in front")
	await physics_frames(175)
	check(top.is_there(), "until it comes in again")
	b.between_planes = false
	kit.set_flag("plane", 0)
	await _gone(b)
	await _gone(back)
