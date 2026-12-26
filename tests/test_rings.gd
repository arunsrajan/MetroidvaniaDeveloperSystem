extends "res://tests/test_case.gd"
## An area that is a ring ([method MDSWorld.get_area_ring]): it closes on itself, so the player walks
## over its edge and in at the other one, the rooms there loaded beside; in 2D the view changes there,
## in MDS 2.5D the ring stands as one and the view goes on. With it the area's own light
## ([MDS25DLook]), what stands behind it ([constant MDS25DView.BACKDROP_KEY]), rooms put along other
## bends without being built again, and parts of a room that move along the bend.

const DIR := "res://tests/tmp/rings"
const WORLD := DIR + "/rings.mdsworld.json"
const W := 1000.0
const LEFT := -1000.0
const ROUND := 4000.0

var world: MDSWorld
var game: MDSWorldGame
var player: CharacterBody2D
var rc: MDSRoomCamera

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_world()
	_shape()
	_mapping()
	_looks()
	await _dock()
	await _flat()
	await _round()

func _shape() -> void:
	check(world.get_area_ring("Walk") == Vector2(LEFT, ROUND), "a ring goes from its first room to its last (%s)" % world.get_area_ring("Walk"))
	check(world.get_area_ring("Below") == Vector2.ZERO, "an area is none unless it says so")
	world.set_area_value("Below", "ring", {"x": 5, "width": 700})
	check(world.get_area_ring("Below") == Vector2(5, 700), "it can say where, and how wide")
	world.set_area_value("Below", "ring", null)
	check(is_zero_approx(world.ring_shift("R0", LEFT + 1.0)) and is_equal_approx(world.ring_shift("R0", LEFT - 1.0), ROUND) and is_equal_approx(world.ring_shift("R3", LEFT + ROUND), -ROUND), "past an edge, the map goes on at the other")
	check(is_zero_approx(world.ring_shift("Under", LEFT - 1.0)), "not where there is no ring")
	check(MDSAreaTools.rooms_touch(world, "R0", "R3", Vector2(-ROUND, 0)) and not MDSAreaTools.rooms_touch(world, "R0", "R3"), "its first room and its last touch over the edge")

func _mapping() -> void:
	var map := MDS25DMapping.new(64.0)
	map.set_ring(LEFT, ROUND)
	var r := map.ring_radius(ROUND)
	var a := map.to_world(Vector2(LEFT, 100))
	var b := map.to_world(Vector2(LEFT + ROUND, 100))
	check(a.distance_to(b) < 0.001, "in 3D its edges are one place (%.4f m)" % a.distance_to(b))
	var half := map.to_world(Vector2(LEFT + ROUND * 0.5, 100))
	check_near(a.distance_to(half), r * 2.0, 0.001, "half way round is straight across")
	check((half - a).normalized().dot(-map.normal_at(LEFT)) > 0.999, "...behind the play plane: the camera is outside")
	check(map.to_world(Vector2(LEFT - 300, 0)).distance_to(map.to_world(Vector2(LEFT + ROUND - 300, 0))) < 0.001, "it goes on over its edges")
	map.set_ring(0.0, 0.0)
	check(not map.has_bends(), "no width: straight")

func _looks() -> void:
	var look := MDS25DLook.read({"sun_color": "#ff0000", "sun_energy": 2, "nonsense": 4, "fog": "no colour", "glow": null})
	check(look == {"sun_color": Color.RED, "sun_energy": 2.0}, "a look is read, what is none of it left out (%s)" % look)
	check(Array(MDS25DLook.wrong_keys({"sky": "#fff", "nonsense": 1, "fog": "no colour"})) == ["nonsense", "fog"], "and named")
	var mid := MDS25DLook.mix(MDS25DLook.KEYS, MDS25DLook.KEYS.merged({"sun_energy": 3.1, "sun_side": 325.0}, true), 0.5)
	check_near(mid.sun_energy, 2.1, 0.001, "half way between two looks")
	check_near(mid.sun_side, -35.0, 0.01, "the sun goes the short way round")

