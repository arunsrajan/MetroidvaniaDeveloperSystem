extends "res://tests/test_case.gd"
## What puzzle rooms are made of: MDSSequence (things in the right order) and its MDSSequenceHint,
## MDSSwitch SET, MDSMovingPlatform ONCE, a cutscene's ROOM step, and in MDS 2.5D an object that is a
## part of the room's own 3D scene (MDS25DObject.part) and clips that follow a compared flag.

const Fixture := preload("res://tests/game_fixture.gd")
const SCENE := "res://tests/tmp/parts_room.tscn"
const FLOOR := 576.0

var game: MDSWorldGame
var kit: MDSGameplay
var view: MDS25DView
var notices: PackedStringArray = []

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_static_checks()
	Fixture.build()
	_save_scene()
	_add_objects()
	await _start()
	_sequence()
	await _hint()
	_prompt()
	_set_switches()
	await _platform()
	await _parts_3d()
	await _room_step()
	await _reload()

func _static_checks() -> void:
	for q: Array in [["sequence", MDSSequence], ["sequence_hint", MDSSequenceHint]]:
		var placed := MDSRoomObjects.gameplay_object(q[0], Vector2(300, 0), FLOOR)
		check(is_instance_of(placed, q[1]), "the Room view can place a %s" % q[0])
		placed.free()
		check(MDSMcpValues.can_make(MDSRoomObjects.GAMEPLAY_OBJECTS[q[0]], "node"), "the MCP tools can make one")
	var s := MDSSwitch.new()
	s.mode = MDSSwitch.Mode.SET
	s.flag = "level"
	s.value = 2
	check(s.get_meta(&"mds_grants") == PackedStringArray(["flag:level", "flag:level=2"]), "a SET switch grants its flag at its value")
	s.free()
	check(MDSSequence.chime(440.0) == MDSSequence.chime(440.0), "a note is made once")
	check(MDSCutsceneStep.fields_of(MDSCutsceneStep.Kind.ROOM) == ["room", "gate", "to"], "a ROOM step has its fields")

func _node(n: String) -> Node:
	return game.room_node.get_node(n)

func _sequence() -> void:
	var s := _node("Tune") as MDSSequence
	var got := {"steps": [], "wrong": 0, "done": 0}
	s.advanced.connect(func(n: int) -> void: got.steps.append(n))
	s.mistaken.connect(func() -> void: got.wrong += 1)
	s.completed.connect(func() -> void: got.done += 1)
	check(s.get_switches().size() == 3 and s.get_meta(&"mds_grants") == PackedStringArray(["flag:tune"]), "a sequence takes its switches and grants its flag")
	check(s.note_of(1) == 300.0 and s.note_of(2) > 392.0, "a note given is used, the others go up a scale")
	# The order is 2 1 2 3.
	for n in [2, 1, 1]:
		_strike(s, n)
	check(got.steps == [1, 2] and got.wrong == 1 and s.progress == 0 and not s.is_solved(), "a wrong one starts it over (%s)" % got)
	for n in [2, 1, 2, 1]:
		_strike(s, n)
	check(s.progress == 2 and got.done == 0, "what can be the beginning again still counts (%d)" % s.progress)
	for n in [2, 3]:
		_strike(s, n)
	check(got.done == 1 and s.is_solved() and MDSGameplay.truthy(kit.get_flag("tune")), "the right order solves it and sets its flag")
	_strike(s, 1)
	check(got.done == 1 and s.is_solved(), "it stays solved")

## No frame is drawn in a headless run: the 3D is put in place by hand.
func _sync() -> void:
	for n in game.room_node.find_children("Look", "", true, false):
		(n as MDS25DObject).sync(0.0)

func _strike(s: MDSSequence, n: int) -> void:
	var sw := s.get_switches()[n - 1]
	sw.is_on = false
	sw.activate()

func _hint() -> void:
	var h := _node("Half") as MDSSequenceHint
	check(h.get_steps() == PackedInt32Array([2, 3]), "a hint tells the part of the order it is given (%s)" % h.get_steps())
	h.play()
	check(h.playing and not MDSGameplay.truthy(kit.get_flag("heard_it")), "it plays")
	await h.heard
	check(MDSGameplay.truthy(kit.get_flag("heard_it")) and h._shown == [2, 3], "heard to its end, it sets its flag and still shows the marks")

func _set_switches() -> void:
	var one := _node("ValveOne") as MDSSwitch
	var two := _node("ValveTwo") as MDSSwitch
	two.activate()
	check(int(kit.get_flag("level", 0)) == 0 and notices.has("Too stiff"), "a switch says its own words while it is locked (%s)" % ", ".join(notices))
	one.activate()
	check(int(kit.get_flag("level", 0)) == 1 and one.is_on and not two.is_on, "a SET switch sets its value")
	two.activate()
	check(int(kit.get_flag("level", 0)) == 2 and two.is_on and not one.is_on, "another with the same flag sets another, and the first is off")

