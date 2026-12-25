extends "res://tests/test_case.gd"
## The time_anchor ability and MDSAnchorable: one thing at a time held still, harmless and solid, an
## enemy too; MDSPendulum swings what is under it; MDSGong stuns what its ring reaches; MDSWaveArena
## shuts its doors, brings its waves and is won for good.

const Fixture := preload("res://tests/game_fixture.gd")
const SAVE := "res://tests/tmp/anchor_save.json"
const FLOOR := 576.0

var game: MDSWorldGame
var kit: MDSGameplay
var p: MDSPlayer

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_static_checks()
	Fixture.build()
	_add_objects()
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await _start()
	await _pendulum()
	await _anchor()
	await _enemy()
	await _gong()
	await _arena()
	await _nest()
	await _appears()
	await _stop()

func _static_checks() -> void:
	var a := load("res://addons/MetroidvaniaDeveloperSystem/gameplay/data/time_anchor.tres") as MDSAbilityData
	check(a and a.id == "time_anchor" and a.input_action == &"anchor", "the kit has the time_anchor ability, on the anchor button")
	check(MDSGameplaySetup.ACTIONS.has("anchor") and MDSInputBuffer.BUILT_IN.has("anchor"), "there is an anchor button")
	for q: Array in [["pendulum", MDSPendulum], ["gong", MDSGong], ["wave_arena", MDSWaveArena]]:
		var placed := MDSRoomObjects.gameplay_object(q[0], Vector2(300, 0), FLOOR)
		check(is_instance_of(placed, q[1]), "the Room view can place a %s" % q[0])
		placed.free()
	var held := MDSAnchorable.new()
	held.flag = "Bell Held"
	check(held.get_meta(&"mds_grants") == PackedStringArray(["flag:bell_held"]), "what is held grants its flag")
	held.free()
	var boss := MDSBoss.new()
	var walker := MDSWalker.new()
	check(walker.can_be_held and not boss.can_be_held, "enemies can be held, bosses not")
	boss.free()
	walker.free()

func _place(root: Node, parent: Node, n: Node, n_name: String) -> Node:
	n.name = n_name
	parent.add_child(n)
	n.owner = root
	return n

func _add_objects() -> void:
	var path := Fixture.DIR + "/garden_01.tscn"
	var root := (load(path) as PackedScene).instantiate() as Node2D
	root.get_node("Guard").free()
	var bell := MDSPendulum.new()
	bell.position = Vector2(500, FLOOR - 460)
	bell.period = 1.0
	bell.angle = 40.0
	bell.phase = 0.25
	_place(root, root, bell, "Bell")
	var body := MDSHazard.new()
	body.size = Vector2(64, 64)
	body.position = Vector2(0, 300)
	_place(root, bell, body, "Body")
	var top := MDSPlatform.new()
	top.size = Vector2(64, 12)
	top.position = Vector2(0, 262)
	top.solid_when = PackedStringArray(["flag:bell_held"])
	_place(root, bell, top, "Top")
	var hold := MDSAnchorable.new()
	hold.position = Vector2(0, 280)
	hold.flag = "bell_held"
	hold.reach = 420.0
	_place(root, bell, hold, "Hold")
	var gong := MDSGong.new()
	gong.position = Vector2(100, FLOOR - 48)
	gong.reach = 400
	gong.time = 0.5
	gong.flag = "ringing"
	_place(root, root, gong, "Gong")
	var arena := MDSWaveArena.new()
	arena.position = Vector2(900, FLOOR - 200)
	arena.size = Vector2(300, 400)
	arena.flag = "arena"
	arena.pause = 0.1
	arena.grace = 0.2
	arena.starts_when = PackedStringArray(["flag:ready"])
	_place(root, root, arena, "Arena")
	var door := MDSArenaDoor.new()
	door.position = Vector2(720, FLOOR - 90)
	_place(root, root, door, "Door")
	arena.doors = [door]
	for i in 2:
		var w := _place(root, arena, Node2D.new(), "Wave%d" % (i + 1))
		for k in i + 1:
			var en := MDSWalker.new()
			en.position = Vector2(-60 + k * 100, 170)
			_place(root, w, en, "Foe%d" % k)
	var prize := MDSPlatform.new()
	prize.position = Vector2(560, FLOOR - 300)
	_place(root, root, prize, "Prize")
	var appears := MDSAppears.new()
	appears.when = PackedStringArray(["flag:prize", "!flag:taken"])
	_place(root, prize, appears, "Appears")
	save_scene(root, path)
	root.free()

func _appears() -> void:
	var prize := _node("Prize") as MDSPlatform
	var appears := prize.get_node("Appears") as MDSAppears
	var solid := func() -> bool:
		var q := PhysicsPointQueryParameters2D.new()
		q.position = prize.global_position
		return not prize.get_world_2d().direct_space_state.intersect_point(q).is_empty()
	await physics_frames(2)
	check(not appears.is_there() and not prize.visible and not solid.call(), "a prize isn't there before its flag")
	kit.set_flag("prize")
	await physics_frames(2)
	check(appears.is_there() and prize.visible and solid.call(), "then it is")
	kit.set_flag("taken")
	await physics_frames(2)
	check(not appears.is_there() and not prize.visible and not solid.call(), "and it goes when a condition asks for the opposite")