## The 2.5D dock shows a room of a ring curved, as the game does: before, what stands in it and the
## collision over it lay straight beside its curved 3D scene, and the view of its far end was empty.
func _dock() -> void:
	var pv := MDS25DPreview.new()
	add_child(pv)
	var room: Node2D = load(world.get_scene_path("R0")).instantiate()
	pv.read_world(world)
	pv.show_room(room)
	pv.rebuild()
	check_near(pv.ring_width(), ROUND, 0.01, "the dock knows the ring")
	var want := MDS25DMapping.new(pv.mapping.ppm)
	want.set_ring(0.0, ROUND)
	check(pv.mapping.to_world(Vector2(W, 0)).distance_to(want.to_world(Vector2(W, 0))) < 0.001 and is_equal_approx(wrapf(pv.mapping.heading_at(0.0), -PI, PI), 0.0), "the room's far end is on the curve, its near one faces the view")
	check(not pv._make.visible, "no collision is made from a curved scene as if it were straight")
	var under: Node2D = load(world.get_scene_path("Under")).instantiate()
	pv.show_room(under)
	pv.rebuild()
	check(not pv.mapping.has_bends(), "a room of another area is straight")
	pv.queue_free()
	room.free()
	under.free()
	await get_tree().process_frame

# --- In the game ------------------------------------------------------------------------------------

func _start(room: String) -> void:
	game = MDSWorldGame.new()
	game.world_file = WORLD
	game.save_file = ""
	game.exploration_file = ""
	game.gate_cooldown = 0.0
	game.fade_time = 0.0
	game.stream_rooms = true
	game.depth_25d = 1
	game.starting_room = room
	player = CharacterBody2D.new()
	player.name = "Player"
	player.add_to_group(&"player", true)
	var cs := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(32, 64)
	cs.shape = box
	player.add_child(cs)
	var script := GDScript.new()
	script.source_code = "extends CharacterBody2D\nvar run := 0.0\nfunc _physics_process(delta: float) -> void:\n\tvelocity.x = run\n\tvelocity.y = minf(velocity.y + 980.0 * delta, 900.0)\n\tmove_and_slide()\n"
	script.reload()
	player.set_script(script)
	game.add_child(player)
	game.player = player
	rc = MDSRoomCamera.new()
	rc.use_world_settings = false
	rc.target = player
	game.add_child(rc)
	game.room_camera = rc

## Walks until in [param room] (or 5 seconds): what it saw on the way.
func _walk(run: float, room: String, view: MDS25DView = null) -> Dictionary:
	var out := {"held": 0, "by": Vector2.ZERO, "worst": 0.0, "turn": 0.0}
	var crossed := func(by: Vector2) -> void: out.by += by
	game.ring_crossed.connect(crossed)
	player.set(&"run", run)
	var was := Transform3D.IDENTITY
	var stood := Vector3.INF
	for i in 300:
		await get_tree().physics_frame
		out.held += int(game.changing_room)
		if view:
			view.camera.sync()
			var cam := view.camera.transform
			var at := view.to_world(player.global_position)
			if stood != Vector3.INF:
				out.worst = maxf(out.worst, at.distance_to(stood))
				out.turn = maxf(out.turn, rad_to_deg(cam.basis.z.angle_to(was.basis.z)))
			was = cam
			stood = at
		if game.current_room == room and i > 20:
			break
	player.set(&"run", 0.0)
	game.ring_crossed.disconnect(crossed)
	return out

func _flat() -> void:
	_start("R0")
	add_child(game)
	await _until_ready()
	var around: Array = game.streamed.keys()
	around.sort()
	check(around == ["R1", "R3", "Under"], "in its first room, its last is loaded beside it too (%s)" % [around])
	check(game.get_camera_bounds().position.x == LEFT, "in 2D the view ends at the edge (%s)" % game.get_camera_bounds())
	player.global_position = Vector2(LEFT + 60, 560)
	await get_tree().physics_frame
	var saw := await _walk(-500.0, "R3")
	check(game.current_room == "R3" and player.global_position.x > LEFT + ROUND - 200.0, "walking on over the edge comes in at the other (%s, %.0f)" % [game.current_room, player.global_position.x])
	check(saw.by == Vector2(ROUND, 0) and saw.held == 0, "never held (%s)" % saw)
	await get_tree().process_frame
	check(rc.camera.get_screen_center_position().x > LEFT + ROUND - W, "and the view is there at once (%.0f)" % rc.camera.get_screen_center_position().x)
	game.queue_free()
	await get_tree().process_frame

