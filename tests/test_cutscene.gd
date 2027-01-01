extends "res://tests/test_case.gd"
## Cutscenes: MDSCutsceneStep shows only its kind's fields, MDSCutscene finds labels and problems,
## MDSCutscenePlayer locks the player, walks and moves actors, holds the camera, plays dialogue,
## sets flags, branches, fades, and gives everything back at the end; a skip leaves the same
## result at once; MDSCutsceneTrigger plays once; MDSPlayer locks by reason.

const Fixture := preload("res://tests/game_fixture.gd")
const K := MDSCutsceneStep.Kind

var game: MDSWorldGame
var kit: MDSGameplay
var box: MDSDialogueBox
var director: MDSCameraDirector

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_resources()
	Fixture.build()
	game = _game()
	add_child(game)
	await game.room_loaded
	await physics_frames(5)
	await _locks()
	await _plays()
	await _skips()
	await _parallel()
	await _gives()
	await _videos()
	await _trigger()
	await _preview()
	game.queue_free()
	await get_tree().process_frame
	get_tree().paused = false

func _resources() -> void:
	var s := MDSCutsceneStep.make(K.DIALOGUE, {"seconds": 3.0, "nope": 1})
	check(s.kind == K.DIALOGUE and is_equal_approx(s.seconds, 3.0), "make sets the kind and fields, skipping unknown ones")
	var shown := []
	for p in s.get_property_list():
		if p.usage & PROPERTY_USAGE_EDITOR and str(p.name) in ["target", "dialogue", "speaker", "seconds", "zoom", "flag"]:
			shown.append(str(p.name))
	shown.sort()
	check(shown == ["dialogue", "speaker"], "the inspector shows only the kind's fields (%s)" % [shown])
	check(MDSCutsceneStep.make(K.WAIT, {"seconds": 2}).describe() == "Wait 2.0s", "describe says what a step does")
	var c := MDSCutscene.new()
	c.steps = [MDSCutsceneStep.make(K.BRANCH, {"condition": "flag:x", "goto": "later"}), MDSCutsceneStep.make(K.DIALOGUE), MDSCutsceneStep.make(K.WAIT, {"label": "later"}), MDSCutsceneStep.make(K.CAMERA_FOCUS, {"target": NodePath("Nobody")})]
	check(c.find_label("later") == 2 and c.find_label("x") == -1, "find_label finds a labelled step")
	var root := Node2D.new()
	var probs := c.problems(root)
	check(probs.size() == 2 and probs[0].begins_with("Step 2") and "Nobody" in probs[1], "problems names a step with no dialogue and a path not in the room (%s)" % [probs])
	var gift := MDSCutscene.new()
	gift.steps = [MDSCutsceneStep.make(K.ABILITY), MDSCutsceneStep.make(K.SET_FLAG, {"flag": "Woken"})]
	check(gift.problems().size() == 1 and "ability" in gift.problems()[0], "a step that gives no ability is a problem")
	gift.steps[0].ability = load("res://addons/MetroidvaniaDeveloperSystem/gameplay/data/rewind.tres")
	var giver := MDSCutsceneTrigger.new()
	giver.cutscene = gift
	check(gift.steps[0].describe() == "Give rewind" and giver.get_meta(&"mds_grants") == PackedStringArray(["rewind", "flag:woken"]), "a trigger says what its cutscene gives")
	giver.free()
	c.steps[0].goto = "gone"
	check(c.problems().size() == 2 and "gone" in c.problems()[0], "and a branch to a missing label")
	root.free()

func _locks() -> void:
	var p := game.player as MDSPlayer
	p.lock_input(&"a")
	p.lock_input(&"b")
	p.unlock_input(&"a")
	check(p.is_locked() and p.lock_reasons() == [&"b"], "it stays locked while a reason is left")
	Input.action_press(&"move_right")
	var x := p.global_position.x
	await physics_frames(10)
	check(absf(p.global_position.x - x) < 1.0, "locked, it ignores input")
	p.unlock_input(&"b")
	await physics_frames(10)
	check(not p.is_locked() and p.global_position.x > x + 5.0, "unlocked, it moves again")
	Input.action_release(&"move_right")
	await physics_frames(20)

