@tool
class_name MDS25DMcpTools
extends MDSMcpToolsObjects
## MCP tools of MDS 2.5D, added to MDS's MCP server while the add-on is enabled: the world's 2.5D
## settings, 3D props and depth paths in a room, checking a 3D model, and timing an attack to an
## animation. Scenes are opened, changed and saved as MDS's own node tools do.

const PROP_KINDS := ["tree", "pine", "bush", "rock", "pillar", "crystal", "mushroom", "crate", "grass", "lantern", "stalagmite", "arch"]

func _register() -> void:
	var where := _where_schema()
	_add("mds25d_settings", "Reads or sets the world's 2.5D view: on, projection (perspective or orthographic), tilt (degrees, orthographic only: shows the tops of things), angle (perspective's field of view), ppm (pixels in a metre). Leave all out to read them.", AUTHOR,
		{"world": _world_schema(), "on": S.boolean(), "projection": S.choice(["perspective", "orthographic"]), "tilt": S.number("", 0.0, 60.0),
			"angle": S.number("", 5.0, 100.0), "ppm": S.number("", 8.0, 1024.0)}, [], _settings)
	_add("mds25d_add_prop", "Adds a 3D prop (MDS25DProp) to a room: a built-in kind or a 3D scene (scene: res://...glb), standing at pos (its foot), depth m in front (+) or behind (-) the play plane. scatter copies spread over scatter_width px.", AUTHOR,
		where.merged({"pos": S.point(), "kind": S.choice(PROP_KINDS), "scene_3d": S.text("res://... a 3D scene"), "size": S.number("Height, px", 1.0),
			"depth": S.number("", -30.0, 10.0), "color": S.text("#rrggbb"), "scatter": S.integer("", 1, 64), "scatter_width": S.number("", 0.0),
			"glow": S.boolean(), "seed": S.integer(), "parent": S.text(), "name": S.text(), "on_unsaved": _unsaved_schema()}), ["pos"], _add_prop)
	_add("mds25d_add_path", "Adds or replaces a room's depth path (MDS25DPath): its play plane bends in 3D at each bend {x: px from the room's origin, angle: degrees (+ into the screen), radius: px}. bends: [] removes it.", AUTHOR,
		where.merged({"bends": S.array(S.any_object("{x, angle, radius}")), "on_unsaved": _unsaved_schema()}), ["bends"], _add_path)
	_add("mds25d_check_model", "Checks a 3D model for MDS 2.5D: meshes, height, origin at the feet, facing, animations for each state, hit markers on attacks, hand bones for attachments. Says what to fix.", READ,
		{"path": S.text("res://...glb, .gltf or .tscn")}, ["path"], _check_model)
	_add("mds25d_match_attack", "Times an attack (MDSAttackData .tres) to a model's attack animation from its markers (hit, hit_end): the frames it would need. apply: true writes them into the attack.", AUTHOR,
		{"model": S.text("res://...glb"), "animation": S.text("Its name in the model"), "attack": S.text("res://....tres"), "fps": S.number("", 1.0, 240.0), "apply": S.boolean()}, ["model", "animation"], _match_attack)

const SETTINGS := {"on": "view_25d", "projection": "view_25d_projection", "tilt": "view_25d_tilt", "angle": "view_25d_angle", "ppm": "view_25d_ppm"}

func _settings(args: Dictionary, _report: Callable) -> Dictionary:
	var changing := false
	for k in SETTINGS:
		if args.has(k):
			changing = true
	var world := ctx.edit_world(args) if changing else ctx.read_world(args)
	if not world:
		return ctx.error
	if changing:
		for k: String in SETTINGS:
			if args.has(k):
				world.set_setting(SETTINGS[k], args[k])
		var bad := ctx.save_world(world)
		if not bad.is_empty():
			return bad
	var out := {"world": world.path}
	for k: String in SETTINGS:
		out[k] = world.get_setting(SETTINGS[k], null)
	return out

