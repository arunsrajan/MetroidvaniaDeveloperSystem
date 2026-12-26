extends "res://tests/test_case.gd"
## Big things to fight with: [MDSToppling] falls across the way when struck, hurts who is under it, stops
## what charges, and is stood up again by a rewind; [MDSSeesaw] tips to the side that carries more and
## throws who is on its other end; an [MDSPendulum] that hangs still until it is struck; a hazard that
## strikes what an attack would set off.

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
	await _topples()
	await _stops_a_charge()
	await _rewinds()
	await _tips()
	await _throws()
	await _struck_pendulum()
	game.queue_free()
	await get_tree().process_frame

func _static_checks() -> void:
	for q: Array in [["toppling", MDSToppling], ["seesaw", MDSSeesaw]]:
		var n := MDSRoomObjects.gameplay_object(q[0], Vector2(200, 300), FLOOR)
		check(n != null and is_instance_of(n, q[1]), "the Room view places a %s" % q[0])
		if n:
			n.free()
	var saw := MDSSeesaw.new()
	check(saw.room_check_floors().size() == 2, "the room check knows a see-saw tipped to both sides")
	saw.free()
	var column := MDSToppling.new()
	check(column.room_check_floors().is_empty(), "and counts on no column that has yet to fall")
	column.free()
	var h := MDSHitbox.make(MDSHitbox.Team.HAZARD, Vector2(10, 10))
	h.strikes_objects = true
	check(h.hits_team(MDSHurtbox.Team.NEUTRAL) and h.hits_team(MDSHurtbox.Team.PLAYER) and not h.hits_team(MDSHurtbox.Team.ENEMY), "a hazard that strikes objects doesn't hurt enemies for that")
	h.free()

func _put(x: float, y := FLOOR - 31.0) -> void:
	p.global_position = Vector2(x, y)
	p.velocity = Vector2.ZERO
	await physics_frames(3)

func _blow(at: Vector2) -> MDSDamageInfo:
	var info := MDSDamageInfo.make(1, "physical", p)
	info.origin = at
	return info

func _column(x: float) -> MDSToppling:
	var c := MDSToppling.new()
	c.size = Vector2(64, 64)
	c.warn_time = 0.1
	c.fall_time = 0.3
	c.position = Vector2(x, FLOOR - 32.0)
	room.add_child(c)
	return c

func _foe(x: float) -> MDSWalker:
	var foe := MDSWalker.new()
	foe.patrol_speed = 0.0
	foe.position = Vector2(x, FLOOR - 30.0)
	room.add_child(foe)
	return foe

func _topples() -> void:
	var c := _column(400)
	await _put(376)
	check(c.state == MDSToppling.State.STANDING and not c.is_there() and p.is_on_floor(), "standing it is in nobody's way")
	var foe := _foe(446)
	await physics_frames(3)
	foe.health.set_max(20, true)
	var told: Array = []
	c.struck.connect(func() -> void: told.append("struck"))
	c.toppled.connect(func() -> void: told.append("toppled"))
	var hb := c.get_node("Strike") as MDSHurtbox
	check(hb.receive(_blow(Vector2(300, FLOOR))) == 1 and c.state == MDSToppling.State.SHAKING, "a blow sets it off")
	check(hb.receive(_blow(Vector2(300, FLOOR))) == 0, "once")
	var life: int = p.health.current
	await physics_frames(12)
	check(c.state == MDSToppling.State.FALLING and MDSInDepth.lean_of(c) > 0.0 and p.health.current == life, "it shakes, then falls, and hurts nobody yet")
	await physics_frames(30)
	check(told == ["struck", "toppled"] and c.is_there() and is_equal_approx(MDSInDepth.lean_of(c), PI * 0.5), "it lies across the way (%s)" % [told])
	check(p.health.current == life - 1 and foe.health.current == 15, "who was under it is hurt, the enemy most (%d of %d, %d of 20)" % [p.health.current, life, foe.health.current])
	var r := Rect2(c.global_position - c.size * 0.5, c.size).grow(-2.0)
	check(not MDSRisingGround.body_rect(p).intersects(r) and not MDSRisingGround.body_rect(foe).intersects(r), "and is out of it by now")
	await _put(400, FLOOR - 64.0 - 60.0)
	await physics_frames(25)
	check(p.is_on_floor() and p.global_position.y < FLOOR - 64.0, "it can be stood on")
	p.heal_full()
	foe.free()
	c.free()