func _round() -> void:
	_start("Under")
	var view := MDS25DView.new()
	view.name = "View25D"
	view.background_3d = false
	game.add_child(view)
	add_child(game)
	await _until_ready()
	check(game.draws_rings, "MDS 2.5D draws rings")
	check(not view.mapping.has_bends() and view.backdrop() == null, "below it the play plane is straight, with nothing behind")
	var plain := view.current_look()
	check(view.rooms.has("R0") and view.rooms.has("Under"), "the room over it shows")
	var r0: Node3D = view.rooms.get("R0")
	var straight := r0.transform if r0 else Transform3D.IDENTITY
	var sun: DirectionalLight3D = view._sun
	check(sun and is_equal_approx(sun.light_energy, view.sun_energy), "lit as the view says")
	# Up into the ring.
	player.global_position = Vector2(LEFT + 500, 560)
	player.velocity = Vector2.ZERO
	for i in 60:
		await get_tree().physics_frame
		if game.current_room == "R0":
			break
	await _until_ready()
	check(game.current_room == "R0" and view.mapping.has_bends(), "in the ring the play plane goes round")
	check(view.rooms.get("R0") == r0 and not r0.transform.is_equal_approx(straight), "a room's own 3D scene is put along it, not made again")
	check(r0.transform.is_equal_approx(view.mapping.place_at(world.get_origin("R0"))), "where it belongs")
	check(is_instance_valid(view.rooms.get("Under")), "the rooms around go on showing")
	check(view.rooms.has("R3"), "with those over the edge")
	var back := view.backdrop()
	check(back != null and back.transform.is_equal_approx(view.mapping.place_at(Vector2(LEFT, 0), -2.0)), "what stands behind the area is there")
	check(back and (back.get_node(^"Tower") as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "casting no shadow on it")
	await get_tree().create_timer(0.5).timeout
	check(is_equal_approx(sun.light_energy, 2.5) and sun.light_color.is_equal_approx(Color.RED), "the area's own light has come (%.2f)" % sun.light_energy)
	check(view._env.environment.fog_enabled and is_equal_approx(view._env.environment.fog_density, 0.01), "and its fog")
	check(game.get_camera_bounds().position.x == LEFT - W, "the view looks over the edge (%s)" % game.get_camera_bounds())
	# Over the edge: in 3D nothing jumps.
	player.global_position = Vector2(LEFT + 120, 560)
	for i in 40:
		await get_tree().process_frame
	var saw := await _walk(-500.0, "R3", view)
	check(game.current_room == "R3" and saw.by == Vector2(ROUND, 0), "over the edge into its last room (%s)" % saw)
	check(saw.worst < 0.4 and saw.turn < 3.0, "nothing jumps: the player goes %.2f m a frame at most, the view turns %.2f degrees" % [saw.worst, saw.turn])
	await _until_ready()
	var heading := view.mapping.heading_at(rc.camera.get_screen_center_position().x)
	check(absf(angle_difference(sun.rotation.y, heading + deg_to_rad(view.sun_angles.y))) < 0.05, "the sun turns with the view")
	# A platform that is a part of the room's scene goes along the bend.
	var lift: MDSPlatform = game.room_node.get_node(^"Lift")
	var shown: Node3D = (view.rooms.get("R3") as Node3D).get_node(^"LiftPart")
	var part: MDS25DObject = lift.get_node(^"Object25D")
	part.sync()
	var before := shown.global_transform
	check(before.origin.distance_to(view.to_world(lift.global_position)) < 0.02, "a part stands on its platform (%.3f m off)" % before.origin.distance_to(view.to_world(lift.global_position)))
	lift.position += Vector2(-400, -128)
	part.sync()
	check(shown.global_position.distance_to(view.to_world(lift.global_position)) < 0.02, "and goes with it round the bend (%.3f m off)" % shown.global_position.distance_to(view.to_world(lift.global_position)))
	check(shown.global_basis.z.normalized().dot(view.mapping.normal_at(lift.global_position.x)) > 0.999, "turning")
	# Out of the play plane too, leaning (a pendulum that swings toward the camera).
	var deep := MDSInDepth.new(lift)
	deep.put(192.0, -0.4)
	part.sync()
	var out := view.mapping.normal_at(lift.global_position.x)
	check(shown.global_position.distance_to(view.to_world(lift.global_position, 3.0)) < 0.02, "and out of the play plane, straight toward the camera there (%.3f m off)" % shown.global_position.distance_to(view.to_world(lift.global_position, 3.0)))
	check(absf(shown.global_basis.y.normalized().dot(out) - sin(-0.4)) < 0.001 and absf(shown.global_basis.y.normalized().dot(Vector3.UP) - cos(0.4)) < 0.001, "leaning away from it")
	deep.put(0.0)
	part.sync()
	check(shown.global_position.distance_to(view.to_world(lift.global_position)) < 0.02 and shown.global_basis.y.normalized().dot(Vector3.UP) > 0.999, "and back")
	# Out of the ring again.
	game.load_room("Under", "", Vector2(LEFT + 500, 1100))
	await _until_ready()
	await get_tree().create_timer(0.5).timeout
	check(not view.mapping.has_bends() and view.backdrop() == null, "out of it the play plane is straight, with nothing behind")
	check(is_equal_approx(sun.light_energy, view.sun_energy) and is_zero_approx(angle_difference(sun.rotation.y, deg_to_rad(view.sun_angles.y))), "and the light is the view's again")
	check(plain.is_empty() or is_equal_approx(plain.sun_energy, view.sun_energy), "sanity: it was before")
	# An atmosphere lights a place by itself; its sun turns with the ring too.
	var air := MDS25DAtmosphere.new()
	air.sun_energy = 0.7
	air.sun_angles = Vector2(40, 20)
	view.atmosphere = air
	await get_tree().create_timer(0.4).timeout
	check(view.current_atmosphere() == air, "an atmosphere has come")
	game.load_room("R0", "", Vector2(LEFT + 500, 560))
	await _until_ready()
	await get_tree().create_timer(0.5).timeout
	check(view.mapping.has_bends(), "back in the ring")
	check(is_equal_approx(sun.light_energy, 0.7), "with an atmosphere the area's look is not used (%.2f)" % sun.light_energy)
	heading = view.mapping.heading_at((view.camera.last_view.centre as Vector2).x)
	check(absf(angle_difference(sun.rotation.y, heading + deg_to_rad(20.0))) < 0.05, "and its sun turns with the view")
	game.queue_free()
	await get_tree().process_frame

# --- The world --------------------------------------------------------------------------------------

func _world() -> void:
	world = MDSWorld.new()
	world.path = WORLD
	world.data.areas["Walk"] = {"color": "#81b853", "ring": true, "look_3d": {"sun_color": "#ff0000", "sun_energy": 2.5, "fog_density": 0.01, "time": 0.2},
		"backdrop_3d": {"scene": DIR + "/tower.tscn", "depth": -2}}
	world.data.areas["Below"] = {"color": "#444466", "look_3d": {"time": 0.2}}
	for i in 4:
		world.add_room("R%d" % i, Rect2(LEFT + i * W, 0, W, 648), 0, "Walk")
	world.add_room("Under", Rect2(LEFT, 648, W, 648), 0, "Below")
	_scene_3d("tower", "Tower")
	_scene_3d("room", "Wall")
	# Made bent to the ring, as a room of it is.
	var map := MDS25DMapping.new(64.0)
	map.set_ring(0.0, ROUND)
	_scene_3d("lift", "LiftPart", map.place_at(Vector2.ZERO).affine_inverse() * map.place_at(Vector2(500, 400)))
	for id in world.get_room_ids():
		var root := Node2D.new()
		root.name = id
		var floor_body := StaticBody2D.new()
		floor_body.name = "Floor"
		var fs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(W, 48)
		fs.shape = shape
		fs.position = Vector2(W / 2.0, 624)
		floor_body.add_child(fs)
		root.add_child(floor_body)
		if id == "R3":
			var lift := MDSPlatform.new()
			lift.name = "Lift"
			lift.position = Vector2(500, 400)
			var look := MDS25DObject.new()
			look.name = "Object25D"
			look.part = "LiftPart"
			lift.add_child(look)
			root.add_child(lift)
			world.set_room_value(id, "scene_3d", DIR + "/lift.tscn")
		if id == "R0":
			world.set_room_value(id, "scene_3d", DIR + "/room.tscn")
		var path := "%s/%s.tscn" % [DIR, id.to_lower()]
		save_scene(root, path)
		root.free()
		world.set_room_scene(id, path)
	world.save()
	MDSWorld._cache.erase(WORLD)

func _scene_3d(file: String, part: String, at := Transform3D.IDENTITY) -> void:
	var root := Node3D.new()
	root.name = file.capitalize()
	var m := MeshInstance3D.new()
	m.name = part
	m.mesh = BoxMesh.new()
	m.transform = at
	root.add_child(m)
	save_scene(root, "%s/%s.tscn" % [DIR, file])
	root.free()

func _until_ready() -> void:
	for i in 600:
		if not game.current_room.is_empty() and not game.changing_room and game.is_stream_ready():
			break
		await get_tree().physics_frame
	for i in 3:
		await get_tree().process_frame
