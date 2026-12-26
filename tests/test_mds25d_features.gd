extends "res://tests/test_case.gd"
## MDS 2.5D's 3D-model features (addons/MDS25D):
## - the orthographic camera with a tilt, and the stretch that keeps the play plane on the 2D game;
## - depth paths: the play plane bending in 3D, the ground cut to follow it;
## - large rooms: ground merged into chunks; doors, bars and breakable walls left to their objects;
## - 3D props, scattered; 3D objects (pickups, doors, switches, save points) and their state;
## - built-in models for every enemy look and bosses, attachments, attack timing from markers;
## - fight moves playing their own animation on an enemy's model, timed to the hit; loose names;
## - the toon and outline art style; MDS lights in 3D; 3D hit particles and dust;
## - the model check; the editor preview; the view putting it all together in a running game.

const Fixture := preload("res://tests/game_fixture.gd")
const DIR := TMP + "/mds25d_features"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_ortho_tilt()
	_bends()
	_builder_mapping_and_chunks()
	_props()
	_objects()
	_acrobatics()
	await _swing_hang()
	await _fight_moves()
	_creatures()
	_shared_creatures()
	_attack_timing()
	_attachments()
	_art_style()
	_lights()
	await _effects()
	_model_check()
	await _preview()
	await _view_features()

func _ortho_tilt() -> void:
	var map := MDS25DMapping.new(64.0, 0.0)
	check(map.to_world(Vector2(128, -64), 0.5).is_equal_approx(MDS25DSpace.to_3d(Vector2(128, -64), 64.0, 0.5)), "with no tilt and no path, the mapping is the plain 2D -> 3D one")
	map.tilt = 30.0
	check_near(map.stretch(), 1.0 / cos(deg_to_rad(30.0)), 0.0001, "a tilt stretches the 3D world up by 1 / cos(tilt)")
	var vp := SubViewport.new()
	vp.size = Vector2i(1152, 648)
	add_child(vp)
	var cam := MDS25DCamera.new()
	cam.follow = false
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.tilt = 30.0
	cam.mapping = map
	vp.add_child(cam)
	var worst := 0.0
	for c in [[1.0, Vector2(0, 0)], [2.0, Vector2(-500, 200)], [0.5, Vector2(300, -90)]]:
		var xf := Transform2D(0.0, Vector2(c[0], c[0]), 0.0, c[1])
		cam.sync_to(xf, Vector2(vp.size))
		for p in [Vector2(10, 20), Vector2(700, 300), Vector2(-200, 900)]:
			worst = maxf(worst, cam.unproject_position(map.to_world(p)).distance_to(xf * p))
	check(worst < 0.01, "orthographic with a tilt: the play plane is still drawn where the 2D game is (worst %.5f px)" % worst)
	cam.sync_to(Transform2D.IDENTITY, Vector2(vp.size))
	var front := cam.unproject_position(map.to_world(Vector2(400, 300), 0.0))
	var back := cam.unproject_position(map.to_world(Vector2(400, 300), -2.0))
	check(back.y < front.y - 1.0 and is_equal_approx(back.x, front.x), "things behind the play plane show higher up (%s vs %s): the tops show" % [back, front])
	check(cam.basis.z.y > 0.4, "the camera looks down")
	vp.free()

func _bends() -> void:
	var map := MDS25DMapping.new(64.0)
	map.set_bends([Vector3(640, 90, 128)])
	check(map.has_bends(), "a bend bends the play plane")
	check(map.to_world(Vector2(64, 0)).is_equal_approx(Vector3(1, 0, 0)), "before the bend it runs straight")
	var r := 128.0 / 64.0
	var length := r * PI * 0.5
	var after_x := 640.0 + length * 64.0 * 0.5 + 64.0 * 3.0
	check_near(map.heading_at(after_x), PI * 0.5, 0.0001, "after a 90 degree bend it runs into the screen")
	var a := map.to_world(Vector2(after_x, 0))
	var b := map.to_world(Vector2(after_x + 64.0, 0))
	check_near(a.distance_to(b), 1.0, 0.0001, "one metre of 2D is still one metre along the bent path")
	check(b.z < a.z - 0.99 and absf(b.x - a.x) < 0.001, "...going away from the camera (-z)")
	var worst := 0.0
	var last := map.to_world(Vector2(0, 0))
	for i in range(1, 400):
		var p := map.to_world(Vector2(i * 4.0, 0))
		worst = maxf(worst, absf(p.distance_to(last) - 4.0 / 64.0))
		last = p
	check(worst < 0.002, "the path has no jumps or kinks (worst step error %.5f m)" % worst)
	check(map.normal_at(after_x).dot(Vector3(b - a).normalized()) < 0.001, "the play plane's normal is square to the path")
	var path := MDS25DPath.new()
	path.position = Vector2(100, 0)
	path.add_bend(200, -45)
	check(path.world_bends()[0] == Vector3(300, -45, 256), "a path's bends are in the room's world x")
	path.free()

func _room_strip() -> Node2D:
	var room := Node2D.new()
	var floor_shape := MDSFreeform.new()
	floor_shape.name = "Floor"
	floor_shape.points = PackedVector2Array([Vector2(0, 500), Vector2(4000, 500), Vector2(4000, 648), Vector2(0, 648)])
	floor_shape.smooth = false
	floor_shape.edge_clumps = false
	room.add_child(floor_shape)
	var wall := MDSBreakable.new()
	wall.name = "Cracked"
	wall.position = Vector2(600, 400)
	room.add_child(wall)
	var crate := StaticBody2D.new()
	crate.name = "Crate"
	crate.position = Vector2(3000, 460)
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(64, 64)
	cs.shape = rs
	crate.add_child(cs)
	room.add_child(crate)
	return room

