extends "res://tests/test_case.gd"
## Controllable hazards ([MDSHazard]: timed, by a story flag, by game code; travelling and crushing),
## their built-in sounds ([MDSHazardSounds]), their 3D looks in MDS 2.5D ([MDS25DHazards]), the
## animated 3D backgrounds behind rooms ([MDS25DBackground]), and faster room changes: the rooms
## the gates lead to loaded ahead ([member MDSWorldGame.preload_gate_rooms]), a room's 3D built as
## it is placed ([signal MDSWorldGame.room_placed]) and the 3D scenes of the rooms next door
## readied unseen ([member MDS25DView.preload_rooms]).

const Fixture := preload("res://tests/game_fixture.gd")
const DIR := TMP + "/mds25d_hazards"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	await _timed()
	await _flag_and_manual()
	await _travel_and_crush()
	_sounds()
	_looks()
	_backgrounds()
	await _in_game()

func _hazard(props: Dictionary) -> MDSHazard:
	var h := MDSHazard.new()
	for k in props:
		h.set(k, props[k])
	add_child(h)
	return h

func _timed() -> void:
	var h := _hazard({"look": MDSHazard.Look.FLAME, "control": MDSHazard.Switching.TIMED, "on_time": 1.0, "off_time": 1.0, "warn_time": 0.25, "size": Vector2(32, 96)})
	var log: Array[String] = []
	h.turned_on.connect(func() -> void: log.append("on"))
	h.turned_off.connect(func() -> void: log.append("off"))
	h.warned.connect(func() -> void: log.append("warn"))
	check(h.is_on() and h.hitbox.active, "a timed hazard starts on (its cycle starts on), and hurts")
	for i in 11:
		h._update(0.1)
	check(not h.is_on() and not h.hitbox.active and log == ["off"], "after on_time it goes off and stops hurting (%s)" % [log])
	for i in 8:
		h._update(0.1)
	check(h.is_warning() and log == ["off", "warn"], "warn_time before coming on it warns (%s)" % [log])
	for i in 3:
		h._update(0.1)
	check(h.is_on() and h.hitbox.active and log == ["off", "warn", "on"] and not h.is_warning(), "then comes on again (%s)" % [log])
	var late := _hazard({"control": MDSHazard.Switching.TIMED, "on_time": 1.0, "off_time": 1.0, "time_offset": 1.2})
	check(not late.is_on(), "time_offset starts it later in its cycle: a row fires one after another")
	check_near(late.cycle_phase(), 0.6, 0.001, "cycle_phase() says where it is")
	h.queue_free()
	late.queue_free()
	await get_tree().process_frame

func _flag_and_manual() -> void:
	var game := Fixture.make_game()
	add_child(game)
	await game.room_loaded
	var kit := MDSGameplay.find(game)
	if not kit:
		kit = MDSGameplay.new()
		kit.name = "Gameplay"
		game.add_child(kit)
		kit = MDSGameplay.find(game)
	check(kit != null, "the game has its gameplay kit")
	if not kit:
		game.queue_free()
		return
	var laser := MDSHazard.new()
	laser.look = MDSHazard.Look.LASER
	laser.control = MDSHazard.Switching.FLAG
	laser.flag = "lab_power"
	laser.size = Vector2(256, 12)
	game.room_node.add_child(laser)
	check(not laser.is_on() and not laser.hitbox.active, "a flag hazard is off while its flag isn't set")
	kit.set_flag("lab_power", true)
	check(laser.is_on() and laser.hitbox.active, "setting the flag (a switch) turns it on at once")
	kit.set_flag("lab_power", false)
	check(not laser.is_on(), "...and clearing it, off")
	var guard := MDSHazard.new()
	guard.control = MDSHazard.Switching.FLAG
	guard.flag = "lab_power"
	guard.flag_inverted = true
	game.room_node.add_child(guard)
	check(guard.is_on(), "flag_inverted: on while the flag isn't set (a lever turns it off)")
	var saw := MDSHazard.new()
	saw.look = MDSHazard.Look.SAW
	saw.control = MDSHazard.Switching.MANUAL
	saw.start_on = false
	game.room_node.add_child(saw)
	check(not saw.is_on(), "a manual hazard can start off")
	saw.turn_on(true)
	check(not saw.is_on() and saw.is_warning(), "turn_on(true) warns first")
	for i in 5:
		saw._update(0.1)
	check(saw.is_on() and not saw.is_warning(), "...then comes on after warn_time")
	saw.toggle()
	check(not saw.is_on(), "toggle() turns it off")
	var spikes := MDSHazard.new()
	game.room_node.add_child(spikes)
	spikes.turn_off()
	check(not spikes.is_on() and spikes.control == MDSHazard.Switching.MANUAL, "any hazard can be turned off from game code (it becomes manual)")
	game.queue_free()
	await get_tree().process_frame

