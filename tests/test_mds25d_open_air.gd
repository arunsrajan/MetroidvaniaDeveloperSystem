extends "res://tests/test_case.gd"
## MDS 2.5D's painted places and what lives in them:
## - [MDS25DWind]: a place's wind_25d value, still until its flag is set, and the shader globals;
## - [MDS25DAtmosphere]: blending, the value atmosphere_25d of a room, area and world, picked by
##   conditions; the view's sky, sun, fill, player light and air ([MDS25DAir]) following it;
## - [MDS25DHushed]: glass round an enemy, cracks, the flag and count when it is freed, the freed one
##   living on; [MDS25DWindRun]: starts, catches, ends for good;
## - [MDS25DModel]: turned toward the camera, flashing when hurt; streams of air (kind "wind");
## - [MDS25DSceneImport]: materials by name, copies joined, no-shadow parts;
## - [MDS25DDistance]: the backdrop of an atmosphere, following and fading; [MDS25DDashWall] and
##   [MDS25DDeepWater];
## - every painted shader compiles.

const Fixture := preload("res://tests/game_fixture.gd")
const DIR := TMP + "/mds25d_open_air"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_shaders()
	_wind_settings()
	_atmospheres()
	_import()
	await _distance()
	await _in_game()

func _shaders() -> void:
	var folder := "res://addons/MDS25D/shaders/painted/"
	for f in DirAccess.get_files_at(folder):
		if f.get_extension() == "gdshader":
			var s := load(folder + f) as Shader
			check(s != null and not s.get_shader_uniform_list().is_empty(), "%s compiles" % f)

func _wind_settings() -> void:
	check(MDS25DWind.read(null).strength == 0.0, "no wind_25d value: no wind")
	check_near(MDS25DWind.read(0.4).strength, 0.4, 0.001, "a number is a wind that always blows so much")
	var s := MDS25DWind.read({"flag": "bell", "delay": 1, "strength": 0.8})
	check(s.flag == "bell" and s.delay == 1.0 and is_equal_approx(s.strength, 0.8) and s.still == 0.0, "a dictionary says when, how much and how soon")
	check(MDS25DWind.conditions("bell, !storm, boss:Old Pike") == PackedStringArray(["flag:bell", "!flag:storm", "boss:Old Pike"]), "a bare name is a flag (%s)" % [MDS25DWind.conditions("bell, !storm, boss:Old Pike")])

## Conditions are the running game's, so the wind is tried with its kit.
func _wind_moves(kit: MDSGameplay) -> void:
	var w := MDS25DWind.new()
	var heard := []
	w.changed.connect(func(v: float) -> void: heard.append(v))
	w.use(MDS25DWind.read({"flag": "bell", "rise_time": 2.0, "delay": 0.5}))
	w.tick(get_tree(), kit, 0.1)
	check(w.value == 0.0, "still before its flag")
	kit.set_flag("bell", true)
	w.tick(get_tree(), kit, 0.1)
	w.tick(get_tree(), kit, 0.1)
	check(w.value == 0.0, "the delay holds it")
	for i in 5:
		w.tick(get_tree(), kit, 0.1)
	check(w.value > 0.0 and w.value < 0.3, "then it rises (%.2f)" % w.value)
	for i in 30:
		w.tick(get_tree(), kit, 0.1)
	check_near(w.value, 1.0, 0.001, "to its strength")
	check(heard.size() > 5 and heard[-1] == 1.0, "and tells it")
	var again := MDS25DWind.new()
	again.use(MDS25DWind.read({"flag": "bell", "delay": 5.0}))
	again.tick(get_tree(), kit, 0.016)
	check_near(again.value, 1.0, 0.001, "coming back to a place already woken finds it blowing")
	kit.set_flag("bell", false)
	var v := [{"when": "woken", "use": DIR + "/b.tres"}, {"use": DIR + "/a.tres"}]
	check(MDS25DAtmosphere.pick(v, kit).drift == "snow", "of a list, the first whose conditions are met counts")
	kit.set_flag("woken", true)
	check(MDS25DAtmosphere.pick(v, kit).drift == "embers", "...so a flag changes a place's light")
	check(MDS25DAtmosphere.pick(null, kit) == null and MDS25DAtmosphere.pick("res://nope.tres", kit) == null, "no value, or a file that isn't there: none")

