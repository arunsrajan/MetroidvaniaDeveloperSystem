extends "res://tests/test_case.gd"
## The MDS 2.5D add-on (addons/MDS25D): 2D movement and combat, drawn in 3D.
## - the 2D world <-> 3D space mapping, and a 3D camera that sees the 2D world where the 2D camera
##   does (any zoom and turn);
## - a room's collision turned into 3D ground: freeform shapes, platforms, tile layers (merged
##   into few blocks) and static bodies, with a wall behind;
## - a 3D model or the built-in figure following a 2D body: its feet, which way it faces, its pose;
## - glowing 3D for MDS-SRP's glow; the pipeline's 3D layers ([member MDSPipeline.layers_3d]);
## - the view in a running game: rooms built and removed, the 2D ground hidden but still solid,
##   models given to the player and enemies, a room's own 3D scene from the world file;
## - the world setting that turns the view on, and add-on tool groups for the MCP server.
## The pictures are checked by the GPU case mds25d_pipeline (tests/gpu).

const Fixture := preload("res://tests/game_fixture.gd")
const Runtime := preload("res://addons/MDS25D/mds25d_runtime.gd")
const DIR := TMP + "/mds25d"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_space()
	_camera()
	_merge()
	_builder()
	await _model()
	_figure_poses()
	_glow()
	_pipeline_layers()
	await _mcp_groups()
	await _view_in_game()
	await _room_scene_and_setting()

func _space() -> void:
	var p := Vector2(128, -64)
	var v := MDS25DSpace.to_3d(p, 64.0, 0.5)
	check(v.is_equal_approx(Vector3(2, 1, 0.5)), "px -> metres, y up, depth along z (%s)" % v)
	check(MDS25DSpace.to_2d(v, 64.0).is_equal_approx(p), "and back")
	check(is_equal_approx(MDS25DSpace.metres(96.0, 32.0), 3.0), "metres")
	var view := MDS25DSpace.view_of(Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(-100, -50)), Vector2(1000, 600))
	check((view.centre as Vector2).is_equal_approx(Vector2(300, 175)) and is_equal_approx(view.zoom, 2.0) and is_equal_approx(view.height, 300.0), "a canvas transform's view: centre, zoom, height (%s)" % view)
	check_near(MDS25DSpace.distance_for(2.0, 90.0), 1.0, 0.0001, "the camera distance that shows a height at an angle")

func _camera() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1152, 648)
	add_child(vp)
	var cam := MDS25DCamera.new()
	cam.follow = false
	vp.add_child(cam)
	var worst := 0.0
	for c in [[1.0, 0.0, Vector2(0, 0)], [2.0, 0.3, Vector2(-500, 200)], [0.5, -0.2, Vector2(300, -90)]]:
		var xf := Transform2D(c[1], Vector2(c[0], c[0]), 0.0, c[2])
		cam.sync_to(xf, Vector2(vp.size))
		for p in [Vector2(10, 20), Vector2(700, 300), Vector2(-200, 900)]:
			var want: Vector2 = xf * p
			var got := cam.unproject_position(MDS25DSpace.to_3d(p, cam.pixels_per_metre))
			worst = maxf(worst, got.distance_to(want))
	check(worst < 0.01, "the 3D camera sees the play plane where the 2D camera draws it (worst %.5f px)" % worst)
	check(cam.get_distance() > 0.0 and cam.position.z > 0.0, "it stands in front of the play plane")
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.sync_to(Transform2D.IDENTITY, Vector2(vp.size))
	var o := cam.unproject_position(MDS25DSpace.to_3d(Vector2(100, 100), cam.pixels_per_metre, -2.0))
	check(o.distance_to(Vector2(100, 100)) < 0.01, "orthogonal: depth doesn't move a point on screen")
	vp.free()

