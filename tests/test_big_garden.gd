extends "res://tests/test_case.gd"
## Big things to strike and to ride: an [MDSTurntable] carries who stands on its deck round behind the play
## plane to the other side; an [MDSGeyser] lifts the player and throws enemies; an [MDSSpringboard] bends and
## throws; an [MDSBellJar] cages enemies and covers the player; an [MDSRoller] rolls through enemies and
## stands as cover.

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
	await _turntable()
	await _geyser()
	await _springboard()
	await _bell_jar()
	await _roller()
	game.queue_free()
	await get_tree().process_frame

func _static_checks() -> void:
	for q: Array in [["turntable", MDSTurntable], ["geyser", MDSGeyser], ["springboard", MDSSpringboard], ["bell_jar", MDSBellJar], ["roller", MDSRoller]]:
		var n := MDSRoomObjects.gameplay_object(q[0], Vector2(200, 300), FLOOR)
		check(n != null and is_instance_of(n, q[1]), "the Room view places a %s" % q[0])
		if n:
			n.free()
	for e: StringName in [&"turntable", &"turntable_stops", &"geyser_struck", &"geyser", &"board_bends", &"board_throws", &"jar_cut", &"jar_lands", &"jar_bursts", &"roller", &"roller_hits", &"roller_stops"]:
		check(MDSSoundBank.DEFAULT_EVENTS.has(e), "there is a sound event %s" % e)
	# A room check counts the springboard as a floor and as a jump.
	var scene := Node2D.new()
	var board := MDSSpringboard.new()
	board.position = Vector2(300, 400)
	scene.add_child(board)
	var rc := MDSRoomCheck.new()
	rc.build_from_scene(scene, self)
	check(rc.launchers.size() == 1 and is_equal_approx(rc.launchers[0].height, 320.0), "the room check knows that a springboard throws")
	scene.free()
	rc.free_proxy()

func _put(x: float, y := FLOOR - 31.0) -> void:
	p.global_position = Vector2(x, y)
	p.velocity = Vector2.ZERO
	await physics_frames(3)

func _blow(at: Vector2) -> MDSDamageInfo:
	var info := MDSDamageInfo.make(1, "physical", p)
	info.origin = at
	return info

func _foe(x: float, y := FLOOR - 30.0) -> MDSWalker:
	var foe := MDSWalker.new()
	foe.patrol_speed = 0.0
	foe.chase_speed = 0.0
	foe.attack_range = 0.0
	foe.position = Vector2(x, y)
	room.add_child(foe)
	foe.health.current = 40
	return foe

func _gone(n: Node) -> void:
	n.queue_free()
	await physics_frames(3)

