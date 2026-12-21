extends "res://tests/test_case.gd"
## MDS 2.5D's scene animations ([MDS25DSceneAnimations]): the clips made in a room's own 3D scene
## (a .glb from Blender: one AnimationPlayer, a clip for each moving part) play as the room loads,
## all at once; what plays, loops, how fast and a story flag that plays a clip come from the room
## value [constant MDS25DView.ROOM_ANIM_KEY], and so do each clip's sounds; game code plays, pauses, stops and speeds them; props'
## scenes play theirs; the view, the 2.5D preview dock and the World panel's fields.

const Fixture := preload("res://tests/game_fixture.gd")
const Anim := preload("res://tests/anim_scene_fixture.gd")
const SCENE := "res://tests/tmp/anim/mill_room.tscn"

## A stand-in for MDSGameplay's flags.
class Flags:
	extends RefCounted
	signal flag_changed(flag: String, value: Variant)
	var flags := {}
	func get_flag(f: String, default: Variant = false) -> Variant:
		return flags.get(MDSGameplay.normalize_id(f), default)
	func set_flag(f: String, v: Variant = true) -> void:
		flags[MDSGameplay.normalize_id(f)] = v
		flag_changed.emit(MDSGameplay.normalize_id(f), v)

func _run() -> void:
	Anim.save(SCENE)
	await _all_at_once()
	await _settings()
	await _controls()
	await _flags()
	await _sounds()
	_names_and_reading()
	await _props()
	await _view_in_game()
	await _preview()
	_world_panel()

## A scene made and put in the tree, with its animations set by [param cfg].
func _scene(cfg: Dictionary = {}, kit: Object = null) -> Array:
	var root := Anim.make()
	var a := MDS25DSceneAnimations.attach(root, cfg, kit)
	add_child(root)
	return [root, a]

static func _angle(n: Node3D) -> float:
	return n.quaternion.get_angle()

func _all_at_once() -> void:
	var made := _scene()
	var root: Node3D = made[0]
	var a: MDS25DSceneAnimations = made[1]
	check(a != null and a.name == MDS25DSceneAnimations.NODE_NAME and MDS25DSceneAnimations.of(root) == a, "a scene with clips gets its animations")
	check(Array(a.clips()) == ["GateOpen", "VineSway", "WheelSpin"], "...its clips, in order (%s)" % a.clips())
	var src := root.get_node("AnimationPlayer") as AnimationPlayer
	check(not src.active and not src.is_playing(), "the scene's own player is stopped, so it doesn't fight them")
	check(a.is_playing("WheelSpin") and a.is_playing("VineSway") and a.is_playing("GateOpen"), "every clip plays as the scene loads, all at once")
	a._process(0.5)
	var wheel := root.get_node("Wheel") as Node3D
	var vine := root.get_node("Vine") as Node3D
	var gate := root.get_node("Gate") as Node3D
	check(absf(_angle(wheel) - Anim.WHEEL_TURN * 0.25) < 0.05, "the wheel turns (%.3f)" % _angle(wheel))
	check(absf(_angle(vine) - Anim.SWAY * sin(TAU * 0.25)) < 0.05, "...and the vine sways at the same time (%.3f)" % _angle(vine))
	check(absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.05, "...and the gate rises (%.3f)" % gate.position.y)
	var runner := root.find_children("Clip_WheelSpin", "AnimationPlayer", true, false).pop_front() as AnimationPlayer
	var held := false
	if runner:
		var anim := runner.get_animation(&"clip")
		for t in anim.get_track_count():
			if str(anim.track_get_path(t)) == "Vine":
				held = true
	check(runner and not held, "a clip leaves out the parts it only holds still (Blender's rest pose for the others)")
	a._process(1.75)
	check(a.is_playing("WheelSpin") and a.is_playing("GateOpen"), "clips loop by default")
	root.queue_free()
	var bare := Node3D.new()
	check(MDS25DSceneAnimations.attach(bare) == null, "a scene where nothing moves gets none")
	bare.free()
	await get_tree().process_frame

