extends "res://tests/test_case.gd"
## Platform nodes with the real player over physics frames: it rides a moving platform without
## sliding off, a crumbling platform breaks after its shake and comes back once the player is
## clear, a timed platform follows its cycle, a falling platform drops after its delay, an elevator
## goes to a stop by name, a spring launches the player as high as its height (the arc
## MDSMovementConfig gives), and a conveyor carries the player at its speed. The room check
## reaches a top exit only through a moving platform or a spring.

var player: MDSPlayer
var level: Node2D
var host: SubViewport

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_room_objects()
	await _moving()
	await _crumbling()
	await _timed()
	await _falling()
	await _elevator()
	await _spring()
	await _conveyor()
	_room_check()

func _block(parent: Node, r: Rect2) -> StaticBody2D:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	b.add_child(cs)
	parent.add_child(b)
	return b

## A fresh level with a floor at y 500 and the player, plus [param node] (added before the player).
func _stage(node: Node2D, at: Vector2) -> void:
	if is_instance_valid(level):
		level.free()
	level = Node2D.new()
	level.name = "Level"
	add_child(level)
	_block(level, Rect2(-2000, 500, 6000, 100))
	if node:
		level.add_child(node)
	player = load(MDSPlayer.SCENE).instantiate()
	level.add_child(player)
	player.global_position = at
	await physics_frames(40)

## As [method _stage], without waiting for the player to land.
func _stage_no_wait(node: Node2D, at: Vector2) -> void:
	if is_instance_valid(level):
		level.free()
	level = Node2D.new()
	add_child(level)
	_block(level, Rect2(-2000, 500, 6000, 100))
	level.add_child(node)
	player = load(MDSPlayer.SCENE).instantiate()
	level.add_child(player)
	player.global_position = at

func _room_objects() -> void:
	var kinds := {"moving_platform": "MDSMovingPlatform", "crumbling_platform": "MDSCrumblingPlatform", "timed_platform": "MDSTimedPlatform", "falling_platform": "MDSFallingPlatform", "elevator": "MDSElevator", "spring": "MDSSpring", "conveyor": "MDSConveyor"}
	for k: String in kinds:
		check(MDSRoomObjects.GAMEPLAY_OBJECTS.get(k) == kinds[k], "the Gameplay Objects list has %s" % k)
		var n := MDSRoomObjects.gameplay_object(k, Vector2(100, 0), 500.0)
		check(n != null and n.get_script() != null and n.get_script().get_global_name() == kinds[k], "placing %s makes a %s" % [k, kinds[k]])
		if n:
			n.free()
	var m := MDSMovingPlatform.new()
	var e := MDSElevator.new()
	var sp := MDSSpring.new()
	check(MDSRoomCanvas.route_property(m) == &"points" and MDSRoomCanvas.route_property(e) == &"stops" and MDSRoomCanvas.route_property(sp) == &"", "the Room view drags a moving platform's points and an elevator's stops")
	check(MDSRoomCanvas.route_of(m) == m.points, "it reads the route as offsets from where it is placed")
	m.free()
	e.free()
	sp.free()

func _moving() -> void:
	var m := MDSMovingPlatform.new()
	m.position = Vector2(400, 380)
	m.points = PackedVector2Array([Vector2.ZERO, Vector2(400, 0)])
	m.speed = 120.0
	m.wait = 0.0
	m.start = MDSMovingPlatform.Start.ON_TOUCH
	await _stage(m, Vector2(400, 330))
	check(player.is_on_floor() and m.is_stood_on(), "the player stands on the moving platform")
	check(m.running, "standing on it starts an ON_TOUCH platform")
	var off0 := player.global_position.x - m.global_position.x
	await physics_frames(90)
	var moved := m.global_position.x - 400.0
	check(moved > 100.0, "it moved along its route (%d px)" % int(moved))
	check_near(player.global_position.x - m.global_position.x, off0, 3.0, "the player rides it without sliding")
	check(player.is_on_floor(), "and is still on it")
	var floors := m.room_check_floors()
	check(floors.size() >= 10, "the room check gets a floor all along its route (%d)" % floors.size())