func _platform() -> void:
	var p := _node("Step") as MDSMovingPlatform
	var at := p.position
	await physics_frames(20)
	check(p.position == at, "a platform waits for its condition")
	kit.set_flag("rise")
	await physics_frames(60)
	check(p.position.is_equal_approx(at + Vector2(0, -128)), "ONCE: it goes to the end of its route (%s)" % p.position)
	await physics_frames(60)
	check(p.position.is_equal_approx(at + Vector2(0, -128)), "and stays there")

func _parts_3d() -> void:
	var built := view.rooms[game.current_room] as Node3D
	var step := built.find_child("StepPart", true, false) as Node3D
	var sand := built.find_child("SandPart", true, false) as Node3D
	var lever := built.find_child("LeverPart", true, false) as Node3D
	var shown := (_node("Step/Look") as MDS25DObject)
	await get_tree().process_frame
	_sync()
	check(shown.instance == null and is_zero_approx((_node("Step") as Node2D).self_modulate.a), "an object that is a part of the 3D scene has no shape of its own, and its 2D drawing is hidden")
	check_near(step.position.y, -6.0 + 128.0 / 64.0, 0.02, "the part goes where the platform goes (%.2f)" % step.position.y)
	var ground := _node("Sand") as MDSRisingGround
	kit.set_flag("sand", 1)
	await physics_frames(60)
	await get_tree().process_frame
	_sync()
	check(is_equal_approx(ground.height, 64.0) and absf(sand.scale.y - 0.5) < 0.02, "a rising ground's part is stretched to its height (%.2f)" % sand.scale.y)
	kit.set_flag("sand", 0)
	await physics_frames(60)
	await get_tree().process_frame
	_sync()
	check(not sand.visible, "and gone at 0")
	check(_node("ValveOne/Look").instance == null, "kind none gives no look")
	# The lever's clip follows level>=2, met since the switches.
	for i in 30:
		await get_tree().process_frame
	check_near(lever.position.x, 3.0, 0.05, "a clip follows a compared flag (%.2f)" % lever.position.x)
	kit.set_flag("level", 3)
	await get_tree().process_frame
	check_near(lever.position.x, 3.0, 0.05, "it isn't played again while it stays met")
	kit.set_flag("level", 1)
	for i in 40:
		await get_tree().process_frame
	check_near(lever.position.x, 2.0, 0.05, "and goes back when it isn't (%.2f)" % lever.position.x)

func _room_step() -> void:
	var p := MDSCutscenePlayer.new()
	game.room_node.add_child(p)
	var c := MDSCutscene.new()
	c.id = "leave"
	var steps: Array[MDSCutsceneStep] = [
		MDSCutsceneStep.make(MDSCutsceneStep.Kind.LOCK_PLAYER),
		MDSCutsceneStep.make(MDSCutsceneStep.Kind.ROOM, {"room": "Crypt_01", "to": Vector2(500, FLOOR)}),
		MDSCutsceneStep.make(MDSCutsceneStep.Kind.SET_FLAG, {"flag": "arrived"}),
		MDSCutsceneStep.make(MDSCutsceneStep.Kind.UNLOCK_PLAYER)]
	c.steps = steps
	var ends: Array = []
	p.finished.connect(func(_c: MDSCutscene, _s: bool) -> void: ends.append(game.current_room))
	await p.play(c)
	await physics_frames(5)
	check(game.current_room == "Crypt_01" and ends == ["Crypt_01"], "a ROOM step takes the player to another room, and the cutscene goes on there (%s)" % game.current_room)
	check_near(game.player.global_position.x, game.world.get_origin("Crypt_01").x + 500.0, 4.0, "they stand where it says")
	check(MDSGameplay.truthy(kit.get_flag("arrived")) and not (game.player as MDSPlayer).is_locked(), "the steps after it are done, and the player has the controls back")
	check(not is_instance_valid(p), "its player is gone at the end")

## Back in the room: what was done stands as it was left.
func _reload() -> void:
	await game.load_room("Garden_01")
	await physics_frames(3)
	var p := _node("Step") as MDSMovingPlatform
	check(p.position.is_equal_approx(Vector2(640, 384 - 128)), "ONCE: with the condition met it is at its end as the room loads (%s)" % p.position)
	await get_tree().process_frame
	_sync()
	var step := (view.rooms["Garden_01"] as Node3D).find_child("StepPart", true, false) as Node3D
	check_near(step.position.y, -4.0, 0.02, "and so is its 3D part (%.2f)" % step.position.y)
	check((_node("Tune") as MDSSequence).is_solved(), "the sequence is still solved")

