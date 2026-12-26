extends "res://tests/test_case.gd"
## MDSPendulum with its swing in DEPTH, and MDSInDepth: what swings out of the play plane toward the camera
## and back touches, hurts and can be held only as it goes by; a platform under it carries who stands on
## it, out there too; a hazard that hurts enemies as well. MDS 2.5D draws it all where it is.

const Fixture := preload("res://tests/game_fixture.gd")
const SCENE := "res://tests/tmp/depth_room.tscn"
const FLOOR := 576.0
const BELL := Vector2(500, FLOOR - 500)
const TOP := 340.0
const BODY := 420.0

var game: MDSWorldGame
var kit: MDSGameplay
var p: MDSPlayer
var view: MDS25DView
var bell: MDSPendulum
var body: MDSHazard
var top: MDSPlatform
var hold: MDSAnchorable

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_static_checks()
	Fixture.build()
	_make_scene()
	_add_objects()
	await _start()
	await _swings()
	await _near_only()
	await _rides()
	await _held()
	await _enemies()
	await _bounce()
	await _drawn()
	game.queue_free()
	await get_tree().process_frame

func _static_checks() -> void:
	var over := Node2D.new()
	var under := Node2D.new()
	var other := Node2D.new()
	over.add_child(under)
	var by := MDSInDepth.new(over)
	check(not MDSInDepth.moves(under) and MDSInDepth.depth_of(under) == 0.0, "what doesn't move in depth is in the play plane")
	by.put(50.0, 0.1)
	check(MDSInDepth.depth_of(under) == 50.0 and is_equal_approx(MDSInDepth.lean_of(under), 0.1) and not MDSInDepth.is_out(under), "what is under an object goes in depth with it")
	check(not MDSInDepth.apart(under, other), "near the play plane it can be touched")
	by.put(200.0, 0.1)
	check(by.out and MDSInDepth.is_out(under) and MDSInDepth.apart(under, other) and MDSInDepth.apart(other, under), "further out it can't")
	check(not MDSInDepth.apart(under, over), "but by what is out there with it")
	check(MDSInDepth.whole_of(under) == over and MDSInDepth.whole_of(other) == null, "what moves in depth is one whole with what is under it")
	check(not MDSInDepth.rides_on(other, under), "nobody rides on it yet")
	var hurts := MDSHazard.new()
	over.add_child(hurts)
	var whole := MDSInDepth.new(over)
	whole.put(80.0)
	check(not hurts.is_away(), "a hazard under it hurts as near as the rest is touched")
	hurts.depth_reach = 50.0
	whole.put(80.0)
	var before := hurts.is_away()
	whole.put(-49.0)
	check(before and not hurts.is_away() and not whole.out, "or only as near as it is told")
	over.free()
	other.free()
	var sideways := MDSPendulum.new()
	check(sideways.swing == MDSPendulum.Swing.SIDEWAYS, "a pendulum swings across the screen unless it is told otherwise")
	sideways.free()

func _make_scene() -> void:
	DirAccess.make_dir_recursive_absolute(TMP)
	var root := Node3D.new()
	root.name = "DepthRoom"
	var m := MeshInstance3D.new()
	m.name = "BellPart"
	var box := BoxMesh.new()
	box.size = Vector3(1.5, 3.4, 1.5)
	m.mesh = box
	m.position = Vector3(BELL.x, -(BELL.y + BODY), 0) / 64.0
	root.add_child(m)
	save_scene(root, SCENE)
	root.free()

func _place(root: Node, parent: Node, n: Node, n_name: String) -> Node:
	n.name = n_name
	parent.add_child(n)
	n.owner = root
	return n

