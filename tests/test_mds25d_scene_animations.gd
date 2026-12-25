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
	await _objects_on_their_own()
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

## A clip that turns three clocks at once (one with a hand under it), as Blender bakes it.
static func _clock_room() -> Node3D:
	var root := Node3D.new()
	root.name = "ClockRoom"
	var anim := Animation.new()
	anim.length = 2.0
	anim.loop_mode = Animation.LOOP_LINEAR
	for nm in ["Clock1", "Clock2", "Clock3"]:
		var c := Node3D.new()
		c.name = nm
		root.add_child(c)
		var mi := MeshInstance3D.new()
		mi.name = "Face"
		mi.mesh = BoxMesh.new()
		c.add_child(mi)
		var t := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(t, NodePath(nm))
		for k in 3:
			anim.rotation_track_insert_key(t, k, Quaternion(Vector3.FORWARD, k * PI * 0.5))
	var hand := Node3D.new()
	hand.name = "Hand"
	root.get_node("Clock2").add_child(hand)
	var h := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(h, NodePath("Clock2/Hand"))
	anim.position_track_insert_key(h, 0.0, Vector3.ZERO)
	anim.position_track_insert_key(h, 2.0, Vector3(0, 1, 0))
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"Clocks", anim)
	ap.add_animation_library(&"", lib)
	return root

## Each object of a clip on its own ("parts"): its own speed, direction, start, flag and sound.
func _objects_on_their_own() -> void:
	var flags := Flags.new()
	var root := _clock_room()
	var cfg := {"clips": {"Clocks": {"speed": 1.0, "sound": "saw"}},
		"parts": {"Clock2": {"speed": 0.5, "reverse": true}, "Clock3": {"flag": "clock_fixed", "sound": "laser"}, "Nope*": {"speed": 3.0}}}
	var a := MDS25DSceneAnimations.attach(root, cfg, flags)
	add_child(root)
	check(Array(a.clips()) == ["Clocks", "Clock2", "Clock3"], "objects named in parts get clips of their own (%s)" % a.clips())
	check(Array(a.parts_of("Clocks")) == ["Clock1"] and Array(a.parts_of("Clock2")) == ["Clock2", "Hand"], "...taken out of their clip, with what sits under them (%s, %s)" % [a.parts_of("Clocks"), a.parts_of("Clock2")])
	var s2 := a.clip_settings("Clock2")
	check(s2.reverse and is_equal_approx(float(s2.speed), 0.5) and s2.play and s2.loop, "an object's own settings, else its clip's (%s)" % s2)
	check(not a.clip_settings("Clock3").play and a.clip_settings("Clock3").flag == "clock_fixed", "an object can wait for a flag while its clip plays")
	check(a.clip_sound("Clocks") != null and a.clip_sound("Clock2") == null and a.clip_sound("Clock3") != null, "the clip keeps its sound; an object makes its own only when given one")
	a._process(0.5)
	var c1 := root.get_node("Clock1") as Node3D
	var c2 := root.get_node("Clock2") as Node3D
	var c3 := root.get_node("Clock3") as Node3D
	check(absf(c1.quaternion.get_angle() - PI * 0.25) < 0.05, "the clip turns the clock left in it (%.2f)" % c1.quaternion.get_angle())
	check(absf(c2.quaternion.get_angle() - PI * 0.875) < 0.08 or absf(c2.quaternion.get_angle() - PI * 0.875) > TAU - 0.08 or absf(TAU - c2.quaternion.get_angle() - PI * 0.875) < 0.08, "a reversed object at half speed turns back from the end (%.2f)" % c2.quaternion.get_angle())
	check(c3.quaternion.get_angle() < 0.01, "an object waiting for its flag stays still")
	flags.set_flag("clock_fixed", true)
	a._process(0.5)
	check(c3.quaternion.get_angle() > 0.1, "...and turns once the flag is set")
	a.set_reverse("Clock2", false)
	check(not a.info().filter(func(i: Dictionary) -> bool: return i.name == "Clock2")[0].reverse, "set_reverse() turns it round")
	a.set_clip_speed("Clock2", 2.0)
	check(is_equal_approx(a.info().filter(func(i: Dictionary) -> bool: return i.name == "Clock2")[0].speed, 2.0), "set_clip_speed() keeps its direction")
	root.queue_free()
	var off := _clock_room()
	var b := MDS25DSceneAnimations.attach(off, {"parts": {"Clock*": {"offset": 0.5}}})
	add_child(off)
	check(Array(b.clips()) == ["Clock1", "Clock2", "Clock3"] and absf(b.position("Clock1") - 0.5) < 0.01, "an offset starts an object that far into its clip; a wildcard names many (%s)" % b.clips())
	off.queue_free()
	var reading := _clock_room()
	var described := MDS25DSceneAnimations.describe(reading, cfg)
	var names: Array = described.map(func(d: Dictionary) -> String: return d.name)
	check(Array(a.made_clips()) == ["Clocks"], "made_clips() lists the clips as made")
	var made := a.made_parts("Clocks")
	var hand := made.filter(func(p: Dictionary) -> bool: return p.name == "Hand")
	check(made.size() == 4 and hand.size() == 1 and hand[0].under == "Clock2", "made_parts() lists every object a clip moves, with the one each sits under (%s)" % [made])
	check(a.part_settings("Clock2", "Clocks").own and is_equal_approx(a.part_settings("Clock2", "Clocks").speed, 0.5) and not a.part_settings("Clock1", "Clocks").own, "part_settings(): an object's own, else its clip's")
	check(names == ["Clocks", "Clock2", "Clock3"] and described[0].parts == PackedStringArray(["Clock1"]) and described[1].part_of == "Clocks" and described[1].reverse, "describe() lists the objects' clips and what each clip moves (%s)" % [described])
	reading.free()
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
	await _several_flags()
	await _dials()
	await get_tree().process_frame