func _gives() -> void:
	var c := MDSCutscene.new()
	c.steps = [MDSCutsceneStep.make(K.ABILITY, {"ability": load("res://addons/MetroidvaniaDeveloperSystem/gameplay/data/rewind.tres")})]
	var cp := MDSCutscenePlayer.new()
	game.room_node.add_child(cp)
	check(not game.has_ability("rewind"), "the ability isn't there yet")
	await cp.play(c)
	check(game.has_ability("rewind"), "an ABILITY step gives it")
	cp.free()

func _plays() -> void:
	var room := game.room_node
	var p := game.player as MDSPlayer
	var guide := Node2D.new()
	guide.name = "Guide"
	guide.position = Vector2(900, 540)
	room.add_child(guide)
	var spot := Marker2D.new()
	spot.name = "Spot"
	spot.position = Vector2(p.global_position.x - room.global_position.x + 120, 500)
	room.add_child(spot)
	var cp := MDSCutscenePlayer.new()
	cp.name = "Cutscene"
	room.add_child(cp)
	var talk := MDSDialogueData.make("guide_hi", "Guide", ["Hello.", "Follow me."])
	talk.lines[1].set_flag = "heard_guide"
	var c := MDSCutscene.new()
	c.id = "meet_guide"
	c.steps = [
		MDSCutsceneStep.make(K.LOCK_PLAYER),
		MDSCutsceneStep.make(K.CAMERA_FOCUS, {"target": NodePath("Guide"), "zoom": 1.4, "seconds": 0.0, "wait": false}),
		MDSCutsceneStep.make(K.MOVE_ACTOR, {"to_node": NodePath("Spot"), "speed": 300.0}),
		MDSCutsceneStep.make(K.MOVE_ACTOR, {"target": NodePath("Guide"), "to": Vector2(800, 540), "seconds": 0.2}),
		MDSCutsceneStep.make(K.DIALOGUE, {"dialogue": talk, "speaker": NodePath("Guide")}),
		MDSCutsceneStep.make(K.SET_FLAG, {"flag": "met_guide"}),
		MDSCutsceneStep.make(K.BRANCH, {"condition": "flag:met_guide", "goto": "after"}),
		MDSCutsceneStep.make(K.SET_FLAG, {"flag": "branch_missed"}),
		MDSCutsceneStep.make(K.FADE, {"label": "after", "fade_alpha": 0.5, "seconds": 0.1}),
		MDSCutsceneStep.make(K.WAIT, {"seconds": 0.1}),
		MDSCutsceneStep.make(K.FADE, {"fade_alpha": 0.0, "seconds": 0.0}),
		MDSCutsceneStep.make(K.CAMERA_RELEASE),
		MDSCutsceneStep.make(K.UNLOCK_PLAYER),
	]
	check(c.problems(room).is_empty(), "the cutscene has no problems (%s)" % [c.problems(room)])
	var ended := []
	cp.finished.connect(func(_c: MDSCutscene, skipped: bool) -> void: ended.append(skipped))
	cp.play(c)
	await physics_frames(3)
	check(cp.playing and p.is_locked(), "it plays and locks the player")
	check(director.current_kind() == MDSCameraDirector.Kind.FOCUS, "the camera holds on the guide")
	var waited := 0
	while not box.is_open() and waited < 400:
		await physics_frames(1)
		waited += 1
	check(absf(p.global_position.x - spot.global_position.x) < 3.0, "the player walked to the spot (%s)" % p.global_position.x)
	check(guide.position.distance_to(Vector2(800, 540)) < 0.5, "the guide moved to its place")
	check(box.is_open(), "the dialogue opens")
	while box.is_open() and waited < 800:
		box.advance()
		await get_tree().process_frame
		waited += 1
	waited = 0
	while cp.playing and waited < 300:
		await get_tree().process_frame
		waited += 1
	check(not cp.playing and ended == [false], "it ends, not skipped")
	check(MDSGameplay.truthy(kit.get_flag("heard_guide")) and MDSGameplay.truthy(kit.get_flag("met_guide")), "the dialogue's and the step's flags are set")
	check(not MDSGameplay.truthy(kit.get_flag("branch_missed")), "the branch jumped past a step")
	waited = 0
	while director.is_overriding() and waited < 240:
		await get_tree().process_frame
		waited += 1
	check(not p.is_locked() and not director.is_overriding(), "the player and the camera are given back")
	check(cp._fade_rect != null and is_zero_approx(cp._fade_rect.color.a), "the fade is clear again")
	guide.free()
	spot.free()
	cp.free()

