extends "res://tests/test_case.gd"
## MDS 2.5D's clip bodies ([MDS25DClipBodies]): platforms and hazards under it go where the parts of
## the same name go in a clip of the room's own 3D scene, the clip shown in 3D keeps their time
## whatever speed the room's animations play at, pop-up spikes stay put and hurt only while out
## (sounding as they come out and go in, held in while switched off), and rooms next door go on moving.

const Fixture := preload("res://tests/game_fixture.gd")
const SCENE := "res://tests/tmp/anim/trap_room.tscn"
const PPM := 64.0

func _run() -> void:
	_save_scene()
	check(MDS25DClipBodies.read_clip(SCENE, "Traps") != null and MDS25DClipBodies.read_clip(SCENE, "Nope") == null and MDS25DClipBodies.read_clip("", "Traps") == null, "read_clip() finds a clip in a 3D scene by name")
	check(MDSMcpValues.can_make("MDS25DClipBodies", "node"), "the MCP tools can make one")
	_pop_up_sounds()
	_part_settings()
	await _in_game()

## Each part's own settings, by name: parts beats speeds, a name of its own beats a wildcard.
func _part_settings() -> void:
	var b := MDS25DClipBodies.new()
	b.speed = 2.0
	b.speeds = {"Saw*": 3.0}
	b.parts = {"Saw1": {"reverse": true, "offset": 1.5}, "Lift*": {"flag": "lever", "speed": 0.5}, "Lift9": {"paused": true}}
	var saw := Node2D.new()
	saw.name = "Saw1"
	check(b.part_settings("Saw1").reverse == true and is_equal_approx(float(b.part_settings("Saw1").speed), 3.0) and is_equal_approx(float(b.part_settings("Saw1").offset), 1.5), "a part's settings come from parts and speeds (%s)" % b.part_settings("Saw1"))
	check(is_equal_approx(b.speed_of(saw), -6.0), "...its speed is the clip's times its own, below 0 in reverse")
	check(b.part_settings("Lift2").flag == "lever" and b.part_settings("Lift9").paused == true and b.part_settings("Lift9").flag == "", "a name of its own wins over one with a *")
	check(b.part_settings("Other") == MDS25DClipBodies.PART_KEYS, "a part named nowhere keeps the defaults")
	b.set_part("Saw1", {"paused": true})
	check(b.part_settings("Saw1").paused == true and b.part_settings("Saw1").reverse == true, "set_part() changes some settings and keeps the rest")
	saw.free()
	b.free()

## A pop-up hazard hurts only while out and on, and sounds as it comes out and goes in.
func _pop_up_sounds() -> void:
	var h := MDSHazard.new()
	add_child(h)
	check(not h.pops_up() and h.is_out() and h.hitbox.active, "a hazard no clip pops up is out while it is on")
	h.set_out(false)
	check(h.pops_up() and not h.is_out() and not h.hitbox.active and h.is_on(), "set_out(false): a pop-up hazard that is in doesn't hurt, though it is on")
	h.set_out(true)
	check(h.is_out() and h.hitbox.active and h.playing_sound() == h.sound_for("on"), "...it hurts as it comes out, with its \"on\" sound")
	h.set_out(false)
	check(h.playing_sound() == h.sound_for("off"), "...and makes its \"off\" sound as it goes in")
	h.set_out(true)
	h.turn_off()
	check(not h.is_out() and not h.hitbox.active and h.playing_sound() == h.sound_for("off"), "switched off while out, it goes in: no hurting, the \"off\" sound")
	h.set_out(false)
	h.turn_on()
	check(not h.hitbox.active and h.playing_sound() == h.sound_for("off"), "switched on while its part is in, it waits for the part to come out (no \"on\" sound yet)")
	h.free()