func _crumbling() -> void:
	var c := MDSCrumblingPlatform.new()
	c.position = Vector2(400, 380)
	c.shake_time = 0.3
	c.respawn_time = 0.4
	var times := {}
	c.crumbled.connect(func() -> void: times.crumbled = Time.get_ticks_msec())
	c.restored.connect(func() -> void: times.restored = Time.get_ticks_msec())
	# Under it, on the floor, the player would hold it broken: stand clear before it comes back.
	_stage_no_wait(c, Vector2(400, 330))
	var shook := -1
	for i in 120:
		await physics_frames(1)
		if shook < 0 and c.state == MDSCrumblingPlatform.State.SHAKING:
			shook = i
		if times.has("crumbled") and not times.has("moved"):
			times.moved = true
			check(i - shook >= 15 and i - shook <= 22, "it breaks after its shake (%d frames)" % (i - shook))
			check(not c.solid, "broken, it can't be stood on")
			await physics_frames(10)
			player.global_position = Vector2(1500, 460)
	check(shook >= 0, "stood on, it starts to shake")
	check(times.has("restored") and c.solid and c.state == MDSCrumblingPlatform.State.WHOLE, "it comes back once the player is clear")

func _timed() -> void:
	var t := MDSTimedPlatform.new()
	t.position = Vector2(1200, 300)
	t.on_time = 0.4
	t.off_time = 0.4
	t.phase = 0.0
	await _stage(t, Vector2(0, 460))
	# 40 frames (0.67 s) in: in its off time.
	check(not t.solid, "a timed platform vanishes after its on time")
	await physics_frames(20)
	check(t.solid, "and comes back after its off time")
	var f := MDSTimedPlatform.new()
	f.condition = "flag:bridge"
	level.add_child(f)
	await physics_frames(20)
	check(not f.solid, "with a condition it is gone while unmet")

func _falling() -> void:
	var f := MDSFallingPlatform.new()
	f.position = Vector2(400, 300)
	f.delay = 0.2
	f.fall_distance = 120.0
	f.respawn_time = 0.3
	var low := 300.0
	var events: Array = []
	f.fell.connect(func() -> void: events.append("fell"))
	f.restored.connect(func() -> void: events.append("restored"))
	_stage_no_wait(f, Vector2(400, 250))
	for i in 150:
		await physics_frames(1)
		low = maxf(low, f.position.y)
		if events == ["fell"] and f.state == MDSFallingPlatform.State.GONE:
			player.global_position = Vector2(1500, 460)
	check(events.size() >= 1 and events[0] == "fell", "landed on, it falls (%s)" % [events])
	check(low >= 410.0, "down its fall distance (%d)" % int(low))
	check(events.has("restored") and f.position == Vector2(400, 300), "and is back in its place after a while")

func _elevator() -> void:
	var e := MDSElevator.new()
	e.position = Vector2(400, 480)
	e.stops = PackedVector2Array([Vector2.ZERO, Vector2(0, -200)])
	e.stop_names = PackedStringArray(["Bottom", "Top"])
	e.speed = 400.0
	e.one_way = false
	await _stage(e, Vector2(400, 420))
	var got: Array = []
	e.arrived.connect(func(i: int, n: String) -> void: got.append([i, n]))
	check(e.stop_index("Top") == 1 and e.stop_index("nowhere") == -1, "stops are found by name")
	check(e.go_to_stop("Top"), "it sets off for a named stop")
	await physics_frames(45)
	check(e.stop == 1 and e.position.is_equal_approx(Vector2(400, 280)), "it reaches the stop (%s)" % e.position)
	check(got == [[1, "Top"]], "and says so (%s)" % [got])
	check(player.global_position.y < 300.0, "carrying the player up (%d)" % int(player.global_position.y))
	check(level.get_children().filter(func(n: Node) -> bool: return n is MDSElevator.CallSwitch).size() == 2, "each stop has a call switch")