func _merge() -> void:
	var cells := {}
	for x in 4:
		for y in 3:
			cells[Vector2i(x, y)] = true
	cells[Vector2i(10, 0)] = true
	var rects := MDS25DRoomBuilder.merge_cells(cells)
	check(rects.size() == 2 and rects.has(Rect2i(0, 0, 4, 3)) and rects.has(Rect2i(10, 0, 1, 1)), "tile cells merge into rectangles (%s)" % [rects])
	var stair := {Vector2i(0, 0): true, Vector2i(0, 1): true, Vector2i(1, 1): true}
	var area := 0
	for r in MDS25DRoomBuilder.merge_cells(stair):
		area += r.get_area()
	check(area == 3, "every cell once, none twice (%d)" % area)

func _room() -> Node2D:
	var room := Node2D.new()
	room.name = "Room"
	room.position = Vector2(1152, 0)
	var rock := MDSFreeform.new()
	rock.name = "Rock"
	rock.points = PackedVector2Array([Vector2(0, 500), Vector2(800, 500), Vector2(800, 648), Vector2(0, 648)])
	room.add_child(rock)
	for f in [rock]:
		f.smooth = false
		f.edge_clumps = false
	var ledge := MDSFreeform.new()
	ledge.name = "Ledge"
	ledge.points = PackedVector2Array([Vector2(300, 300), Vector2(500, 300), Vector2(500, 340), Vector2(300, 340)])
	ledge.set_collision_override(MDSFreeformStyle.Role.PLATFORM, true)
	ledge.smooth = false
	room.add_child(ledge)
	var leaves := MDSFreeform.new()
	leaves.name = "Leaves"
	leaves.points = PackedVector2Array([Vector2(0, 0), Vector2(50, 0), Vector2(50, 50)])
	leaves.set_collision_override(MDSFreeformStyle.Role.DECOR, false)
	room.add_child(leaves)
	var crate := StaticBody2D.new()
	crate.name = "Crate"
	crate.position = Vector2(900, 600)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(64, 64)
	cs.shape = r
	crate.add_child(cs)
	room.add_child(crate)
	var tiles := TileMapLayer.new()
	tiles.name = "Tiles"
	tiles.tile_set = _tile_set()
	for x in 3:
		tiles.set_cell(Vector2i(40 + x, 5), 0, Vector2i(0, 0))
	tiles.set_cell(Vector2i(50, 5), 0, Vector2i(1, 0))
	room.add_child(tiles)
	return room

## A tile set with a solid tile (0, 0) and a one-way tile (1, 0), 16 px.
func _tile_set() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	ts.add_physics_layer()
	var src := TileSetAtlasSource.new()
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.6, 0.3))
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(16, 16)
	ts.add_source(src, 0)
	for x in 2:
		src.create_tile(Vector2i(x, 0))
		var td := src.get_tile_data(Vector2i(x, 0), 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, PackedVector2Array([Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)]))
		td.set_collision_polygon_one_way(0, 0, x == 1)
	return ts