func _settings() -> void:
	var made := _scene({"play": false, "clips": {"WheelSpin": {"play": true, "speed": 2.0}, "GateOpen": {"loop": false}}})
	var root: Node3D = made[0]
	var a: MDS25DSceneAnimations = made[1]
	check(a.is_playing("WheelSpin") and not a.is_playing("VineSway") and not a.is_playing("GateOpen"), "play: false keeps clips still, but a clip set to play plays")
	a._process(0.25)
	check(absf(_angle(root.get_node("Wheel")) - Anim.WHEEL_TURN * 0.25) < 0.05, "a clip's own speed (2: a quarter turn in 0.25 s)")
	a.play("GateOpen")
	var finished := []
	a.clip_finished.connect(func(c: StringName) -> void: finished.append(c))
	a._process(1.5)
	check(not a.is_playing("GateOpen") and absf((root.get_node("Gate") as Node3D).position.y - Anim.GATE_RISE) < 0.01, "a clip set not to loop plays once and holds its end")
	check(finished == [&"GateOpen"], "...and says it finished (%s)" % [finished])
	root.queue_free()
	made = _scene({"speed": 0.5})
	a = made[1]
	a._process(1.0)
	check(absf((made[0].get_node("Gate") as Node3D).position.y - Anim.GATE_RISE * 0.5) < 0.05, "speed slows every clip (half speed: half way in 1 s)")
	a.view_speed = 2.0
	a._process(0.25)
	check(absf((made[0].get_node("Gate") as Node3D).position.y - Anim.GATE_RISE * 0.75) < 0.05, "the view's speed multiplies it (half times two: a quarter more in 0.25 s)")
	made[0].queue_free()
	await get_tree().process_frame

func _sounds() -> void:
	var made := _scene({"clips": {"WheelSpin": {"sound": "saw", "hit_sound": "crusher", "hit_times": [0.5], "sound_volume_db": -3.0, "sound_range": 20.0},
		"GateOpen": {"loop": false, "play": false, "sound": "spikes", "sound_at": "Vine"}, "VineSway": {"sound": "res://tests/tmp/no_such.ogg"}}})
	var root: Node3D = made[0]
	var a: MDS25DSceneAnimations = made[1]
	var hum := a.clip_sound("WheelSpin")
	var thud := a.clip_hit_sound("WheelSpin")
	check(hum and thud and hum.stream == MDSHazardSounds.get_sound(MDSHazard.Look.SAW, "loop") and thud.stream == MDSHazardSounds.get_sound(MDSHazard.Look.CRUSHER, "hit"), "a clip's sound and hit sound, built-in ones by name")
	check(hum and hum.get_parent() == root.get_node("Wheel") and is_equal_approx(hum.volume_db, -3.0) and is_equal_approx(hum.max_distance, 20.0), "...come from the part the clip moves, as loud and as far as set")
	check(a.clip_sound("VineSway") == null and a.clip_sound("Nope") == null, "a sound file that isn't there makes none")
	check(MDS25DSceneAnimations.sound_stream("res://tests/tmp/no_such.ogg") == null and MDS25DSceneAnimations.sound_stream("LASER") == MDSHazardSounds.get_sound(MDSHazard.Look.LASER, "loop"), "sound_stream() reads a built-in name (any case) or a file")
	a._process(0.1)
	check(hum.playing and not thud.playing, "a looping clip's sound plays while it plays")
	a._process(0.5)
	check(thud.playing, "...and its hit sound when it gets to a hit time (0.5 s)")
	a.pause()
	a._process(0.1)
	check(not hum.playing, "paused, it is quiet")
	a.resume()
	a._process(0.1)
	check(hum.playing, "...and sounds again as it plays on")
	root.visible = false
	a._process(0.1)
	check(not hum.playing, "nothing sounds while the scene is hidden (a room made ahead)")
	root.visible = true
	var clang := a.clip_sound("GateOpen")
	check(clang and clang.get_parent() == root.get_node("Vine") and clang.stream == MDSHazardSounds.get_sound(MDSHazard.Look.SPIKES, "on"), "sound_at puts a clip's sound on another part; a clip that doesn't loop gets the one-off sound")
	a._process(0.05)
	check(not clang.playing, "...quiet until the clip plays")
	a.play("GateOpen")
	a._process(0.05)
	check(clang.playing, "...it sounds once as the clip starts")
	a.set_clip_speed("WheelSpin", 2.0)
	a._process(0.05)
	check(is_equal_approx(hum.pitch_scale, 2.0), "a faster clip sounds higher")
	check(MDS25DSceneAnimations._passed(1.9, 0.1, 0.0, 2.0) and MDS25DSceneAnimations._passed(0.4, 0.6, 0.5, 2.0) and not MDS25DSceneAnimations._passed(0.6, 0.9, 0.5, 2.0) and MDS25DSceneAnimations._passed(0.6, 0.4, 0.5, 2.0, true), "hit times are found across the loop's end and playing backwards")
	root.queue_free()
	await get_tree().process_frame