func _builder_mapping_and_chunks() -> void:
	var room := _room_strip()
	var pieces := MDS25DRoomBuilder.collect(room)
	check(not pieces.any(func(p: Dictionary) -> bool: return p.node.name == &"Cracked"), "a breakable wall isn't built as ground: its 3D object breaks with it")
	check(pieces.any(func(p: Dictionary) -> bool: return p.node.name == &"Crate"), "a plain static body still is")
	var style := MDS25DRoomStyle.new()
	style.chunk_size = 1024.0
	var built := MDS25DRoomBuilder.build(room, style, 64.0)
	var grounds := built.get_children().filter(func(c: Node) -> bool: return c.name != &"BackWall")
	check(int(built.get_meta(&"mds25d_chunks")) == 2 and grounds.size() == 2, "a wide room's ground is split into chunks (%d meshes)" % grounds.size())
	style.chunk_size = 0.0
	style.draw_distance = 40.0
	built = MDS25DRoomBuilder.build(room, style, 64.0)
	var one := built.get_node(^"Ground0") as MeshInstance3D
	check(built.get_child_count() == 2, "chunk size 0: one mesh for all the solid ground")
	check(is_equal_approx(one.visibility_range_end, 40.0), "ground further than the draw distance isn't drawn")
	# A tilt stretches the ground up; a path bends it.
	var tilted := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(), MDS25DMapping.new(64.0, 40.0))
	var ta := (tilted.get_node(^"Ground0") as MeshInstance3D).mesh.get_aabb()
	check_near(ta.end.y, -428.0 / 64.0 / cos(deg_to_rad(40.0)), 0.001, "with a tilt the ground is stretched up to line up with the camera")
	var map := MDS25DMapping.new(64.0)
	map.set_bends([Vector3(2000, 90, 256)])
	var bent := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(), map)
	var bm := (bent.get_node(^"Ground0") as MeshInstance3D).mesh
	var ba := bm.get_aabb()
	check(ba.position.z < -20.0, "the ground follows the bend into the screen (to z %.1f)" % ba.position.z)
	check(bm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() > one.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), "...cut into strips to curve")
	var arrays := bm.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outward := 0
	for k in range(0, verts.size(), 3):
		var n: Vector3 = normals[k]
		var face := (verts[k + 1] - verts[k]).cross(verts[k + 2] - verts[k]).normalized()
		if absf(absf(n.dot(face)) - 1.0) < 0.01:
			outward += 1
	check(outward == verts.size() / 3, "every bent face has its own flat normal (%d of %d)" % [outward, verts.size() / 3])
	room.free()

func _props() -> void:
	var p := MDS25DProp.new()
	p.kind = "pine"
	p.size = 192.0
	p.position = Vector2(500, 600)
	p.depth = -2.0
	var copy: Dictionary = p.placements()[0]
	var made := p.make_3d(64.0, copy)
	check_near(MDS25DShapes.bounds_of(made).size.y, 3.0, 0.15, "a built-in prop is as tall as its size (192 px = 3 m)")
	made.free()
	p.scatter = 6
	p.scatter_width = 600.0
	var copies := p.placements()
	check(copies.size() == 6, "scatter makes copies")
	var xs := copies.map(func(c: Dictionary) -> float: return (c.at as Vector2).x)
	check(xs.min() >= 200.0 and xs.max() <= 800.0 and xs != xs.duplicate().map(func(_x: float) -> float: return 0.0), "...spread over the scatter width")
	check(copies.map(func(c: Dictionary) -> float: return c.depth).any(func(d: float) -> bool: return not is_equal_approx(d, -2.0)), "...each a little nearer or deeper")
	for k in MDS25DShapes.PROPS:
		var n := MDS25DShapes.prop(k, 1.5)
		check(MDS25DShapes.meshes_of(n).size() > 0, "built-in prop %s has meshes" % k)
		n.free()
	var room := Node2D.new()
	room.add_child(p)
	p.scatter = 1
	var map := MDS25DMapping.new(64.0)
	var holder := MDS25DView.make_props(room, map)
	check(holder and holder.get_child_count() == 1 and (holder.get_child(0) as Node3D).position.is_equal_approx(map.to_world(Vector2(500, 600), -2.0)), "a room's props stand where they are, at their depth")
	holder.free()
	# Leaning: toward the camera, to the side, and each copy its own way.
	p.lean = 30.0
	holder = MDS25DView.make_props(room, map)
	var up := (holder.get_child(0) as Node3D).basis.y.normalized()
	check(up.z > 0.45 and absf(up.x) < 0.01, "a prop leaning forward tips its top toward the camera (%s)" % up)
	check((holder.get_child(0) as Node3D).position.is_equal_approx(map.to_world(Vector2(500, 600), -2.0)), "...about its foot")
	holder.free()
	p.lean = 0.0
	p.lean_side = 20.0
	p.turn = 90.0
	holder = MDS25DView.make_props(room, map)
	up = (holder.get_child(0) as Node3D).basis.y.normalized()
	check(up.x > 0.3 and absf(up.z) < 0.01, "leaning to the side tips it right as the camera sees it, whichever way it's turned (%s)" % up)
	holder.free()
	p.lean_side = 0.0
	p.turn = 0.0
	p.scatter = 6
	var still := p.placements()
	p.scatter_lean = 25.0
	var leaning := p.placements()
	check(leaning.all(func(c: Dictionary) -> bool: return absf(c.lean) <= 25.0 and absf(c.lean_side) <= 25.0)
		and leaning.any(func(c: Dictionary) -> bool: return absf(c.lean) > 1.0), "scatter_lean leans each copy its own way, within the limit")
	check(range(6).all(func(i: int) -> bool: return (still[i].at as Vector2).is_equal_approx(leaning[i].at) and is_equal_approx(still[i].size, leaning[i].size)),
		"...leaving where the copies stand and their sizes as they were")
	p.scatter = 1
	p.scatter_lean = 0.0
	room.free()
	var scene := Node3D.new()
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(2, 10, 2)
	mi.mesh = bx
	mi.position.y = 5
	scene.add_child(mi)
	save_scene(scene, DIR + "/statue.tscn")
	scene.free()
	var q := MDS25DProp.new()
	q.scene = load_fresh(DIR + "/statue.tscn")
	q.size = 128.0
	var s3 := q.make_3d(64.0, q.placements()[0])
	check_near(s3.scale.y * 10.0, 2.0, 0.001, "a prop's own scene is scaled to its size")
	s3.free()
	q.free()