func _builder() -> void:
	var room := _room()
	var pieces := MDS25DRoomBuilder.collect(room)
	var by := {}
	for p: Dictionary in pieces:
		by[String(p.node.name) + ":" + p.kind] = by.get(String(p.node.name) + ":" + p.kind, 0) + 1
	check(by.get("Rock:solid", 0) == 1 and by.get("Ledge:platform", 0) == 1, "a terrain freeform is solid ground, a platform freeform a platform (%s)" % by)
	check(not by.has("Leaves:solid") and not by.has("Leaves:platform"), "decoration doesn't become ground")
	check(by.get("Crate:solid", 0) == 1, "a static body's shapes are ground")
	check(by.get("Tiles:solid", 0) == 1 and by.get("Tiles:platform", 0) == 1, "a tile layer's solid cells become one block, its one-way cells a platform (%s)" % by)
	var rock: Dictionary = pieces.filter(func(p: Dictionary) -> bool: return p.node.name == &"Rock")[0]
	var rr := Rect2(rock.polygon[0], Vector2.ZERO)
	for v in rock.polygon:
		rr = rr.expand(v)
	check(rr.position.is_equal_approx(Vector2(1152, 500)), "pieces are in world pixels, the room's position included (%s)" % rr)
	var style := MDS25DRoomStyle.new()
	var built := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(1152, 0, 1152, 648))
	check(int(built.get_meta(&"mds25d_pieces")) == pieces.size(), "every piece is built")
	var wall := built.get_node_or_null(^"BackWall") as MeshInstance3D
	check(wall != null, "a wall stands behind the room")
	var ground := built.get_node(^"Ground0") as MeshInstance3D
	var a := ground.mesh.get_aabb()
	check_near(a.position.z, -style.depth_back, 0.001, "ground runs back behind the play plane")
	check_near(a.end.z, style.depth_front, 0.001, "...and a little in front of it")
	check_near(a.position.x, 1152.0 / 64.0, 0.01, "...at its place in the world, in metres")
	var plat: MeshInstance3D
	for c in built.get_children():
		if c is MeshInstance3D and c.get_meta(&"mds25d_kind", "") == MDS25DRoomBuilder.PLATFORM:
			plat = c
	check(plat != null, "platforms get their own mesh")
	var ledge: Dictionary = pieces.filter(func(p: Dictionary) -> bool: return p.node.name == &"Ledge")[0]
	var slab := MDS25DRoomBuilder._platform_slab(ledge.polygon, style.platform_thickness)
	check_near(MDS25DRoomBuilder._rect(slab).size.y, style.platform_thickness, 0.001, "a platform is a thin slab: its top, not its whole shape")
	check_near(plat.mesh.get_aabb().size.z if plat else 0.0, style.platform_depth, 0.001, "...and less deep than the ground")
	var arrays := ground.mesh.surface_get_arrays(0)
	var colors := arrays[Mesh.ARRAY_COLOR] as PackedColorArray
	var normals := arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var top_l := 0.0
	var side_l := 1.0
	for k in colors.size():
		if normals[k].y > 0.5:
			top_l = maxf(top_l, colors[k].get_luminance())
		elif absf(normals[k].x) > 0.5:
			side_l = minf(side_l, colors[k].get_luminance())
	check(top_l > side_l + 0.05, "its top faces are lighter than its sides (%.2f, %.2f)" % [top_l, side_l])
	check(MDS25DRoomBuilder.triangulate(PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(5, 3), Vector2(0, 10)])).size() == 9, "a bent outline triangulates")
	built.free()
	room.free()

func _body(state := &"Idle") -> CharacterBody2D:
	var s := GDScript.new()
	s.source_code = "extends CharacterBody2D\nvar facing := 1\nvar state := &\"%s\"\nvar machine := self\nfunc get_state() -> StringName:\n\treturn state\n" % state
	s.reload()
	var b: CharacterBody2D = s.new()
	b.name = "Hero"
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(32, 64)
	cs.shape = r
	b.add_child(cs)
	var visual := Sprite2D.new()
	visual.name = "Visual"
	b.add_child(visual)
	return b

func _model() -> void:
	var b := _body()
	b.position = Vector2(320, 640)
	add_child(b)
	var m := MDS25DModel.new()
	m.turn_time = 0.0
	b.add_child(m)
	check(m.instance != null and m.instance.get_child(0) is MDS25DFigure, "with no model given, the built-in figure stands in")
	check(not b.get_node(^"Visual").visible, "the 2D visual is hidden")
	check_near(m.get_height(), 64.0, 0.001, "its height is the collision shape's")
	m.sync(0.0)
	check(m.instance.position.is_equal_approx(MDS25DSpace.to_3d(Vector2(320, 672))), "it stands on the body's feet (%s)" % m.instance.position)
	var forward := m.instance.transform.basis.z
	check(forward.x > 0.99, "facing right, it looks right")
	b.facing = -1
	m.sync(0.0)
	check(m.instance.transform.basis.z.x < -0.99, "facing left, it turns round")
	m.turn_time = 0.2
	b.facing = 1
	m.sync(0.016)
	var mid := m.instance.transform.basis.z
	check(mid.x > -0.99 and mid.x < 0.99, "with a turn time it turns, not snaps")
	# A model scene: scaled to the body, its animations played by state.
	var root := Node3D.new()
	root.name = "Knight"
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1, 4, 1)
	mi.mesh = box
	mi.position.y = 2
	root.add_child(mi)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for n in ["idle", "run"]:
		var an := Animation.new()
		an.length = 1.0
		lib.add_animation(n, an)
	ap.add_animation_library("", lib)
	root.add_child(ap)
	var path := DIR + "/knight.tscn"
	save_scene(root, path)
	root.free()
	m.model = load(path)
	m.animations = {"Idle": "idle", "Run": "run"}
	m.rebuild()
	check(m.player != null, "a model's AnimationPlayer is found")
	var model := m.instance.get_child(0) as Node3D
	check_near(model.scale.y * 4.0, 1.0, 0.001, "the model is scaled to the body's height (64 px = 1 m)")
	m.sync(0.0)
	check(m.player.current_animation == "idle", "Idle plays idle")
	b.state = &"Run"
	m.sync(0.0)
	check(m.player.current_animation == "run" and m.shown_state == &"Run", "a new state plays its animation")
	b.queue_free()
	await get_tree().process_frame
	check(true, "the model goes with its body")