func _controls() -> void:
	var made := _scene({"play": false})
	var root: Node3D = made[0]
	var a: MDS25DSceneAnimations = made[1]
	var gate := root.get_node("Gate") as Node3D
	check(a.play("GateOpen") and a.is_playing("GateOpen"), "game code plays a clip")
	check(not a.play("Nope"), "...not one it doesn't have")
	a._process(0.5)
	a.pause()
	check(a.paused and not a.is_playing(), "pause() holds everything")
	a._process(0.5)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.05, "...where it is")
	a.resume()
	a._process(0.25)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.75) < 0.05, "resume() plays on (%.2f)" % gate.position.y)
	a.pause("GateOpen")
	check(not a.is_playing("GateOpen"), "one clip pauses on its own")
	a.resume("GateOpen")
	check(a.is_playing("GateOpen"), "...and plays on")
	a.set_clip_speed("GateOpen", 0.0)
	a._process(0.5)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.75) < 0.05, "a clip's speed is set from code")
	a.set_clip_speed("GateOpen", 1.0)
	a.seek("GateOpen", 0.2)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.2) < 0.05 and is_equal_approx(a.position("GateOpen"), 0.2), "seek() shows a clip at a time")
	check(is_equal_approx(a.length("GateOpen"), 1.0), "a clip's length")
	a.stop("GateOpen")
	check(not a.is_playing("GateOpen") and gate.position.y < 0.01, "stop() puts it back to its start")
	a.set_loop("WheelSpin", false)
	a.play("WheelSpin")
	a._process(2.5)
	check(not a.is_playing("WheelSpin"), "set_loop(false) plays it once")
	root.queue_free()
	await get_tree().process_frame

func _flags() -> void:
	var kit := Flags.new()
	var made := _scene({"clips": {"GateOpen": {"flag": "Mill Lever"}}}, kit)
	var root: Node3D = made[0]
	var a: MDS25DSceneAnimations = made[1]
	var gate := root.get_node("Gate") as Node3D
	var s := a.clip_settings("GateOpen")
	check(not s.play and not s.loop and s.flag == "Mill Lever", "a clip with a flag waits for it and plays once (%s)" % s)
	check(a.is_playing("WheelSpin") and not a.is_playing("GateOpen"), "...while the rest play")
	kit.set_flag("mill_lever", true)
	check(a.is_playing("GateOpen"), "setting the flag plays it")
	a._process(1.2)
	check(absf(gate.position.y - Anim.GATE_RISE) < 0.01, "...to its end: the gate is open")
	kit.set_flag("mill_lever", false)
	a._process(0.5)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.05, "clearing it plays it back: the gate closes (%.2f)" % gate.position.y)
	root.queue_free()
	kit.flags["mill_lever"] = true
	made = _scene({"clips": {"GateOpen": {"flag": "mill_lever"}}}, kit)
	check(absf((made[0].get_node("Gate") as Node3D).position.y - Anim.GATE_RISE) < 0.01, "a flag already set shows the clip at its end as the scene loads")
	made[0].queue_free()
	made = _scene({"clips": {"WheelSpin": {"flag": "power", "loop": true}}}, kit)
	a = made[1]
	check(not a.is_playing("WheelSpin"), "a looping clip with a flag waits too")
	kit.set_flag("power", true)
	check(a.is_playing("WheelSpin"), "...plays while it is set")
	kit.set_flag("power", false)
	check(not a.is_playing("WheelSpin"), "...and pauses when cleared")
	made[0].queue_free()
	await get_tree().process_frame