func _objects() -> void:
	var cp := MDSCheckpoint.new()
	var sw := MDSSwitch.new()
	var door := MDSArenaDoor.new()
	var wall := MDSBreakable.new()
	var gate := MDSGate.new()
	var coin := MDSCurrencyPickup.new()
	check(MDS25DObject.kind_of(cp) == "checkpoint" and MDS25DObject.kind_of(sw) == "switch" and MDS25DObject.kind_of(door) == "bars"
		and MDS25DObject.kind_of(wall) == "breakable" and MDS25DObject.kind_of(coin) == "coin", "objects are known by their class")
	gate.mode = MDSGate.Mode.INTERACT
	check(MDS25DObject.kind_of(gate) == "door", "a gate you open is a door")
	var plain := Node2D.new()
	check(MDS25DObject.kind_of(plain) == "", "anything else isn't an object")
	plain.free()
	for k in MDS25DObject.KINDS:
		var shape := MDS25DObject.make_shape(k, cp, 64.0)
		check(shape and MDS25DShapes.meshes_of(shape).size() > 0, "a built-in %s has meshes" % k)
		shape.free()
	add_child(sw)
	var o := MDS25DObject.new()
	sw.add_child(o)
	check(o.instance != null and o.moving != null, "a switch gets a 3D lever")
	check(sw.self_modulate.a == 0.0, "the 2D drawing is hidden")
	var off := o.moving.rotation.z
	sw.is_on = true
	for i in 30:
		o.sync(0.05)
	check(o.moving.rotation.z < off - 0.5, "thrown, the lever turns (%.2f -> %.2f)" % [off, o.moving.rotation.z])
	sw.remove_child(o)
	o.free()
	check(sw.self_modulate.a == 1.0, "taken away, the 2D drawing comes back")
	sw.free()
	var bench := MDSBench.new()
	bench.add_child(MDS25DObject.new())
	add_child(bench)
	var drawn := bench.get_children(true).filter(func(c: Node) -> bool: return c is Polygon2D)
	check(not drawn.is_empty() and drawn.all(func(c: Node) -> bool: return not (c as Polygon2D).visible), "a bench's own drawing is hidden too, though it is made after")
	bench.free()
	add_child(door)
	var od := MDS25DObject.new()
	door.add_child(od)
	od.sync(0.0)
	var open_y := od.moving.position.y
	door.set(&"_down", 1.0)
	od.sync(0.0)
	check(od.moving.position.y < open_y, "arena bars come down as the door shuts")
	door.free()
	# A hatch: wider than tall, its two halves slide aside.
	var hatch := MDSArenaDoor.new()
	hatch.size = Vector2(256, 32)
	var halves := Node3D.new()
	for half: String in ["Moving", "Other"]:
		var h3 := Node3D.new()
		h3.name = half
		halves.add_child(h3)
		h3.owner = halves
	var packed := PackedScene.new()
	packed.pack(halves)
	halves.free()
	add_child(hatch)
	var oh := MDS25DObject.new()
	oh.scene = packed
	hatch.add_child(oh)
	oh.sync(0.0)
	var other := oh.moving.get_parent().get_node(^"Other") as Node3D
	check(oh.moving.position.x < -1.0 and is_equal_approx(other.position.x, -oh.moving.position.x) and is_zero_approx(oh.moving.position.y), "a hatch's halves slide aside")
	hatch.set(&"_down", 1.0)
	oh.sync(0.0)
	check(is_zero_approx(oh.moving.position.x) and is_zero_approx(other.position.x), "and meet as it shuts")
	hatch.free()
	for n in [cp, wall, gate, coin]:
		n.free()