func _turntable() -> void:
	var t := MDSTurntable.new()
	t.turn_time = 1.0
	t.wait_time = 0.5
	t.axle_depth = -60.0
	t.turns_when = PackedStringArray(["flag:dial"])
	t.position = Vector2(400, FLOOR - 100.0)
	var hand := Node2D.new()
	t.add_child(hand)
	var deck := MDSPlatform.new()
	deck.size = Vector2(100, 14)
	deck.position = Vector2(-160, 0)
	t.add_child(deck)
	room.add_child(t)
	var said: Array = []
	t.set_off.connect(func(s: int) -> void: said.append(["off", s]))
	t.arrived.connect(func(s: int) -> void: said.append(["there", s]))
	await _put(240, FLOOR - 100.0 - 7.0 - 31.0)
	await physics_frames(45)
	check(p.is_on_floor() and not t.moving and said.is_empty() and t.side() == -1, "a turntable waits for its conditions, and is a step")
	kit.set_flag("dial", true)
	await physics_frames(2)
	check(t.moving and said == [["off", 1]], "then it sets off to the other side")
	await physics_frames(30)
	check(absf(deck.global_position.x - 400.0) < 40.0 and MDSInDepth.depth_of(deck) < -180.0, "behind the play plane (%d)" % MDSInDepth.depth_of(deck))
	check(p.is_on_floor() and absf(p.global_position.x - deck.global_position.x) < 20.0 and MDSInDepth.depth_of(p) < -170.0, "and takes the player along")
	check(is_equal_approx(MDSInDepth.turn_of(hand), t.turned) and t.turned < 0.0 and hand.position.is_equal_approx(Vector2(0, -t.lift)) and is_equal_approx(deck.position.y, -t.lift), "its hand turns in place, lifted a little")
	await physics_frames(34)
	check(not t.moving and said.back() == ["there", 1] and deck.position.is_equal_approx(Vector2(160, 0)) and absf(MDSInDepth.depth_of(deck)) < 0.5, "it comes in again on the other side")
	check(p.is_on_floor() and p.global_position.x > 540.0 and t.side() == 1, "with the player")
	await _put(480)
	await physics_frames(60)
	check(MDSInDepth.is_out(deck) and not deck.is_there(), "out there nobody else can step on it")
	await physics_frames(30)
	check(is_zero_approx(t.turned) and is_equal_approx(deck.position.x, -160.0), "and it goes back the way it came")
	kit.set_flag("dial", false)
	await physics_frames(60)
	check(not t.moving, "without its conditions it stays")
	await _gone(t)
	# Where the area is a ring, in a true circle on it.
	var area := game.world.get_room_area(game.current_room)
	game.world.set_area_value(area, "ring", {"x": 0.0, "width": 8960.0})
	var v := MDSTurntable.new()
	v.turn_time = 1.0
	v.wait_time = 0.1
	v.axle_depth = -134.0
	v.position = Vector2(700, FLOOR - 100.0)
	var e := MDSPlatform.new()
	e.position = Vector2(-595, 0)
	v.add_child(e)
	room.add_child(v)
	var around := 8960.0 / TAU
	var least := INF
	var most := 0.0
	var side: Array = []
	v.arrived.connect(func(_s: int) -> void: side.append([roundf(e.position.x), absf(roundf(MDSInDepth.depth_of(e)))]))
	for i in 75:
		await physics_frames(1)
		var off := around + MDSInDepth.depth_of(e)
		var from := Vector2(off * sin(e.position.x / around), off * cos(e.position.x / around) - around + 134.0).length()
		least = minf(least, from)
		most = maxf(most, from)
	check(is_equal_approx(v.bend, around) and most - least < 0.5 and most > 560.0, "in a ring it turns in a circle there (%.1f to %.1f)" % [least, most])
	check(side.size() == 1 and absf(side[0][0] - 595.0) <= 1.0 and side[0][1] <= 1.0, "and comes in on the other side (%s)" % [side])
	game.world.set_area_value(area, "ring", null)
	await _gone(v)
	# Before the play plane, and round and round.
	for w: Array in [[MDSTurntable.Way.BEFORE, false], [MDSTurntable.Way.ROUND, true]]:
		var u := MDSTurntable.new()
		u.way = w[0]
		u.turn_time = 0.5
		u.wait_time = 0.1
		u.axle_depth = -60.0
		u.position = Vector2(400, FLOOR - 100.0)
		var d := MDSPlatform.new()
		d.position = Vector2(-160, 0)
		u.add_child(d)
		room.add_child(u)
		var low := 0.0
		var high := 0.0
		var ends: Array = []
		u.arrived.connect(func(_s: int) -> void: ends.append([roundf(d.position.x), absf(roundf(MDSInDepth.depth_of(d)))]))
		for i in 80:
			await physics_frames(1)
			low = minf(low, MDSInDepth.depth_of(d))
			high = maxf(high, MDSInDepth.depth_of(d))
		check(ends.size() >= 2 and ends[0] == [160.0, 0.0] and ends[1] == [-160.0, 0.0], "way %d comes in on both sides (%s)" % [w[0], ends])
		check(high > 100.0 and (low < -180.0) == bool(w[1]), "way %d goes by the front%s" % [w[0], " and the back" if w[1] else ""])
		await _gone(u)