func _add_prop(args: Dictionary, _report: Callable) -> Dictionary:
	var scene3d: PackedScene = null
	if args.has("scene_3d"):
		scene3d = MDSGuardedLoad.scene(str(args.scene_3d))
		if not scene3d:
			return ctx.fail("not_found", "%s isn't a scene in the project." % args.scene_3d)
		var r := MDS25DModelCheck.check_scene(scene3d)
		if r.problems.size() > 0 and str(r.problems[0]).contains("not a 3D node"):
			return ctx.fail("not_3d", "%s isn't a 3D scene." % args.scene_3d)
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var parent := root.get_node_or_null(NodePath(str(args.get("parent", "."))))
	if not parent:
		return _drop_scene(opened, ctx.fail("node_not_found", "The scene has no node %s." % args.get("parent"), "mds_scene_tree lists them."))
	var prop := MDS25DProp.new()
	prop.name = str(args.get("name", "Prop3D"))
	prop.position = _vec2(args.pos)
	if args.has("kind"):
		prop.kind = str(args.kind)
	if scene3d:
		prop.scene = scene3d
	for k in ["size", "depth", "scatter_width"]:
		if args.has(k):
			prop.set(k, float(args[k]))
	for k in ["scatter", "seed"]:
		if args.has(k):
			prop.set(k, int(args[k]))
	if args.has("color"):
		prop.color = S.color(args.color, prop.color)
	if args.has("glow"):
		prop.glow = bool(args.glow)
	parent.add_child(prop, true)
	prop.owner = root
	var at := str(root.get_path_to(prop))
	var copies := prop.placements().size()
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else {"scene": opened.path, "node": at, "copies": copies}

func _add_path(args: Dictionary, _report: Callable) -> Dictionary:
	var bends := PackedVector3Array()
	for b in args.bends:
		if not b is Dictionary or not b.has("x") or not b.has("angle"):
			return ctx.fail("bad_arguments", "Each bend needs x and angle.")
		var angle := float(b.angle)
		if absf(angle) > 180.0:
			return ctx.fail("bad_arguments", "A bend turns 180 degrees at most.")
		bends.append(Vector3(float(b.x), angle, float(b.get("radius", 256.0))))
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var path := MDS25DPath.find_in(root)
	if bends.is_empty():
		if path:
			path.get_parent().remove_child(path)
			path.free()
		var bad0 := _save_scene(opened)
		return bad0 if not bad0.is_empty() else {"scene": opened.path, "removed": true}
	if not path:
		path = MDS25DPath.new()
		path.name = "DepthPath"
		root.add_child(path, true)
		path.owner = root
	path.bends = bends
	var at := str(root.get_path_to(path))
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else {"scene": opened.path, "node": at, "bends": bends.size()}

func _check_model(args: Dictionary, _report: Callable) -> Dictionary:
	var p := MDSMcpGuard.normalize(str(args.path))
	if p.is_empty():
		return ctx.fail("bad_arguments", "%s is not a path inside res://." % args.path)
	var r := MDS25DModelCheck.check(p)
	r.erase("bones")
	return r

func _match_attack(args: Dictionary, _report: Callable) -> Dictionary:
	var scene := MDSGuardedLoad.scene(str(args.model))
	if not scene:
		return ctx.fail("not_found", "%s isn't a scene in the project." % args.model)
	var inst := scene.instantiate()
	var ap := inst.find_children("*", "AnimationPlayer", true, false).pop_front() as AnimationPlayer if inst else null
	var anim := ap.get_animation(str(args.animation)) if ap and ap.has_animation(str(args.animation)) else null
	var names := ap.get_animation_list() if ap else PackedStringArray()
	if inst:
		inst.free()
	if not anim:
		return ctx.fail("not_found", "%s has no animation %s." % [args.model, args.animation], "Its animations: %s" % ", ".join(names))
	var fps := float(args.get("fps", 60.0))
	var frames := MDS25DAttackTiming.frames_from(anim, fps)
	if frames.is_empty():
		return ctx.fail("no_marker", "%s has no hit marker." % args.animation, "Add a marker named hit (and hit_end) in the animation where the blow lands.")
	var out := {"frames": frames, "hit": MDS25DAttackTiming.hit_time(anim), "length": anim.length}
	if args.has("attack"):
		var ap_path := MDSMcpGuard.normalize(str(args.attack))
		var attack := load(ap_path) as MDSAttackData if not ap_path.is_empty() and ResourceLoader.exists(ap_path) else null
		if not attack:
			return ctx.fail("not_found", "%s isn't an MDSAttackData." % args.attack)
		out["speed_now"] = MDS25DAttackTiming.speed_for(anim, attack)
		if args.get("apply", false):
			if not ctx.touch(ap_path):
				return ctx.error
			MDS25DAttackTiming.match_attack(attack, anim)
			var err := ResourceSaver.save(attack, ap_path)
			if err != OK:
				return ctx.fail("save_failed", "Could not save %s: %s." % [ap_path, error_string(err)])
			out["applied"] = true
	return out