func _acrobatics() -> void:
	# Swing points, run walls, thrown blades and the shadow get 3D shapes too.
	var bar := MDSSwingPoint.new()
	var rope := MDSSwingPoint.new()
	rope.kind = MDSSwingPoint.Kind.ROPE
	var run := MDSRunWall.new()
	var blade := MDSReturningWeapon.new()
	var shade := MDSPlayerShadow.new()
	check(MDS25DObject.kind_of(bar) == "swing" and MDS25DObject.kind_of(run) == "run_wall"
		and MDS25DObject.kind_of(blade) == "blade" and MDS25DObject.kind_of(shade) == "shadow", "the acrobat's things are known by their class")
	var b3 := MDS25DObject.make_shape("swing", bar, 64.0)
	var r3 := MDS25DObject.make_shape("swing", rope, 64.0)
	check(b3.get_node_or_null(^"Moving") == null and r3.get_node_or_null(^"Moving/Rope") != null, "a bar stays put, a rope hangs and can sway")
	var rope_mesh := r3.get_node(^"Moving/Rope") as Node3D
	check_near(rope_mesh.position.y, -rope.length / 64.0 * 0.5, 0.001, "the rope hangs its whole length")
	var w3 := MDS25DObject.make_shape("run_wall", run, 64.0)
	check(MDS25DShapes.meshes_of(w3).all(func(m: MeshInstance3D) -> bool: return m.position.z < -0.5), "a run wall is a panel on the back wall, behind the player")
	var s3 := MDS25DObject.make_shape("shadow", shade, 64.0)
	var fig := s3.get_node(^"Moving") as MDS25DFigure
	check(fig != null and (fig.meshes()[0].material_override as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, "the shadow is a see-through figure")
	check(MDS25DObject.anchor_of("shadow", shade, 64.0).y > shade.global_position.y, "the shadow stands on its feet")
	for n in [b3, r3, w3, s3]:
		n.free()
	for n in [bar, rope, run, blade, shade]:
		n.free()
	# The figure has poses for the new moves.
	var f := MDS25DFigure.new()
	f._build()
	f.pose(&"Idle", Vector2.ZERO, 0.0)
	var idle_arms := _arm_angle(f)
	f.pose(&"Swing", Vector2(200, 0), 0.016)
	var swing_arms := _arm_angle(f)
	check(swing_arms < idle_arms - 2.0, "swinging, the arms reach up (%.2f -> %.2f)" % [idle_arms, swing_arms])
	f.pose(&"WallRun", Vector2(0, -400), 0.1)
	check(_arm_angle(f) != swing_arms, "wall running has its own pose")
	f.free()

## A player's model on a rope hangs from the hands, turned with the swing, not twice round it.
func _swing_hang() -> void:
	var rope := MDSSwingPoint.new()
	rope.kind = MDSSwingPoint.Kind.ROPE
	rope.length = 100.0
	rope.position = Vector2(400, 100)
	add_child(rope)
	var p := MDSPlayer.instantiate_default()
	add_child(p)
	p.abilities_without_game = PackedStringArray(["swing"])
	var m := MDS25DModel.new()
	p.add_child(m)
	await get_tree().process_frame
	var swing := p.machine.get_node(^"Swing") as MDSPlayerSwingState
	p.global_position = Vector2(400, 100 + 60 + p.body_size.y * 0.5 + 2.0)
	var ok := p.machine.transition_to(&"Swing")
	if not ok:
		check(false, "the player catches the rope to test the hang")
	else:
		var ppm := MDS25DSpace.DEFAULT_PPM
		for a in [0.0, 0.7, -0.5]:
			swing.angle = a
			m.sync(0.0)
			var hold := MDS25DSpace.to_3d(swing.hold_point(), ppm, m.depth)
			var rel := m.instance.transform.origin - hold
			var dir := Vector3(sin(a), -cos(a), 0.0)
			check(rel.normalized().distance_to(dir) < 0.02, "on a rope at %.1f rad, the model hangs straight out from the hands (%s)" % [a, rel.normalized()])
	p.queue_free()
	rope.queue_free()
	await get_tree().process_frame

## A model scene with animations named loosely, and a strike with a hit marker.
func _move_model() -> PackedScene:
	var root := Node3D.new()
	root.name = "Brute"
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.position.y = 0.5
	root.add_child(mesh)
	mesh.owner = root
	var ap := AnimationPlayer.new()
	root.add_child(ap)
	ap.owner = root
	var lib := AnimationLibrary.new()
	for n: String in ["Armature|Idle", "run_loop", "strike_heavy", "dash", "Fight"]:
		var a := Animation.new()
		a.length = 1.0 if n == "strike_heavy" else 0.8
		var tr := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(tr, NodePath("../MeshInstance3D:position:x"))
		a.track_insert_key(tr, 0.0, 0.0)
		a.track_insert_key(tr, a.length, 0.1)
		if n == "strike_heavy":
			a.add_marker("hit", 0.5)
		lib.add_animation(n, a)
	ap.add_animation_library("", lib)
	mesh.name = "MeshInstance3D"
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps

func _fight_moves() -> void:
	# MDS only tells: a move shown by its context says its animation and its timing, sped up.
	var e := MDSEnemy.new()
	e.body_size = Vector2(40, 60)
	var told: Array = []
	e.move_started.connect(func(mv: MDSMove, anim: StringName, secs: float, hit: float) -> void: told.append([mv, anim, secs, hit]))
	e.move_ended.connect(func(mv: MDSMove) -> void: told.append([mv, &"ended"]))
	var ctx := MDSMoveContext.new(e)
	ctx.speed_scale = 2.0
	var strike := MDSMoveStrike.new()
	strike.windup = 0.4
	ctx.show_move(strike)
	ctx.hide_move(strike)
	check(told.size() == 2 and told[0][1] == &"strike", "a move starting tells its animation, the one of its kind (%s)" % [told])
	if told.size() == 2:
		check_near(float(told[0][3]), 0.2, 0.0001, "and when its blow lands, in real seconds (sped up by the phase)")
		check_near(float(told[0][2]), strike.animation_seconds() / 2.0, 0.0001, "and how long it lasts")
		check(told[1][1] == &"ended", "a move ending says so")
	strike.animation = &"slam"
	check(strike.animation_name() == &"slam", "a move's own animation wins over its kind's")
	strike.animation = &""
	for mv: MDSMove in [MDSMoveDash.new(), MDSMoveBeam.new(), MDSMoveShoot.new(), MDSMoveThrow.new(), MDSMoveWind.new(), MDSMoveBurrow.new(), MDSMoveOrbit.new()]:
		check(mv.hit_seconds() > 0.0 and mv.hit_seconds() <= mv.animation_seconds(), "%s knows when its blow lands (%.2f of %.2f s)" % [mv.animation_key(), mv.hit_seconds(), mv.animation_seconds()])
	check(MDSMoveWait.new().hit_seconds() == 0.0, "a wait has no blow")
	# MDS 2.5D plays it on the enemy's model.
	var m := MDS25DModel.new()
	m.model = _move_model()
	m.animations = {&"Jump": "dash"}
	e.add_child(m)
	add_child(e)
	await get_tree().process_frame
	check(m.player != null, "the model's own AnimationPlayer is found")
	if not m.player:
		e.queue_free()
		return
	check(m.find_animation(&"Idle") == "Armature|Idle", "a state plays a loosely named animation (Idle: Armature|Idle)")
	check(m.find_animation(&"Run") == "run_loop", "Run plays run_loop")
	check(m.find_animation(&"Jump") == "dash", "a mapped name wins")
	check(m.find_animation(&"WallSlide") == "", "a state the model has nothing for finds nothing")
	var ok_names := MDS25DModelCheck.anim_for("idle", ["Armature|Idle"], {}) == m.find_animation(&"Idle")
	check(ok_names, "the game finds names the way the model check does")
	e.move_started.emit(strike, strike.animation_name(), 1.2, 0.25)
	check(m.player.current_animation == "strike_heavy", "a strike plays the model's strike animation (%s)" % m.player.current_animation)
	check_near(m.player.get_playing_speed(), 0.5 / 0.25, 0.001, "sped up so its hit marker lands with the strike's blow")
	check(m.get_move() == strike, "the move shown is the strike")
	m.sync(0.1)
	check(m.player.current_animation == "strike_heavy", "the state's animation doesn't cut the move short")
	var wait := MDSMoveWait.new()
	e.move_started.emit(wait, wait.animation_name(), 0.5, 0.0)
	check(m.player.current_animation == "strike_heavy", "a move the model has no animation for leaves the one playing")
	e.move_ended.emit(wait)
	e.move_ended.emit(strike)
	check(m.get_move() == null and m.shown_state != &"Move", "when the move ends the state's animation comes back")
	m.sync(0.1)
	check(m.player.current_animation != "strike_heavy", "and plays (%s)" % m.player.current_animation)
	var dash := MDSMoveDash.new()
	e.move_started.emit(dash, dash.animation_name(), 0.4, 0.0)
	check(m.player.current_animation == "dash", "a dash plays the model's dash")
	check_near(m.player.get_playing_speed(), 0.8 / 0.4, 0.001, "without a hit marker, stretched over the move")
	e.move_ended.emit(dash)
	# A knight with no model of its own swings in time with the move.
	var k := MDSEnemy.new()
	k.look = MDSEnemy.Look.KNIGHT
	k.body_size = Vector2(40, 60)
	var km := MDS25DModel.new()
	k.add_child(km)
	add_child(k)
	await get_tree().process_frame
	var fig: Variant = km._creature.parts.get("figure") if km._creature else null
	k.move_started.emit(strike, &"strike", 1.0, 0.25)
	if fig is MDS25DFigure:
		check_near((fig as MDS25DFigure).attack_windup, 0.25, 0.001, "a knight winds up for as long as the strike does")
	else:
		check(false, "a knight has a built-in figure")
	km.sync(0.5)
	check_near(km.move_progress(), 0.5, 0.001, "and swings through the strike as it runs")
	k.move_ended.emit(strike)
	check(km.move_progress() < 0.0, "and stops when it ends")
	e.queue_free()
	k.queue_free()
	await get_tree().process_frame

func _arm_angle(f: MDS25DFigure) -> float:
	return f.arm_l.rotation.x

func _creatures() -> void:
	var looks := {}
	for i in 6:
		var e := MDSEnemy.new()
		e.look = i
		looks[MDS25DCreature.kind_for(e)] = true
		var c := MDS25DCreature.new()
		c.kind = MDS25DCreature.kind_for(e)
		c.size = Vector2(1.0, 1.0)
		c.build()
		check(MDS25DShapes.meshes_of(c).size() >= 2, "enemy look %s has a 3D model" % c.kind)
		c.pose(&"Run", Vector2(100, 0), 0.1)
		c.free()
		e.free()
	check(looks.size() == 6, "every enemy look has its own model (%s)" % [looks.keys()])
	var boss := MDSBoss.new()
	check(MDS25DCreature.kind_for(boss) == "boss", "a boss is a boss")
	var bc := MDS25DCreature.new()
	bc.kind = "boss"
	bc.size = Vector2(2, 3)
	bc.build()
	check(bc.find_child("Sword", true, false) != null, "the boss holds a sword")
	bc.free()
	boss.free()

## Creatures alike share their meshes and materials, so a room of enemies needs no new shaders.
func _shared_creatures() -> void:
	MDS25DCreature.clear_made()
	var made: Array = []
	for k in ["crawler", "bat", "turret", "worm"]:
		var pair: Array = []
		for i in 2:
			var c := MDS25DCreature.new()
			c.kind = k
			c.size = Vector2(0.8, 0.6)
			c.color = Color(0.5, 0.2, 0.2)
			c.build()
			pair.append(c)
		var a: Array = MDS25DShapes.meshes_of(pair[0])
		var b: Array = MDS25DShapes.meshes_of(pair[1])
		var same := a.size() == b.size() and a.size() > 0
		for i in mini(a.size(), b.size()):
			var ma := a[i] as MeshInstance3D
			var mb := b[i] as MeshInstance3D
			same = same and ma.mesh == mb.mesh and ma.material_override == mb.material_override and ma != mb
		check(same, "a second %s shares the first's meshes and materials (%d parts)" % [k, a.size()])
		(pair[1] as MDS25DCreature).pose(&"Run", Vector2(100, 0), 0.1)
		var moved := true
		match k:
			"crawler": moved = (pair[1].parts.legs as Array).size() == 6 and absf((pair[1].parts.legs[0] as Node3D).rotation.y) > 0.0
			"bat": moved = pair[1].parts.has("wing1") and absf((pair[1].parts["wing1"] as Node3D).rotation.x) > 0.0
			"turret": moved = pair[1].parts.head is Node3D
			"worm": moved = (pair[1].parts.segments as Array).size() == 6
		check(moved, "...and its moving parts are found and move (%s)" % k)
		made.append_array(pair)
	var other := MDS25DCreature.new()
	other.kind = "crawler"
	other.size = Vector2(0.8, 0.6)
	other.color = Color(0.2, 0.5, 0.2)
	other.build()
	var first := MDS25DShapes.meshes_of(made[0])[0] as MeshInstance3D
	check((MDS25DShapes.meshes_of(other)[0] as MeshInstance3D).material_override != first.material_override, "one of another color has its own")
	made.append(other)
	var holder := Node3D.new()
	add_child(holder)
	check(not MDS25DCreature.is_warm("beetle", Vector2(1, 0.5), Color.RED) and MDS25DCreature.warm("beetle", Vector2(1, 0.5), Color.RED, holder) and MDS25DCreature.is_warm("beetle", Vector2(1, 0.5), Color.RED), "warm() makes a creature ahead")
	var shelf := holder.get_node_or_null("CreatureShelf") as Node3D
	check(shelf and shelf.get_child_count() >= 1 and not (shelf.get_child(0) as Node3D).visible, "...kept unseen in the 3D world (so its shaders are ready)")
	check(not MDS25DCreature.warm("beetle", Vector2(1, 0.5), Color.RED, holder), "...once")
	check(not MDS25DCreature.warm("knight", Vector2(1, 2), Color.RED, holder), "knights and bosses are made each time (their figure isn't copied)")
	var e := MDSEnemy.new()
	e.look = 1
	var spec := MDS25DModel.creature_spec(e, 0.0, 64.0, MDS25DView.ENEMY_COLOR)
	check(spec.kind == "bat" and spec.color == (e.body_color if e.get(&"body_color") is Color else MDS25DView.ENEMY_COLOR), "creature_spec() gives an enemy's kind, size and color as its model would (%s)" % spec)
	e.free()
	for c: Node in made:
		c.free()
	MDS25DCreature.clear_made()
	check(not MDS25DCreature.is_warm("beetle", Vector2(1, 0.5), Color.RED), "clear_made() forgets them")
	holder.queue_free()

func _attack_timing() -> void:
	var anim := Animation.new()
	anim.length = 0.5
	anim.add_marker(&"hit", 0.2)
	anim.add_marker(&"hit_end", 0.3)
	check_near(MDS25DAttackTiming.hit_time(anim), 0.2, 0.0001, "an attack animation's hit marker")
	var f := MDS25DAttackTiming.frames_from(anim, 60.0)
	check(f == {"startup": 12, "active": 6, "recovery": 12}, "frames from the markers: wind-up to the hit, the hit, the rest (%s)" % f)
	var a := MDSAttackData.new()
	a.startup_frames = 6
	a.active_frames = 3
	a.recovery_frames = 9
	check_near(MDS25DAttackTiming.speed_for(anim, a), 2.0, 0.01, "the animation is sped up so its hit lands when the attack's does")
	check(MDS25DAttackTiming.match_attack(a, anim) and a.startup_frames == 12 and a.active_frames == 6, "or the attack takes the animation's frames")
	var plain := Animation.new()
	plain.length = 0.6
	check(MDS25DAttackTiming.frames_from(plain).is_empty(), "no marker: nothing to time from")
	check_near(MDS25DAttackTiming.speed_for(plain, a), 0.6 / a.total_time(), 0.01, "...and it plays over the whole attack")
	var w := 0.3
	check(MDS25DFigure.attack_swing(0.0, w) < MDS25DFigure.attack_swing(w, w) and MDS25DFigure.attack_swing(1.0, w) < MDS25DFigure.attack_swing(w, w), "the figure winds up until the hit, then swings through")

func _attachments() -> void:
	var at := MDS25DAttachment.new()
	at.shape = "sword"
	at.states = PackedStringArray(["Attack"])
	var made := at.make(1.0)
	check(made.name == &"Attachment" and MDS25DShapes.meshes_of(made).size() > 0, "an attachment makes its 3D")
	made.free()
	check(at.shows_in(&"Attack") and not at.shows_in(&"Idle"), "an attachment can show only in some states")
	at.needs_ability = "old_blade"
	var holder := MDSPlayer.new()
	check(not at.is_owned_by(holder) and not at.is_owned_by(null), "an attachment can wait for an ability")
	holder.free()
	var b := CharacterBody2D.new()
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(32, 64)
	cs.shape = r
	b.add_child(cs)
	add_child(b)
	var m := MDS25DModel.new()
	var sword := MDS25DAttachment.new()
	m.attachments = [sword]
	b.add_child(m)
	var hand := m.attach_point("hand_r")
	check(hand and hand.get_node_or_null(^"Attachment") != null, "the figure holds it in its right hand")
	b.free()

func _art_style() -> void:
	var style := MDS25DArtStyle.new()
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.RED
	mi.material_override = m
	n.add_child(mi)
	check(style.apply(n) == 1, "the art style restyles every mesh")
	var t := mi.material_override as ShaderMaterial
	check(t and t.shader == MDS25DArtStyle.TOON and t.get_shader_parameter(&"albedo") == Color.RED, "toon: its colors kept, lit in bands")
	check(t and t.next_pass is ShaderMaterial and (t.next_pass as ShaderMaterial).shader == MDS25DArtStyle.OUTLINE, "...with an outline")
	style.apply(n)
	check(mi.material_override == t, "restyling twice changes nothing")
	var room := Node3D.new()
	var rm := MeshInstance3D.new()
	rm.mesh = BoxMesh.new()
	rm.material_override = StandardMaterial3D.new()
	room.add_child(rm)
	style.apply(room, true)
	check((rm.material_override as ShaderMaterial).next_pass == null, "rooms get no outline unless asked")
	style.shading = MDS25DArtStyle.Shading.STANDARD
	var plain := Node3D.new()
	var pm := MeshInstance3D.new()
	pm.mesh = BoxMesh.new()
	plain.add_child(pm)
	style.apply(plain)
	var got := pm.get_surface_override_material(0)
	check(got is BaseMaterial3D and got.next_pass != null, "standard shading keeps Godot's material and only outlines")
	for x in [n, room, plain]:
		x.free()

func _lights() -> void:
	var view := MDS25DView.new()
	view.pixels_per_metre = 64.0
	var parent := Node3D.new()
	add_child(parent)
	var room := Node2D.new()
	add_child(room)
	var lamp := MDSLight.new()
	lamp.radius = 256.0
	lamp.color = Color(1, 0.5, 0.2)
	lamp.energy = 2.0
	lamp.shadows = true
	lamp.position = Vector2(320, 128)
	room.add_child(lamp)
	var dim := MDSLight.new()
	dim.position = Vector2(640, 128)
	room.add_child(dim)
	var ls := MDS25DLights.new()
	ls.energy_scale = 1.5
	check(ls.add_under(room, parent) == 2, "every MDS light gets a 3D light")
	ls.sync(view, 0.0)
	var o: OmniLight3D = ls.lights[lamp]
	check_near(o.omni_range, 4.0, 0.0001, "as far-reaching as the 2D light (256 px = 4 m)")
	check(o.light_color == lamp.color and is_equal_approx(o.light_energy, 3.0), "its color, its energy (scaled)")
	check(o.position.is_equal_approx(view.to_world(Vector2(320, 128), ls.depth)), "a little in front of the play plane")
	check(o.shadow_enabled and not (ls.lights[dim] as OmniLight3D).shadow_enabled, "it casts shadows when the 2D light does")
	lamp.flicker = 1.0
	var seen := {}
	for t in 8:
		ls.sync(view, t * 0.37)
		seen[snappedf(o.light_energy, 0.01)] = true
	check(seen.size() > 1, "it flickers with the 2D light")
	lamp.queue_free()
	await_frame_free(lamp)
	ls.clear()
	check(ls.lights.is_empty(), "cleared")
	room.free()
	parent.free()
	view.free()

func await_frame_free(n: Node) -> void:
	if is_instance_valid(n) and n.is_inside_tree():
		n.get_parent().remove_child(n)
		n.free()

func _effects() -> void:
	var view := MDS25DView.new()
	var parent := Node3D.new()
	add_child(parent)
	var room := Node2D.new()
	add_child(room)
	var fx := MDS25DEffects.new(view, parent)
	var p := MDSHitParticles.burst("sparks" if MDSHitParticles.PARTICLES.has("sparks") else MDSHitParticles.PARTICLES.keys()[0], room, Vector2(320, 320), Vector2.RIGHT)
	var b := fx.from_2d(p)
	check(b != null and b.get_parent() == parent and b.emitting, "a 2D hit burst flies in 3D too")
	check(b and b.position.is_equal_approx(view.to_world(Vector2(320, 320))) and is_equal_approx(b.initial_velocity_max, p.initial_velocity_max / 64.0), "...from the same place, as fast (in metres)")
	check(b and b.amount == p.amount, "...as many")
	check(p.modulate.a == 0.0, "the flat 2D burst is hidden")
	var puff := MDSHitParticles.burst("dust_puff", room, Vector2(320, 320), Vector2.UP)
	var cloud := fx.from_2d(puff)
	check(cloud and cloud.mesh is QuadMesh and (cloud.material_override as StandardMaterial3D).albedo_texture == puff.texture and b.mesh is SphereMesh, "dust and smoke are soft in 3D as well, sparks are grains")
	var d := fx.dust(Vector2(100, 600))
	check(d != null and d.get_parent() == parent, "dust puffs up")
	var body := Node2D.new()
	room.add_child(body)
	var ice := MDSAttackFX.play("freeze_overlay", room, Vector2.ZERO, 1.0, MDSAttackFX.Team.ENEMY, 1.0, body)
	check(not fx.body_from_2d(ice) and (ice.get_node("Quad") as CanvasItem).visible, "a body with no model keeps the flat ice")
	var model := MDS25DModel.new()
	body.add_child(model)
	var mesh := MeshInstance3D.new()
	parent.add_child(mesh)
	model.instance = mesh
	ice.duration = 0.1
	check(fx.body_from_2d(ice) and not (ice.get_node("Quad") as CanvasItem).visible, "one with a model wears it on the model")
	var over := mesh.material_overlay as ShaderMaterial
	check(over != null and over.shader == MDS25DEffects.BODY and over.get_shader_parameter(&"shocked") == 0.0, "...as frost over its own look")
	for i in 5000:
		await get_tree().process_frame
		if not mesh.material_overlay:
			break
	check(mesh.material_overlay == null, "...until it thaws")
	model.instance = null
	var zone := MDSCombatZone.marker(Vector2(500, 300), Vector2(60, 200), 0.1, Color.ORANGE)
	zone.anchor_bottom = true
	zone.mark_only = false
	zone.active_time = 0.3
	room.add_child(zone)
	var soft := fx.zone_from_2d(zone)
	check(soft != null and soft.get_parent() == zone and zone.self_modulate.a == 0.0 and is_equal_approx(soft.position.y, -100.0), "a place that warns glows softly where it stands, its box unseen")
	for i in 60:
		await get_tree().physics_frame
		if not is_instance_valid(soft) or float((soft.material as ShaderMaterial).get_shader_parameter(&"burst")) > 0.0:
			break
	check(is_instance_valid(soft) and float((soft.material as ShaderMaterial).get_shader_parameter(&"warn")) == 1.0, "...gathers, then bursts as it goes off")
	room.free()
	parent.free()
	view.free()

func _model_check() -> void:
	var good := Node3D.new()
	good.name = "Hero"
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 2.0, 0.4)
	mi.mesh = box
	mi.position.y = 1.0
	good.add_child(mi)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for n in ["Idle", "Run_Loop", "Attack"]:
		var an := Animation.new()
		an.length = 0.5
		if n != "Attack":
			an.loop_mode = Animation.LOOP_LINEAR
		else:
			an.add_marker(&"hit", 0.2)
		lib.add_animation(n, an)
	ap.add_animation_library("", lib)
	good.add_child(ap)
	save_scene(good, DIR + "/hero.tscn")
	good.free()
	var r := MDS25DModelCheck.check(DIR + "/hero.tscn")
	check(r.ok and r.problems.is_empty(), "a good model passes (%s)" % [r.problems])
	check_near(r.height, 2.0, 0.001, "its height")
	check(r.states.idle == "Idle" and r.states.run == "Run_Loop" and r.states.attack == "Attack", "its animations found for each state, by name (%s)" % [r.states])
	check(is_equal_approx(float(r.attack_hits.Attack), 0.2), "the attack's hit marker")
	check(r.faces == "+z", "which way it faces (%s)" % r.faces)
	var floating := Node3D.new()
	var fm := MeshInstance3D.new()
	fm.mesh = BoxMesh.new()
	floating.add_child(fm)
	save_scene(floating, DIR + "/centred.tscn")
	floating.free()
	var f := MDS25DModelCheck.check(DIR + "/centred.tscn")
	check(not f.ok and str(f.problems).contains("origin"), "a model with its origin in its middle is told to move it to its feet (%s)" % [f.problems])
	check(str(f.notes).contains("AnimationPlayer"), "...and that it has no animations")
	var flat := Node2D.new()
	save_scene(flat, DIR + "/flat.tscn")
	flat.free()
	check(not MDS25DModelCheck.check(DIR + "/flat.tscn").ok, "a 2D scene isn't a model")
	check(not MDS25DModelCheck.check(DIR + "/nothing.glb").ok, "nor is a missing file")
	check(MDS25DModelCheck.summary(r).contains("ready"), "a summary to read")