func _stops_a_charge() -> void:
	await _put(640)
	var c := _column(500)
	var e := MDSCharger.build()
	e.position = Vector2(330, FLOOR - 30.0)
	e.max_charge_time = 3.0
	room.add_child(e)
	c.topple()
	var stunned := false
	var past := false
	p.health.invulnerable = true
	for i in 200:
		await get_tree().physics_frame
		stunned = stunned or e.machine.get_state() == &"Stunned"
		past = past or e.global_position.x > 500.0
		if stunned:
			break
	check(stunned and not past, "what charges runs into it and is dazed (%.0f)" % e.global_position.x)
	p.health.invulnerable = false
	e.free()
	c.free()

func _rewinds() -> void:
	game.grant_ability("rewind")
	var c := _column(400)
	var back := MDSRewindable.new()
	back.rewind_time = 0.2
	back.reach = 300.0
	c.add_child(back)
	await _put(300)
	check(not back.can_rewind(), "standing there is nothing to rewind")
	c.topple()
	await physics_frames(40)
	check(back.can_rewind(), "lying there is")
	var said := [0]
	back.rewound.connect(func() -> void: said[0] += 1)
	p.buffer.press("rewind")
	await physics_frames(20)
	check(c.state == MDSToppling.State.STANDING and not c.is_there() and is_zero_approx(MDSInDepth.lean_of(c)) and said[0] == 1, "a rewind stands it up again")
	c.topple()
	await physics_frames(40)
	check(c.is_there(), "to be felled once more")
	c.free()

func _saw() -> MDSSeesaw:
	var s := MDSSeesaw.new()
	s.size = Vector2(320, 16)
	s.tilt = 14.0
	s.tip_time = 0.6
	s.position = Vector2(500, FLOOR + 10.0 - 160.0 * sin(deg_to_rad(14.0)))
	room.add_child(s)
	return s

func _tips() -> void:
	await _put(100)
	var s := _saw()
	var sides: Array = []
	s.tipped.connect(func(side: int) -> void: sides.append(side))
	await physics_frames(5)
	check(is_equal_approx(s.tipped_to, -1.0) and is_equal_approx(s.rotation, deg_to_rad(-14.0)), "with nobody on it its left end is down")
	# Under its high end the way is open.
	await _put(700)
	Input.action_press(&"move_left")
	await physics_frames(150)
	Input.action_release(&"move_left")
	check(p.global_position.x < 300.0, "it is walked past below its high end (%.0f)" % p.global_position.x)
	await _put(300)
	Input.action_press(&"move_right")
	var high := INF
	for i in 120:
		await get_tree().physics_frame
		high = minf(high, p.global_position.y)
		if p.global_position.x > 640.0:
			break
	Input.action_release(&"move_right")
	check(high < FLOOR - 31.0 - 30.0, "it is walked up from its low end (%.0f px up)" % (FLOOR - 31.0 - high))
	# From wherever she sets off, at full speed.
	var ups := 0
	for i in 8:
		await _put(290.0 - i * 1.7)
		await physics_frames(50)
		var top := INF
		Input.action_press(&"move_right")
		for k in 90:
			await get_tree().physics_frame
			top = minf(top, p.global_position.y)
			if p.global_position.x > 560.0:
				break
		Input.action_release(&"move_right")
		ups += int(top < FLOOR - 31.0 - 20.0)
	check(ups == 8, "it is run up from any place (%d of 8)" % ups)
	check(s.tipped_to > -1.0, "and goes down where they are")
	await _put(600, FLOOR - 110.0)
	await physics_frames(60)
	check(sides.has(1) and is_equal_approx(s.tipped_to, 1.0), "to its stop (%s)" % [sides])
	await _put(100)
	await physics_frames(90)
	check(is_equal_approx(s.tipped_to, -1.0), "left alone it goes back")
	s.free()