func _several_flags() -> void:
	var kit := Flags.new()
	var made := _scene({"clips": {"GateOpen": {"flag": "Bell Rung, !mended"}}}, kit)
	var a: MDS25DSceneAnimations = made[1]
	var gate := made[0].get_node("Gate") as Node3D
	check(absf(gate.position.y) < 0.01, "a clip that asks for several flags waits for all of them")
	kit.set_flag("other")
	check(not a.is_playing("GateOpen"), "...another flag is nothing to it")
	kit.set_flag("bell_rung")
	a._process(1.2)
	check(absf(gate.position.y - Anim.GATE_RISE) < 0.01, "...then plays")
	kit.set_flag("mended")
	a._process(1.2)
	check(absf(gate.position.y) < 0.01, "...and plays back when one it wants not set is")
	made[0].queue_free()
	made = _scene({"clips": {"GateOpen": {"flag": "bell_rung, !mended"}}}, kit)
	check(absf((made[0].get_node("Gate") as Node3D).position.y) < 0.01, "...as it stands when the scene loads again")
	made[0].queue_free()
	# Once: played each time the flag is set, never back.
	made = _scene({"clips": {"GateOpen": {"flag": "struck", "once": true}}}, kit)
	a = made[1]
	gate = made[0].get_node("Gate") as Node3D
	kit.set_flag("struck")
	a._process(0.5)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.03, "a clip that plays once plays when its flag is set")
	kit.set_flag("struck", false)
	check(not a.is_playing("GateOpen") and absf(gate.position.y) < 0.01, "...and never back")
	kit.set_flag("struck")
	a._process(0.5)
	check(a.is_playing("GateOpen") and absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.03, "...and again the next time")
	made[0].queue_free()