func _travel_and_crush() -> void:
	var saw := _hazard({"look": MDSHazard.Look.SAW, "travel": Vector2(200, 0), "travel_time": 1.0, "travel_wait": 0.5})
	saw.position = Vector2(100, 100)
	saw._home = saw.position
	for i in 10:
		saw._update(0.1)
	check(saw.position.is_equal_approx(Vector2(300, 100)), "a travelling saw reaches the far end in travel_time (%s)" % saw.position)
	for i in 20:
		saw._update(0.1)
	check(saw.position.is_equal_approx(Vector2(100, 100)), "...and comes back home (%s)" % saw.position)
	check_near(saw.travel_amount(0.5), 0.5, 0.001, "eased both ways: half way at half time")
	var crusher := _hazard({"look": MDSHazard.Look.CRUSHER, "travel": Vector2(0, 160), "travel_time": 1.0, "travel_wait": 0.3, "travel_style": MDSHazard.Travel.CRUSH})
	crusher._home = crusher.position
	var slams := [0]
	crusher.slammed.connect(func() -> void: slams[0] += 1)
	check(crusher.travel_amount(0.2) >= 0.999 and crusher.travel_amount(0.1) < 0.5, "a crusher slams down in a fifth of travel_time, speeding up")
	for i in 30:
		crusher._update(0.05)
	check(slams[0] == 1, "slammed is told once per slam (%d)" % slams[0])
	var timed := _hazard({"control": MDSHazard.Switching.MANUAL, "start_on": false, "travel": Vector2(100, 0)})
	timed._home = Vector2.ZERO
	for i in 5:
		timed._update(0.1)
	check(timed.position == Vector2.ZERO, "off, it doesn't travel")
	for n: Node in [saw, crusher, timed]:
		n.queue_free()
	await get_tree().process_frame

func _sounds() -> void:
	for look: int in [MDSHazard.Look.SAW, MDSHazard.Look.LASER, MDSHazard.Look.FLAME, MDSHazard.Look.ELECTRIC]:
		var loop := MDSHazardSounds.get_sound(look, "loop")
		check(loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD and loop.data.size() > 1000, "%s has a built-in looping sound" % MDSHazard.Look.keys()[look])
		check(MDSHazardSounds.get_sound(look, "on") != null, "...and one as it comes on")
	check(MDSHazardSounds.get_sound(MDSHazard.Look.CRUSHER, "hit") != null, "a crusher thuds as it lands")
	check(MDSHazardSounds.get_sound(MDSHazard.Look.SPIKES, "on") != null and MDSHazardSounds.get_sound(MDSHazard.Look.SPIKES, "warn") != null, "spikes ring as they shoot up and rattle before")
	check(MDSHazardSounds.get_sound(MDSHazard.Look.PIT, "loop") == null, "a pit is silent")
	check(MDSHazardSounds.get_sound(MDSHazard.Look.LASER, "loop") == MDSHazardSounds.get_sound(MDSHazard.Look.LASER, "loop"), "made once, then kept")
	var own := AudioStreamWAV.new()
	var h := MDSHazard.new()
	h.look = MDSHazard.Look.SAW
	h.sound_loop = own
	check(h.sound_for("loop") == own and h.sound_for("on") == MDSHazardSounds.get_sound(MDSHazard.Look.SAW, "on"), "your own sound wins; the others stay built-in")
	add_child(h)
	check(h.playing_loop() == own, "a saw that is on plays its loop")
	h.turn_off()
	check(h.playing_loop() == null and h.playing_sound() == MDSHazardSounds.get_sound(MDSHazard.Look.SAW, "off"), "off, the loop stops and it winds down")
	h.free()
	var quiet := MDSHazard.new()
	quiet.look = MDSHazard.Look.SAW
	quiet.sound = false
	add_child(quiet)
	check(quiet.playing_loop() == null and quiet.get_children(true).filter(func(c: Node) -> bool: return c is AudioStreamPlayer2D).is_empty(), "sound off: no players at all")
	quiet.free()