func _add_objects() -> void:
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_room_value("Garden_01", MDS25DView.ROOM_SCENE_KEY, SCENE)
	world.save()
	var path := Fixture.DIR + "/garden_01.tscn"
	var root := (load(path) as PackedScene).instantiate() as Node2D
	root.get_node("Guard").free()
	var b := MDSPendulum.new()
	b.swing = MDSPendulum.Swing.DEPTH
	b.position = BELL
	b.angle = 40.0
	b.period = 2.0
	b.reach = 60.0
	_place(root, root, b, "Bell")
	var weight := MDSHazard.new()
	weight.mode = MDSHazard.Mode.DAMAGE
	weight.size = Vector2(96, 100)
	weight.position = Vector2(0, BODY)
	weight.hurts_enemies = true
	weight.enemy_damage = 3
	_place(root, b, weight, "Body")
	var look := MDS25DObject.new()
	look.part = "BellPart"
	look.floor_shadow = 2.0
	_place(root, weight, look, "Look")
	var plank := MDSPlatform.new()
	plank.size = Vector2(110, 12)
	plank.position = Vector2(0, TOP)
	_place(root, b, plank, "Top")
	var a := MDSAnchorable.new()
	a.position = Vector2(0, TOP)
	a.reach = 900.0
	_place(root, b, a, "Hold")
	save_scene(root, path)
	root.free()
	load_fresh(path)

func _start() -> void:
	game = Fixture.make_game()
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	game.remove_child(game.player)
	game.player.free()
	p = load(MDSPlayer.SCENE).instantiate()
	game.add_child(p)
	game.player = p
	view = MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await physics_frames(3)
	bell = game.room_node.get_node("Bell")
	body = bell.get_node("Body")
	top = bell.get_node("Top")
	hold = bell.get_node("Hold")

func _put(x: float, y := FLOOR - 31.0) -> void:
	p.global_position = Vector2(x, y)
	p.velocity = Vector2.ZERO
	await physics_frames(3)

## Puts the bell [param part] of its way through its swing (0: by the player, going out; 0.25: out).
func _swing_to(part: float) -> void:
	bell.clock = part * bell.period
	await physics_frames(2)

func _is_solid() -> bool:
	return not (top.get_node(^"Shape") as CollisionShape2D).disabled

func _swings() -> void:
	await _put(60)
	var sides := {}
	var far := 0.0
	var high := INF
	var worst := 0.0
	var turned: Array = []
	var passed: Array = []
	bell.turned.connect(func(s: int) -> void: turned.append(s))
	bell.passed.connect(func(s: int) -> void: passed.append(s))
	for i in 130:
		await get_tree().physics_frame
		var deep := MDSInDepth.depth_of(body)
		sides[signf(deep)] = true
		far = maxf(far, absf(deep))
		high = minf(high, body.position.y)
		worst = maxf(worst, absf(Vector2(body.position.y, deep).length() - BODY) + absf(body.position.x) + absf(body.rotation))
	check(sides.has(1.0) and sides.has(-1.0) and absf(far - BODY * sin(deg_to_rad(40.0))) < 4.0, "it swings out and in, as far as it says (%.0f px)" % far)
	check(absf(high - BODY * cos(deg_to_rad(40.0))) < 2.0, "rising to both ends (%.0f px)" % high)
	check(worst < 0.1, "on the screen it only goes up and down (%.2f)" % worst)
	check(turned.size() >= 2 and turned.has(1) and turned.has(-1) and passed.size() >= 2 and passed.has(1) and passed.has(-1), "it tells every time it turns and goes by (%s, %s)" % [turned, passed])

func _near_only() -> void:
	await _swing_to(0.25)
	check(top.is_away() and not _is_solid() and not body.hitbox.active, "out toward the camera it is neither solid nor does it hurt")
	check(MDSInDepth.depth_of(top) > 200.0 and is_equal_approx(top.depth, MDSInDepth.depth_of(top)), "its platform knows how far out it is (%.0f px)" % top.depth)
	var life: int = p.health.current
	bell.set_physics_process(false)
	await _put(BELL.x)
	await physics_frames(6)
	check(p.health.current == life, "who stands where it goes by isn't touched while it is out")
	bell.set_physics_process(true)
	await _put(60)
	await _swing_to(0.0)
	check(not top.is_away() and _is_solid() and body.hitbox.active, "as it goes by it does both")
	await _put(BELL.x)
	await _swing_to(0.98)
	await physics_frames(6)
	check(p.health.current == life - 1, "who stands in its way then is hit (%d of %d)" % [p.health.current, life])
	p.heal_full()
	await _put(60)