## Mover1 goes 2 m right and back in 4 s; Spikes1 comes up 0.5 m in the second second and goes back in the fourth.
func _save_scene() -> void:
	DirAccess.make_dir_recursive_absolute(SCENE.get_base_dir())
	var root := Node3D.new()
	var anim := Animation.new()
	anim.length = 4.0
	anim.loop_mode = Animation.LOOP_LINEAR
	for part: Array in [["Mover1", [[0.0, Vector3(4, -6, 0)], [2.0, Vector3(6, -6, 0)], [4.0, Vector3(4, -6, 0)]]],
			["Spikes1", [[0.0, Vector3(10, -8.5, 0)], [1.0, Vector3(10, -8.5, 0)], [2.0, Vector3(10, -8, 0)], [3.0, Vector3(10, -8, 0)], [4.0, Vector3(10, -8.5, 0)]]],
			["Saw1", [[0.0, Vector3(14, -6, 0)], [2.0, Vector3(16, -6, 0)], [4.0, Vector3(14, -6, 0)]]],
			["Laser1", [[0.0, Vector3(20, -6, 0)], [2.0, Vector3(20, -6.5, 0)], [4.0, Vector3(20, -6, 0)]]],
			["OnlySeen", [[0.0, Vector3.ZERO], [4.0, Vector3.ONE]]]]:
		var n := Node3D.new()
		n.name = part[0]
		root.add_child(n)
		n.owner = root
		var t := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(t, NodePath(part[0]))
		for k: Array in part[1]:
			anim.position_track_insert_key(t, k[0], k[1])
		if part[0] == "Saw1":
			# The blade under it turns.
			var blade := Node3D.new()
			blade.name = "Blade"
			n.add_child(blade)
			blade.owner = root
			var r := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(r, NodePath("Saw1/Blade"))
			for k in 5:
				anim.rotation_track_insert_key(r, k, Quaternion(Vector3.FORWARD, k * PI / 2.0 * 0.999))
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
	bodies.speeds = {"Laser*": 2.0}
	room.add_child(bodies)
	bodies.owner = room
	var spikes := MDSHazard.new()
	spikes.name = "Spikes1"
	spikes.position = Vector2(10, 8) * PPM
	var saw := MDSHazard.new()
	saw.look = MDSHazard.Look.SAW
	var laser := MDSHazard.new()
	laser.look = MDSHazard.Look.LASER
	for n: Array in [[MDSPlatform.new(), "Mover1", Vector2.ZERO], [spikes, "Spikes1", spikes.position], [MDSPlatform.new(), "Still", Vector2(50, 60)],
			[saw, "Saw1", Vector2.ZERO], [laser, "Laser1", Vector2.ZERO]]:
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
	var spike_part := view.rooms["Garden_01"].find_child("Spikes1", true, false) as Node3D
	check(spike_part and absf(spike_part.position.y - -8.0) < 0.05, "the spikes' part is out in 3D (%s)" % [spike_part.position if spike_part else null])
	spikes.turn_off()
	await get_tree().process_frame
	await get_tree().process_frame
	check(not spikes.hitbox.active and bodies.is_held_in(spikes) and spikes.playing_sound() == spikes.sound_for("off"), "spikes switched off while their part is out stop hurting, with their \"off\" sound")
	check(spike_part and absf(spike_part.position.y - -8.5) < 0.05 and absf(spike_part.position.x - 10.0) < 0.05, "...and their part is held in, in 3D (%s at %.2f s)" % [spike_part.position if spike_part else null, bodies.time])
	spikes.turn_on()
	await get_tree().physics_frame
	await get_tree().process_frame
	check(spikes.hitbox.active and not bodies.is_held_in(spikes) and spikes.playing_sound() == spikes.sound_for("on"), "switched on again while the clip has them out, they come out and hurt (%.2f s)" % bodies.time)
	check(spike_part and absf(spike_part.position.y - -8.0) < 0.05, "...and their part follows the clip again (%s)" % [spike_part.position if spike_part else null])
	await _others_switched(view, bodies)
	await _platform_settings(game, view, bodies)
	await _follows(view, bodies, spikes)
	for i in 120:
		if game.streamed.has("Garden_02"):
			break
		await get_tree().process_frame
	var next: Node = game.streamed.get("Garden_02")
	check(next != null, "the room next door is loaded")
	check((game._stream_held.get("Garden_02", {}) as Dictionary).get(SCENE) is PackedScene, "...after its 3D scene, which MDS 2.5D names for it, loaded in the background")
	if next:
		next.process_mode = Node.PROCESS_MODE_DISABLED
		var there := next.get_node("Traps") as MDS25DClipBodies
		var was := there.time
		for i in 10:
			await get_tree().physics_frame
		check(there.time != was and there._tracks.size() == 4, "...and goes on moving while its room is inert")
	game.queue_free()
	await get_tree().process_frame
	MDSWorld._cache.erase(Fixture.WORLD)

