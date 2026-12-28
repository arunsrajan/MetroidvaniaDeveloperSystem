extends "res://tests/mcp_test_case.gd"
## MDS 2.5D's MCP tools (addons/MDS25D/mcp): the world's 2.5D settings, 3D props and depth paths in
## a scene, checking a 3D model and timing an attack to its animation; the view in the game scene,
## its lights, art style and room style; 3D models on bodies, object looks, a room's 3D scene, and
## reading it all.

const TOOLS := preload("res://addons/MDS25D/mcp/mds25d_mcp_tools.gd")

func _run() -> void:
	MDSMcpProtocol.register_group(TOOLS)
	start_server()
	await _listed()
	await _settings()
	await _props_and_paths()
	await _models()
	await _view_tools()
	await _model_tools()
	await _object_and_room_tools()
	await _area_tools()
	await _room_animation_tools()
	await _hazard_and_background_tools()
	await _open_air_tools()
	end_server()
	MDSMcpProtocol.unregister_group(TOOLS)

func _listed() -> void:
	var names := server.list_tools().map(func(t: Dictionary) -> String: return t.name)
	for n in ["mds25d_settings", "mds25d_add_prop", "mds25d_add_path", "mds25d_check_model", "mds25d_match_attack",
			"mds25d_view", "mds25d_light", "mds25d_art_style", "mds25d_room_style", "mds25d_room_kit", "mds25d_model", "mds25d_object", "mds25d_room_scene", "mds25d_room_pieces", "mds25d_room_bake", "mds25d_room_collision", "mds25d_area", "mds25d_room_animations", "mds25d_atmosphere", "mds25d_place_style", "mds25d_biome", "mds25d_wind", "mds25d_hushed", "mds25d_wind_run", "mds25d_background", "mds25d_add_hazard", "mds25d_get"]:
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
	r = await ok("mds25d_add_prop", {"scene": scene, "pos": {"x": 600, "y": 400}, "kind": "water_wheel", "size": 256, "spin": -40, "lean": 12, "lean_side": -8, "turn": 30})
	root = (load_fresh(scene) as PackedScene).instantiate()
	var wheel := root.get_node_or_null(NodePath(str(r.node))) as MDS25DProp
	check(wheel and wheel.kind == "water_wheel" and is_equal_approx(wheel.spin, -40.0), "a turning water wheel is added")
	check(wheel and is_equal_approx(wheel.lean, 12.0) and is_equal_approx(wheel.lean_side, -8.0) and is_equal_approx(wheel.turn, 30.0), "...leaning and turned as asked")
	root.free()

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

## The game scene made for these checks.
const GAME := WORK + "/game.tscn"
const HERO := WORK + "/models/hero.tscn"