func _rides() -> void:
	await _put(60)
	await _swing_to(0.9)
	p.global_position = Vector2(BELL.x, BELL.y + TOP - 80.0)
	p.velocity = Vector2.ZERO
	var on := false
	for i in 40:
		await get_tree().physics_frame
		if top.riders.has(p):
			on = true
			break
	check(on, "it can be boarded as it goes by")
	var out := 0.0
	var worst := 0.0
	var up := INF
	var life: int = p.health.current
	for i in 120:
		await get_tree().physics_frame
		await get_tree().process_frame
		out = maxf(out, absf(MDSInDepth.depth_of(p)))
		worst = maxf(worst, absf(MDSInDepth.depth_of(p) - top.depth))
		up = minf(up, p.global_position.y)
	check(top.riders.has(p) and out > 200.0, "who stands on it goes out with it (%.0f px)" % out)
	check(worst < 0.01, "just as far as it does")
	check(up < BELL.y + TOP * cos(deg_to_rad(40.0)) - 25.0, "and up (%.0f)" % up)
	check(p.health.current == life, "and is hurt by nothing of it")
	# A jump on the spot lands on it again, though it is out by then.
	await _swing_to(0.1)
	p.buffer.press("jump")
	var jumped := false
	for i in 50:
		await get_tree().physics_frame
		jumped = jumped or not p.is_on_floor()
	check(jumped and top.riders.has(p) and p.is_on_floor() and p.global_position.y < BELL.y + TOP, "a jump on the spot lands on it again")
	# Off to the side: back in the play plane.
	await _swing_to(0.2)
	p.global_position.x += 140.0
	await physics_frames(3)
	check(not top.riders.has(p) and MDSInDepth.depth_of(p) == 0.0 and MDSInDepth.carrier_of(p) == 0, "who leaves it is in the play plane again")
	check(top.is_away() and not _is_solid(), "and out there it is solid no more")
	await _put(60)

func _press() -> void:
	p.buffer.press("anchor")
	await physics_frames(2)

func _held() -> void:
	game.grant_ability("time_anchor")
	p.powers.anchor_time = 0.6
	await _put(300)
	await _swing_to(0.25)
	check(not hold.can_hold() and not hold.marked, "out there it can't be held")
	await _press()
	check(not hold.is_held(), "not by trying either")
	await physics_frames(20)
	await _swing_to(0.99)
	check(hold.can_hold() and hold.marked, "as it goes by it can")
	await _press()
	check(hold.is_held(), "and is")
	var life: int = p.health.current
	p.global_position = Vector2(BELL.x, top.global_position.y - 60.0)
	p.velocity = Vector2.ZERO
	await physics_frames(16)
	check(p.is_on_floor() and top.riders.has(p) and p.health.current == life, "held, it is a step that hurts nobody")
	check(is_equal_approx(MDSInDepth.depth_of(p), top.depth), "where it stands still")
	for i in 60:
		if not hold.is_held():
			break
		await get_tree().physics_frame
	await _swing_to(0.25)
	check(not hold.is_held() and top.riders.has(p) and top.depth > 200.0, "let go it carries them on")
	check(hold.can_hold(), "who rides on it can hold it out there")
	var lamp := Node2D.new()
	var next := MDSAnchorable.new()
	next.reach = 2000.0
	lamp.add_child(next)
	game.room_node.add_child(lamp)
	var far := p.global_position.distance_to(hold.global_position)
	lamp.global_position = p.global_position + Vector2(far * 1.4 * p.facing, 0)
	check(hold.is_stood_on() and not next.is_stood_on() and MDSAnchorable.nearest(get_tree(), p.global_position, 320.0, p.facing) == next, "but from it they reach for the next thing first")
	lamp.global_position = p.global_position + Vector2(far * 1.8 * p.facing, 0)
	check(MDSAnchorable.nearest(get_tree(), p.global_position, 320.0, p.facing) == hold, "unless that is much further")
	lamp.free()
	await _press()
	var at := top.depth
	await physics_frames(10)
	check(hold.is_held() and is_equal_approx(top.depth, at) and p.is_on_floor(), "and it stops there")
	p.powers.lift_anchor()
	await _put(60)