func _atmospheres() -> void:
	var a := MDS25DAtmosphere.new()
	var b := MDS25DAtmosphere.new()
	a.sky_high = Color.BLACK
	b.sky_high = Color.WHITE
	a.drift = "snow"
	b.drift = "embers"
	a.drift_amount = 100
	b.drift_amount = 200
	var m := a.blended(b, 0.25)
	check_near(m.sky_high.r, 0.25, 0.001, "colours blend")
	check(m.drift == "snow" and m.drift_amount == 125 and a.blended(b, 0.6).drift == "embers", "amounts blend; what drifts changes half way")
	var e := a.make_environment()
	check(e.sky != null and e.fog_enabled and is_equal_approx(e.ambient_light_energy, a.ambient_energy), "it makes an Environment with a painted sky and haze")
	a.sun_angles = Vector2(90, 0)
	check(a.sun_direction().is_equal_approx(Vector3.UP), "a sun straight down stands overhead (%s)" % a.sun_direction())
	ResourceSaver.save(a, DIR + "/a.tres")
	ResourceSaver.save(b, DIR + "/b.tres")

func _import() -> void:
	var mats := DIR + "/materials"
	DirAccess.make_dir_recursive_absolute(mats)
	var shared := StandardMaterial3D.new()
	shared.albedo_color = Color.GREEN
	ResourceSaver.save(shared, mats + "/Grass.tres")
	var scene := Node3D.new()
	var box := BoxMesh.new()
	var arrays := ArrayMesh.new()
	arrays.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, box.get_mesh_arrays())
	var own := StandardMaterial3D.new()
	own.resource_name = "Grass"
	arrays.surface_set_material(0, own)
	for i in 20:
		var mi := MeshInstance3D.new()
		mi.name = "Tuft_%03d" % i
		mi.mesh = arrays
		mi.position.x = i * 2.0
		scene.add_child(mi)
	var one := MeshInstance3D.new()
	one.name = "Glow_noshadow"
	one.mesh = box
	scene.add_child(one)
	var out := MDS25DSceneImport.prepare(scene, mats, 8, 16.0)
	check(out.materials == 1 and (arrays.surface_get_material(0) as StandardMaterial3D).albedo_color == Color.GREEN, "a material is replaced by the project's of that name (%s)" % out)
	check(out.repeats == 20 and out.groups == 3, "20 copies become one MultiMesh for each 16 m")
	var many := scene.find_children("*", "MultiMeshInstance3D", true, false)
	check(many.size() == 3 and many.all(func(n: Node) -> bool: return n.owner == scene), "...kept in the scene")
	check((many[1] as MultiMeshInstance3D).multimesh.buffer[3] == 16.0, "...where the copies stood")
	check(one.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and one.get_parent() == scene, "a part named noshadow casts none; a single one stays")
	scene.free()

static func _box_model() -> PackedScene:
	var root := Node3D.new()
	root.name = "Beast"
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = BoxMesh.new()
	mi.position.y = 0.5
	root.add_child(mi)
	mi.owner = root
	var p := PackedScene.new()
	p.pack(root)
	root.free()
	return p

