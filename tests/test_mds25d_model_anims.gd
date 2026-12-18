extends "res://tests/test_case.gd"
## MDS25DModel and a model's own animations:
## - the animations embedded in a model (.fbx, .glb...) listed, the object name before "|" never
##   matching a state by itself;
## - the inspector's Animation map: a dropdown of them for each movement state, written to animations;
## - animation_fps holding poses in whole frames, animation_speed, and loop_moves;
## - a state's own frames a second (animation_fps_by_state), set beside its animation.

## Stands in for a body: its state machine's state, as MDSPlayer's machine reports it.
class FakeMachine extends RefCounted:
	var state: StringName = &"Idle"
	func get_state() -> StringName:
		return state

class FakeBody extends Node2D:
	var machine := FakeMachine.new()
	var velocity := Vector2.ZERO
	var facing := 1

func _run() -> void:
	_names()
	_map()
	_fps_map()
	await _playback()
	await _per_state()

## A model like an .fbx export: a mesh and an AnimationPlayer whose animations carry the object's
## name ("Runner|Sprint"), none of them looping, and Godot's RESET.
static func make_model() -> PackedScene:
	var root := Node3D.new()
	root.name = "Runner"
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 1.8, 0.3)
	mi.mesh = box
	mi.position.y = 0.9
	root.add_child(mi)
	mi.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for a: Array in [["Runner|Breathing", 2.0], ["Runner|Sprint", 0.5], ["Runner|Airborne", 0.6], ["Runner|Swing_Sword", 0.5], ["RESET", 0.001]]:
		var an := Animation.new()
		an.length = a[1]
		var t := an.add_track(Animation.TYPE_VALUE)
		an.track_set_path(t, NodePath("MeshInstance3D:position:x"))
		an.track_insert_key(t, 0.0, 0.0)
		an.track_insert_key(t, an.length, 1.0)
		lib.add_animation(a[0], an)
	ap.add_animation_library("", lib)
	root.add_child(ap)
	ap.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps

func _names() -> void:
	var scene := make_model()
	var names := MDS25DModelCheck.animation_names(scene)
	check(names == PackedStringArray(["Runner|Airborne", "Runner|Breathing", "Runner|Sprint", "Runner|Swing_Sword"]), "a model's own animations are listed, RESET left out (%s)" % names)
	check(MDS25DModelCheck.animation_names(null).is_empty(), "...none without a model")
	check(MDS25DModelCheck.anim_for("run", Array(names), {}) == "", "\"Runner|...\" doesn't play for Run just for its object's name")
	check(MDS25DModelCheck.anim_for("idle", ["Armature|Idle", "Armature|Walk"], {}) == "Armature|Idle", "\"Armature|Idle\" still plays for Idle")
	check(MDS25DModelCheck.anim_for("run", ["Rig|run_loop"], {}) == "Rig|run_loop", "...and \"Rig|run_loop\" for Run")
	check(MDS25DModelCheck.short_name("Runner|Sprint") == "Sprint" and MDS25DModelCheck.short_name("Idle") == "Idle", "short_name drops the object name")

func _prop(m: Object, name: String) -> Dictionary:
	for p in m.get_property_list():
		if p.name == name:
			return p
	return {}

func _map() -> void:
	var player := MDSPlayer.new()
	var m := MDS25DModel.new()
	player.add_child(m)
	check(_prop(m, "animation_map/Idle").is_empty(), "without a model there is no animation dropdown")
	m.model = make_model()
	check(m.model_animations().size() == 4, "the model's animations are read for the inspector")
	var idle := _prop(m, "animation_map/Idle")
	check(idle.get("hint") == PROPERTY_HINT_ENUM and idle.get("usage") == PROPERTY_USAGE_EDITOR, "each movement state gets a dropdown, not saved by itself")
	check(str(idle.get("hint_string")) == "(by name),Runner|Airborne,Runner|Breathing,Runner|Sprint,Runner|Swing_Sword", "...offering found-by-name and each animation (%s)" % idle.get("hint_string"))
	for st in MDSPlayer.STATE_NAMES:
		if _prop(m, "animation_map/" + st).is_empty():
			check(false, "the player's state %s is in the Animation map" % st)
	check(not _prop(m, "animation_map/WallRun").is_empty() and not _prop(m, "animation_map/Swing").is_empty(), "...every state of the player's, WallRun and Swing too")
	check(m.get(&"animation_map/Run") == MDS25DModel.BY_NAME, "an unmapped state reads (by name)")
	m.set(&"animation_map/Run", "Runner|Sprint")
	m.set(&"animation_map/Fall", "Runner|Airborne")
	check(m.animations == {"Run": "Runner|Sprint", "Fall": "Runner|Airborne"}, "picking one writes it into animations (%s)" % m.animations)
	check(m.get(&"animation_map/Run") == "Runner|Sprint", "...and reads back")
	m.set(&"animation_map/Run", MDS25DModel.BY_NAME)
	check(m.animations == {"Fall": "Runner|Airborne"}, "(by name) takes it out of the map")
	m.animations = {"Fall": "Runner|Airborne", "Slash": "Runner|Swing_Sword"}
	check(not _prop(m, "animation_map/Slash").is_empty(), "an attack id already mapped shows in the Animation map too")
	player.free()

	var enemy := FakeBody.new()
	var e := MDS25DModel.new()
	enemy.add_child(e)
	e.model = make_model()
	check(not _prop(e, "animation_map/Patrol").is_empty() and not _prop(e, "animation_map/Chase").is_empty() and _prop(e, "animation_map/WallRun").is_empty(), "an enemy's map lists an enemy's states")
	enemy.free()