func _dials() -> void:
	var kit := Flags.new()
	var made := _scene({"clips": {"GateOpen": {"flag": "level", "steps": 2, "start": 1}, "WheelSpin": {"flag": "hour", "steps": 4, "loop": true}}}, kit)
	var a: MDS25DSceneAnimations = made[1]
	var gate := made[0].get_node("Gate") as Node3D
	check(a.is_dial("GateOpen") and not a.is_dial("VineSway") and absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.02, "a clip with steps stands where its flag's number says, its start before it is set (%.2f)" % gate.position.y)
	a._process(0.5)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.5) < 0.02 and not a.is_playing("GateOpen"), "...and stays there")
	kit.set_flag("level", 2)
	check(a.is_playing("GateOpen"), "...goes on when it changes")
	a._process(0.25)
	check(absf(gate.position.y - Anim.GATE_RISE * 0.75) < 0.03, "...at its speed (%.2f)" % gate.position.y)
	a._process(1.0)
	check(absf(gate.position.y - Anim.GATE_RISE) < 0.01 and not a.is_playing("GateOpen"), "...as far as it says")
	kit.set_flag("level", 0)
	a._process(2.0)
	check(absf(gate.position.y) < 0.01, "...and back")
	var whole := a.length("WheelSpin")
	kit.set_flag("hour", 3)
	a._process(whole)
	check(absf(a.position("WheelSpin") - whole * 0.75) < 0.01, "a looping dial goes round")
	kit.set_flag("hour", 0)
	a._process(whole * 0.125)
	check(absf(a.position("WheelSpin") - whole * 0.875) < 0.01, "...on past the top, the short way (%.2f of %.2f)" % [a.position("WheelSpin"), whole])
	a._process(whole)
	check(fposmod(a.position("WheelSpin") + 0.005, whole) < 0.01, "...to its start")
	made[0].queue_free()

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
	var rows := 1
	for c in dock.animations.made_clips():
		rows += 1 + dock.animations.made_parts(c).size()
	var cols := MDS25DPreview.TABLE_COLUMNS.size()
	var titles: Array = []
	for i in range(0, grid.get_child_count() if grid else 0, cols):
		titles.append((grid.get_child(i) as Label).text.strip_edges())
	check(grid and grid.get_child_count() == cols * rows and rows > 1 + dock.animations.made_clips().size(), "the Animations table has a row for each clip and each object it moves (%s)" % [titles])
	check(titles.has("Wheel") and titles.has("Gate"), "...the wheel and the gate among them")
	check(dock.animations and not dock.animations.is_playing("GateOpen"), "...and the dock plays as they say")
	dock.set_clip_value("WheelSpin", "speed", null)
	dock.set_clip_value("GateOpen", "flag", null)
	check(world.get_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, null) == null, "settings put back leave nothing in the world")
	table.free()
	# One object on its own, from the table: saved in the world file, and played so.
	dock.set_part_value("Wheel", "speed", 2.0)
	dock.set_part_value("Wheel", "reverse", true)
	dock.set_part_value("Wheel", "offset", 0.5)
	var on_disk := MDSWorld.load_world(Fixture.WORLD).get_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, {}) as Dictionary
	check(on_disk.get("parts", {}).get("Wheel", {}) == {"speed": 2.0, "reverse": true, "offset": 0.5}, "an object's settings are saved in the world file at once (%s)" % on_disk)
	dock.rebuild()
	var ws := dock.animations.part_settings("Wheel", "WheelSpin")
	check(dock.animations.has_clip("Wheel") and ws.own and is_equal_approx(ws.speed, 2.0) and ws.reverse, "...and it plays on its own, as set (%s)" % ws)
	var in_game := MDS25DSceneAnimations.attach(Anim.make(), on_disk)
	check(Array(in_game.clips()).has("Wheel") and is_equal_approx(in_game.clip_settings("Wheel").speed, 2.0), "the game plays it as the world file says")
	in_game.root.free()
	table = dock.clips_editor()
	grid = table.find_children("*", "GridContainer", true, false).pop_front() as GridContainer
	var reset_on := false
	for i in range(0, grid.get_child_count(), cols):
		if (grid.get_child(i) as Label).text.strip_edges() == "Wheel":
			reset_on = not (grid.get_child(i + cols - 1) as Button).disabled
	check(reset_on, "its row's reset button is on")
	table.free()
	dock.reset_part("Wheel")
	check(MDSWorld.load_world(Fixture.WORLD).get_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, null) == null, "reset puts it back with its clip, in the file too")
	# A clip an MDS25DClipBodies plays: its platforms and hazards are set on that node.
	var traps := MDS25DClipBodies.new()
	traps.name = "Traps"
	traps.clip = "GateOpen"
	room.add_child(traps)
	var gate_body := MDSPlatform.new()
	gate_body.name = "Gate"
	traps.add_child(gate_body)
	var lone := MDSPlatform.new()
	lone.name = "Lift9"
	traps.add_child(lone)
	var edits: Array = []
	dock.edit_property = func(node: Object, property: String, value: Variant) -> void:
		edits.append(property)
		node.set(property, value)
	table = dock.clips_editor()
	grid = table.find_children("*", "GridContainer", true, false).pop_front() as GridContainer
	titles.clear()
	for i in range(0, grid.get_child_count(), cols):
		titles.append((grid.get_child(i) as Label).text.strip_edges())
	check(titles.has("Gate (platform)") and not titles.has("Gate") and titles.any(func(t: String) -> bool: return t.begins_with("GateOpen") and "MDS25DClipBodies" in t), "a clip an MDS25DClipBodies plays lists its platforms and hazards (%s)" % [titles])
	check(titles.any(func(t: String) -> bool: return t.begins_with("Lift9: no part")), "...and says which of them the clip doesn't move")
	table.free()
	dock.set_body_part(traps, "Gate", "speed", 0.5)
	dock.set_body_part(traps, "Gate", "reverse", true)
	dock.set_body_part(traps, "Gate", "flag", "lift_lever")
	dock.set_body_part(traps, "Gate", "flag_inverted", true)
	check(traps.parts == {"Gate": {"speed": 0.5, "reverse": true, "flag": "lift_lever", "flag_inverted": true}} and edits.size() == 4, "its settings go on the MDS25DClipBodies node, through the editor (%s)" % traps.parts)
	check(world.get_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, null) == null, "...not in the world")
	dock.set_body_part(traps, "Gate", "paused", true)
	check(traps.part_settings("Gate").paused, "Plays off pauses it")
	dock.set_body_part(traps, "Gate", "speed", 1.0)
	check(not traps.parts.Gate.has("speed"), "a default takes the setting out")
	dock.reset_body_part(traps, "Gate")
	check(traps.parts.is_empty(), "reset takes them all out")
	dock.edit_property = Callable()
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