func _skips() -> void:
	var room := game.room_node
	var p := game.player as MDSPlayer
	var guide := Node2D.new()
	guide.name = "Guide"
	guide.position = Vector2(400, 500)
	room.add_child(guide)
	var cp := MDSCutscenePlayer.new()
	room.add_child(cp)
	var talk := MDSDialogueData.make("long", "Guide", ["One.", "Two.", "Three."])
	talk.lines[2].set_flag = "told_three"
	var c := MDSCutscene.new()
	c.steps = [
		MDSCutsceneStep.make(K.LOCK_PLAYER),
		MDSCutsceneStep.make(K.WAIT, {"seconds": 5.0}),
		MDSCutsceneStep.make(K.MOVE_ACTOR, {"target": NodePath("Guide"), "to": Vector2(100, 500), "seconds": 4.0}),
		MDSCutsceneStep.make(K.DIALOGUE, {"dialogue": talk}),
		MDSCutsceneStep.make(K.SET_FLAG, {"flag": "after_skip"}),
		MDSCutsceneStep.make(K.FADE, {"fade_alpha": 0.25, "seconds": 3.0}),
	]
	var ended := []
	cp.finished.connect(func(_c: MDSCutscene, skipped: bool) -> void: ended.append(skipped))
	c.skippable = false
	cp.play(c)
	await physics_frames(3)
	await _press(&"pause")
	check(cp.playing, "a cutscene that isn't skippable goes on")
	cp.skip()
	await physics_frames(3)
	check(not cp.playing, "skip() still ends it")
	c.skippable = true
	ended.clear()
	MDSGameplay.find_from(cp).set_flag("after_skip", false)
	guide.position = Vector2(400, 500)
	cp.play(c)
	await physics_frames(3)
	await _press(&"pause")
	await physics_frames(3)
	check(not cp.playing and ended == [true], "pause skips it at once")
	check(guide.position.distance_to(Vector2(100, 500)) < 0.5, "the guide stands where it would have")
	check(MDSGameplay.truthy(kit.get_flag("after_skip")) and MDSGameplay.truthy(kit.get_flag("told_three")), "skipped steps and skipped lines set their flags")
	check(is_equal_approx(cp._fade_rect.color.a, 0.25), "the fade is as the cutscene leaves it")
	check(not p.is_locked() and not box.is_open() and not get_tree().paused, "the player is unlocked and nothing is left open")
	cp._fade_rect.color.a = 0.0
	guide.free()
	cp.free()

## A VIDEO step: over the whole screen with the game held still, to its end or a skip.
func _videos() -> void:
	var none := MDSCutscene.new()
	none.steps = [MDSCutsceneStep.make(K.VIDEO)]
	check(none.problems().size() == 1 and "no video" in none.problems()[0], "problems names a video step with no video")
	var film: VideoStream = load("res://tests/cutscene_clip.ogv")
	check(film != null, "an .ogv file loads as a video")
	var room := game.room_node
	var cp := MDSCutscenePlayer.new()
	room.add_child(cp)
	var c := MDSCutscene.new()
	c.steps = [MDSCutsceneStep.make(K.VIDEO, {"video": film}), MDSCutsceneStep.make(K.SET_FLAG, {"flag": "saw_film"})]
	check("cutscene_clip.ogv" in c.steps[0].describe(), "describe names the video")
	var ended := []
	cp.finished.connect(func(_c: MDSCutscene, skipped: bool) -> void: ended.append(skipped))
	cp.play(c)
	await get_tree().process_frame
	await get_tree().process_frame
	var layer := cp.get_node_or_null(^"CutsceneVideo") as CanvasLayer
	check(layer != null and layer.layer > 90, "the video shows over the game and the fade")
	check(get_tree().paused and not MDSGameplay.truthy(kit.get_flag("saw_film")), "the game holds still, and the next step waits")
	var waited := 0
	while cp.playing and waited < 2000:
		await get_tree().process_frame
		waited += 1
	check(ended == [false] and MDSGameplay.truthy(kit.get_flag("saw_film")), "the video plays to its end, then the next step")
	check(not get_tree().paused and cp.get_node_or_null(^"CutsceneVideo") == null, "the game goes on, the video gone")
	check(cp.process_mode == Node.PROCESS_MODE_INHERIT, "and its process mode is as it was")
	kit.set_flag("saw_film", false)
	ended.clear()
	cp.play(c)
	await get_tree().process_frame
	await get_tree().process_frame
	await _press(&"pause")
	await get_tree().process_frame
	check(ended == [true] and not get_tree().paused and MDSGameplay.truthy(kit.get_flag("saw_film")), "pause skips the video, and the steps after it are done")
	c.steps[0].pause_game = false
	cp.play(c)
	await get_tree().process_frame
	check(cp.playing and not get_tree().paused, "with pause_game off the game goes on behind it")
	cp.skip()
	await physics_frames(3)
	c.steps[0].pause_game = true
	cp.play(c)
	await get_tree().process_frame
	cp.free()
	check(not get_tree().paused, "a room gone during a video doesn't leave the game paused")
	await get_tree().process_frame