func _preview() -> void:
	var pv := MDS25DPreview.new()
	add_child(pv)
	var room := _room_strip()
	var prop := MDS25DProp.new()
	prop.position = Vector2(300, 500)
	room.add_child(prop)
	var sw := MDSSwitch.new()
	sw.position = Vector2(900, 470)
	room.add_child(sw)
	var lamp := MDSLight.new()
	lamp.position = Vector2(1200, 300)
	room.add_child(lamp)
	var path := MDS25DPath.new()
	path.add_bend(2000, 60)
	room.add_child(path)
	add_child(room)
	pv.show_room(room)
	pv.rebuild()
	check(pv._content != null and pv._content.get_child_count() >= 4, "the preview shows the room in 3D: ground, props, objects, lights")
	check(pv.mapping.has_bends(), "...bent by its depth path")
	check(pv._info.text.contains("1 props") and pv._info.text.contains("2 objects") and pv._info.text.contains("1 lights"), "...and says what it shows (%s)" % pv._info.text)
	pv.set_view(true, 30.0)
	await get_tree().process_frame
	check(pv.camera.projection == Camera3D.PROJECTION_ORTHOGONAL and is_equal_approx(pv.mapping.tilt, 30.0), "the preview switches to orthographic with a tilt")
	pv.set_view(false, 0.0, 45.0)
	check(pv.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(pv.camera.fov, 45.0), "...and back to perspective")
	room.queue_free()
	pv.queue_free()
	await get_tree().process_frame