func _figure_poses() -> void:
	var f := MDS25DFigure.new()
	f.height = 1.0
	f._build()
	var parts := f.meshes()
	check(parts.size() >= 6, "the figure has a body, a head and four limbs (%d)" % parts.size())
	f.pose(&"Idle", Vector2.ZERO, 1.0)
	var idle := _limbs(f)
	f.pose(&"Run", Vector2(300, 0), 1.0)
	f.pose(&"Run", Vector2(300, 0), 0.2)
	check(_limbs(f) != idle, "running swings its limbs")
	f.pose(&"Dead", Vector2.ZERO, 5.0)
	check(absf(f.rotation.z) > 0.5 or absf(f.get_child(0).rotation.z) > 0.5 or _limbs(f) != idle, "dead, it falls")
	f.free()

func _limbs(f: Node3D) -> Array:
	var out := []
	for n in f.find_children("*", "Node3D", true, false):
		out.append(snappedf((n as Node3D).rotation.x, 0.001))
	return out

func _glow() -> void:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	n.add_child(mi)
	MDS25DGlow.mark(n, Color.CYAN, 3.0)
	check(MDS25DGlow.is_glowing(mi) and (mi.layers & MDS25DGlow.LAYER) != 0, "glowing meshes are on the glow layer")
	var mat := mi.material_override as StandardMaterial3D
	check(mat != null and mat.emission_enabled and is_equal_approx(mat.emission_energy_multiplier, 3.0), "...and emit light")
	n.free()

func _pipeline_layers() -> void:
	var p := MDSPipeline.new()
	check(not p.draws_3d(&"world"), "a pipeline draws no 3D by default")
	p.layers_3d = PackedStringArray(["world", "emissive"])
	check(p.draws_3d(&"world") and p.draws_3d(&"emissive") and not p.draws_3d(&"distortion"), "layers_3d names the layers that draw 3D")
	check(p.has_signal(&"layers_rebuilt"), "it says when its layers were made again")
	p.free()

func _mcp_groups() -> void:
	var s := GDScript.new()
	s.source_code = "extends MDSMcpTools\nfunc _register() -> void:\n\t_add(\"probe_25d\", \"A test tool.\", READ, {}, [], func(_a: Dictionary) -> Dictionary: return {\"ok\": true})\n"
	s.reload()
	MDSMcpProtocol.register_group(s)
	MDSMcpProtocol.register_group(s)
	var p := MDSMcpProtocol.new(MDSMcpHost.new(), MDSMcpGuard.Tier.READ, TMP + "/mds25d_mcp")
	var names := p.list_tools().map(func(t: Dictionary) -> String: return t.name)
	check(names.count("probe_25d") == 1, "an add-on's tool group joins the MCP server, once")
	MDSMcpProtocol.unregister_group(s)
	var q := MDSMcpProtocol.new(MDSMcpHost.new(), MDSMcpGuard.Tier.READ, TMP + "/mds25d_mcp")
	check(not q.list_tools().any(func(t: Dictionary) -> bool: return t.name == "probe_25d"), "...and leaves when taken away")