## A nest that keeps sending them until it is broken.
func _nest() -> void:
	await _put(900.0)
	var room := game.room_node
	var nest := MDSBreakable.new()
	nest.position = Vector2(300, FLOOR - 330)
	nest.size = Vector2(40, 60)
	room.add_child(nest)
	var comes := MDSSpawner.new()
	comes.position = Vector2(300, FLOOR - 60)
	comes.waves = PackedInt32Array([1])
	comes.interval = 0.05
	comes.spread = 0.0
	comes.endless = true
	comes.start_range = 200.0
	comes.source = nest
	room.add_child(comes)
	await physics_frames(10)
	check(not comes.running, "a nest waits until the player is near")
	await _put(300.0)
	await physics_frames(10)
	check(comes.running and comes.alive.size() == 1, "then one comes out")
	comes.alive[0].free()
	await physics_frames(10)
	check(comes.running and comes.alive.size() == 1, "and as it falls, another")
	nest.break_now()
	comes.alive[0].free()
	await physics_frames(10)
	check(not comes.running and not comes.alive.any(func(e: Variant) -> bool: return is_instance_valid(e)), "until the nest is broken")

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

func _press() -> void:
	p.buffer.press("anchor")
	await physics_frames(2)

func _pendulum() -> void:
	var bell := _node("Bell") as MDSPendulum
	var body := _node("Bell/Body") as Node2D
	var top := _node("Bell/Top") as MDSPlatform
	await _put(60)
	var sides := {}
	var level := true
	var far := 0.0
	var passed := [0]
	bell.passed.connect(func(_s: int) -> void: passed[0] += 1)
	for i in 70:
		await get_tree().physics_frame
		sides[signf(body.position.x)] = true
		far = maxf(far, absf(body.position.x))
		level = level and is_zero_approx(top.rotation)
		check_quiet(is_equal_approx(body.position.length(), 300.0), "it hangs as far off as it was put")
	check(sides.has(1.0) and sides.has(-1.0) and absf(far - 300.0 * sin(deg_to_rad(40.0))) < 6.0, "a pendulum swings to both sides, as far as it says (%.0f px)" % far)
	check(level and not is_zero_approx(body.rotation), "what hangs from it turns, a platform stays level")
	check(passed[0] >= 2, "it tells when it goes through the bottom (%d)" % passed[0])
	check(is_equal_approx(bell.angle_in(1.0), bell.now), "and where it will be")
	bell.swings_when = PackedStringArray(["flag:tolling"])

func check_quiet(ok: bool, what: String) -> void:
	if not ok:
		check(false, what)

func _anchor() -> void:
	var bell := _node("Bell") as MDSPendulum
	var body := _node("Bell/Body") as MDSHazard
	var top := _node("Bell/Top") as MDSPlatform
	var hold := _node("Bell/Hold") as MDSAnchorable
	await _put(380)
	await _press()
	check(not hold.is_held(), "nothing is held before the ability")
	await physics_frames(20) # the press is forgotten
	game.grant_ability("time_anchor")
	await physics_frames(2)
	check(hold.marked, "what could be held is marked")
	check(not top.solid, "its top isn't there while it swings")
	var refused := [0]
	p.powers.anchor_refused.connect(func() -> void: refused[0] += 1)
	p.powers.anchor_time = 1.0
	await _press()
	check(hold.is_held() and p.powers.anchor == hold and MDSGameplay.truthy(kit.get_flag("bell_held")), "the anchor button holds it, and sets its flag")
	var at := body.global_position
	await physics_frames(12)
	check(body.global_position.is_equal_approx(at), "it stands still")
	check(top.solid, "its top is there now")
	# Stood on, and harmless.
	var life: int = p.health.current
	p.global_position = top.global_position - Vector2(0, 70)
	p.velocity = Vector2.ZERO
	await physics_frames(20)
	check(p.is_on_floor() and absf(p.global_position.x - top.global_position.x) < 4.0 and p.global_position.y < top.global_position.y, "it can be stood on (%s over %s)" % [p.global_position, top.global_position])
	check(p.health.current == life, "and hurts nobody")
	await get_tree().create_timer(0.9).timeout
	check(not hold.is_held() and not MDSGameplay.truthy(kit.get_flag("bell_held")), "then it goes on by itself")
	at = body.global_position
	await physics_frames(10)
	check(not body.global_position.is_equal_approx(at), "swinging")
	await _put(380)
	await _press()
	check(hold.is_held(), "it can be held again")
	await _press()
	check(not hold.is_held() and p.powers.anchor == null, "pressed again with nothing else near, it is let go")
	await _put(1200)
	await _press()
	check(refused[0] == 1, "out of reach there is nothing to hold (%d)" % refused[0])