func _geyser() -> void:
	var g := MDSGeyser.new()
	g.size = Vector2(100, 300)
	g.position = Vector2(400, FLOOR - 150.0)
	g.strike_at = Vector2(0, 110)
	g.warn_time = 0.2
	g.stands = 2.0
	g.rest_time = 0.3
	var other := MDSGeyser.new()
	other.size = Vector2(60, 100)
	other.position = Vector2(-200, 100)
	other.strike_size = Vector2.ZERO
	other.warn_time = 0.2
	g.add_child(other)
	room.add_child(g)
	var said := [0, 0, 0, []]
	g.struck.connect(func() -> void: said[0] += 1)
	g.erupted.connect(func() -> void: said[1] += 1)
	g.ended.connect(func() -> void: said[2] += 1)
	g.threw.connect(func(e: MDSEnemy) -> void: said[3].append(e))
	var hb := g.get_node("Struck") as MDSHurtbox
	await _put(400)
	await physics_frames(20)
	check(not g.running and p.is_on_floor(), "a geyser rests until it is struck")
	var foe := _foe(430)
	await physics_frames(5)
	var life := foe.health.current
	var mine := p.health.current
	check(hb.receive(_blow(Vector2(360, 540))) == 1 and said[0] == 1 and not g.running, "struck, it gathers first")
	check(hb.receive(_blow(Vector2(360, 540))) == 0, "once")
	await physics_frames(24)
	check(g.running and said[1] == 1 and g.grown > 0.1 and said[3] == [foe], "then it shoots up, and throws who stands in it")
	check(other.running and other.get_node_or_null("Struck") == null, "another one under it comes along")
	check(foe.health.current == life - g.enemy_damage and foe.stunned_left > 0.0, "an enemy is hurt and dazed")
	var top := foe.global_position.y
	for i in 30:
		await physics_frames(1)
		top = minf(top, foe.global_position.y)
	check(top < FLOOR - 170.0, "and flies up (%d)" % (FLOOR - top))
	await physics_frames(40)
	var feet := MDSRisingGround.body_rect(p).end.y
	check(absf(feet - g.top()) < 40.0 and p.health.current == mine, "the player is lifted to its top, and held there unhurt (%d)" % (feet - g.top()))
	Input.action_press(&"jump")
	await physics_frames(12)
	var up := p.global_position.y
	for i in 20:
		await physics_frames(1)
		up = minf(up, p.global_position.y)
	Input.action_release(&"jump")
	check(up < g.top() - 31.0 - 70.0, "and can jump on from there (%d)" % (g.top() - up))
	await _put(200)
	await physics_frames(130)
	check(not g.running and said[2] == 1 and g.grown == 0.0, "it sinks back")
	await physics_frames(20)
	check(g.erupt(), "and can be struck again")
	foe.queue_free()
	await _gone(g)
	# By itself, and only when it may.
	var h := MDSGeyser.new()
	h.every = 0.3
	h.warn_time = 0.0
	h.runs_when = PackedStringArray(["flag:spring_flows"])
	h.position = Vector2(400, FLOOR - 192.0)
	room.add_child(h)
	await physics_frames(30)
	check(not h.running, "a geyser with conditions waits for them")
	kit.set_flag("spring_flows", true)
	await physics_frames(5)
	check(h.running, "then it comes by itself")
	await _gone(h)

func _springboard() -> void:
	var b := MDSSpringboard.new()
	b.throw_height = 260.0
	b.fixed_at = -80.0
	b.bend_time = 0.3
	b.position = Vector2(400, FLOOR - 110.0)
	room.add_child(b)
	var said: Array = []
	b.bent.connect(func() -> void: said.append("bent"))
	b.threw.connect(func(who: Node2D) -> void: said.append(who))
	await _put(420, FLOOR - 118.0 - 31.0)
	await physics_frames(12)
	check(said == ["bent"] and b.rotation > 0.05 and b.position.y > FLOOR - 110.0, "a springboard bends under the player (%s, %.2f, at %s)" % [[said, b.state, b._bend], b.rotation, p.global_position])
	var root := b.to_global(Vector2(-80, 0))
	check(root.distance_to(Vector2(320, FLOOR - 110.0)) < 0.6, "about the end it is fixed at")
	var top := p.global_position.y
	for i in 60:
		await physics_frames(1)
		top = minf(top, p.global_position.y)
	check(said.has(p) and top < FLOOR - 118.0 - 31.0 - 200.0, "and throws them up (%d)" % (FLOOR - 149.0 - top))
	await _put(100)
	await physics_frames(90)
	check(b.state == MDSSpringboard.State.STILL and is_zero_approx(b.rotation) and b.position.is_equal_approx(Vector2(400, FLOOR - 110.0)), "then it is still again")
	# Held down.
	Input.action_press(&"move_down")
	await _put(420, FLOOR - 118.0 - 31.0)
	await physics_frames(50)
	check(b.state == MDSSpringboard.State.BENT and p.is_on_floor(), "who holds down keeps it bent")
	Input.action_release(&"move_down")
	await physics_frames(4)
	check(p.velocity.y < -200.0, "until they let go")
	await _put(100)
	await physics_frames(80)
	# An enemy.
	var foe := _foe(420, FLOOR - 160.0)
	var life := foe.health.current
	top = FLOOR
	for i in 70:
		await physics_frames(1)
		if said.has(foe):
			top = minf(top, foe.global_position.y)
	check(said.has(foe) and foe.health.current < life and top < FLOOR - 270.0, "an enemy is thrown and hurt (%d)" % (FLOOR - top))
	foe.queue_free()
	await _gone(b)

