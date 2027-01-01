extends "res://tests/test_case.gd"
## [MDS25DTitle]: the title over the 3D world, its camera and the displays it hides, the credits that
## roll when the story ends; and [MDS25DObject] with a scene of its own: its clips by state, its size,
## an NPC turning to whoever talks to it. And [MDS25DView] keeping the camera on the player after a shake.

const Fixture := preload("res://tests/game_fixture.gd")
const DIR := TMP + "/mds25d_title"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	await _title()
	await _waits_for_the_game()
	await _shake()
	await _objects()

func _title() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	var kit := MDSGameplay.new()
	game.add_child(kit)
	var view := MDS25DView.new()
	game.add_child(view)
	var layer := CanvasLayer.new()
	game.add_child(layer)
	var hud := MDSHud.new()
	layer.add_child(hud)
	var screen := MDSTitleScreen.new()
	screen.name = "Title"
	layer.add_child(screen)
	var t := MDS25DTitle.new()
	t.title = screen
	t.logo = PlaceholderTexture2D.new()
	t.look_at = Vector2(700, 300)
	t.zoom = 1.5
	t.drift = Vector2.ZERO
	t.hide = [hud] as Array[CanvasItem]
	t.credits = "Made by\nA test"
	t.credits_when = PackedStringArray(["flag:the_end"])
	t.credits_time = 0.5
	var heard := []
	t.title_shown.connect(func() -> void: heard.append("shown"))
	t.title_left.connect(func() -> void: heard.append("left"))
	t.credits_ended.connect(func() -> void: heard.append("credits"))
	game.add_child(t)
	add_child(game)
	await game.room_loaded
	if game.player and not get_viewport().get_camera_2d():
		var c := Camera2D.new()
		game.player.add_child(c)
		c.make_current()
	# The game fades in first: the title waits for that.
	for i in 600:
		if screen.is_open():
			break
		await get_tree().process_frame
	await get_tree().process_frame
	check(screen.is_open() and get_tree().paused and heard == ["shown"], "the title opens as the game starts")
	check(not hud.visible, "...without the game's own displays")
	check(view.process_mode == Node.PROCESS_MODE_ALWAYS, "...and the 3D world goes on behind it")
	var panel := screen.get_child(0) as PanelContainer
	var box := panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	check(box and box.bg_color.a < 0.5, "...seen through it")
	check(screen.find_child("Logo", true, false) != null and not screen._title_label.visible, "the logo stands where the name was")
	var cam := get_viewport().get_camera_2d()
	check(cam != null and cam.top_level, "the camera leaves the player")
	if cam:
		check(cam.global_position.distance_to(game.world.get_origin(game.current_room) + Vector2(700, 300)) < 2.0, "the camera rests on its place (%s)" % cam.global_position)
	t.open_options()
	check(t._options.is_open() and not t._options.find_children("*", "HSlider", true, false).is_empty(), "the options open over the title")
	t._options.close()
	check(screen.is_open() and get_tree().paused, "...and leave it open")
	screen.select_slot_new(3)
	await get_tree().process_frame
	check(not screen.is_open() and hud.visible and heard == ["shown", "left"], "a slot chosen: the game's own displays are back")
	check(cam != null and not cam.top_level and cam.position == Vector2.ZERO, "...and the camera is with the player")
	check(view.process_mode == Node.PROCESS_MODE_INHERIT and not t.is_ended() and not t.rolling, "...and the game goes on")
	for i in 10:
		await get_tree().process_frame
	check(not t.rolling, "no credits before the end")
	if cam:
		cam.top_level = true
		screen.show_title()
		await get_tree().process_frame
		await get_tree().process_frame
		screen.close()
		await get_tree().process_frame
		check(cam.top_level, "a camera that follows on its own keeps doing so")
		cam.top_level = false
		cam.position = Vector2.ZERO
		heard.resize(2)
	get_tree().paused = false
	await _settled(game)
	check(not game.changing_room, "the room of the new game is there")
	if game.player is MDSPlayer:
		(game.player as MDSPlayer).lock_input(&"cutscene_1")
	kit.set_flag("the_end", true)
	for i in 3:
		await get_tree().process_frame
	check(t.rolling and get_tree().paused, "the credits roll when the story ends")
	for i in 5000:
		await get_tree().process_frame
		if not t.rolling:
			break
	check(not t.rolling and heard.slice(2) == ["credits", "shown"], "...go by, and the title shows again (%s)" % [heard])
	var id := game.current_room
	game.world.set_room_value(id, "name", "The Last Hall")
	screen._refresh_slots()
	await get_tree().process_frame
	var texts := screen.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(texts.any(func(s: String) -> bool: return s.begins_with("The Last Hall ")), "a saved game shows its room's name (%s)" % [texts])
	screen.select_slot_continue(3)
	await _settled(game)
	for i in 5:
		await get_tree().process_frame
	check(not t.rolling, "going on with an ended game rolls them no second time")
	check(not (game.player is MDSPlayer) or (game.player as MDSPlayer).lock_reasons().is_empty(), "...and the cutscene of the end no longer holds the player")
	# As after starting the program again: nothing has rolled yet, the save has ended.
	screen.show_title()
	t._rolled = false
	kit.set_flag("the_end", false)
	screen.select_slot_continue(3)
	await _settled(game)
	for i in 5:
		await get_tree().process_frame
	check(t.is_ended() and not t.rolling, "...nor does an ended save on another day")
	get_tree().paused = false
	kit.set_flag("the_end", false)
	for i in 3:
		await get_tree().process_frame
	kit.set_flag("the_end", true)
	for i in 3:
		await get_tree().process_frame
	check(t.rolling, "a game begun anew has its credits at its own end")
	t.end_credits()
	screen.delete_slot(3)
	get_tree().paused = false
	game.queue_free()
	await get_tree().process_frame

