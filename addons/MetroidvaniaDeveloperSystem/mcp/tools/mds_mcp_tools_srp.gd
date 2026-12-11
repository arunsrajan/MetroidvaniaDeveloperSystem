@tool
class_name MDSMcpToolsSrp
extends MDSMcpToolsObjects
## MDS-SRP: a Look's settings, lights, Look volumes, depth bands, and the running game's
## pipeline (debug views, pass timings). Scenes are opened, changed and saved as the generic node
## tools do.

const BANDS := ["far", "near", "world", "actor"]
const READY_MADE_DIR := "res://addons/MetroidvaniaDeveloperSystem/rendering/presets/"

func _register() -> void:
	var where := _where_schema()
	_add("mds_srp_set_look_param", "Sets values of a Look file (MDSPipelineAsset): pass look for the Look's own (ambient_level, fog_color, wind_strength), or a pass class (index: which of that class). Ready-made Looks are read-only: mds_resource_copy one first.", AUTHOR,
		{"path": S.text("res://....tres"), "pass": S.text("look, or a pass class"), "index": S.integer("", 0), "set": S.any_object("{property: value}; colors #rrggbb, vectors {x, y}")}, ["path", "pass", "set"], _set_look_param)
	_add("mds_srp_add_volume", "Adds an MDSLookVolume to a scene: blends a Look override in near the camera. override: a ready-made id (mds_catalog render_looks) or an MDSLookOverride .tres. Lights: mds_node_add class MDSLight.", AUTHOR,
		where.merged({"pos": S.point(), "size": S.point(), "override": S.text(), "blend_distance": S.number("", 0.0), "weight": S.number("", 0.0, 1.0), "priority": S.integer(), "global": S.boolean(), "on_unsaved": _unsaved_schema()}), ["override"], _add_volume)
	_add("mds_srp_assign_bands", "Puts a scene's node and all under it in a band: far (blurred distance), near (dark foreground), world, or actor (rim light).", AUTHOR,
		where.merged({"node": S.text("From the scene's root"), "band": S.choice(BANDS), "on_unsaved": _unsaved_schema()}), ["node", "band"], _assign_bands)
	_add("mds_srp_debug_view", "Shows a debug view in the game run from the editor: \"\", luminance, layer:<name>, shared:<name>, pass:<n>. mds_srp_stats lists them.", AUTHOR,
		{"view": S.text()}, ["view"], _debug_view, {"editor_only": true, "writes": false})
	_add("mds_srp_stats", "The pipeline of the game run from the editor: its Look, GPU ms per pass, debug views. profiling: true turns timings on (ask again a second later).", READ,
		{"profiling": S.boolean()}, [], _stats, {"editor_only": true})

func _set_look_param(args: Dictionary, _report: Callable) -> Dictionary:
	var path := MDSMcpGuard.normalize(str(args.path))
	if path.begins_with(READY_MADE_DIR):
		return ctx.fail("read_only", "%s is a ready-made Look of the plugin." % path, "Copy it with mds_resource_copy and change the copy.")
	var res := _open_resource(args.path)
	if res == null:
		return ctx.error
	var look := res as MDSPipelineAsset
	if look == null:
		return ctx.fail("bad_arguments", "%s isn't a Look (MDSPipelineAsset)." % args.path)
	var target: Object = look
	var which := str(args["pass"])
	if which != "look":
		var n := int(args.get("index", 0))
		target = null
		for p in look.passes:
			if p and MDSMcpValues.class_of(p) == which:
				if n == 0:
					target = p
					break
				n -= 1
		if target == null:
			return ctx.fail("not_found", "The Look has no %s (index %d)." % [which, int(args.get("index", 0))], "mds_resource_get lists its passes.")
	if not ctx.touch(look.resource_path):
		return ctx.error
	var values := MDSMcpValues.new()
	if not values.set_all(target, args.set):
		ResourceLoader.load(look.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		return ctx.fail("bad_value", values.error, "mds_class_info lists its properties.")
	var err := ResourceSaver.save(look, look.resource_path)
	if err != OK:
		return ctx.fail("save_failed", "Could not save %s: %s." % [look.resource_path, error_string(err)])
	ctx.host.resource_written(look.resource_path)
	return {"path": look.resource_path, "pass": which, "set": args.set.keys()}

func _add_volume(args: Dictionary, report: Callable) -> Dictionary:
	var ov := str(args.override)
	if not MDSLooks.OVERRIDES.has(ov) and not (ov.ends_with(".tres") and ResourceLoader.exists(ov)):
		return ctx.fail("not_found", "%s is neither a ready-made override nor an override file." % ov, "mds_catalog with kind render_looks lists the overrides.")
	var given := {"override": MDSLooks.override_path_of(ov) if MDSLooks.OVERRIDES.has(ov) else ov}
	for k in ["size", "blend_distance", "weight", "priority"]:
		if args.has(k):
			given[k] = args[k]
	if args.has("global"):
		given["global_volume"] = args.global
	var a := {"world": args.get("world"), "room": args.get("room"), "scene": args.get("scene"), "class": "MDSLookVolume",
		"name": "LookVolume", "set": given, "on_unsaved": args.get("on_unsaved", "refuse")}
	if args.has("pos"):
		a["pos"] = args.pos
	return await _node_add(_given(a), report)

## [param d] without its null values (arguments not given).
static func _given(d: Dictionary) -> Dictionary:
	var out := {}
	for k: String in d:
		if d[k] != null:
			out[k] = d[k]
	return out

func _assign_bands(args: Dictionary, _report: Callable) -> Dictionary:
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var node := root.get_node_or_null(NodePath(str(args.node))) as CanvasItem
	if node == null:
		return _drop_scene(opened, ctx.fail("node_not_found", "The scene has no CanvasItem %s." % args.node, "mds_scene_tree lists them."))
	var changed := 0
	match str(args.band):
		"far":
			changed = MDSRenderLayers.set_band(node, MDSRenderLayers.FAR)
		"near":
			changed = MDSRenderLayers.set_band(node, MDSRenderLayers.NEAR)
		"world":
			changed = MDSRenderLayers.set_band(node, MDSRenderLayers.WORLD)
		"actor":
			changed = MDSRenderLayers.mark_actor(node)
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else {"scene": opened.path, "node": args.node, "band": args.band, "changed": changed}

func _debug_view(args: Dictionary, _report: Callable) -> Dictionary:
	var view := str(args.view)
	if not ctx.host.send_srp(MDSSrpDebugger.DEBUG_VIEW, [view]):
		return ctx.fail("not_running", "No game is running from the editor.", "Start one with mds_play.")
	return {"view": view}

func _stats(args: Dictionary, _report: Callable) -> Dictionary:
	if args.has("profiling") and not ctx.host.send_srp(MDSSrpDebugger.PROFILING, [bool(args.profiling)]):
		return ctx.fail("not_running", "No game is running from the editor.", "Start one with mds_play.")
	var live := ctx.host.live_srp()
	if live.is_empty():
		return {"running": false, "hint": "Nothing heard: run the game from the editor and turn profiling on (profiling: true), then ask again."}
	live["running"] = true
	return live