func _looks() -> void:
	var looks := {MDSHazard.Look.SPIKES: "Moving", MDSHazard.Look.THORNS: "Moving", MDSHazard.Look.SAW: "Moving",
		MDSHazard.Look.LASER: "Moving/Beam", MDSHazard.Look.FLAME: "Moving/Fire", MDSHazard.Look.CRUSHER: "Moving", MDSHazard.Look.ELECTRIC: "Moving/Arcs"}
	for look: int in looks:
		var h := MDSHazard.new()
		h.look = look as MDSHazard.Look
		h.size = Vector2(96, 64)
		check(MDS25DObject.kind_of(h) == "hazard", "a %s hazard gets a 3D look" % MDSHazard.Look.keys()[look])
		var made := MDS25DObject.make_shape("hazard", h, 64.0)
		check(made.get_node_or_null(NodePath(looks[look])) != null and MDS25DShapes.meshes_of(made).size() > 0 or look == MDSHazard.Look.FLAME, "...with its parts (%s)" % looks[look])
		made.free()
		h.free()
	var none := MDSHazard.new()
	none.look = MDSHazard.Look.NONE
	check(MDS25DObject.kind_of(none) == "", "a hazard with no look gets none")
	none.free()
	var bodies := MDS25DClipBodies.new()
	var part := MDSHazard.new()
	bodies.add_child(part)
	check(MDS25DObject.kind_of(part) == "", "a hazard moved by a clip of the room's 3D scene is drawn by that scene")
	bodies.free()
	# States: spikes sink while off, a laser's beam shows only while on, a fire jet emits only while on.
	var sp := MDSHazard.new()
	sp.control = MDSHazard.Switching.MANUAL
	sp.start_on = false
	add_child(sp)
	var root := MDS25DHazards.make(sp, 64.0)
	for i in 30:
		MDS25DHazards.show_state(root, sp, i * 0.05, 0.05, 64.0)
	var low := (root.get_node(^"Moving") as Node3D).scale.y
	sp.turn_on()
	for i in 30:
		MDS25DHazards.show_state(root, sp, i * 0.05, 0.05, 64.0)
	check(low < 0.2 and (root.get_node(^"Moving") as Node3D).scale.y > 0.95, "3D spikes are sunk while off and shoot up when on (%.2f -> %.2f)" % [low, (root.get_node(^"Moving") as Node3D).scale.y])
	root.free()
	sp.look = MDSHazard.Look.LASER
	root = MDS25DHazards.make(sp, 64.0)
	MDS25DHazards.show_state(root, sp, 0.0, 0.05, 64.0)
	var shown := (root.get_node(^"Moving") as Node3D).visible
	sp.turn_off()
	MDS25DHazards.show_state(root, sp, 0.0, 0.05, 64.0)
	check(shown and not (root.get_node(^"Moving") as Node3D).visible, "a 3D laser's beam shows only while it is on")
	root.free()
	sp.look = MDSHazard.Look.FLAME
	root = MDS25DHazards.make(sp, 64.0)
	add_child(root)
	MDS25DHazards.show_state(root, sp, 0.0, 0.05, 64.0)
	var fire := root.get_node(^"Moving/Fire") as CPUParticles3D
	var off_emit := fire.emitting
	sp.turn_on()
	MDS25DHazards.show_state(root, sp, 0.0, 0.05, 64.0)
	check(not off_emit and fire.emitting, "a fire jet burns only while on")
	root.free()
	sp.free()

func _backgrounds() -> void:
	check(MDS25DBackground.preset_for_style("deep_water") == "water" and MDS25DBackground.preset_for_style("forest_canopy") == "forest"
		and MDS25DBackground.preset_for_style("storm_clouds") == "storm" and MDS25DBackground.preset_for_style("ember_glow") == "embers"
		and MDS25DBackground.preset_for_style("") == "hills", "each MDS background style picks a 3D background")
	for p: String in MDS25DBackground.PRESETS:
		var bg := MDS25DBackground.make(Rect2(0, -10, 18, 10), {"preset": p})
		var want: int = ((MDS25DBackground.PRESETS[p] as Dictionary).get("layers", []) as Array).size()
		check(bg.layers().size() == want and bg.sky() != null, "preset %s: %d layers and a sky" % [p, bg.layers().size()])
		bg.free()
	var forest := MDS25DBackground.make(Rect2(0, -10, 18, 10), {"preset": "forest", "sky": "forest_canopy"})
	check(forest.particles() != null and forest.particles().name.contains("leaves") and forest.shafts().size() > 0, "a forest has falling leaves and light shafts")
	check(forest.get_node_or_null(^"SkyViewport") != null and (forest.sky().material_override as StandardMaterial3D).albedo_texture is ViewportTexture, "its sky is the room's 2D animated background, drawn into a texture")
	var mat := forest.layers()[1].material_override as ShaderMaterial
	forest.tick(0.5, null)
	var t1 := float(mat.get_shader_parameter("anim_time"))
	forest.paused = true
	forest.tick(0.5, null)
	check(is_equal_approx(t1, 0.5) and is_equal_approx(float(mat.get_shader_parameter("anim_time")), 0.5) and forest.particles().speed_scale == 0.0, "it sways on, and holds still while paused")
	forest.paused = false
	forest.speed = 2.0
	forest.tick(0.5, null)
	check(is_equal_approx(float(mat.get_shader_parameter("anim_time")), 1.5), "speed plays it faster")
	forest.free()
	var storm := MDS25DBackground.make(Rect2(0, -10, 18, 10), {"preset": "storm"})
	check(storm.get_node_or_null(^"Lightning") != null and storm.particles().name.contains("rain"), "a storm has rain and lightning")
	storm.free()