func _enemies() -> void:
	var foe := MDSWalker.new()
	foe.patrol_speed = 0.0
	foe.position = Vector2(BELL.x, FLOOR - 30.0)
	game.room_node.add_child(foe)
	await _swing_to(0.25)
	bell.set_physics_process(false)
	await physics_frames(8)
	foe.health.set_max(50, true)
	foe.global_position.x = BELL.x
	await physics_frames(4)
	check(foe.health.current == 50, "an enemy under it is safe while it is out")
	bell.set_physics_process(true)
	await _swing_to(0.88)
	var hits := 0
	var had: int = foe.health.current
	for i in 30:
		foe.global_position.x = BELL.x
		await get_tree().physics_frame
		if foe.health.current != had:
			hits += 1
			had = foe.health.current
	check(hits == 1 and foe.health.current == 47, "as it goes by it hits the enemy once, harder than the player (%d hits, %d left)" % [hits, foe.health.current])
	foe.queue_free()
	var plain := MDSHitbox.make(MDSHitbox.Team.HAZARD, Vector2(10, 10))
	check(plain.hits_team(MDSHurtbox.Team.PLAYER) and not plain.hits_team(MDSHurtbox.Team.ENEMY), "a hazard hurts no enemies unless it is told to")
	plain.hits_enemies = true
	check(plain.hits_team(MDSHurtbox.Team.ENEMY) and not plain.hits_team(MDSHurtbox.Team.NEUTRAL), "then enemies, not switches and walls")
	plain.free()

## The player's down attack finds something to bounce off.
func _bounce() -> void:
	var c: MDSAttackController = p.attacks
	c.current = MDSAttackData.make("down", 1, [])
	c.current.direction = MDSAttackData.Direction.DOWN
	c.hitbox.get_rect_shape().size = Vector2(60, 60)
	c.hitbox.monitoring = true
	bell.set_physics_process(false)
	var finds := func(away: bool, bounces: bool) -> bool:
		body.set_meta(MDSInDepth.OUT, away)
		body.set_meta(MDSInDepth.DEPTH, 300.0 if away else 0.0)
		body.hitbox.pogo = bounces
		p.global_position = body.global_position
		p.velocity = Vector2.ZERO
		await physics_frames(3)
		p.global_position = body.global_position
		c._bounced = false
		c.current.direction = MDSAttackData.Direction.DOWN
		c.hitbox.monitoring = true
		await physics_frames(1)
		return c._hits_hazard()
	p.health.invulnerable = true
	check(await finds.call(false, true), "a down attack bounces off it as it goes by")
	check(not await finds.call(true, true), "not while it is out there")
	check(not await finds.call(false, false), "nor when it is told not to let it")
	p.health.invulnerable = false
	c.current = null
	c.hitbox.monitoring = false
	bell.set_physics_process(true)
	p.heal_full()
	await _put(60)

## Lets the view look at it for a while.
func _look(look: MDS25DObject) -> void:
	var left := 0.6
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		# A window of its own size: a headless one is tiny.
		view.camera.sync_to(Transform2D(0.0, Vector2(576, 400) - p.global_position), Vector2(1152, 648))
		look.sync()