func _view_tools() -> void:
	await ok("mds_game_scene_create", {"world": WORLD, "path": GAME, "include_gameplay_kit": false})
	var read: Dictionary = await ok("mds25d_view", {"game": GAME})
	check(read.view == "none" and str(read.note).contains("mds25d_settings"), "a game scene without a view says so (%s)" % read)
	var r: Dictionary = await ok("mds25d_view", {"game": GAME, "hide_2d_backgrounds": false, "auto_models": ["player"], "draw_distance": 120,
		"enemy_models": {"MDSBoss": HERO}, "object_models": {"bench": HERO}})
	check(r.added_view == true and r.hide_2d_backgrounds == false and r.auto_models == ["player"] and is_equal_approx(float(r.draw_distance), 120.0), "a view is added and set (%s)" % r)
	var view := _game_view()
	check(view and view.get_parent() is MDSWorldGame and view.enemy_models.get("MDSBoss") == HERO and view.object_models.get("bench") == HERO, "...under the game, with its 3D scenes for bosses and benches")
	_free_owner(view)
	r = await ok("mds25d_view", {"game": GAME, "enemy_models": {"MDSBoss": ""}})
	check(r.added_view == false and r.enemy_models.is_empty() and r.object_models.has("bench"), "a second call changes the same view; \"\" takes a scene away (%s)" % r)
	r = await ok("mds25d_view", {"game": GAME, "water_3d": false, "water_depth_back": 4.5, "waterfall_depth": -1.2})
	check(r.water_3d == false and is_equal_approx(float(r.water_depth_back), 4.5) and is_equal_approx(float(r.waterfall_depth), -1.2) and is_equal_approx(float(r.water_depth_front), -1.0), "the view's water is set and read (%s)" % r)
	await refused("mds25d_view", {"game": GAME, "enemy_models": {"MDSBoss": WORK + "/none.glb"}}, "not_found")
	await refused("mds25d_view", {"game": WORK + "/g/room.tscn"}, "no_game")

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	ResourceSaver.save(env, WORK + "/env.tres")
	r = await ok("mds25d_light", {"game": GAME, "sun_energy": 2.5, "sun_down": 70, "sun_color": "#ffcc88", "lights_3d": false, "environment": WORK + "/env.tres"})
	check(is_equal_approx(float(r.light.sun_energy), 2.5) and is_equal_approx(float(r.light.sun_down), 70.0) and r.light.lights_3d == false and r.light.environment == WORK + "/env.tres", "lights are set (%s)" % r.light)
	view = _game_view()
	check(view.sun_angles == Vector2(70, -35) and view.sun_color == Color("#ffcc88") and view.environment != null, "...in the game scene")
	_free_owner(view)
	await refused("mds25d_light", {"game": GAME, "sun_color": "orange-ish"}, "bad_arguments")
	await refused("mds25d_light", {"game": GAME, "environment": WORK + "/w.mdsworld.json"}, "not_found")

	r = await ok("mds25d_art_style", {"game": GAME, "preset": "toon", "bands": 4, "outline_color": "#202040", "outline_width": 0.05})
	check(r.art_style.shading == "toon" and r.art_style.bands == 4 and r.art_style.outline_color == "#202040" and r.art_style.file == "", "a toon art style is set in the scene (%s)" % r.art_style)
	r = await ok("mds25d_art_style", {"game": GAME, "rim": 0.5, "save_as": WORK + "/look.tres"})
	check(r.art_style.file == WORK + "/look.tres" and r.art_style.bands == 4 and is_equal_approx(float(r.art_style.rim), 0.5), "...changed and saved to share (%s)" % r.art_style)
	check((load_fresh(WORK + "/look.tres") as MDS25DArtStyle).bands == 4, "...the file holds it")
	await ok("mds25d_art_style", {"game": GAME, "bands": 2})
	check((load_fresh(WORK + "/look.tres") as MDS25DArtStyle).bands == 2, "changing a shared style changes its file")
	r = await ok("mds25d_art_style", {"game": GAME, "preset": "standard"})
	check(r.art_style.shading == "standard" and r.art_style.outline == false, "the standard preset: Godot's shading, no outline")
	r = await ok("mds25d_art_style", {"game": GAME, "preset": "off"})
	check(r.art_style.preset == "off" and _game_view_then(func(v: MDS25DView) -> bool: return v.art_style == null), "off takes it away")
	await refused("mds25d_art_style", {"game": GAME, "preset": "off", "bands": 3}, "bad_arguments")
	await ok("mds25d_art_style", {"game": GAME, "use": WORK + "/look.tres"})
	check(_game_view_then(func(v: MDS25DView) -> bool: return v.art_style and v.art_style.resource_path == WORK + "/look.tres"), "use shares a saved style")

	r = await ok("mds25d_room_style", {"game": GAME})
	check(r.room_style.default == true and is_equal_approx(float(r.room_style.depth_back), 3.0), "reading the room style gives the defaults (%s)" % r.room_style)
	r = await ok("mds25d_room_style", {"game": GAME, "depth_back": 6, "back_wall_color": "#102030", "use_textures": false, "chunk_size": 0})
	check(r.room_style.default == false and is_equal_approx(float(r.room_style.depth_back), 6.0) and r.room_style.back_wall_color == "#102030" and r.room_style.use_textures == false, "the room style is set (%s)" % r.room_style)
	r = await ok("mds25d_room_style", {"game": GAME, "reset": true, "platform_depth": 2})
	check(is_equal_approx(float(r.room_style.depth_back), 3.0) and is_equal_approx(float(r.room_style.platform_depth), 2.0), "reset starts again from the defaults")
	await refused("mds25d_room_style", {"game": GAME, "depth_back": 99}, "bad_arguments")

	r = await ok("mds25d_room_kit", {"game": GAME})
	check(r.room_style.kit.preset == "off", "no room kit at first (%s)" % r.room_style.kit)
	r = await ok("mds25d_room_kit", {"game": GAME, "preset": "castle", "border_width": 60, "rock_color": "#405060", "pillars_above": false, "seed": 7})
	var kit: Dictionary = r.room_style.kit
	check(kit.stone_color == "#6f7276" and is_equal_approx(float(kit.border_width), 60.0) and kit.rock_color == "#405060" and kit.pillars_above == false and int(kit.seed) == 7, "a castle kit is set and changed (%s)" % kit)
	check(is_equal_approx(float(r.room_style.depth_back), 3.0), "...keeping the room style")
	check(_game_view_then(func(v: MDS25DView) -> bool: return v.room_style and v.room_style.kit and is_equal_approx(v.room_style.kit.border_width, 60.0)), "...in the game scene")
	r = await ok("mds25d_room_kit", {"game": GAME, "support_scene": HERO, "ruin_scenes": [HERO], "save_as": WORK + "/kit.tres"})
	check(r.room_style.kit.support_scene == HERO and r.room_style.kit.ruin_scenes == [HERO] and r.room_style.kit.file == WORK + "/kit.tres", "its own 3D pieces, saved to share (%s)" % r.room_style.kit)
	r = await ok("mds25d_room_kit", {"game": GAME, "support_scene": ""})
	check(r.room_style.kit.support_scene == "" and (load(WORK + "/kit.tres") as MDS25DRoomKit).support_scene == null, "\"\" goes back to the built-in pillar, in the shared kit too")
	await refused("mds25d_room_kit", {"game": GAME, "support_scene": WORK + "/look.tres"}, "not_found")
	await refused("mds25d_room_kit", {"game": GAME, "border_width": 9999}, "bad_arguments")
	await refused("mds25d_room_kit", {"game": GAME, "stone_color": "sandy"}, "bad_arguments")
	await refused("mds25d_room_kit", {"game": GAME, "preset": "off", "ledges": false}, "bad_arguments")
	r = await ok("mds25d_room_kit", {"game": GAME, "preset": "off"})
	check(r.room_style.kit.preset == "off" and _game_view_then(func(v: MDS25DView) -> bool: return v.room_style.kit == null), "off takes the kit away")
	r = await ok("mds25d_room_kit", {"game": GAME, "use": WORK + "/kit.tres"})
	check(r.room_style.kit.file == WORK + "/kit.tres" and r.room_style.kit.stone_color == "#6f7276", "use shares a saved kit")
	check(r.room_style.kit.rules == [], "a kit has no rules of its own at first")
	ResourceSaver.save(MDS25DLedgesRule.new(), WORK + "/ledges_rule.tres")
	r = await ok("mds25d_room_kit", {"game": GAME, "rules": [{"rule": "arcade"}, {"rule": "ruins", "enabled": false}, {"rule": WORK + "/ledges_rule.tres", "seed_offset": 3}]})
	var want := [{"rule": "arcade", "enabled": true, "seed_offset": 0}, {"rule": "ruins", "enabled": false, "seed_offset": 0}, {"rule": WORK + "/ledges_rule.tres", "enabled": true, "seed_offset": 3}]
	check(r.room_style.kit.rules == want, "its rules are set: built-in ones and a file (%s)" % [r.room_style.kit.rules])
	check((load(WORK + "/kit.tres") as MDS25DRoomKit).rules.size() == 3, "...in the shared kit")
	check(r.room_style.kit.separate_seeds == false, "the rules share their random picks at first")
	r = await ok("mds25d_room_kit", {"game": GAME, "separate_seeds": true})
	check(r.room_style.kit.separate_seeds == true and (load(WORK + "/kit.tres") as MDS25DRoomKit).separate_seeds, "...or each has its own")
	r = await ok("mds25d_room_kit", {"game": GAME, "rules": []})
	check(r.room_style.kit.rules == [], "[] goes back to the built-in rules")
	r = await ok("mds25d_room_kit", {"game": GAME, "rules": [{"rule": "borders"}, {"rule": "scatter", "surface": "ceiling", "density": 12, "lean": 10, "pieces": [{"prop": "stalagmite", "size": 0.6, "weight": 3}, {"scene": HERO}]}]})
	var strewn := (load(WORK + "/kit.tres") as MDS25DRoomKit).rules[1] as MDS25DScatterRule
	check(strewn and strewn.surface == MDS25DScatterRule.Surface.CEILING and is_equal_approx(strewn.density, 12.0) and strewn.pieces.size() == 2 and strewn.pieces[0].prop == "stalagmite" and strewn.pieces[1].scene.resource_path == HERO, "a scatter rule is set with its pieces")
	var told: Dictionary = r.room_style.kit.rules[1]
	check(told.rule == "scatter" and told.surface == "ceiling" and told.pieces[0].weight == 3.0 and told.pieces[1].scene == HERO, "...and read back (%s)" % told)
	await refused("mds25d_room_kit", {"game": GAME, "rules": [{"rule": "ledges", "density": 3}]}, "bad_arguments")
	await refused("mds25d_room_kit", {"game": GAME, "rules": [{"rule": "scatter", "pieces": [{"prop": "gargoyle"}]}]}, "bad_arguments")
	await ok("mds25d_room_kit", {"game": GAME, "rules": []})
	await refused("mds25d_room_kit", {"game": GAME, "rules": [{"rule": "gargoyles"}]}, "not_found")
	await refused("mds25d_room_kit", {"game": GAME, "rules": [{"rule": WORK + "/kit.tres"}]}, "not_found")
	await refused("mds25d_room_kit", {"game": GAME, "preset": "off", "rules": []}, "bad_arguments")