func _trigger() -> void:
	var p := game.player as MDSPlayer
	var room := game.room_node
	var c := MDSCutscene.new()
	c.steps = [MDSCutsceneStep.make(K.SET_FLAG, {"flag": "!seen_count"}), MDSCutsceneStep.make(K.SET_FLAG, {"flag": "seen_trigger"})]
	var t := MDSCutsceneTrigger.new()
	t.name = "Trigger"
	t.cutscene = c
	var floor_y := p.global_position.y - room.global_position.y + 30
	p.global_position = room.to_global(Vector2(500, floor_y - 30))
	t.position = Vector2(850, floor_y)
	var played := [0]
	t.triggered.connect(func(_c: MDSCutscene) -> void: played[0] += 1)
	room.add_child(t)
	await physics_frames(3)
	var home := p.global_position
	p.global_position = t.global_position + Vector2(0, -30)
	await physics_frames(5)
	check(played[0] == 1 and MDSGameplay.truthy(kit.get_flag("seen_trigger")), "walking in plays it")
	check(t.is_spent(), "once, it is spent")
	p.global_position = home
	await physics_frames(5)
	p.global_position = t.global_position + Vector2(0, -30)
	await physics_frames(5)
	check(played[0] == 1, "it doesn't play again")
	check(t.get_cutscene_player() is MDSCutscenePlayer and t.get_child_count() >= 2, "it plays through a player it made")
	p.global_position = home
	# After a save and a load, the same trigger in the same room stays spent.
	var path_in_room := room.get_path_to(t)
	var at := t.position
	var save := game.get_save_data()
	t.free()
	game.stored_objects.clear()
	game.set_save_data(save)
	await game.room_loaded
	await physics_frames(3)
	room = game.room_node
	var again := MDSCutsceneTrigger.new()
	again.name = String(path_in_room)
	again.cutscene = c
	again.position = at
	var replayed := [0]
	again.triggered.connect(func(_c: MDSCutscene) -> void: replayed[0] += 1)
	room.add_child(again)
	await physics_frames(3)
	p.global_position = again.global_position + Vector2(0, -30)
	await physics_frames(5)
	check(again.is_spent() and replayed[0] == 0, "after a save and a load it doesn't play again")
	p.global_position = room.to_global(Vector2(500, at.y - 30))
	again.free()
	await _late_condition(room, c, at)

## Its condition comes true while the player already stands in it.
func _late_condition(room: Node2D, c: MDSCutscene, at: Vector2) -> void:
	var p := game.player as MDSPlayer
	var home := room.to_global(Vector2(500, at.y - 30))
	kit.set_flag("lamp_lit", false)
	var t := MDSCutsceneTrigger.new()
	t.cutscene = c
	t.once = false
	t.condition = "flag:lamp_lit"
	t.position = at
	var played := [0]
	t.triggered.connect(func(_c: MDSCutscene) -> void: played[0] += 1)
	room.add_child(t)
	await physics_frames(3)
	p.global_position = t.global_position + Vector2(0, -30)
	await physics_frames(5)
	check(played[0] == 0, "with its condition unmet, walking in plays nothing")
	kit.set_flag("lamp_lit", true)
	await physics_frames(5)
	check(played[0] == 1, "once it is met it plays, the player standing there already")
	await physics_frames(20)
	check(played[0] == 1, "...one time, though it can play again (%d)" % played[0])
	p.global_position = home
	kit.set_flag("lamp_lit", false)
	await physics_frames(5)
	p.global_position = t.global_position + Vector2(0, -30)
	await physics_frames(5)
	p.global_position = home
	await physics_frames(5)
	kit.set_flag("lamp_lit", true)
	await physics_frames(5)
	check(played[0] == 1, "met after the player has left, it waits for the next visit")
	t.free()

