extends "res://tests/test_case.gd"
## Enemy pathfinding: a room's navigation built from its collision (MDSRoomNavigation, from the
## solids MDSRoomCheck copies), enemies steering along it (MDSEnemy.steer_toward): a flyer gets home
## around a wall it would be stuck against flying straight, a walker steps off a ledge to reach the
## player below, and MDSWorldGame gives rooms with enemies their navigation when they load.

const WALL_GAP_TOP := 520.0

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_solids()
	_slivers()
	await _steering()
	await _flyer_around_wall(true)
	await _flyer_around_wall(false)
	await _walker_off_ledge(true)
	await _walker_off_ledge(false)
	await _world_game_adds_it()

## A room 1200 x 700: walls all round, a wall in the middle from the ceiling down to 120 px above
## the floor, and (when [param ledge]) a raised block on the left, 240 px high.
func _room(ledge := false) -> Node2D:
	var room := Node2D.new()
	room.name = "Room"
	var rects: Array[Rect2] = [Rect2(0, 640, 1200, 60), Rect2(0, 0, 1200, 40), Rect2(0, 0, 40, 700), Rect2(1160, 0, 40, 700), Rect2(580, 40, 40, WALL_GAP_TOP - 40)]
	if ledge:
		rects = [Rect2(0, 640, 1200, 60), Rect2(0, 0, 1200, 40), Rect2(0, 0, 40, 700), Rect2(1160, 0, 40, 700), Rect2(40, 400, 460, 240)]
	for i in rects.size():
		var body := StaticBody2D.new()
		body.name = "Solid%d" % i
		body.collision_layer = MDSGameplaySetup.bit("world")
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rects[i].size
		cs.shape = shape
		cs.position = rects[i].get_center()
		body.add_child(cs)
		room.add_child(body)
	return room

func _solids() -> void:
	var room := _room()
	var polys := MDSRoomCheck.new().solid_polygons(room)
	var wall := false
	for p in polys:
		if MDSGeometry.bounds(p).is_equal_approx(Rect2(580, 40, 40, WALL_GAP_TOP - 40)):
			wall = true
	check(polys.size() == 5 and wall, "the room's solids are the static bodies' shapes, in the room's coordinates")
	room.free()

## The bake can leave slivers a hundredth of a pixel wide between two polygons.
func _slivers() -> void:
	var nav := NavigationPolygon.new()
	nav.vertices = PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 100), Vector2(100.01, 0), Vector2(200, 0), Vector2(200, 100)])
	nav.add_polygon(PackedInt32Array([0, 1, 2]))
	nav.add_polygon(PackedInt32Array([1, 3, 2]))
	nav.add_polygon(PackedInt32Array([3, 4, 5, 2]))
	MDSRoomNavigation._weld(nav)
	var shared := 0
	if nav.get_polygon_count() == 2:
		for v in nav.get_polygon(0):
			if nav.get_polygon(1).has(v):
				shared += 1
	check(nav.get_polygon_count() == 2 and shared == 2, "a sliver in the navigation is closed up, and what is on either side of it is joined")

func _with_navigation(room: Node2D) -> MDSRoomNavigation:
	var nav := MDSRoomNavigation.ensure(room)
	add_child(room)
	return nav

func _steering() -> void:
	var room := _room()
	var nav := _with_navigation(room)
	await physics_frames(10)
	check(nav.navigation_polygon != null and nav.navigation_polygon.get_polygon_count() > 0, "the room's open space becomes navigation")
	var map := room.get_world_2d().navigation_map
	var path := NavigationServer2D.map_get_path(map, Vector2(300, 300), Vector2(900, 300), true)
	var under := false
	for p in path:
		if p.y > WALL_GAP_TOP and p.x > 540.0 and p.x < 660.0:
			under = true
	check(path.size() >= 3 and under, "a path from one side of the wall to the other goes through the gap under it")
	var e := MDSFlyer.new()
	e.position = Vector2(300, 300)
	room.add_child(e)
	await physics_frames(2)
	e.steer_toward(Vector2(900, 300))
	await physics_frames(2)
	var dir := e.steer_toward(Vector2(900, 300))
	check(dir.y > 0.5, "an enemy steers down toward the gap, not straight at the wall (%s)" % dir)
	e.use_navigation = false
	check(e.steer_toward(Vector2(900, 300)).is_equal_approx((Vector2(900, 300) - e.global_position).normalized()), "without navigation it heads straight on")
	room.queue_free()
	await physics_frames(2)