func _in_game() -> void:
	Fixture.build()
	ResourceSaver.save(MDS25DAtmosphere.new(), DIR + "/world.tres")
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_setting(MDS25DAtmosphere.ROOM_KEY, DIR + "/a.tres")
	world.set_area_value("Gardens", MDS25DWind.ROOM_KEY, {"flag": "bell", "rise_time": 0.1})
	world.save()
	var game := Fixture.make_game()
	var kit := MDSGameplay.new()
	game.add_child(kit)
	var view := MDS25DView.new()
	view.atmosphere_time = 0.2
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	for i in 3:
		await get_tree().process_frame
	check(view.current_atmosphere() and view.current_atmosphere().drift == "snow", "the world's atmosphere shows")
	check(view._env.environment.sky != null and view._fill != null and view._by_player != null, "...with its sky, the light from it and the light by the player")
	check(view.air and view.air._drift and view.air._drift_name == "snow", "...and what drifts in its air")
	_wind_moves(kit)
	check(view.wind.value == 0.0 and view.place_value(game.current_room, MDS25DWind.ROOM_KEY) is Dictionary, "the area's wind is still")
	kit.set_flag("bell", true)
	game.world.set_room_value(game.current_room, MDS25DAtmosphere.ROOM_KEY, DIR + "/b.tres")
	for i in 5000:
		await get_tree().process_frame
		if view.wind.value >= 1.0 and view._look_at >= 1.0 and view._look_to.drift == "embers":
			break
	check(view.wind.value > 0.0, "its flag brings it (%.2f)" % view.wind.value)
	check(view.current_atmosphere().drift == "embers", "a room's own atmosphere wins over the world's")

	# A creature in glass.
	var held := MDS25DHushed.new()
	held.name = "Held"
	held.flag = "freed_guard"
	held.position = Vector2(500, 500)
	var e := MDSWalker.new()
	e.name = "Beast"
	e.respawn = MDSEnemy.Respawn.NEVER
	var m := MDS25DModel.new()
	m.model = _box_model()
	m.height = 64.0
	m.toward_camera = 20.0
	e.add_child(m)
	held.add_child(e)
	game.room_node.add_child(held)
	for i in 4:
		await get_tree().process_frame
	check(held.enemy == e and held._shell != null, "a hushed enemy stands in a glass shell")
	var body := m.instance.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	check(body.get_instance_shader_parameter(&"mds25d_hush") == 1.0, "...and is grey")
	m.turn_time = 0.0
	m.sync(0.1)
	check_near(absf(rad_to_deg(m.instance.rotation.y)), 70.0, 0.1, "toward_camera turns a model toward the camera")
	var hit := MDSDamageInfo.new()
	hit.amount = 1
	e.health.apply_damage(hit)
	e.hurt.emit(hit)
	check(held._crack_to > 0.0, "a hit cracks the shell (%.2f)" % held._crack_to)
	m.sync(0.01)
	check(m._flash_shown > 0.0, "a model flashes as it is hurt")
	var told := [false]
	held.freed.connect(func() -> void: told[0] = true)
	e.died.emit()
	await get_tree().process_frame
	check(told[0] and held.is_free and bool(kit.get_flag("freed_guard")) and int(kit.get_flag("freed")) == 1, "beaten, it is free: its flag is set and it is counted")
	check(held._body != null and held._shell == null, "...the shell is gone and the creature stands there")
	for i in 3:
		await get_tree().process_frame
	held.queue_free()
	var later := MDS25DHushed.new()
	later.model = _box_model()
	later.position = Vector2(500, 500)
	game.room_node.add_child(later)
	for i in 3:
		await get_tree().process_frame
	check(later.is_free and later._body != null and is_equal_approx(later._colour, 1.0), "with its enemy gone for good, the freed one lives in the room")
	later.queue_free()

	# A stream of air.
	var air := MDSCurrent.new()
	air.position = Vector2(300, 300)
	var look := MDS25DObject.new()
	look.kind = "wind"
	air.add_child(look)
	game.room_node.add_child(air)
	await get_tree().process_frame
	look.sync(1.0)
	check(look.moving and look.moving.get_child_count() == 3 and look.moving.visible, "kind wind shows a current as running air")

	# A run ahead of the wind.
	var player := MDSPlayer.new()
	player.name = "Runner"
	for n in get_tree().get_nodes_in_group(&"player"):
		n.remove_from_group(&"player")
	game.add_child(player)
	player.add_to_group(&"player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var run := MDS25DWindRun.new()
	run.points = PackedVector2Array([Vector2(0, 0), Vector2(1000, 0), Vector2(1000, -600)])
	run.position = Vector2(100, 500)
	run.flag = "ran"
	run.starts_when = ["flag:storm"]
	run.warning = 0.05
	run.head_start = 100.0
	run.shake = 0.0
	game.room_node.add_child(run)
	check_near(run.get_length(), 1600.0, 1.0, "its way can turn and climb")
	var start := run.to_global(Vector2.ZERO)
	player.global_position = start
	await physics_frames(2)
	check(run.state == MDS25DWindRun.Run.WAITING, "it waits for its conditions")
	check(run.get_meta(&"mds_grants", PackedStringArray()) == PackedStringArray(["flag:ran"]), "it tells the reachability checks which flag it earns")
	kit.set_flag("storm", true)
	await physics_frames(6)
	check(run.state == MDS25DWindRun.Run.RUNNING, "then comes")
	run.front = 500.0
	await physics_frames(2)
	check(run.state != MDS25DWindRun.Run.RUNNING and player.global_position.distance_to(start) < 60.0, "caught, the player is back at the start")
	await physics_frames(8)
	player.global_position = run.to_global(Vector2(1000, -595))
	await physics_frames(2)
	check(run.state == MDS25DWindRun.Run.DONE and bool(kit.get_flag("ran")), "at the end it is over, and its flag set")
	check(run.is_done(), "...for good")

	# A wall that a dash breaks.
	var wall := MDS25DDashWall.new()
	wall.name = "Clay"
	wall.size = Vector2(80, 200)
	wall.position = Vector2(1500, 500)
	game.room_node.add_child(wall)
	await get_tree().process_frame
	var blow := MDSDamageInfo.new()
	blow.breaks = ["wall"]
	check(wall.mds_take_hit(blow) == 0 and is_instance_valid(wall), "a dash wall takes no harm from attacks")
	var ways: Array[int] = []
	wall.dashed_through.connect(func(w: int) -> void: ways.append(w))
	player.global_position = wall.global_position + Vector2(-70, 0)
	player.velocity = Vector2(330, 0)
	player.machine.force(&"Run")
	await physics_frames(2)
	check(ways.is_empty(), "running into it does nothing")
	player.machine.force(&"Dash")
	player.velocity = Vector2(-760, 0)
	await physics_frames(2)
	check(ways.is_empty(), "nor does a dash away from it")
	player.velocity = Vector2(760, 0)
	await physics_frames(2)
	check(ways == [1] and not is_instance_valid(wall), "a dash into it breaks it")
	var again := MDS25DDashWall.new()
	again.name = "Clay"
	again.position = Vector2(1500, 500)
	game.room_node.add_child(again)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(again), "...for good")

	# Water too deep for those who can't swim.
	var deep := MDS25DDeepWater.new()
	deep.size = Vector2(300, 100)
	deep.position = Vector2(2400, 800)
	deep.safe_with = ["flag:can_swim"]
	game.room_node.add_child(deep)
	await physics_frames(2)
	check(deep.is_on() and not deep.is_safe() and deep.mode == MDSHazard.Mode.RESPAWN, "deep water turns back who can't swim")
	kit.set_flag("can_swim", true)
	await physics_frames(2)
	check(not deep.is_on() and deep.is_safe(), "...and lets those who can")
	# A room that loads while the player swims: the water it is in stays known.
	var pool := MDSSwimZone.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(400, 300)
	shape.shape = box
	pool.add_child(shape)
	pool.position = Vector2(2400, 800)
	game.room_node.add_child(pool)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.global_position = pool.global_position
	player.velocity = Vector2.ZERO
	await physics_frames(3)
	player.global_position = pool.global_position
	await physics_frames(1)
	player.water_zones.clear()
	game.room_loaded.emit(game.current_room)
	await physics_frames(3)
	check(player.water_zones.has(pool), "a room that loads around a swimmer leaves it swimming")
	game.queue_free()
	await get_tree().process_frame