func _fps_map() -> void:
	var player := MDSPlayer.new()
	var m := MDS25DModel.new()
	player.add_child(m)
	var fig := _prop(m, "animation_map/Run fps")
	check(fig.get("type") == TYPE_INT and fig.get("hint") == PROPERTY_HINT_RANGE and str(fig.get("hint_string")) == "0,60,1" and fig.get("usage") == PROPERTY_USAGE_EDITOR,
		"each state has its own frames a second, the built-in figure's too (%s)" % fig)
	check(not _prop(m, "animation_map/Attack fps").is_empty(), "...and attacks have one")
	m.model = make_model()
	var names: Array = m.get_property_list().map(func(p: Dictionary) -> String: return p.name)
	var at := names.find("animation_map/Run")
	check(at >= 0 and names[at + 1] == "animation_map/Run fps", "with a model, a state's frames a second sit right under its animation")
	check(m.get(&"animation_map/Run fps") == 0, "a state not set reads 0 (the model's frames a second)")
	m.set(&"animation_map/Run fps", 12)
	m.set(&"animation_map/Idle fps", 6)
	check(m.animation_fps_by_state == {"Run": 12, "Idle": 6}, "setting one writes it into animation_fps_by_state (%s)" % m.animation_fps_by_state)
	check(m.get(&"animation_map/Run fps") == 12, "...and reads back")
	m.set(&"animation_map/Run fps", 0)
	check(m.animation_fps_by_state == {"Idle": 6}, "0 takes it out")
	m.set(&"animation_map/Idle fps", 90)
	check(m.animation_fps_by_state == {"Idle": 60}, "...and more than 60 is held at 60")
	m.animation_fps = 10
	check(m.fps_for(&"Idle") == 60 and m.fps_for(&"Run") == 10, "a state's own frames a second win, the others use animation_fps")
	player.free()

func _playback() -> void:
	var body := FakeBody.new()
	add_child(body)
	var m := MDS25DModel.new()
	m.model = make_model()
	m.animations = {"Idle": "Runner|Breathing", "Run": "Runner|Sprint"}
	m.animation_fps = 10
	body.add_child(m)
	RenderingServer.frame_pre_draw.disconnect(m._on_pre_draw)
	m.set_process(false)
	var ap := m.player
	check(ap != null and ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "animation_fps steps the model's animation by hand")
	check(ap.current_animation == "Runner|Breathing", "Idle plays the animation picked for it (%s)" % ap.current_animation)
	var start := ap.current_animation_position
	m.sync(0.05)
	check(is_equal_approx(ap.current_animation_position, start), "less than a frame of 1/10 s: the pose holds")
	m.sync(0.05)
	check(is_equal_approx(ap.current_animation_position, start + 0.1), "a whole frame: it moves on 0.1 s (%s)" % ap.current_animation_position)
	m.sync(0.03)
	m.sync(0.08)
	check(is_equal_approx(ap.current_animation_position, start + 0.2), "time left over carries to the next frame (%s)" % ap.current_animation_position)
	m.animation_speed = 2.0
	check(is_equal_approx(ap.speed_scale, 2.0), "animation_speed sets the speed")
	m.sync(0.1)
	check(is_equal_approx(ap.current_animation_position, start + 0.4), "...twice as fast: one frame moves it 0.2 s (%s)" % ap.current_animation_position)
	m.animation_speed = 1.0
	m.animation_fps = 0
	check(ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "animation_fps 0 plays it smoothly again")

	# Sprint lasts 0.5 s and doesn't loop in its file: loop_moves starts it again.
	m.animation_fps = 20
	body.machine.state = &"Run"
	m.sync(0.05)
	check(ap.current_animation == "Runner|Sprint", "Run plays its animation")
	for i in 14:
		m.sync(0.05)
	check(ap.is_playing() and ap.current_animation == "Runner|Sprint", "past its end, a movement state's animation plays again")
	m.loop_moves = false
	for i in 14:
		m.sync(0.05)
	check(not ap.is_playing(), "loop_moves off: it stops at its end")
	body.queue_free()
	await get_tree().process_frame

func _per_state() -> void:
	var body := FakeBody.new()
	add_child(body)
	var m := MDS25DModel.new()
	m.model = make_model()
	m.animations = {"Idle": "Runner|Breathing", "Run": "Runner|Sprint"}
	m.animation_fps_by_state = {"Run": 10}
	body.add_child(m)
	RenderingServer.frame_pre_draw.disconnect(m._on_pre_draw)
	m.set_process(false)
	var ap := m.player
	check(ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "one state with frames a second steps the animation by hand")
	var start := ap.current_animation_position
	m.sync(0.03)
	check(is_equal_approx(ap.current_animation_position, start + 0.03), "Idle, with none of its own and animation_fps 0, still moves smoothly (%s)" % ap.current_animation_position)
	body.machine.state = &"Run"
	m.sync(0.05)
	check(ap.current_animation == "Runner|Sprint", "Run plays its animation")
	var run_start := ap.current_animation_position
	m.sync(0.03)
	check(is_equal_approx(ap.current_animation_position, run_start), "Run at its own 10 a second: 0.08 s, less than a frame, holds the pose")
	m.sync(0.02)
	check(is_equal_approx(ap.current_animation_position, run_start + 0.1), "...a whole frame moves it on 0.1 s (%s)" % ap.current_animation_position)
	m.animation_fps_by_state = {}
	check(ap.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "none left: smooth again")
	body.queue_free()
	await get_tree().process_frame
