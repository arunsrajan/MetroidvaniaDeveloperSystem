extends "res://tests/test_case.gd"
## MDS 2.5D's clip bodies ([MDS25DClipBodies]): platforms and hazards under it go where the parts of
## the same name go in a clip of the room's own 3D scene, the clip shown in 3D keeps their time
## whatever speed the room's animations play at, pop-up spikes stay put and hurt only while out, and
## rooms next door go on moving.

const Fixture := preload("res://tests/game_fixture.gd")
const SCENE := "res://tests/tmp/anim/trap_room.tscn"
const PPM := 64.0

func _run() -> void:
	_save_scene()
	check(MDS25DClipBodies.read_clip(SCENE, "Traps") != null and MDS25DClipBodies.read_clip(SCENE, "Nope") == null and MDS25DClipBodies.read_clip("", "Traps") == null, "read_clip() finds a clip in a 3D scene by name")
	check(MDSMcpValues.can_make("MDS25DClipBodies", "node"), "the MCP tools can make one")
	await _in_game()

## Mover1 goes 2 m right and back in 4 s; Spikes1 comes up 0.5 m in the second second and goes back in the fourth.
func _save_scene() -> void:
	DirAccess.make_dir_recursive_absolute(SCENE.get_base_dir())
	var root := Node3D.new()
	var anim := Animation.new()
	anim.length = 4.0
	anim.loop_mode = Animation.LOOP_LINEAR
	for part: Array in [["Mover1", [[0.0, Vector3(4, -6, 0)], [2.0, Vector3(6, -6, 0)], [4.0, Vector3(4, -6, 0)]]],
			["Spikes1", [[0.0, Vector3(10, -8.5, 0)], [1.0, Vector3(10, -8.5, 0)], [2.0, Vector3(10, -8, 0)], [3.0, Vector3(10, -8, 0)], [4.0, Vector3(10, -8.5, 0)]]],
			["OnlySeen", [[0.0, Vector3.ZERO], [4.0, Vector3.ONE]]]]:
		var n := Node3D.new()
		n.name = part[0]
		root.add_child(n)
		n.owner = root
		var t := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(t, NodePath(part[0]))
		for k: Array in part[1]:
			anim.position_track_insert_key(t, k[0], k[1])
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	var lib := AnimationLibrary.new()
	lib.add_animation(&"Traps", anim)
	ap.add_animation_library(&"", lib)
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, SCENE)
	root.free()

## Puts an MDS25DClipBodies with a platform, spikes and a still platform in room [param id]'s scene.
func _add_bodies(world: MDSWorld, id: String) -> void:
	var path := world.get_scene_path(id)
	var room := (load(path) as PackedScene).instantiate()
	var bodies := MDS25DClipBodies.new()
	bodies.name = "Traps"
	room.add_child(bodies)
	bodies.owner = room
	var spikes := MDSHazard.new()
	spikes.name = "Spikes1"
	spikes.position = Vector2(10, 8) * PPM
	for n: Array in [[MDSPlatform.new(), "Mover1", Vector2.ZERO], [spikes, "Spikes1", spikes.position], [MDSPlatform.new(), "Still", Vector2(50, 60)]]:
		n[0].name = n[1]
		n[0].position = n[2]
		bodies.add_child(n[0])
		n[0].owner = room
	var packed := PackedScene.new()
	packed.pack(room)
	ResourceSaver.save(packed, path)
	packed.take_over_path(path)
	room.free()

func _in_game() -> void:
	Fixture.build()
	var world := MDSWorld.get_cached(Fixture.WORLD)
	for id in ["Garden_01", "Garden_02"]:
		world.set_room_value(id, MDS25DView.ROOM_SCENE_KEY, SCENE)
		_add_bodies(world, id)
	world.set_room_value("Garden_01", MDS25DView.ROOM_ANIM_KEY, {"speed": 8.0})
	world.save()
	var game := Fixture.make_game()
	game.stream_rooms = true
	var view := MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	var bodies := game.room_node.get_node("Traps") as MDS25DClipBodies
	var mover := bodies.get_node("Mover1") as MDSPlatform
	var spikes := bodies.get_node("Spikes1") as MDSHazard
	await _until(bodies, 1.0)
	check(mover.position.distance_to(Vector2(5, 6) * PPM) < 6.0, "a platform is where its part is (%s at %.2f s)" % [mover.position, bodies.time])
	check(bodies.get_node("Still").position == Vector2(50, 60), "...one without a part stays where it is")
	check(bodies.place_of(mover, 1.0).distance_to(Vector2(6, 6) * PPM) < 6.0, "place_of() tells where it will be")
	check(not spikes.hitbox.active and spikes.position == Vector2(10, 8) * PPM, "spikes that are in don't hurt, and stay where they are placed")
	await _until(bodies, 2.5)
	check(spikes.hitbox.active, "...and hurt when they are out")
	await get_tree().process_frame
	await get_tree().process_frame
	var part := view.rooms["Garden_01"].find_child("Mover1", true, false) as Node3D
	check(absf((part.global_position.x - view.rooms["Garden_01"].global_position.x) * PPM - mover.position.x) < 4.0, "the 3D keeps their time though the room's animations play at 8 times the speed")
	check(not bodies.visible, "the 2D drawing is hidden while the 3D shows")
	for i in 120:
		if game.streamed.has("Garden_02"):
			break
		await get_tree().process_frame
	var next: Node = game.streamed.get("Garden_02")
	check(next != null, "the room next door is loaded")
	if next:
		next.process_mode = Node.PROCESS_MODE_DISABLED
		var there := next.get_node("Traps") as MDS25DClipBodies
		var was := there.time
		for i in 10:
			await get_tree().physics_frame
		check(there.time != was and there._tracks.size() == 2, "...and goes on moving while its room is inert")
	game.queue_free()
	await get_tree().process_frame
	MDSWorld._cache.erase(Fixture.WORLD)

func _until(bodies: MDS25DClipBodies, seconds: float) -> void:
	for i in 600:
		if bodies.time >= seconds:
			return
		await get_tree().physics_frame