func _model_tools() -> void:
	var body := WORK + "/g/knight.tscn"
	await ok("mds_scene_create", {"path": body, "class": "CharacterBody2D"})
	var r: Dictionary = await ok("mds25d_model", {"scene": body, "model": HERO, "animations": {"Attack": "Slash", "run": "Idle"}, "height": 96, "depth": -0.5,
		"attachments": [{"shape": "sword", "point": "hand_r", "states": ["Attack"], "offset": [0, 0.1, 0]}, {"scene": HERO, "point": "Spine", "scale": 0.3}]})
	check(r.added == true and r.model == HERO and r.animations.get("Attack") == "Slash", "a 3D model is put on a body (%s)" % r)
	check(r.check.ok == true and r.check.states.get("attack") == "Slash", "...checked, with the animation each state plays (%s)" % r.check.states)
	check(str(r.check.warnings).contains("no bone Spine"), "...and told an attachment's bone isn't there")
	check(r.model_animations == ["Idle", "Slash"], "...listing the model's own animations to map (%s)" % [r.get("model_animations")])
	check(r.has("states") and r.has("fight_moves"), "...and the body's states and fight moves to map them to")
	r = await ok("mds25d_model", {"scene": body, "animation_fps": 12, "animation_speed": 1.5, "loop_moves": false})
	check(int(r.animation_fps) == 12 and is_equal_approx(float(r.animation_speed), 1.5) and r.loop_moves == false, "frames a second, speed and looping are set (%s)" % r)
	var saved := (load_fresh(body) as PackedScene).instantiate()
	var sm := saved.get_node_or_null("Model3D") as MDS25DModel
	check(sm and sm.animation_fps == 12 and is_equal_approx(sm.animation_speed, 1.5) and not sm.loop_moves and sm.animations.get("Attack") == "Slash", "...in the scene file, the map kept")
	saved.free()
	await refused("mds25d_model", {"scene": body, "animation_fps": 90}, "bad_arguments")
	r = await ok("mds25d_model", {"scene": body, "animation_fps_by_state": {"Run": 12, "Idle": 0}})
	check(r.animation_fps_by_state.size() == 1 and int(r.animation_fps_by_state.get("Run", 0)) == 12, "a state's own frames a second are set, 0 left out (%s)" % [r.get("animation_fps_by_state")])
	await refused("mds25d_model", {"scene": body, "animation_fps_by_state": {"Run": 75}}, "bad_arguments")
	var root := (load_fresh(body) as PackedScene).instantiate()
	var m := root.get_node_or_null("Model3D") as MDS25DModel
	check(m and m.model.resource_path == HERO and is_equal_approx(m.height, 96.0) and m.attachments.size() == 2 and m.attachments[0].states == PackedStringArray(["Attack"]) and m.attachments[0].offset == Vector3(0, 0.1, 0), "...in the scene file")
	root.free()
	r = await ok("mds25d_model", {"scene": body, "model": "", "color": "#40a0ff", "attachments": [{"shape": "lantern", "point": "hips", "glow": true}]})
	check(r.added == false and r.model == "" and r.figure.color == "#40a0ff" and r.attachments[0].shape == "lantern" and not r.has("warnings"), "the same model goes back to the built-in figure (%s)" % r)
	r = await ok("mds25d_model", {"scene": body, "attachments": [{"shape": "orb", "point": "tail"}]})
	check(str(r.get("warnings")).contains("tail"), "the figure has no point tail: a warning")
	await refused("mds25d_model", {"scene": body, "attachments": [{"shape": "axe"}]}, "bad_arguments")
	await refused("mds25d_model", {"scene": body, "attachments": [{"offset": [1, 2]}]}, "bad_arguments")
	await refused("mds25d_model", {"scene": body, "node": "Nope"}, "node_not_found")
	await refused("mds25d_model", {"scene": body, "model": body}, "not_3d")
	# An enemy in a room.
	await ok("mds_room_scene_create", {"world": WORLD, "room": "R1"})
	var e: Dictionary = await ok("mds_node_add", {"world": WORLD, "room": "R1", "class": "MDSEnemy", "name": "Brute", "pos": {"x": 400, "y": 500}})
	r = await ok("mds25d_model", {"world": WORLD, "room": "R1", "node": str(e.node), "model": HERO})
	check(r.body == str(e.node) and r.check.ok, "an enemy in a room gets a model (%s)" % r)