## A saw switched off stops where it is, in 2D and 3D, blade too, and goes on from there; a laser goes dark.
func _others_switched(view: MDS25DView, bodies: MDS25DClipBodies) -> void:
	var saw := bodies.get_node("Saw1") as MDSHazard
	var laser := bodies.get_node("Laser1") as MDSHazard
	var room3d: Node3D = view.rooms["Garden_01"]
	var saw_part := room3d.find_child("Saw1", true, false) as Node3D
	var blade := saw_part.get_node("Blade") as Node3D
	var laser_part := room3d.find_child("Laser1", true, false) as Node3D
	check(saw.hitbox.active and saw_part.visible and laser_part.visible and is_equal_approx(bodies.time_of(saw), bodies.time), "a saw that is on keeps the clip's time, and it and the laser show")
	check(is_equal_approx(bodies.speed_of(laser), 2.0) and is_equal_approx(bodies.speed_of(saw), 1.0) and absf(bodies.time_of(laser) - fposmod(bodies.time * 2.0, 4.0)) < 0.1, "a part with a speed of its own (speeds: Laser* 2) goes at it (%.2f s into the clip, the clip at %.2f s)" % [bodies.time_of(laser), bodies.time])
	var want_y := bodies._clip.position_track_interpolate(bodies._tracks[laser], bodies.time_of(laser)).y
	check(absf(laser_part.position.y - want_y) < 0.02, "...in 3D too (%.3f, %.3f)" % [laser_part.position.y, want_y])
	saw.turn_off()
	laser.turn_off()
	await get_tree().process_frame
	var at := saw.position
	var part_at := saw_part.position
	var turned := blade.quaternion
	for i in 20:
		await get_tree().physics_frame
	await get_tree().process_frame
	check(not saw.hitbox.active and saw.position.distance_to(at) < 0.5 and bodies.place_of(saw, 1.0).distance_to(at) < 0.5, "a saw switched off stops where it is and doesn't hurt (%s, %s)" % [at, saw.position])
	check(saw_part.position.distance_to(part_at) < 0.005 and blade.quaternion.is_equal_approx(turned), "...in 3D too, its blade with it")
	check(not laser_part.visible and not laser.hitbox.active, "a laser switched off goes dark (its part is hidden)")
	var off_for := bodies.time - bodies.time_of(saw)
	saw.turn_on()
	laser.turn_on()
	for i in 10:
		await get_tree().physics_frame
	await get_tree().process_frame
	check(saw.hitbox.active and saw.position.distance_to(at) > 1.0 and absf(fposmod(bodies.time - bodies.time_of(saw), 4.0) - fposmod(off_for, 4.0)) < 0.05, "switched on, it goes on from where it stopped (%.2f s behind the clip)" % fposmod(bodies.time - bodies.time_of(saw), 4.0))
	check(absf(saw_part.position.x * PPM - (saw.position.x + bodies.position.x)) < 2.0 or absf((saw_part.global_position.x - room3d.global_position.x) * PPM - saw.position.x) < 4.0, "...and its 3D part is where its 2D body is")
	check(laser_part.visible and laser.hitbox.active, "a laser switched on shows again")