func _bell_jar() -> void:
	var j := MDSBellJar.new()
	j.size = Vector2(130, 140)
	j.position = Vector2(400, FLOOR - 220.0)
	j.cord_at = Vector2(200, 180)
	j.stands = 1.2
	j.rise_time = 0.3
	j.mends_after = 0.6
	room.add_child(j)
	var hb := j.get_node("Struck") as MDSHurtbox
	var cord := j.get_node("Cord") as MDSHurtbox
	var said: Array = []
	j.cut.connect(func() -> void: said.append("cut"))
	j.landed.connect(func(n: int) -> void: said.append(n))
	j.burst.connect(func() -> void: said.append("burst"))
	j.hung.connect(func() -> void: said.append("hung"))
	await _put(600)
	var foe := _foe(420)
	await physics_frames(5)
	check(cord.global_position.is_equal_approx(Vector2(600, FLOOR - 40.0)) and cord.receive(_blow(Vector2(580, 540))) == 1, "a bell jar's cord can be cut")
	await physics_frames(50)
	check(cord.global_position.is_equal_approx(Vector2(600, FLOOR - 40.0)), "the cord stays where it is tied")
	check(said == ["cut", 1] and absf(j.global_position.y - FLOOR) < 1.5 and j.caught == [foe], "it comes down over an enemy (%s, at %s, them at %s)" % [said, j.global_position, foe.global_position])
	check(foe.stunned_left > 0.0 and foe.health.current == 39, "who is caught")
	foe.global_position.x = 520.0
	await physics_frames(2)
	check(j.inside().has_point(foe.global_position), "and doesn't get out")
	check(hb.receive(_blow(Vector2(480, 540))) == 1 and said.back() == "burst" and foe.health.current == 33 and not j.visible, "struck once more it bursts, and hurts them")
	await physics_frames(3)
	check(foe.stunned_left < 1.0 and not hb.enabled, "then they are free")
	await physics_frames(40)
	check(said.back() == "hung" and j.visible and j.position.is_equal_approx(Vector2(400, FLOOR - 220.0)), "a new one hangs there")
	# Cover.
	foe.global_position.x = 560.0
	await _put(400)
	hb.receive(_blow(Vector2(380, 400)))
	await physics_frames(45)
	check(said.back() is int and said.back() == 0 and hb.receive(_blow(Vector2(380, 540))) == 0, "over the player it stands, and doesn't break")
	var mine := p.health.current
	var shot := MDSProjectile.fire(null, room, Vector2(200, FLOOR - 40.0), Vector2.RIGHT, MDSHitbox.Team.ENEMY, MDSAttackData.new())
	foe.global_position.x = 440.0
	await physics_frames(25)
	check(p.health.current == mine and (not is_instance_valid(shot) or shot.is_queued_for_deletion()), "no shot comes through it")
	check(not j.inside().grow(-2.0).intersects(MDSRisingGround.body_rect(foe)), "and no enemy (%d)" % foe.global_position.x)
	check(not p.test_move(p.global_transform, Vector2(-120, 0)), "but the player goes out and in")
	await physics_frames(60)
	check(j.state == MDSBellJar.State.HANGING, "it is drawn up again")
	# Too big for it.
	foe.body_size = Vector2(160, 60)
	for c in foe.get_children():
		if c is CollisionShape2D:
			var box := RectangleShape2D.new()
			box.size = foe.body_size
			(c as CollisionShape2D).shape = box
	foe.global_position = Vector2(400, FLOOR - 31.0)
	await _put(650)
	var life := foe.health.current
	j.drop()
	await physics_frames(45)
	check(j.state == MDSBellJar.State.BROKEN or said.back() == "hung" and said.has("burst"), "it breaks on who is too big for it")
	check(foe.health.current == life - j.burst_damage, "and that hurts")
	foe.queue_free()
	await _gone(j)