func _object_and_room_tools() -> void:
	var b: Dictionary = await ok("mds_node_add", {"world": WORLD, "room": "R1", "class": "MDSBench", "name": "Bench", "pos": {"x": 200, "y": 500}})
	var r: Dictionary = await ok("mds25d_object", {"world": WORLD, "room": "R1", "node": str(b.node), "depth": 0.5})
	check(r.added == true and r.shows == "bench" and is_equal_approx(float(r.depth), 0.5), "a bench gets its own 3D look (%s)" % r)
	r = await ok("mds25d_object", {"world": WORLD, "room": "R1", "node": str(b.node), "scene_3d": HERO})
	check(r.added == false and r.shows == HERO, "...then a 3D scene of its own (%s)" % r)
	var plain: Dictionary = await ok("mds_node_add", {"world": WORLD, "room": "R1", "class": "Node2D", "name": "Statue", "pos": {"x": 600, "y": 500}})
	await refused("mds25d_object", {"world": WORLD, "room": "R1", "node": str(plain.node)}, "unknown_object")
	r = await ok("mds25d_object", {"world": WORLD, "room": "R1", "node": str(plain.node), "kind": "tablet"})
	check(r.shows == "tablet", "any node can take a built-in look by kind")
	r = await ok("mds25d_room_scene", {"world": WORLD, "room": "R2", "scene_3d": HERO})
	check(r.scene_3d == HERO and str(MDSWorld.load_world(WORLD).get_room_value("R2", MDS25DView.ROOM_SCENE_KEY, "")) == HERO, "a room is given its own 3D scene")
	await refused("mds25d_room_scene", {"world": WORLD, "room": "R9", "scene_3d": HERO}, "room_not_found")
	await ok("mds25d_room_scene", {"world": WORLD, "room": "R1", "scene_3d": HERO})
	var mc: Dictionary = await ok("mds25d_room_collision", {"world": WORLD, "room": "R1"})
	check(mc.made == true and int(mc.solids) >= 1 and mc.source == "meshes", "collision is made from the room's 3D scene (%s)" % mc)
	var rs := (load_fresh(str(mc.scene)) as PackedScene).instantiate()
	check(MDS25DMeshCollision.body_of(rs) != null, "...saved in the room's scene as one body")
	rs.free()
	mc = await ok("mds25d_room_collision", {"world": WORLD, "room": "R1", "depth": 15.0})
	check(mc.made == false and str(mc.get("warnings", [])).contains("crosses the play plane"), "nothing at that depth: nothing made, and told why")
	rs = (load_fresh(str(mc.scene)) as PackedScene).instantiate()
	check(MDS25DMeshCollision.body_of(rs) == null, "...and the body made before is gone")
	rs.free()
	await ok("mds25d_room_scene", {"world": WORLD, "room": "R1", "scene_3d": ""})
	await refused("mds25d_room_scene", {"world": WORLD, "room": "R2", "scene_3d": WORK + "/g/knight.tscn"}, "not_3d")
	await ok("mds25d_add_prop", {"world": WORLD, "room": "R1", "pos": {"x": 900, "y": 500}, "kind": "rock"})
	var g: Dictionary = await ok("mds25d_get", {"world": WORLD, "game": GAME, "room": "R1"})
	check(g.settings.on == true and g.view.light.lights_3d == false, "reading gives the settings and the view (%s)" % [g.keys()])
	check(g.room.models.size() == 1 and g.room.objects.size() == 2 and g.room.props.size() == 1 and g.room.scene_3d == "", "...and what is 3D in the room (%s)" % g.room)
	g = await ok("mds25d_get", {"world": WORLD, "room": "R2"})
	check(g.room.scene_3d == HERO, "...with the room's own 3D scene")
	r = await ok("mds25d_room_scene", {"world": WORLD, "room": "R2", "scene_3d": ""})
	check(r.built_from_collision == true, "\"\" builds the room from its collision again")
	await refused("mds25d_room_collision", {"world": WORLD, "room": "R2"}, "no_scene_3d")