## A platform reversed, paused, or moving only while a story flag is set; in 3D too.
func _platform_settings(game: MDSWorldGame, view: MDS25DView, bodies: MDS25DClipBodies) -> void:
	var mover := bodies.get_node("Mover1") as MDSPlatform
	var part := view.rooms["Garden_01"].find_child("Mover1", true, false) as Node3D
	bodies.set_part("Mover1", {"reverse": true})
	await get_tree().physics_frame
	var was := bodies.time_of(mover)
	for i in 6:
		await get_tree().physics_frame
	var now := bodies.time_of(mover)
	check(fposmod(was - now, 4.0) > 0.03 and fposmod(was - now, 4.0) < 1.0, "a platform set to reverse goes back through the clip (%.2f -> %.2f s)" % [was, now])
	await get_tree().process_frame
	var want := bodies._clip.position_track_interpolate(bodies._tracks[mover], bodies.time_of(mover))
	check(absf(part.position.x - want.x) < 0.15 and mover.position.distance_to(bodies.place_of(mover)) < 3.0, "...in 2D and 3D alike (%.2f, %.2f)" % [part.position.x, want.x])
	bodies.set_part("Mover1", {"paused": true})
	await get_tree().physics_frame
	was = bodies.time_of(mover)
	var at := mover.position
	for i in 6:
		await get_tree().physics_frame
	check(is_equal_approx(bodies.time_of(mover), was) and mover.position.distance_to(at) < 0.01, "paused, it stays where it is (%.3f %.3f %s %s)" % [was, bodies.time_of(mover), at, mover.position])
	var kit := MDSGameplay.find(game)
	if not kit:
		kit = MDSGameplay.new()
		kit.name = "Gameplay"
		game.add_child(kit)
		kit = MDSGameplay.find(game)
	bodies.set_part("Mover1", {"paused": false, "flag": "lift_lever"})
	if kit:
		kit.set_flag("lift_lever", false)
	for i in 6:
		await get_tree().physics_frame
	check(is_equal_approx(bodies.time_of(mover), was), "with a flag, it waits while the flag is clear")
	if kit:
		kit.set_flag("lift_lever", true)
	for i in 6:
		await get_tree().physics_frame
	check(kit != null and not is_equal_approx(bodies.time_of(mover), was), "...and moves once the flag is set (a lever starts a lift) (%s %.3f %.3f)" % [kit, was, bodies.time_of(mover)])
	bodies.set_part("Mover1", {"flag": "", "reverse": false})

## With follow the bodies go where the room's animations have the clip.
func _follows(view: MDS25DView, bodies: MDS25DClipBodies, spikes: MDSHazard) -> void:
	var mover := bodies.get_node("Mover1") as MDSPlatform
	var part := view.rooms["Garden_01"].find_child("Mover1", true, false) as Node3D
	var played := view.animations("Garden_01")
	bodies.follow = true
	for at: float in [1.0, 2.0, 2.5]:
		played.seek("Traps", at)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await get_tree().process_frame
		var want := bodies._clip.position_track_interpolate(bodies._tracks[mover], at)
		check(is_equal_approx(bodies.time, at) and mover.position.distance_to(Vector2(want.x, 6.0) * PPM) < 1.0 and absf(part.position.x - want.x) < 0.01, "a body that follows the clip is where the room's animations have its part, at %.1f s (%s)" % [at, mover.position])
	check(spikes.hitbox.active, "...and spikes hurt as it has them out")
	for i in 5:
		await get_tree().physics_frame
	check(is_equal_approx(bodies.time, 2.5), "...and wait while it stands")
	bodies.follow = false

func _until(bodies: MDS25DClipBodies, seconds: float) -> void:
	for i in 600:
		if bodies.time >= seconds:
			return
		await get_tree().physics_frame