func _flyer_around_wall(navigate: bool) -> void:
	var room := _room()
	if navigate:
		_with_navigation(room)
	else:
		add_child(room)
	var f := MDSFlyer.new()
	f.hover_speed = 200.0
	f.use_navigation = navigate
	f.position = Vector2(300, 300)
	room.add_child(f)
	await physics_frames(3)
	f.home = Vector2(900, 300)
	f.machine.force(&"Return")
	var best := INF
	for i in 180:
		await get_tree().physics_frame
		best = minf(best, f.global_position.distance_to(f.home))
	if navigate:
		check(best < 24.0 and f.global_position.x > 620.0, "a flyer gets home around the wall along the room's navigation (closest %.0f px)" % best)
	else:
		check(f.global_position.x < 580.0, "without navigation it stays stuck against the wall, as before")
	room.queue_free()
	await physics_frames(2)

func _player_at(room: Node2D, pos: Vector2) -> CharacterBody2D:
	var p := CharacterBody2D.new()
	p.name = "Player"
	p.add_to_group(&"player")
	p.collision_layer = MDSGameplaySetup.bit("player")
	p.collision_mask = 0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(32, 64)
	cs.shape = shape
	p.add_child(cs)
	p.position = pos
	room.add_child(p)
	return p

func _walker_off_ledge(navigate: bool) -> void:
	var room := _room(true)
	if navigate:
		_with_navigation(room)
	else:
		add_child(room)
	var player := _player_at(room, Vector2(820, 608))
	var w := MDSWalker.new()
	w.use_navigation = navigate
	w.facing = 1
	w.position = Vector2(300, 380)
	room.add_child(w)
	await physics_frames(3)
	w.detector.sight_range = 1000.0
	w.detector.needs_line_of_sight = false
	w.machine.force(&"Chase")
	var best := INF
	for i in 240:
		await get_tree().physics_frame
		best = minf(best, w.global_position.distance_to(player.global_position))
	if navigate:
		check(best < w.attack_range + 10.0, "a walker steps off the ledge and reaches the player below (closest %.0f px)" % best)
	else:
		check(w.global_position.y < 400.0, "without navigation it stops at the ledge, as before")
	room.queue_free()
	await physics_frames(2)

func _world_game_adds_it() -> void:
	var game := MDSWorldGame.new()
	var plain := _room()
	var fighting := _room()
	fighting.add_child(MDSWalker.new())
	var own := _room()
	own.add_child(MDSWalker.new())
	var mine := MDSRoomNavigation.new()
	mine.name = "Mine"
	own.add_child(mine)
	game._add_navigation(plain)
	game._add_navigation(fighting)
	game._add_navigation(own)
	check(not plain.has_node(^"Navigation"), "a room without enemies gets no navigation")
	check(fighting.get_node_or_null(^"Navigation") is MDSRoomNavigation, "a room with enemies gets navigation when it loads")
	check(not own.has_node(^"Navigation") and own.has_node(^"Mine"), "a room with its own navigation keeps it")
	game.room_navigation = false
	var off := _room()
	off.add_child(MDSWalker.new())
	game._add_navigation(off)
	check(not off.has_node(^"Navigation"), "room_navigation off adds none")
	for n: Node in [plain, fighting, own, off, game]:
		n.free()