func _names_and_reading() -> void:
	var root := Anim.make()
	var lib := (root.get_node("AnimationPlayer") as AnimationPlayer).get_animation_library(&"")
	lib.rename_animation(&"VineSway", &"Armature|VineSway")
	var d := MDS25DSceneAnimations.describe(root, {"play": false, "clips": {"vinesway": {"play": true, "speed": 0.5}, "GateOpen": {"flag": "x"}}})
	check(d.size() == 3 and d[0].name == "Armature|VineSway" and d[0].play and is_equal_approx(float(d[0].speed), 0.5), "settings name a clip as Blender does, or by its short name in any case (%s)" % [d[0]])
	check(not d[1].play and not d[2].play and d[1].flag == "x" and not d[1].loop and is_equal_approx(float(d[1].length), 1.0), "describe() reads every clip without playing it (%s)" % [d])
	check(Array(MDS25DSceneAnimations.clip_names(root)) == ["Armature|VineSway", "GateOpen", "WheelSpin"], "clip_names() (%s)" % MDS25DSceneAnimations.clip_names(root))
	var a := MDS25DSceneAnimations.attach(root, {})
	check(a.has_clip("VineSway") and a.has_clip("armature|vinesway"), "a clip is found by its short name")
	var tree := AnimationTree.new()
	var other := AnimationPlayer.new()
	other.name = "Driven"
	var l2 := AnimationLibrary.new()
	l2.add_animation(&"Walk", Anim._clip(1.0, "Vine"))
	other.add_animation_library(&"", l2)
	var holder := Node3D.new()
	holder.add_child(other)
	holder.add_child(tree)
	tree.anim_player = NodePath("../Driven")
	check(MDS25DSceneAnimations.clip_names(holder).is_empty(), "a player an AnimationTree runs is left to it")
	holder.free()
	root.free()

func _props() -> void:
	var prop := MDS25DProp.new()
	prop.scene = load(SCENE)
	prop.size = 0.0
	var made := prop.make_3d(64.0, prop.placements()[0])
	var a := MDS25DSceneAnimations.of(made)
	check(a != null and not a.owns_spin and a.is_playing("WheelSpin"), "a prop's scene plays its own clips")
	made.free()
	prop.animations = false
	made = prop.make_3d(64.0, prop.placements()[0])
	a = MDS25DSceneAnimations.of(made)
	check(a != null and not a.is_playing(), "...not with animations off")
	made.free()
	prop.animations = true
	prop.scatter = 3
	var starts := []
	for c in prop.placements():
		made = prop.make_3d(64.0, c)
		add_child(made)
		starts.append(snappedf(MDS25DSceneAnimations.of(made).position("WheelSpin"), 0.001))
		made.queue_free()
	check(starts.size() == 3 and not (starts[0] == starts[1] and starts[1] == starts[2]), "a scatter's copies start at different points of their clips (%s)" % [starts])
	prop.free()
	# A turning machine prop under a scene's animations follows its pause and speed.
	var room := Anim.make()
	var wheel := MDS25DShapes.prop("water_wheel", 2.0, Color.WHITE)
	room.add_child(wheel)
	var part := wheel.find_child(MDS25DShapes.SPIN_PART, true, false) as Node3D
	MDS25DShapes.set_spin(part, 90.0)
	var ra := MDS25DSceneAnimations.attach(room, {"speed": 0.5})
	check(is_equal_approx(float(part.get_meta(MDS25DShapes.SPIN_SCALE_META, -1.0)), 0.5), "turning props follow the scene's speed")
	ra.paused = true
	check(is_equal_approx(float(part.get_meta(MDS25DShapes.SPIN_SCALE_META, -1.0)), 0.0), "...and its pause")
	add_child(room)
	var before := part.rotation.z
	MDS25DShapes.spin_all(get_tree(), 1.0)
	check(is_equal_approx(part.rotation.z, before), "a paused prop doesn't turn")
	ra.paused = false
	MDS25DShapes.spin_all(get_tree(), 1.0)
	check(absf(absf(part.rotation.z - before) - deg_to_rad(45.0)) < 0.01, "...and turns at half speed again (%.3f)" % (part.rotation.z - before))
	room.queue_free()
	await get_tree().process_frame