func _drawn() -> void:
	var look: MDS25DObject = body.get_node("Look")
	var part := (view.rooms.get("Garden_01") as Node3D).get_node(^"BellPart") as MeshInstance3D
	var model: MDS25DModel
	for c in p.get_children():
		if c is MDS25DModel:
			model = c
	check(model != null, "the player has a 3D model")
	view.camera.follow = false
	for at: float in [0.0, 0.12, 0.25, 0.6, 0.75]:
		await _swing_to(at)
		look.sync()
		var want := Vector3(BELL.x, -body.global_position.y, MDSInDepth.depth_of(body)) / 64.0
		var rope := (Vector3(BELL.x, -BELL.y, 0) / 64.0 - want).normalized()
		check(part.global_position.distance_to(want) < 0.02 and part.global_basis.y.normalized().dot(rope) > 0.9999, "at %.2f of its swing the part is where the bell is, hanging from its pivot (%.3f m off)" % [at, part.global_position.distance_to(want)])
	# Its shadow on the floor: small and faint out there, there in full as it goes by.
	await _put(1000)
	await _swing_to(0.25)
	look.sync()
	var shadow := look._shadow
	check(shadow != null and shadow.visible and absf(shadow.global_position.y + FLOOR / 64.0 - 0.05) < 0.01, "it casts a shadow on the floor under it")
	var small := shadow.global_basis.x.length()
	var faint := shadow.transparency
	check(shadow.global_position.z <= look.floor_edges.y and shadow.global_position.z > 0.0, "which stays on the floor (%.2f)" % shadow.global_position.z)
	await _swing_to(0.0)
	look.sync()
	check(shadow.global_basis.x.length() > small * 1.2 and shadow.transparency < faint, "and grows and darkens as it comes (%.2f to %.2f m)" % [small, shadow.global_basis.x.length()])
	# Between the camera and the player it is see-through.
	await _look(look)
	check(is_zero_approx(part.transparency), "it is solid to look at")
	await _put(BELL.x)
	await _swing_to(0.2)
	bell.set_physics_process(false)
	await _look(look)
	check(part.transparency > 0.5, "in front of the player it is see-through (%.2f)" % part.transparency)
	await _put(1050)
	await _look(look)
	check(is_zero_approx(part.transparency), "beside them it isn't (%.2f)" % part.transparency)
	bell.set_physics_process(true)
	# The model goes out with it.
	await _swing_to(0.93)
	p.global_position = Vector2(BELL.x, BELL.y + TOP - 60.0)
	p.velocity = Vector2.ZERO
	for i in 40:
		await get_tree().physics_frame
		if top.riders.has(p):
			break
	model.sync(1.0)
	await _swing_to(0.25)
	model.sync(0.016)
	check(top.riders.has(p) and absf(model.get_depth() - top.depth / 64.0) < 0.01 and absf(model.instance.global_position.z - top.depth / 64.0) < 0.02, "who rides on it is drawn out there (%.2f of %.2f m)" % [model.instance.global_position.z, top.depth / 64.0])
	check(model.instance.global_basis.y.normalized().dot(part.global_basis.y.normalized()) > 0.9999 and model.instance.global_basis.y.normalized().dot(Vector3.UP) < 0.8, "leaning as it does")
	await _look(look)
	check(MDSInDepth.rides_on(p, body) and is_zero_approx(part.transparency), "and it isn't see-through under them (%.2f)" % part.transparency)
	await _swing_to(0.25)
	model.sync(1.0)
	p.global_position.x += 200.0
	await physics_frames(2)
	model.sync(0.1)
	var after := model.get_depth()
	model.sync(1.0)
	check(after > 0.2 and after < top.depth / 64.0 and is_zero_approx(model.get_depth()), "and comes back into the play plane after leaving it, not at once (%.2f m)" % after)
	check(model.instance.global_basis.y.normalized().dot(Vector3.UP) > 0.9999, "upright")
	# What it hangs from moves and turns: the part goes along.
	bell.set_physics_process(false)
	look.sync()
	var was := part.global_position
	var from := body.global_position
	var stood := bell.transform
	bell.position += Vector2(96, -32)
	bell.rotation = 0.5
	look.sync()
	var went := body.global_position - from
	check((part.global_position - was).distance_to(Vector3(went.x, -went.y, 0) / 64.0) < 0.02, "moved with its parent, the part is where it is (%s)" % (part.global_position - was))
	bell.transform = stood
	look.sync()
	bell.set_physics_process(true)