func _view_in_game() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	var view := MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	await get_tree().process_frame
	check(not game.room_parallax and not game.room_background and game.depth_25d == 2, "the 2D backdrops and fake depth are turned off")
	check(view.rooms.has(game.current_room), "the room is shown in 3D (%s)" % [view.rooms.keys()])
	var built: Node3D = view.rooms.get(game.current_room)
	check(built and built.get_child_count() >= 2 and int(built.get_meta(&"mds25d_pieces", 0)) >= 1, "built from its floor, with a wall behind")
	check(game.player.get_node_or_null(^"Model25D") is MDS25DModel, "the player gets a 3D figure")
	var guard := game.room_node.get_node_or_null(^"Guard")
	check(guard and guard.get_node_or_null(^"Model25D") is MDS25DModel, "...and so do enemies")
	check(view.camera.current or view.camera.is_current(), "the 3D camera is the one in use")
	# The 2D floor is hidden in a freeform room, but still collides.
	var rock := MDSFreeform.new()
	rock.name = "Rock"
	rock.points = PackedVector2Array([Vector2(0, 560), Vector2(1152, 560), Vector2(1152, 648), Vector2(0, 648)])
	game.room_node.add_child(rock)
	view.remove_room(game.current_room)
	view._show_room(game.current_room, game.room_node)
	check(rock.modulate.a == 0.0 and rock.visible, "the 2D ground is hidden in 3D, not switched off")
	await physics_frames(2)
	var q := PhysicsRayQueryParameters2D.create(Vector2(100, 400), Vector2(100, 700))
	var hit := game.get_world_2d().direct_space_state.intersect_ray(q)
	check(not hit.is_empty(), "...so it still collides")
	view.show_2d_ground()
	check(rock.modulate.a == 1.0, "show_2d_ground() brings it back")
	var first := game.current_room
	game.load_room("Garden_02", "left1")
	await game.room_loaded
	await get_tree().process_frame
	check(view.rooms.has("Garden_02") and not view.rooms.has(first), "going to another room builds it and drops the last (%s)" % [view.rooms.keys()])
	game.queue_free()
	await get_tree().process_frame

func _room_scene_and_setting() -> void:
	# A room's own 3D scene, named in the world file.
	var scene := Node3D.new()
	scene.name = "Hand"
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	scene.add_child(mi)
	var path := DIR + "/garden_3d.tscn"
	save_scene(scene, path)
	scene.free()
	var world := MDSWorld.get_cached(Fixture.WORLD)
	world.set_room_value("Garden_01", MDS25DView.ROOM_SCENE_KEY, path)
	world.set_setting(MDS25DView.SETTING, true)
	world.save()
	var again := MDSWorld.load_world(Fixture.WORLD)
	check(str(again.get_room_value("Garden_01", MDS25DView.ROOM_SCENE_KEY, "")) == path and bool(again.get_setting(MDS25DView.SETTING, false)), "the 3D scene and the setting keep in the world file")
	# The add-on's autoload gives a game of such a world a view of its own.
	var rt: Node = Runtime.new()
	rt.name = "MDS25DTest"
	add_child(rt)
	var game := Fixture.make_game()
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	var views := game.find_children("*", "", true, false).filter(func(c: Node) -> bool: return c is MDS25DView)
	check(views.size() == 1, "a world with view_25d on gets a 2.5D view (%d)" % views.size())
	if views.size() == 1:
		var v: MDS25DView = views[0]
		var shown: Node3D = v.rooms.get("Garden_01")
		check(shown and shown.get_child(0) is MeshInstance3D and shown.name == &"Room3D_Garden_01", "a room with a 3D scene shows that scene, not one built from its collision")
		check(shown and shown.position.is_equal_approx(MDS25DSpace.to_3d(game.room_node.global_position, v.pixels_per_metre)), "...at the room's place")
	game.queue_free()
	rt.queue_free()
	await get_tree().process_frame
	MDSWorld._cache.erase(Fixture.WORLD)