static func root_has_warm(view: MDS25DView, id: String) -> bool:
	return view.root3d.get_node_or_null(NodePath("Warm3D_" + id)) != null

func _in_game() -> void:
	var world := MDSWorld.get_cached(Fixture.WORLD)
	var scene := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	scene.add_child(mi)
	mi.owner = scene
	var path := DIR + "/garden2_3d.tscn"
	save_scene(scene, path)
	scene.free()
	world.set_room_value("Garden_02", MDS25DView.ROOM_SCENE_KEY, path)
	world.set_room_value("Garden_01", MDS25DView.ROOM_BACKGROUND_KEY, "water")
	world.set_room_value("Garden_02", MDS25DView.ROOM_BACKGROUND_KEY, "snow")
	var game := Fixture.make_game()
	var view := MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	check(game.get_gate_rooms("Garden_01").has("Garden_02") and game.get_gate_rooms("Garden_01").has("Crypt_01"), "a room's gate rooms: through its gates and its map links (%s)" % [game.get_gate_rooms("Garden_01")])
	for i in 60:
		if game.is_room_preloaded("Garden_02") and view.is_room_warm("Garden_02"):
			break
		await get_tree().process_frame
	check(game.is_room_preloaded("Garden_02"), "the next room's 2D scene is loaded in the background before the player goes")
	check(view.is_room_warm("Garden_02"), "...and its 3D scene readied unseen")
	var bg := view.background("Garden_01")
	check(bg != null and bg.preset == "water", "the room has the 3D background its value names (%s)" % (bg.preset if bg else "none"))
	var built: Node3D = view.rooms.get("Garden_01")
	check(built != null and built.find_children("BackWall*", "", true, false).is_empty() and int(built.get_meta(&"mds25d_pieces", 0)) >= 0, "a room with a 3D background has no plain back wall")
	check(is_equal_approx(game.fade_time, view.transition_time * 0.5), "the view makes room changes take its transition_time (%.2f)" % game.fade_time)
	var order: Array[String] = []
	game.room_placed.connect(func(id: String) -> void: order.append("placed:%s:%s" % [id, view.rooms.has(id)]), CONNECT_ONE_SHOT)
	game.room_loaded.connect(func(id: String) -> void: order.append("loaded:" + id), CONNECT_ONE_SHOT)
	var warm_node: Node3D = view._warm.get("Garden_02", {}).get("node")
	var warm_bg: MDS25DBackground = view._warm_bg.get("Garden_02")
	check(warm_bg != null and not warm_bg.visible and warm_bg.preset == "snow", "the next room's background is made ahead, unseen")
	var t0 := Time.get_ticks_msec()
	game.load_room("Garden_02", "left1")
	await game.room_loaded
	var took := Time.get_ticks_msec() - t0
	check(order.size() == 2 and order[0] == "placed:Garden_02:true" and order[1] == "loaded:Garden_02", "a room's 3D is built as it is placed, before the camera moves and the fade ends (%s)" % [order])
	check(warm_node != null and view.rooms.get("Garden_02") == warm_node and warm_node.visible, "the 3D scene readied ahead is the one shown")
	check(took < 1000, "the room change is quick (%d ms)" % took)
	check(view.background("Garden_02") == warm_bg and warm_bg.visible, "...and is the one shown")
	for i in 5:
		await get_tree().process_frame
	check(not view.is_room_warm("Garden_02") and not root_has_warm(view, "Garden_02"), "the room shown is no longer among the readied ones")
	world.set_room_value("Garden_02", MDS25DView.ROOM_BACKGROUND_KEY, "")
	check(view.background_preset_of("Garden_02") == "none", "auto: a room without a 2D animated background has no 3D one (its plain back wall stays)")
	world.set_room_value("Garden_02", MDS25DView.ROOM_BACKGROUND_KEY, "auto")
	world.set_room_value("Garden_02", "background", "deep_water")
	check(view.background_preset_of("Garden_02") == "water", "...and one with deep water gets the water background (%s)" % view.background_preset_of("Garden_02"))
	world.set_room_value("Garden_02", "background", "")
	view.background_3d = false
	view.remove_room("Garden_02")
	view._show_room("Garden_02", game.room_node)
	check(view.background("Garden_02") == null, "background_3d off: none")
	world.set_room_value("Garden_02", MDS25DView.ROOM_SCENE_KEY, "")
	world.set_room_value("Garden_01", MDS25DView.ROOM_BACKGROUND_KEY, "")
	game.queue_free()
	await get_tree().process_frame