func _roller() -> void:
	var r := MDSRoller.new()
	r.speed = 500.0
	r.slows = 400.0
	r.position = Vector2(300, FLOOR - 48.0)
	var drum := Node2D.new()
	drum.name = "Drum"
	r.add_child(drum)
	r.rolls = NodePath("Drum")
	room.add_child(r)
	var hb := r.get_node("Struck") as MDSHurtbox
	var said: Array = []
	r.struck.connect(func(s: int) -> void: said.append(s))
	r.stopped.connect(func() -> void: said.append("stopped"))
	r.ran_over.connect(func(e: MDSEnemy) -> void: said.append(e))
	await _put(300, FLOOR - 96.0 - 32.0)
	await physics_frames(20)
	check(r.position.x == 300.0 and p.is_on_floor(), "a roller stands, and can be stood on")
	await _put(200)
	check(p.test_move(p.global_transform, Vector2(80, 0)), "it is in the way")
	var foe := _foe(420)
	await physics_frames(5)
	check(hb.receive(_blow(Vector2(220, 540))) == 1 and said == [1] and r.going > 0.0, "struck it rolls off, away from who struck it")
	check(hb.receive(_blow(Vector2(220, 540))) == 0, "a blow doesn't stop it")
	var top := FLOOR
	for i in 45:
		await physics_frames(1)
		top = minf(top, foe.global_position.y)
	check(said.has(foe) and foe.health.current == 35 and foe.stunned_left > 0.0 and top < FLOOR - 80.0, "it knocks an enemy aside (%d)" % (FLOOR - top))
	check(r.global_position.x > 480.0 and drum.rotation > 3.0, "and rolls on")
	await physics_frames(60)
	check(said.back() == "stopped" and r.going == 0.0, "until it has run out")
	check(foe.is_on_floor() and not MDSRisingGround.body_rect(foe).intersects(Rect2(r.global_position - r.size * 0.5, r.size)) and foe.get_collision_exceptions().is_empty(), "the enemy is clear of it")
	foe.queue_free()
	# The player in its way.
	r.global_position.x = 300.0
	await _put(400)
	var mine := p.health.current
	r.roll(1.0)
	await physics_frames(30)
	check(p.global_position.x > 440.0 and p.health.current == mine and not p.test_move(p.global_transform, Vector2.ZERO), "it pushes the player along, unhurt")
	await physics_frames(80)
	# A wall.
	var wall := StaticBody2D.new()
	wall.collision_layer = MDSGameplaySetup.bit("world")
	var cs := CollisionShape2D.new()
	cs.shape = RectangleShape2D.new()
	(cs.shape as RectangleShape2D).size = Vector2(20, 200)
	wall.add_child(cs)
	wall.position = Vector2(560, FLOOR - 100.0)
	room.add_child(wall)
	r.global_position.x = 300.0
	await _put(520)
	r.roll(1.0)
	await physics_frames(60)
	check(r.going == 0.0 and p.global_position.x < 550.0 and p.global_position.x - r.global_position.x >= 48.0 and not p.test_move(p.global_transform, Vector2.ZERO), "it stops at the player rather than crush them")
	await _put(100)
	r.global_position.x = 300.0
	r.roll(1.0)
	await physics_frames(60)
	check(r.going == 0.0 and absf(r.global_position.x + 48.0 - 550.0) < 3.0, "and at a wall (%d)" % r.global_position.x)
	r.roll(-1.0)
	await physics_frames(5)
	check(r.going < 0.0 and r.global_position.x < 498.0, "from there it can be struck back")
	wall.queue_free()
	await _gone(r)