## The room behind the title runs while its screen fades in. What a player sets off in it (the
## story's first words, a cutscene) waits for the game to begin.
func _waits_for_the_game() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	game.fade_time = 0.4
	var layer := CanvasLayer.new()
	game.add_child(layer)
	var screen := MDSTitleScreen.new()
	layer.add_child(screen)
	var t := MDS25DTitle.new()
	t.title = screen
	game.add_child(t)
	var said := []
	game.room_placed.connect(func(_id: String) -> void:
		var talk := MDSDialogueTrigger.new()
		talk.trigger = MDSDialogueTrigger.Trigger.TOUCH
		talk.dialogue = MDSDialogueData.make("waking", "", ["Wake up."])
		talk.started.connect(func(_d: MDSDialogueData) -> void: said.append("talk"))
		var scene := MDSCutsceneTrigger.new()
		scene.cutscene = MDSCutscene.new()
		scene.triggered.connect(func(_c: MDSCutscene) -> void: said.append("cutscene"))
		for area: Area2D in [talk, scene]:
			area.set(&"size", Vector2(1200, 1200))
			game.room_node.add_child(area)
			area.global_position = game.player.global_position + Vector2(0, 600))
	add_child(game)
	for i in 600:
		await get_tree().physics_frame
		if screen.is_open():
			break
	await physics_frames(200)
	check(screen.is_open() and said.is_empty(), "nothing in the room begins before the game does (%s)" % [said])
	check(game.player.process_mode == Node.PROCESS_MODE_INHERIT, "...and the player is free again under the title")
	screen.select_slot_new(3)
	await _settled(game)
	await physics_frames(300) # this player never lands, and the talk waits a while for that
	said.sort()
	check(said == ["cutscene", "talk"], "a new game: each begins, once (%s)" % [said])
	screen.delete_slot(3)
	get_tree().paused = false
	game.queue_free()
	await get_tree().process_frame

## A slot chosen loads the room anew, and the credits wait for that. How many frames it takes depends
## on the machine.
func _settled(game: MDSWorldGame) -> void:
	await get_tree().process_frame
	for i in 5000:
		if not game.changing_room:
			break
		await get_tree().process_frame

## A shake begun while the camera director holds the view must not leave the camera beside the player.
func _shake() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	var view := MDS25DView.new()
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	for i in 200:
		if not game.changing_room:
			break
		await get_tree().process_frame
	var rc := MDSRoomCamera.new()
	var cam := Camera2D.new()
	cam.top_level = true
	game.player.add_child(cam)
	rc.camera = cam
	rc.target = game.player
	game.add_child(rc)
	game.room_camera = rc
	for i in 3:
		await get_tree().process_frame
	rc.directed = true
	cam.offset = Vector2(900, -200)
	rc.shake(6.0, 0.1)
	check(rc.is_shaking(), "the camera shakes while something else holds it")
	rc.directed = false
	for i in 5000:
		await get_tree().process_frame
		if not rc.is_shaking():
			break
	await get_tree().process_frame
	await get_tree().process_frame
	check(cam.offset == Vector2.ZERO, "after it the view is on the player again (%s)" % cam.offset)
	game.queue_free()
	await get_tree().process_frame

## A box with the clips of an object that opens and shuts.
func _clips(names: Array) -> String:
	var root := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.name = "Box"
	mesh.mesh = BoxMesh.new()
	root.add_child(mesh)
	mesh.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	var lib := AnimationLibrary.new()
	for n: String in names:
		var a := Animation.new()
		a.length = 0.2
		var tr := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tr, NodePath("Box:position"))
		a.track_insert_key(tr, 0.0, Vector3.ZERO)
		lib.add_animation(n, a)
	ap.add_animation_library("", lib)
	var p := PackedScene.new()
	p.pack(root)
	root.free()
	var path := DIR + "/%s.tscn" % "_".join(names).to_lower()
	ResourceSaver.save(p, path)
	return path

func _objects() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	game.add_child(MDSGameplay.new())
	game.add_child(MDS25DView.new())
	add_child(game)
	await game.room_loaded
	var door := MDSBreakable.new()
	door.name = "Thing"
	door.position = Vector2(400, 500)
	var look := MDS25DObject.new()
	look.scene = load(_clips(["Idle", "Open", "Shut"]))
	look.scene_scale = 2.0
	door.add_child(look)
	game.room_node.add_child(door)
	for i in 4:
		await get_tree().process_frame
	check(look.player != null and look.player.current_animation == "Idle", "an object's scene plays Idle (%s)" % [look.player.current_animation if look.player else "no player"])
	check(look.clip_for("open") == "Open" and look.clip_for("ring").is_empty(), "the clip of a state is the one of its name, or none")
	var made := look.player.get_parent() as Node3D
	check_near(made.scale.x, 2.0, 0.01, "scene_scale sets its size")
	game.queue_free()
	await get_tree().process_frame