func _area_tools() -> void:
	var r: Dictionary = await ok("mds25d_area", {"world": WORLD, "area": "A", "ring": true, "look": {"sun_color": "#ffcc88", "sun_energy": 2.0},
		"backdrop": {"scene": HERO, "at": [0, 0], "depth": -3.0}})
	check(is_equal_approx(float(r.ring.width), 2304.0) and absf(float(r.ring.radius) - 2304.0 / 64.0 / TAU) < 0.01, "an area is closed into a ring, and the answer says how far its middle is (%s)" % r.ring)
	check(r.look.sun_energy == 2.0 and r.backdrop.scene == HERO, "...with its light and what stands behind it")
	var w := MDSWorld.load_world(WORLD)
	check(w.get_area_ring("A") == Vector2(0, 2304) and w.get_areas()["A"].has(MDS25DView.LOOK_KEY), "...in the world file")
	r = await ok("mds25d_area", {"world": WORLD, "room": "R1", "look": {"fog": "#102030"}})
	check(r.look.fog == "#102030", "a room has a light of its own")
	await refused("mds25d_area", {"world": WORLD, "area": "A", "look": {"moon": 1}}, "bad_arguments")
	await refused("mds25d_area", {"world": WORLD, "area": "A", "ring": {"x": 0}}, "bad_arguments")
	await refused("mds25d_area", {"world": WORLD, "room": "R1", "ring": true}, "bad_arguments")
	await refused("mds25d_area", {"world": WORLD, "area": "Nowhere"}, "area_not_found")
	await ok("mds25d_area", {"world": WORLD, "room": "R1", "look": null})
	r = await ok("mds25d_area", {"world": WORLD, "area": "A", "ring": false, "look": null, "backdrop": null})
	check(r.ring.is_empty() and r.look.is_empty() and r.backdrop.is_empty(), "all of it is taken away again (%s)" % r)

func _room_animation_tools() -> void:
	var mill := WORK + "/g/mill_room.tscn"
	preload("res://tests/anim_scene_fixture.gd").save(mill)
	await refused("mds25d_room_animations", {"world": WORLD, "room": "R2"}, "no_scene_3d")
	await ok("mds25d_room_scene", {"world": WORLD, "room": "R2", "scene_3d": mill})
	var r: Dictionary = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2"})
	check(r.clips.size() == 3 and r.clips.all(func(c: Dictionary) -> bool: return c.play and c.loop) and r.settings.is_empty(), "reading lists the room's clips, all playing and looping by default (%s)" % [r.clips])
	r = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "speed": 0.5, "clips": {"GateOpen": {"flag": "lever"}, "WheelSpin": {"speed": 2, "loop": false}, "Nope": {"play": false}}})
	var gate: Dictionary = r.clips.filter(func(c: Dictionary) -> bool: return c.name == "GateOpen")[0]
	check(gate.flag == "lever" and not gate.play and not gate.loop, "a clip is set to follow a story flag (%s)" % gate)
	check(str(r.get("warnings", [])).contains("Nope"), "a clip the scene doesn't have is warned about")
	var saved: Dictionary = MDSWorld.load_world(WORLD).get_room_value("R2", MDS25DView.ROOM_ANIM_KEY, {})
	check(is_equal_approx(float(saved.get("speed", 0.0)), 0.5) and saved.clips.WheelSpin.speed == 2.0 and saved.clips.WheelSpin.loop == false, "...saved in the world (%s)" % saved)
	r = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "play": false, "clips": {"WheelSpin": null}})
	check(r.settings.get("play") == false and not r.settings.clips.has("WheelSpin"), "play: false, and null puts a clip back as it was (%s)" % r.settings)
	var g: Dictionary = await ok("mds25d_get", {"world": WORLD, "room": "R2"})
	check(g.room.get("animations", []).size() == 3, "mds25d_get reads the room's animations")
	r = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "reset": true})
	check(r.settings.is_empty() and MDSWorld.load_world(WORLD).get_room_value("R2", MDS25DView.ROOM_ANIM_KEY, null) == null, "reset clears them")
	await refused("mds25d_room_animations", {"world": WORLD, "room": "R2", "clips": {"GateOpen": 3}}, "bad_arguments")
	r = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "clips": {"WheelSpin": {"sound": "saw", "hit_sound": "crusher", "hit_times": [0.5, 1.5], "sound_range": 18, "sound_follows_speed": false}}})
	var wheel: Dictionary = r.clips.filter(func(c: Dictionary) -> bool: return c.name == "WheelSpin")[0]
	saved = MDSWorld.load_world(WORLD).get_room_value("R2", MDS25DView.ROOM_ANIM_KEY, {})
	check(wheel.get("sound") == "saw" and wheel.get("hit_sound") == "crusher" and saved.clips.WheelSpin.hit_times == [0.5, 1.5] and is_equal_approx(float(saved.clips.WheelSpin.sound_range), 18.0) and saved.clips.WheelSpin.sound_follows_speed == false, "a clip gets a sound and a hit sound at times, saved in the world (%s)" % saved)
	await refused("mds25d_room_animations", {"world": WORLD, "room": "R2", "clips": {"WheelSpin": {"sound": "res://nope.ogg"}}}, "bad_arguments")
	r = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "clips": {"WheelSpin": {"sound": "", "hit_sound": "", "hit_times": [], "sound_range": 30, "sound_follows_speed": true}}})
	saved = MDSWorld.load_world(WORLD).get_room_value("R2", MDS25DView.ROOM_ANIM_KEY, {})
	check(not saved.get("clips", {}).get("WheelSpin", {}).has("sound") and not saved.get("clips", {}).get("WheelSpin", {}).has("hit_times"), "\"\" and [] clear them (%s)" % saved)
	r = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "clips": {"GateOpen": {"reverse": true, "offset": 0.25}}, "parts": {"Wheel": {"speed": 0.5, "reverse": true}, "Ghost": {"speed": 2}}})
	saved = MDSWorld.load_world(WORLD).get_room_value("R2", MDS25DView.ROOM_ANIM_KEY, {})
	var wheel_part: Array = r.clips.filter(func(c: Dictionary) -> bool: return c.get("part_of", "") == "WheelSpin")
	check(saved.parts.Wheel.reverse == true and is_equal_approx(float(saved.parts.Wheel.speed), 0.5) and saved.clips.GateOpen.reverse == true and is_equal_approx(float(saved.clips.GateOpen.offset), 0.25), "parts gives one moving object its own settings, and clips take reverse and offset (%s)" % saved)
	check(wheel_part.size() == 1 and wheel_part[0].name == "Wheel" and wheel_part[0].get("reverse", false), "...read back as a clip of its own (%s)" % [r.clips])
	check(str(r.get("warnings", [])).contains("Ghost"), "an object the scene doesn't move is warned about")
	var reading: Dictionary = await ok("mds25d_room_animations", {"world": WORLD, "room": "R2"})
	check(reading.clips.any(func(c: Dictionary) -> bool: return c.has("parts")), "reading lists what each clip moves (%s)" % [reading.clips])
	await ok("mds25d_room_animations", {"world": WORLD, "room": "R2", "reset": true})
	var v: Dictionary = await ok("mds25d_view", {"game": GAME, "room_animations": false, "animation_speed": 0.75})
	check(v.room_animations == false and is_equal_approx(float(v.animation_speed), 0.75), "the view's room animations and their speed are set (%s)" % v)
	await ok("mds25d_view", {"game": GAME, "room_animations": true, "animation_speed": 1.0})
	await ok("mds25d_room_scene", {"world": WORLD, "room": "R2", "scene_3d": ""})