func _throws() -> void:
	var s := _saw()
	var foe := _foe(390)
	foe.position.y -= 40.0
	await _put(100)
	await physics_frames(30)
	foe.health.set_max(20, true)
	var threw: Array = []
	s.threw.connect(func(b: Node2D) -> void: threw.append(b))
	var at := foe.global_position.y
	await _put(630, FLOOR - 330.0)
	var top := INF
	for i in 80:
		await get_tree().physics_frame
		top = minf(top, foe.global_position.y)
	check(threw == [foe] and foe.health.current == 18, "a hard landing on its high end throws the enemy on the other one (%s, %d of 20)" % [threw, foe.health.current])
	check(at - top > 90.0, "well up (%.0f px)" % (at - top))
	foe.free()
	threw.clear()
	# The player is thrown the same, by a blow of somebody else.
	await _put(100)
	await physics_frames(90)
	await _put(390, FLOOR - 60.0)
	await physics_frames(12)
	var life: int = p.health.current
	var hb := s.get_node("Struck") as MDSHurtbox
	check(hb.receive(_blow(Vector2(400, FLOOR))) == 0, "a blow on its low end does nothing")
	var from := p.global_position.y
	check(hb.receive(_blow(Vector2(660, FLOOR))) == 1, "one on its high end brings it down")
	top = INF
	for i in 60:
		await get_tree().physics_frame
		top = minf(top, p.global_position.y)
	check(threw == [p] and from - top > 150.0 and p.health.current == life, "and throws the player up, unhurt (%.0f px)" % (from - top))
	s.free()

func _struck_pendulum() -> void:
	await _put(500)
	var b := MDSPendulum.new()
	b.swing = MDSPendulum.Swing.DEPTH
	b.position = Vector2(500, FLOOR - 500.0)
	b.angle = 40.0
	b.period = 2.0
	b.reach = 60.0
	b.when_struck = true
	b.struck_time = 5.0
	b.strike_at = Vector2(0, 440)
	b.strike_size = Vector2(110, 110)
	var weight := MDSHazard.new()
	weight.name = "Body"
	weight.mode = MDSHazard.Mode.DAMAGE
	weight.size = Vector2(90, 90)
	weight.position = Vector2(0, 440)
	weight.hurts_enemies = true
	weight.strikes_objects = true
	b.add_child(weight)
	room.add_child(b)
	var c := _column(520)
	var life: int = p.health.current
	await physics_frames(30)
	check(b.now == 0.0 and p.health.current == life and c.state == MDSToppling.State.STANDING, "a pendulum that waits for a blow hangs still and hurts nobody")
	var hb := b.get_node("Struck") as MDSHurtbox
	check(hb.receive(_blow(Vector2(420, FLOOR))) == 1, "a blow sends it off")
	await physics_frames(10)
	check(b.now < -5.0 and MDSInDepth.depth_of(weight) < 0.0, "away from who struck it (%.0f)" % b.now)
	check(hb.receive(_blow(Vector2(420, FLOOR))) == 0, "swinging it can't be sent off again")
	await _put(800)
	await physics_frames(70)
	check(c.state != MDSToppling.State.STANDING, "what it strikes on its way is set off")
	c.free()
	await physics_frames(250)
	check(is_zero_approx(b.now) and not weight.hitbox.active, "it comes to rest again (%.1f)" % b.now)
	check(hb.receive(_blow(Vector2(420, FLOOR))) == 1, "and can be struck once more")
	b.free()
	p.heal_full()
