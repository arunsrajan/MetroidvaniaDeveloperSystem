extends "res://tests/mcp_test_case.gd"
## MDS 2.5D's MCP tools (addons/MDS25D/mcp): the world's 2.5D settings, 3D props and depth paths in
## a scene, checking a 3D model and timing an attack to its animation.

const TOOLS := preload("res://addons/MDS25D/mcp/mds25d_mcp_tools.gd")

func _run() -> void:
	MDSMcpProtocol.register_group(TOOLS)
	start_server()
	await _listed()
	await _settings()
	await _props_and_paths()
	await _models()
	end_server()
	MDSMcpProtocol.unregister_group(TOOLS)

func _listed() -> void:
	var names := server.list_tools().map(func(t: Dictionary) -> String: return t.name)
	for n in ["mds25d_settings", "mds25d_add_prop", "mds25d_add_path", "mds25d_check_model", "mds25d_match_attack"]:
		check(names.has(n), "the MCP server has %s while MDS 2.5D is on" % n)

func _settings() -> void:
	await make_world()
	var r: Dictionary = await ok("mds25d_settings", {"world": WORLD, "on": true, "projection": "orthographic", "tilt": 30})
	check(r.on == true and r.projection == "orthographic" and is_equal_approx(float(r.tilt), 30.0), "the 2.5D view is turned on, orthographic with a tilt (%s)" % r)
	var w := MDSWorld.load_world(WORLD)
	check(bool(w.get_setting(MDS25DView.SETTING, false)) and str(w.get_setting(MDS25DView.SETTING_PROJECTION, "")) == "orthographic", "...in the world file")
	var read: Dictionary = await ok("mds25d_settings", {"world": WORLD})
	check(is_equal_approx(float(read.tilt), 30.0), "and read back")
	await refused("mds25d_settings", {"world": WORLD, "tilt": 80}, "bad_arguments")

func _props_and_paths() -> void:
	var scene := WORK + "/g/room.tscn"
	await ok("mds_scene_create", {"path": scene, "class": "Node2D"})
	var r: Dictionary = await ok("mds25d_add_prop", {"scene": scene, "pos": {"x": 300, "y": 600}, "kind": "crystal", "depth": -2.5, "scatter": 4, "glow": true})
	check(r.get("copies") == 4, "a prop is added, scattered (%s)" % r)
	var root := (load_fresh(scene) as PackedScene).instantiate()
	var prop := root.get_node_or_null(NodePath(str(r.node))) as MDS25DProp
	check(prop and prop.kind == "crystal" and is_equal_approx(prop.depth, -2.5) and prop.glow and prop.position == Vector2(300, 600), "...as asked")
	root.free()
	r = await ok("mds25d_add_path", {"scene": scene, "bends": [{"x": 800, "angle": 60}, {"x": 2000, "angle": -60, "radius": 400}]})
	root = (load_fresh(scene) as PackedScene).instantiate()
	var path := MDS25DPath.find_in(root)
	check(path and path.bends.size() == 2 and path.bends[1] == Vector3(2000, -60, 400), "a depth path is added with its bends")
	root.free()
	await ok("mds25d_add_path", {"scene": scene, "bends": [{"x": 500, "angle": 30}]})
	root = (load_fresh(scene) as PackedScene).instantiate()
	check(root.find_children("*", "Node2D", true, false).filter(func(n: Node) -> bool: return n is MDS25DPath).size() == 1 and MDS25DPath.find_in(root).bends.size() == 1, "adding again replaces it")
	root.free()
	await ok("mds25d_add_path", {"scene": scene, "bends": []})
	root = (load_fresh(scene) as PackedScene).instantiate()
	check(MDS25DPath.find_in(root) == null, "no bends removes it")
	root.free()
	await refused("mds25d_add_path", {"scene": scene, "bends": [{"x": 1}]}, "bad_arguments")
	await refused("mds25d_add_prop", {"scene": scene, "pos": {"x": 0, "y": 0}, "scene_3d": WORK + "/none.glb"}, "not_found")

func _models() -> void:
	var hero := Node3D.new()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 2.0, 0.3)
	mi.mesh = box
	mi.position.y = 1.0
	hero.add_child(mi)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var slash := Animation.new()
	slash.length = 0.5
	slash.add_marker(&"hit", 0.25)
	lib.add_animation("Slash", slash)
	var idle := Animation.new()
	idle.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("Idle", idle)
	ap.add_animation_library("", lib)
	hero.add_child(ap)
	var path := WORK + "/models/hero.tscn"
	DirAccess.make_dir_recursive_absolute(WORK + "/models")
	save_scene(hero, path)
	hero.free()
	var r: Dictionary = await ok("mds25d_check_model", {"path": path})
	check(r.ok == true and is_equal_approx(float(r.height), 2.0), "a model is checked (%s)" % [r.get("problems")])
	check(str(r.warnings).contains("run"), "...and told which states have no animation")
	var attack := MDSAttackData.new()
	attack.startup_frames = 5
	var apath := WORK + "/models/slash.tres"
	ResourceSaver.save(attack, apath)
	var m: Dictionary = await ok("mds25d_match_attack", {"model": path, "animation": "Slash", "attack": apath})
	check(m.frames.startup == 15 and not m.has("applied"), "the frames an attack needs to match the animation (%s)" % m)
	await ok("mds25d_match_attack", {"model": path, "animation": "Slash", "attack": apath, "apply": true})
	check((load_fresh(apath) as MDSAttackData).startup_frames == 15, "...written into the attack when asked")
	await refused("mds25d_match_attack", {"model": path, "animation": "Idle"}, "no_marker")
	await refused("mds25d_match_attack", {"model": path, "animation": "Nope"}, "not_found")