func _save_scene() -> void:
	var root := Node3D.new()
	for q: Array in [["StepPart", Vector3(10, -6, 0)], ["SandPart", Vector3(14, -9, 0)], ["LeverPart", Vector3(2, -8, 0)]]:
		var n := Node3D.new()
		n.name = q[0]
		n.position = q[1]
		root.add_child(n)
		n.owner = root
	var anim := Animation.new()
	anim.length = 0.2
	var t := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(t, NodePath("LeverPart"))
	anim.position_track_insert_key(t, 0.0, Vector3(2, -8, 0))
	anim.position_track_insert_key(t, 0.2, Vector3(3, -8, 0))
	var lib := AnimationLibrary.new()
	lib.add_animation(&"Lever", anim)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	ap.add_animation_library(&"", lib)
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, SCENE)
	root.free()

func _look(of: Node, part: String) -> void:
	var o := MDS25DObject.new()
	o.name = "Look"
	if part.is_empty():
		o.kind = "none"
	o.part = part
	of.add_child(o)

func _add_objects() -> void:
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_room_value("Garden_01", MDS25DView.ROOM_SCENE_KEY, SCENE)
	world.set_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, {"clips": {"Lever": {"flag": "level>=2"}}})
	world.save()
	var path := Fixture.DIR + "/garden_01.tscn"
	var root: Node = (load(path) as PackedScene).instantiate()
	root.get_node("Guard").free()
	var tune := MDSSequence.new()
	tune.name = "Tune"
	tune.order = PackedInt32Array([2, 1, 2, 3])
	tune.notes = PackedFloat32Array([300.0])
	tune.flag = "tune"
	tune.position = Vector2(300, FLOOR)
	for i in 3:
		var s := MDSSwitch.new()
		s.name = "Pipe%d" % (i + 1)
		s.mode = MDSSwitch.Mode.TIMED
		s.trigger = MDSSwitch.Trigger.INTERACT
		s.position = Vector2(i * 90, -24)
		tune.add_child(s)
	root.add_child(tune)
	var half := MDSSequenceHint.new()
	half.name = "Half"
	half.sequence = ^"../Tune"
	half.first = 3
	half.count = 2
	half.gap = 0.1
	half.flag = "heard_it"
	half.position = Vector2(900, FLOOR - 24)
	root.add_child(half)
	for i in 2:
		var v := MDSSwitch.new()
		v.name = ["ValveOne", "ValveTwo"][i]
		v.mode = MDSSwitch.Mode.SET
		v.flag = "level"
		v.value = i + 1
		v.trigger = MDSSwitch.Trigger.INTERACT
		if i == 1:
			v.requires = PackedStringArray(["flag:level>=1"])
			v.locked_text = "Too stiff"
		v.position = Vector2(700 + i * 80, FLOOR - 24)
		_look(v, "")
		root.add_child(v)
	var step := MDSMovingPlatform.new()
	step.name = "Step"
	step.mode = MDSMovingPlatform.Mode.ONCE
	step.start = MDSMovingPlatform.Start.ON_CONDITION
	step.condition = "flag:rise"
	step.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -128)])
	step.speed = 400.0
	step.position = Vector2(640, 384)
	_look(step, "StepPart")
	root.add_child(step)
	var sand := MDSRisingGround.new()
	sand.name = "Sand"
	sand.flag = "sand"
	sand.heights = PackedFloat32Array([0, 64, 128])
	sand.speed = 400.0
	sand.width = 64
	sand.position = Vector2(896, FLOOR)
	_look(sand, "SandPart")
	root.add_child(sand)
	check(save_scene(root, path) == OK, "Garden_01 saved with its objects")
	root.free()
	load_fresh(path)

func _start() -> void:
	game = Fixture.make_game()
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	kit.notice.connect(func(t: String) -> void: notices.append(t))
	game.remove_child(game.player)
	game.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	game.add_child(pl)
	game.player = pl
	view = MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await physics_frames(3)

## The prompt goes once a lever is thrown for good.
func _prompt() -> void:
	var s := MDSSwitch.new()
	s.trigger = MDSSwitch.Trigger.INTERACT
	game.room_node.add_child(s)
	s._on_body_entered(game.player)
	check(s._label and s._label.visible, "a lever shows its prompt to a player beside it")
	s.activate()
	check(s.is_on and not s._label.visible, "...and not once it is thrown for good")
	s.free()