func _parallel() -> void:
	var cp := MDSCutscenePlayer.new()
	game.room_node.add_child(cp)
	var c := MDSCutscene.new()
	c.steps = [MDSCutsceneStep.make(K.WAIT, {"seconds": 0.4, "wait": false}), MDSCutsceneStep.make(K.SET_FLAG, {"flag": "beside"})]
	var t0 := Time.get_ticks_msec()
	cp.play(c)
	await physics_frames(2)
	check(MDSGameplay.truthy(kit.get_flag("beside")) and cp.playing, "a step that doesn't wait runs beside the next ones")
	while cp.playing and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame
	check(Time.get_ticks_msec() - t0 >= 380, "the cutscene ends only when its longest step does (%d ms)" % (Time.get_ticks_msec() - t0))
	cp.free()

func _preview() -> void:
	var placed := MDSRoomObjects.gameplay_object("cutscene_trigger", Vector2(200, 0), 576)
	check(placed is MDSCutsceneTrigger and placed.position == Vector2(200, 576), "the Room view can place a cutscene trigger on the floor")
	placed.free()
	var root := Node2D.new()
	root.scene_file_path = Fixture.DIR + "/garden_01.tscn"
	var t := MDSCutsceneTrigger.new()
	t.name = "Intro"
	t.position = Vector2(500, 576)
	root.add_child(t)
	t.owner = root
	check(MDSCutsceneInspectorPlugin.request_for(t).get("error", "") == "Give it a cutscene first.", "Preview needs a cutscene")
	var c := MDSCutscene.new()
	c.steps = [MDSCutsceneStep.make(K.SET_FLAG, {"flag": "previewed"})]
	t.cutscene = c
	var r := MDSCutsceneInspectorPlugin.request_for(t, Fixture.WORLD)
	check(r.get("cutscene") == "Intro" and r.get("scene_path") == root.scene_file_path and r.get("world") == Fixture.WORLD, "Preview plays the room and names the trigger (%s)" % [r])
	check(r.get("position") == Vector2(500 - 48 - 48, 576), "the player starts beside the trigger (%s)" % [r.get("position")])
	var unsaved := Node2D.new()
	var t2 := MDSCutsceneTrigger.new()
	t2.cutscene = c
	unsaved.add_child(t2)
	t2.owner = unsaved
	check(MDSCutsceneInspectorPlugin.request_for(t2).get("error", "") == "Save the room first.", "an unsaved room is named")
	unsaved.free()
	root.free()
	check(MDSRuntime.write_play_request(Fixture.DIR + "/garden_01.tscn", "", Vector3i.ZERO, Vector2(10, 20), "", "", "Intro") == OK, "the play request is written")
	check(MDSRuntime.take_play_request().get("cutscene") == "Intro", "and carries the cutscene")
	var room := game.room_node
	var live := MDSCutsceneTrigger.new()
	live.name = "Live"
	live.cutscene = c
	live.position = Vector2(-5000, -5000)
	room.add_child(live)
	check(MDSCutscenePlayer.play_from_request(room, "Live") and not MDSCutscenePlayer.play_from_request(room, "Nobody"), "a play request plays the cutscene it names")
	await physics_frames(3)
	check(MDSGameplay.truthy(kit.get_flag("previewed")), "and it runs as the room starts")
	live.free()

func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame

func _game() -> MDSWorldGame:
	var g := Fixture.make_game()
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	g.add_child(kit)
	g.remove_child(g.player)
	g.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	g.add_child(pl)
	g.player = pl
	box = MDSDialogueBox.new()
	box.name = "DialogueBox"
	g.add_child(box)
	var rc := MDSRoomCamera.new()
	rc.name = "RoomCamera"
	rc.use_world_settings = false
	rc.room_transition = MDSRoomCamera.Transition.CUT
	g.add_child(rc)
	g.room_camera = rc
	director = MDSCameraDirector.new()
	director.name = "Director"
	rc.add_child(director)
	return g