func _hazard_and_background_tools() -> void:
	var scene := WORK + "/g/hazards.tscn"
	await ok("mds_scene_create", {"path": scene, "class": "Node2D"})
	var r: Dictionary = await ok("mds25d_add_hazard", {"scene": scene, "pos": {"x": 400, "y": 560}, "look": "flame", "size": {"x": 40, "y": 160},
		"control": "timed", "on_time": 1.5, "off_time": 2.0, "warn_time": 0.5, "time_offset": 0.75, "mode": "damage", "damage": 2, "sound_volume_db": -8})
	check(r.look == "flame" and r.control == "timed", "a fire jet is added, timed (%s)" % r)
	var root := (load_fresh(scene) as PackedScene).instantiate()
	var jet := root.get_node_or_null(NodePath(str(r.node))) as MDSHazard
	check(jet and jet.look == MDSHazard.Look.FLAME and jet.control == MDSHazard.Switching.TIMED and is_equal_approx(jet.off_time, 2.0)
		and is_equal_approx(jet.time_offset, 0.75) and jet.mode == MDSHazard.Mode.DAMAGE and jet.damage == 2 and jet.size == Vector2(40, 160), "...as asked, in the scene")
	root.free()
	r = await ok("mds25d_add_hazard", {"scene": scene, "pos": {"x": 700, "y": 300}, "look": "crusher", "travel": {"x": 0, "y": 200}, "travel_style": "crush", "control": "flag", "flag": "press_on", "name": "Press"})
	root = (load_fresh(scene) as PackedScene).instantiate()
	var press := root.get_node_or_null(^"Press") as MDSHazard
	check(press and press.travel == Vector2(0, 200) and press.travel_style == MDSHazard.Travel.CRUSH and press.flag == "press_on", "a crusher on a flag, slamming down 200 px")
	root.free()
	var g: Dictionary = await ok("mds25d_get", {"scene": scene})
	check(g.room.get("hazards", []).size() == 2, "mds25d_get lists a room's hazards (%s)" % [g.room.get("hazards")])
	var b: Dictionary = await ok("mds25d_background", {"world": WORLD, "room": "R1", "preset": "storm"})
	check(b.room_preset == "storm" and b.shown == "storm", "a room's 3D background preset is set (%s)" % b)
	check(str(MDSWorld.load_world(WORLD).get_room_value("R1", MDS25DView.ROOM_BACKGROUND_KEY, "")) == "storm", "...in the world file")
	b = await ok("mds25d_background", {"world": WORLD, "area": "A", "preset": "forest"})
	check(b.area_preset == "forest", "an area's, for all its rooms")
	b = await ok("mds25d_background", {"world": WORLD, "room": "R2"})
	check(b.shown == "forest", "a room with none of its own shows its area's (%s)" % b)
	b = await ok("mds25d_background", {"world": WORLD, "preset": "none"})
	check(b.world_preset == "none", "and the world's")
	await refused("mds25d_background", {"world": WORLD, "area": "Nope", "preset": "forest"}, "area_not_found")
	var v: Dictionary = await ok("mds25d_view", {"game": GAME, "background_3d": true, "background_preset": "embers", "background_depth": 60, "transition_time": 0.15, "preload_rooms": false})
	check(v.background_preset == "embers" and is_equal_approx(float(v.background_depth), 60.0) and is_equal_approx(float(v.transition_time), 0.15) and v.preload_rooms == false, "the view's background and room change settings are set (%s)" % v)
	await ok("mds25d_view", {"game": GAME, "background_preset": "auto", "background_depth": 40, "transition_time": 0.2, "preload_rooms": true})