func _distance() -> void:
	var made := Node3D.new()
	var hill := MeshInstance3D.new()
	hill.name = "Hill"
	hill.mesh = BoxMesh.new()
	made.add_child(hill)
	hill.owner = made
	var scene := PackedScene.new()
	scene.pack(made)
	made.free()
	var a := MDS25DAtmosphere.new()
	var b := MDS25DAtmosphere.new()
	b.backdrop = scene
	b.backdrop_anchor = Vector2(100, 20)
	b.backdrop_follow = Vector2(0.9, 0.5)
	var mid := a.blended(b, 0.25)
	check(mid.backdrop == null and a.blended(b, 0.75).backdrop == scene, "a blended atmosphere has one backdrop or the other")
	var d := MDS25DDistance.new()
	add_child(d)
	d.use(a, b, 0.25)
	d.follow(Vector3(200, -40, 9))
	var n := d.get_child(0) as Node3D
	check(n != null and n.position.is_equal_approx(Vector3(190, -30, 0)), "a backdrop goes along with the camera, slower")
	var shown_hill := n.get_node("Hill") as MeshInstance3D
	check_near(shown_hill.transparency, 0.75, 0.001, "it fades in with its atmosphere")
	d.use(b, b, 1.0)
	check(d.get_child_count() == 1 and is_zero_approx(shown_hill.transparency), "one shared by two atmospheres stays")
	d.use(b, a, 1.0)
	await get_tree().process_frame
	check(d.get_child_count() == 0, "gone when the new one has none")
	d.queue_free()