func _enemy() -> void:
	var bat := MDSFlyer.new()
	bat.name = "Bat"
	bat.position = Vector2(300, FLOOR - 160)
	game.room_node.add_child(bat)
	await _put(220)
	await physics_frames(10)
	p.powers.anchor_time = 1.5
	await _press()
	check(bat.is_held() and bat.is_still(), "an enemy near is held, with nothing under it")
	var at := bat.global_position
	var life: int = p.health.current
	p.global_position = bat.global_position - Vector2(0, 80)
	p.velocity = Vector2.ZERO
	await physics_frames(20)
	check(bat.global_position.is_equal_approx(at) and p.is_on_floor() and p.global_position.y < at.y, "it stands still in the air and can be stood on")
	check(p.health.current == life, "its touch hurts nobody")
	check(p.safe_position.distance_to(p.global_position) > 20.0, "it isn't ground to come back to")
	var hp: int = bat.health.current
	bat.health.iframe_time = 0.0
	bat.hurtbox.receive(MDSDamageInfo.make(1, "physical", p))
	check(bat.health.current == hp - 1, "it can be hit as ever")
	# Another one: the first goes on.
	var second := MDSWalker.new()
	second.name = "Second"
	second.position = Vector2(420, FLOOR - 20)
	game.room_node.add_child(second)
	await physics_frames(4)
	await _put(400, FLOOR - 120)
	await _press()
	check(second.is_held() and not bat.is_held(), "one thing at a time: the next one is held, the first goes on")
	check((bat.collision_layer & MDSGameplaySetup.bit("world")) == 0, "and is ground no more")
	second.health.take_damage(99.0)
	await physics_frames(3)
	check(second.dying and not second.is_held(), "one that falls is let go")
	bat.queue_free()
	await physics_frames(2)

func _gong() -> void:
	var gong := _node("Gong") as MDSGong
	var near := MDSWalker.new()
	near.position = Vector2(260, FLOOR - 20)
	var far := MDSWalker.new()
	far.position = Vector2(700, FLOOR - 20)
	game.room_node.add_child(near)
	game.room_node.add_child(far)
	await _put(60)
	var rang := [0]
	gong.rang.connect(func() -> void: rang[0] += 1)
	gong.mds_take_hit(MDSDamageInfo.make(1, "physical", p))
	gong.mds_take_hit(MDSDamageInfo.make(1, "physical", p))
	check(rang[0] == 1 and MDSGameplay.truthy(kit.get_flag("ringing")), "struck, it rings once until it is at rest")
	await physics_frames(20)
	check(near.stunned_left > 1.0 and far.stunned_left <= 0.0, "its ring stuns what it reaches (%.1f, %.1f)" % [near.stunned_left, far.stunned_left])
	await get_tree().create_timer(0.5).timeout
	check(not MDSGameplay.truthy(kit.get_flag("ringing")), "at rest its flag is off")
	near.queue_free()
	far.queue_free()

func _arena() -> void:
	var arena := _node("Arena") as MDSWaveArena
	var door := _node("Door") as MDSArenaDoor
	check(arena.wave_count() == 2 and not (_node("Arena/Wave1") as Node2D).visible, "the waves wait unseen")
	await _put(900)
	check(not arena.fighting, "it waits for what it needs")
	kit.set_flag("ready")
	await physics_frames(3)
	check(arena.fighting and arena.wave == 0 and door.is_closed, "the player in it, its doors shut and the first wave comes")
	check(arena.standing().size() == 1 and (_node("Arena/Wave1") as Node2D).visible and not (_node("Arena/Wave2") as Node2D).visible, "only the first")
	var came: Array = []
	arena.wave_started.connect(func(i: int) -> void: came.append(i))
	arena.standing()[0].health.take_damage(99.0)
	await get_tree().create_timer(0.4).timeout
	check(came == [1] and arena.standing().size() == 2, "all of it fallen, the next one comes (%s, %d)" % [came, arena.standing().size()])
	check(door.is_closed and not MDSGameplay.truthy(kit.get_flag("arena")), "it isn't won yet")
	for en in arena.standing():
		en.health.take_damage(99.0)
	await physics_frames(4)
	check(arena.won and not door.is_closed and MDSGameplay.truthy(kit.get_flag("arena")), "the last one fallen, the doors open and it is won")
	game.load_room("Garden_02")
	await game.room_loaded
	game.load_room("Garden_01")
	await game.room_loaded
	await _put(900)
	arena = _node("Arena")
	check(arena.won and not arena.fighting and arena.get_node_or_null(^"Wave1") == null, "for good")
	kit.set_flag("arena", false)
	game.load_room("Garden_02")
	await game.room_loaded
	game.load_room("Garden_01")
	await game.room_loaded
	await _put(900)
	arena = _node("Arena")
	check(arena.fighting and arena.standing().size() == 1, "not won, it starts over when the room loads again")