## The view in the game scene file (its scene root is freed by [method _free_owner]).
func _game_view() -> MDS25DView:
	var root := (load_fresh(GAME) as PackedScene).instantiate()
	var views := root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is MDS25DView)
	if views.is_empty():
		root.free()
		return null
	return views[0]

func _free_owner(n: Node) -> void:
	if n:
		(n.owner if n.owner else n).free()

func _game_view_then(test: Callable) -> bool:
	var v := _game_view()
	var r: bool = v != null and test.call(v)
	_free_owner(v)
	return r

func _place_style_tool() -> void:
	var path := WORK + "/fen_style.tres"
	var r: Dictionary = await ok("mds25d_place_style", {"world": WORLD, "path": path, "set": {"depth_back": 5}, "kit": "temple", "area": "A", "use": path})
	var style := load_fresh(path) as MDS25DRoomStyle
	check(style and is_equal_approx(style.depth_back, 5.0) and style.kit and style.kit.stone_color == MDS25DRoomKit.preset("temple").stone_color, "a room style with a kit is made (%s)" % r)
	check(r.value == path and MDSWorld.load_world(WORLD).get_areas().A.get(MDS25DView.ROOM_STYLE_KEY) == path, "...and given to an area, in the world file")
	r = await ok("mds25d_place_style", {"path": path, "set": {"depth_front": 1}, "kit": WORK + "/kit.tres"})
	style = load_fresh(path) as MDS25DRoomStyle
	check(is_equal_approx(style.depth_back, 5.0) and is_equal_approx(style.depth_front, 1.0) and r.style.kit.file == WORK + "/kit.tres", "changing one keeps the rest, and shares a saved kit (%s)" % r.style.kit.file)
	r = await ok("mds25d_place_style", {"world": WORLD, "room": "R1"})
	check(r.value == null and r.shown == path, "a room with none shows its area's (%s)" % r)
	await refused("mds25d_place_style", {"world": WORLD, "area": "A", "use": WORK + "/kit.tres"}, "not_found")
	await refused("mds25d_place_style", {"world": WORLD, "area": "Nope", "use": path}, "area_not_found")
	await refused("mds25d_place_style", {"path": path, "kit": "marzipan"}, "not_found")
	await refused("mds25d_place_style", {"kit": "temple"}, "bad_arguments")
	r = await ok("mds25d_place_style", {"world": WORLD, "area": "A", "use": ""})
	check(r.value == null, "\"\" takes it away")

func _biome_tool() -> void:
	var r: Dictionary = await ok("mds25d_biome", {"world": WORLD, "area": "A", "biome": "forest", "density": 2, "play_3d": true})
	check(r.biome == "forest" and r.own and is_equal_approx(r.density, 2.0) and r.play_3d == true and FileAccess.file_exists(r.file), "an area gets a biome in a file of its own (%s)" % r)
	var file: String = r.file
	r = await ok("mds25d_biome", {"world": WORLD, "room": "R1"})
	check(r.biome == "forest" and not r.own and r.checks is Array, "its room shows it, with checks (%s)" % r)
	r = await ok("mds25d_biome", {"world": WORLD, "area": "A", "haze": 0.1, "main_color": "#ff8800", "seed": 7})
	check(r.file == file and is_equal_approx(r.haze, 0.1) and r.main_color == "#ff8800" and r.seed == 7 and is_equal_approx(r.density, 2.0), "the controls change that file and keep the rest (%s)" % r)
	r = await ok("mds25d_biome", {"world": WORLD, "area": "A", "biome": "", "play_3d": false})
	check(not r.own and r.biome == "" and r.play_3d == false, "\"\" takes it away")
	await refused("mds25d_biome", {"world": WORLD, "area": "A", "haze": 0.5}, "bad_arguments")
	await refused("mds25d_biome", {"world": WORLD, "area": "Nope", "biome": "cave"}, "area_not_found")
	await refused("mds25d_biome", {"world": WORLD, "biome": "", "haze": 0.5}, "bad_arguments")