func _spring() -> void:
	var s := MDSSpring.new()
	s.position = Vector2(400, 500)
	s.height = 200.0
	await _stage(s, Vector2(150, 460))
	# Walk onto it.
	var top := 500.0 - s.size.y
	Input.action_press(&"move_right")
	var peak := INF
	var launched := []
	s.launched.connect(func(_b: Node2D) -> void: launched.append(true))
	for i in 120:
		await physics_frames(1)
		if not launched.is_empty():
			Input.action_release(&"move_right")
			peak = minf(peak, player.global_position.y + player.get_body_height() * 0.5)
	Input.action_release(&"move_right")
	check(not launched.is_empty(), "walking onto the spring launches the player (player at %s)" % player.global_position)
	check_near(top - peak, s.height, 12.0, "the player rises about its height above it")
	check_near(player.config.launch_velocity(200.0), sqrt(2.0 * player.config.gravity * 200.0), 0.01, "launch_velocity is the speed that rises that high")

func _conveyor() -> void:
	var c := MDSConveyor.new()
	c.position = Vector2(600, 488)
	c.size = Vector2(1200, 24)
	c.speed = 100.0
	await _stage(c, Vector2(400, 430))
	check(player.is_on_floor(), "the player stands on the conveyor")
	var x0 := player.global_position.x
	await physics_frames(60)
	check_near(player.global_position.x - x0, 100.0, 15.0, "it carries the player at its speed")
	c.running = false
	x0 = player.global_position.x
	await physics_frames(30)
	check_near(player.global_position.x - x0, 0.0, 2.0, "stopped, it carries nothing")
	level.queue_free()
	await get_tree().process_frame

## The test room of test_room_check without its stair: the top exit is out of reach until a
## moving platform or a spring is added.
func _room() -> Node2D:
	var room := Node2D.new()
	for r in [Rect2(-96, 576, 1344, 168), Rect2(-96, -96, 160, 552), Rect2(1088, -96, 160, 700), Rect2(-96, -96, 576, 160), Rect2(680, -96, 568, 160)]:
		var f := MDSFreeform.new()
		f.smooth = false
		f.points = rect_points(r)
		room.add_child(f)
	return room

func _climb_reported(extra: Node2D) -> bool:
	var room := _room()
	if extra:
		room.add_child(extra)
	var c := MDSRoomCheck.new()
	c.room_rects = [Rect2(0, 0, 1152, 648)]
	c.passages = [{"name": "left1", "pos": Vector2(0, 520), "side": "left"}, {"name": "top1", "pos": Vector2(576, 0), "side": "top"}]
	c.build_from_scene(room, host)
	c.run("Test")
	var out := c.issues.any(func(i: Dictionary) -> bool: return i.kind == "climb")
	c.free_proxy()
	room.free()
	return out

func _room_check() -> void:
	host = SubViewport.new()
	host.disable_3d = true
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.size = Vector2i(4, 4)
	add_child(host)
	check(_climb_reported(null), "without help the top exit is out of reach")
	var m := MDSMovingPlatform.new()
	m.position = Vector2(576, 520)
	m.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -400)])
	check(not _climb_reported(m), "a moving platform up to it makes the top exit reachable")
	var still := MDSMovingPlatform.new()
	still.position = Vector2(400, 520)
	still.points = PackedVector2Array([Vector2.ZERO, Vector2(200, 0)])
	check(_climb_reported(still), "one that only moves along the floor doesn't")
	var s := MDSSpring.new()
	s.position = Vector2(576, 576)
	s.height = 640.0
	check(not _climb_reported(s), "a spring under the hole launches the player out")
	var weak := MDSSpring.new()
	weak.position = Vector2(576, 576)
	weak.height = 100.0
	check(_climb_reported(weak), "a weak spring doesn't")
	var e := MDSElevator.new()
	e.position = Vector2(400, 568)
	e.stops = PackedVector2Array([Vector2.ZERO, Vector2(0, -440)])
	check(not _climb_reported(e), "an elevator up to it does too")
	host.queue_free()