func _view_features() -> void:
	Fixture.build()
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_setting(MDS25DView.SETTING_PROJECTION, "orthographic")
	world.set_setting(MDS25DView.SETTING_TILT, 25.0)
	world.save()
	var game := Fixture.make_game()
	var view := MDS25DView.new()
	view.name = "View25D"
	view.art_style = MDS25DArtStyle.new()
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	await get_tree().process_frame
	check(view.projection == MDS25DView.ViewProjection.ORTHOGRAPHIC and is_equal_approx(view.tilt, 25.0), "the world's settings pick an orthographic camera with a tilt")
	check(view.camera.projection == Camera3D.PROJECTION_ORTHOGONAL and view.camera.mapping == view.mapping, "the camera follows them")
	check_near(view.mapping.stretch(), 1.0 / cos(deg_to_rad(25.0)), 0.0001, "the world is stretched to match")
	var guard := game.room_node.get_node_or_null(^"Guard")
	var gm := guard.get_node_or_null(^"Model25D") as MDS25DModel if guard else null
	check(gm and gm._creature != null, "an enemy gets a built-in creature, not the hero's figure")
	var doors := game.room_node.find_children("*", "MDSGate", true, false).filter(func(g: Node) -> bool: return MDS25DObject.kind_of(g) == "door")
	check(not doors.is_empty() and doors.all(func(g: Node) -> bool: return g.get_node_or_null(^"Object25D") is MDS25DObject), "the room's doors get a 3D door")
	var lamp := MDSLight.new()
	lamp.position = Vector2(400, 300)
	game.room_node.add_child(lamp)
	var cp := MDSCheckpoint.new()
	cp.position = Vector2(500, 560)
	game.room_node.add_child(cp)
	await get_tree().process_frame
	await get_tree().process_frame
	check(view.lights.lights.has(lamp), "a light added to the room lights the 3D")
	check(cp.get_node_or_null(^"Object25D") is MDS25DObject, "an object added to the room gets its 3D look")
	var obj := cp.get_node_or_null(^"Object25D") as MDS25DObject
	var styled := obj and MDS25DShapes.meshes_of(obj.instance).any(func(mi: MeshInstance3D) -> bool: return mi.material_override is ShaderMaterial or mi.get_surface_override_material(0) is ShaderMaterial)
	check(styled, "...in the view's art style")
	var before := view.root3d.get_child_count()
	MDSHitParticles.burst(MDSHitParticles.PARTICLES.keys()[0], game.room_node, Vector2(300, 400))
	await get_tree().process_frame
	await get_tree().process_frame
	check(view.root3d.get_child_count() > before and view.effects.live > 0, "hit particles fly in 3D")
	# A depth path in the room bends what is shown.
	var path := MDS25DPath.new()
	path.add_bend(600, 45)
	game.room_node.add_child(path)
	view._on_room_loaded(game.current_room)
	await get_tree().process_frame
	check(view.mapping.has_bends() and view.rooms.has(game.current_room), "a room's depth path bends its play plane")
	view.set_projection(MDS25DView.ViewProjection.PERSPECTIVE)
	check(view.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(view.mapping.stretch(), 1.0), "set_projection switches while the game runs")
	game.queue_free()
	await get_tree().process_frame
	world.set_setting(MDS25DView.SETTING_PROJECTION, null)
	world.set_setting(MDS25DView.SETTING_TILT, null)
	MDSWorld._cache.erase(Fixture.WORLD)