func _pieces_and_bake_tools() -> void:
	var scene := MDSWorld.load_world(WORLD).get_scene_path("R1")
	var before := load_fresh(scene) as PackedScene
	await refused("mds25d_room_pieces", {"world": WORLD, "room": "R1"}, "no_biome")
	await refused("mds25d_room_bake", {"world": WORLD, "room": "R1", "bake": true}, "cant_bake")
	var root := before.instantiate()
	var body := StaticBody2D.new()
	body.name = "Slab"
	body.position = Vector2(400, 500)
	var cs := CollisionShape2D.new()
	cs.shape = RectangleShape2D.new()
	(cs.shape as RectangleShape2D).size = Vector2(600, 80)
	body.add_child(cs)
	root.add_child(body)
	body.owner = root
	cs.owner = root
	var with_ground := PackedScene.new()
	with_ground.pack(root)
	root.free()
	ResourceSaver.save(with_ground, scene)
	with_ground.take_over_path(scene)
	await ok("mds25d_biome", {"world": WORLD, "room": "R1", "biome": "forest"})
	var r: Dictionary = await ok("mds25d_room_pieces", {"world": WORLD, "room": "R1", "of": "Slab", "near": {"x": 400, "y": 460}, "limit": 3})
	check(r.pieces.size() == 3 and r.count > 3 and r.lost.is_empty(), "a room's pieces, the nearest first (%s)" % [r.pieces])
	var id := str(r.pieces[0].id)
	r = await ok("mds25d_room_pieces", {"world": WORLD, "room": "R1", "id": id, "move": {"x": 30, "y": 0}, "turn": 45, "locked": true})
	check(r.pieces.size() == 1 and r.pieces[0].change.move.x == 30.0 and r.pieces[0].change.locked == true, "one is moved and locked (%s)" % [r.pieces])
	r = await ok("mds25d_room_pieces", {"world": WORLD, "room": "R1", "id": id, "scale": 2})
	check(r.pieces[0].change.turn == 45.0 and r.pieces[0].change.scale == 2.0, "changing one value keeps the others")
	await refused("mds25d_room_pieces", {"world": WORLD, "room": "R1", "id": "supports/pillar:Nope@0,0", "scale": 2}, "piece_not_found")
	await refused("mds25d_room_pieces", {"world": WORLD, "room": "R1", "scale": 2}, "bad_arguments")
	await refused("mds25d_room_pieces", {"world": WORLD, "room": "R1", "id": id, "swap": "prop:frog"}, "bad_arguments")
	r = await ok("mds25d_room_bake", {"world": WORLD, "room": "R1", "bake": true})
	var file := str(r.path)
	check(r.baked == true and r.old == false and FileAccess.file_exists(file), "the room is baked (%s)" % r)
	await ok("mds25d_room_pieces", {"world": WORLD, "room": "R1", "id": id, "reset": true})
	r = await ok("mds25d_room_bake", {"world": WORLD, "room": "R1"})
	check(r.baked == true and r.old == true, "a piece reset: the bake is out of date")
	r = await ok("mds25d_room_bake", {"world": WORLD, "room": "R1", "bake": false})
	check(r.baked == false and FileAccess.file_exists(file), "unbaked, its file kept")
	r = await ok("mds25d_room_pieces", {"world": WORLD, "room": "R1", "id": id})
	check(r.pieces.size() == 1 and not r.pieces[0].has("change"), "the piece is as it was made")
	await ok("mds25d_biome", {"world": WORLD, "room": "R1", "biome": ""})
	ResourceSaver.save(before, scene)

func _open_air_tools() -> void:
	var path := WORK + "/dusk.tres"
	var r: Dictionary = await ok("mds25d_atmosphere", {"world": WORLD, "path": path, "set": {"sky_high": "#203050", "sun_angles": [12, 140], "drift": "embers"}, "area": "A", "use": path})
	var a := load_fresh(path) as MDS25DAtmosphere
	check(a and a.drift == "embers" and a.sun_angles == Vector2(12, 140) and r.value == path, "an atmosphere is made and given to an area (%s)" % r)
	await ok("mds25d_atmosphere", {"path": path, "set": {"haze": 0.3}})
	a = load_fresh(path) as MDS25DAtmosphere
	check(a and is_equal_approx(a.haze, 0.3) and a.drift == "embers", "changing one keeps the rest")
	r = await ok("mds25d_atmosphere", {"world": WORLD, "room": "R1", "use": [{"when": "bell", "use": path}, {"use": path}]})
	check(r.value is Array and r.value.size() == 2, "a room can have one for each time of its story")
	await refused("mds25d_atmosphere", {"path": path, "set": {"drift": "frogs"}}, "bad_value")
	await refused("mds25d_atmosphere", {"world": WORLD, "area": "A", "use": "res://nope.tres"}, "not_found")
	await _place_style_tool()
	await _biome_tool()
	await _pieces_and_bake_tools()
	r = await ok("mds25d_wind", {"world": WORLD, "area": "A", "flag": "bell", "rise_time": 3})
	check(r.value.flag == "bell" and r.value.rise_time == 3.0, "an area's wind waits for its flag (%s)" % r)
	r = await ok("mds25d_wind", {"world": WORLD, "area": "A", "clear": true})
	check(r.value == null, "...and is cleared")
	var scene := WORK + "/g/held.tscn"
	await ok("mds_scene_create", {"path": scene, "class": "Node2D"})
	await ok("mds_node_add", {"scene": scene, "class": "MDSWalker", "name": "Hare", "pos": {"x": 200, "y": 300}})
	r = await ok("mds25d_hushed", {"scene": scene, "node": "Hare", "set": {"after": "FLY_OFF", "flag": "freed_hare"}})
	check(r.added == true and r.has("warnings"), "an enemy is held in glass; one with no model of its own is noted")
	r = await ok("mds25d_wind_run", {"scene": scene, "name": "Gale", "pos": {"x": 0, "y": 400}, "points": [{"x": 0, "y": 0}, {"x": 900, "y": 0}], "starts_when": ["boss:Old Pike"], "flag": "gale_done", "set": {"speed": 300}})
	check(is_equal_approx(r.length, 900.0) and is_equal_approx(r.seconds, 3.0), "a wind run is added (%s)" % r)
	var root := (load_fresh(scene) as PackedScene).instantiate()
	var h := root.get_node_or_null(^"Hushed_Hare") as MDS25DHushed
	check(h and h.position == Vector2(200, 300) and h.after == MDS25DHushed.After.FLY_OFF and h.get_child(0) is MDSWalker and (h.get_child(0) as MDSWalker).respawn == MDSEnemy.Respawn.NEVER, "...as asked, and freed for good")
	var g := root.get_node_or_null(^"Gale") as MDS25DWindRun
	check(g and g.flag == "gale_done" and g.starts_when == PackedStringArray(["boss:Old Pike"]), "the run keeps its conditions")
	root.free()
	await refused("mds25d_hushed", {"scene": scene, "node": "Gale"}, "node_not_found")
	await refused("mds25d_wind_run", {"scene": scene, "name": "Short", "points": [{"x": 0, "y": 0}]}, "bad_arguments")