func _view_in_game() -> void:
	Fixture.build()
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_room_value("Garden_01", MDS25DView.ROOM_SCENE_KEY, SCENE)
	world.set_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, {"clips": {"GateOpen": {"flag": "garden_lever"}}})
	world.save()
	var game := Fixture.make_game()
	var view := MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	var a := view.animations()
	check(a != null and a == view.animations("Garden_01"), "the view gives the room's 3D scene its animations")
	check(a and a.is_playing("WheelSpin") and not a.is_playing("GateOpen"), "...playing as the world's room value says")
	view.animations_paused = true
	check(a and a.paused, "animations_paused holds every room's")
	view.animations_paused = false
	view.animation_speed = 0.5
	check(a and is_equal_approx(a.view_speed, 0.5), "animation_speed reaches them")
	check(view.play_animation("GateOpen") and a.is_playing("GateOpen"), "play_animation() from game code")
	view.stop_animation()
	check(not a.is_playing(), "stop_animation() stops them all")
	var kit := MDSGameplay.find(game)
	if kit:
		a.stop("GateOpen")
		kit.set_flag("garden_lever", true)
		check(a.is_playing("GateOpen"), "a story flag set in the game plays its clip")
	view.room_animations = false
	view.remove_room("Garden_01")
	await get_tree().process_frame
	view._show_room("Garden_01", game.room_node)
	a = view.animations()
	check(a and not a.is_playing("WheelSpin") and a.play("WheelSpin"), "room_animations off: still until game code plays them")
	game.queue_free()
	await get_tree().process_frame
	MDSWorld._cache.erase(Fixture.WORLD)

func _preview() -> void:
	Fixture.build()
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_room_value("Garden_01", MDS25DView.ROOM_SCENE_KEY, SCENE)
	var dock := MDS25DPreview.new()
	add_child(dock)
	dock.read_world(world)
	var room := (load(world.get_scene_path("Garden_01")) as PackedScene).instantiate()
	add_child(room)
	dock.show_room(room)
	dock.rebuild()
	check(dock.animations != null and dock.animations.is_playing("WheelSpin"), "the 2.5D dock plays the room's 3D scene's animations")
	check(dock._clips_button.visible, "...and shows its Animations button")
	dock.set_clip_value("WheelSpin", "speed", 0.25)
	dock.set_clip_value("GateOpen", "flag", "lever")
	var cfg: Dictionary = world.get_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, {})
	check(cfg.get("clips", {}).get("WheelSpin", {}).get("speed") == 0.25 and cfg.clips.GateOpen.flag == "lever", "a clip's settings go in the world (%s)" % cfg)
	dock.rebuild()
	var table := dock.clips_editor()
	var grid := table.find_children("*", "GridContainer", true, false).pop_front() as GridContainer
	check(grid and grid.get_child_count() == 5 * 4, "the Animations table has a row for each clip")
	check(dock.animations and not dock.animations.is_playing("GateOpen"), "...and the dock plays as they say")
	dock.set_clip_value("WheelSpin", "speed", null)
	dock.set_clip_value("GateOpen", "flag", null)
	check(world.get_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, null) == null, "settings put back leave nothing in the world")
	table.free()
	room.queue_free()
	dock.queue_free()
	await get_tree().process_frame
	MDSWorld._cache.erase(Fixture.WORLD)

func _world_panel() -> void:
	check(MDSWorldPanel.ROOM_ANIMATIONS_3D == MDS25DView.ROOM_ANIM_KEY, "the World panel and the view name the same room value")
	var world := MDSWorld.new()
	world.add_room("R1", Rect2(0, 0, 100, 100), 0, "")
	world.set_room_value("R1", MDS25DView.ROOM_ANIM_KEY, {"clips": {"A": {"speed": 2.0}}})
	MDSWorldPanel.set_scene_3d_animation_value(world, "R1", "play", false)
	MDSWorldPanel.set_scene_3d_animation_value(world, "R1", "speed", 0.5)
	var cfg: Dictionary = world.get_room_value("R1", MDS25DView.ROOM_ANIM_KEY, {})
	check(cfg.get("play") == false and cfg.get("speed") == 0.5 and cfg.clips.A.speed == 2.0, "the World panel's fields set play and speed, keeping the clips' own (%s)" % cfg)
	world.set_room_value("R1", MDS25DView.ROOM_ANIM_KEY, null)
	MDSWorldPanel.set_scene_3d_animation_value(world, "R1", "play", false)
	MDSWorldPanel.set_scene_3d_animation_value(world, "R1", "play", null)
	check(world.get_room_value("R1", MDS25DView.ROOM_ANIM_KEY, null) == null, "...and leave nothing when set back")
