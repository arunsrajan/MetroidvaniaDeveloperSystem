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
	_add("mds_srp_set_look_param", "Sets a value of a Look file (MDSPipelineAsset .tres): of the Look itself (pass: look; ambient_level, fog_color, wind_strength...) or of one of its passes (pass: MDSBloomPass, MDSAtmospherePass...; index: which one of that class, default the first). Ready-made Looks are read-only: copy one first with mds_resource_copy. mds_class_info lists what each holds.", AUTHOR,
		{"path": S.text("The Look, res://....tres"), "pass": S.text("look, or a pass class"), "index": S.integer("Which pass of that class, from 0", 0), "property": S.text(), "value": {"description": "Colors #rrggbb, vectors {x, y}, numbers, true/false, text"}}, ["path", "pass", "property", "value"], _set_look_param)
	_add("mds_srp_add_light", "Adds an MDSLight to a room's scene (lights the world with a Look that has a light pass): radius px, color, energy, flicker 0-1, pulse 0-1, shadows.", AUTHOR,
		where.merged({"pos": S.point("In the scene"), "radius": S.number("px", 1.0), "color": S.text("#rrggbb"), "energy": S.number("", 0.0), "flicker": S.number("0-1", 0.0, 1.0), "pulse": S.number("0-1", 0.0, 1.0), "shadows": S.boolean(), "name": S.text(), "parent": S.text("Default the root"), "on_unsaved": _unsaved_schema()}), ["pos"], _add_light)
	_add("mds_srp_add_volume", "Adds an MDSLookVolume to a room's scene: blends a Look override in as the camera comes near. override: a ready-made id (mds_catalog render_looks lists them, kind override) or an MDSLookOverride .tres. global: everywhere in the scene.", AUTHOR,
		where.merged({"pos": S.point("Its middle, in the scene"), "size": S.point("px"), "override": S.text(), "blend_distance": S.number("px", 0.0), "weight": S.number("0-1", 0.0, 1.0), "priority": S.integer(), "global": S.boolean(), "name": S.text(), "on_unsaved": _unsaved_schema()}), ["override"], _add_volume)
	_add("mds_srp_assign_bands", "Puts a node of a scene and everything under it in a depth band: far (blurred, fogged distance), near (dark foreground), world (back to normal), or actor (rim light).", AUTHOR,
		where.merged({"node": S.text("Path from the scene's root"), "band": S.choice(BANDS), "on_unsaved": _unsaved_schema()}), ["node", "band"], _assign_bands)
	_add("mds_srp_debug_view", "Shows a debug view in the running game: \"\" the picture, luminance, layer:<name>, shared:<name> (bloom, light_buffer, shafts...), pass:<n> (the picture after pass n). mds_srp_stats lists the views. Needs a game run from the editor.", AUTHOR,
		{"view": S.text()}, ["view"], _debug_view, {"editor_only": true, "writes": false})
	_add("mds_srp_stats", "The running game's MDS-SRP pipeline: its Look, GPU time per pass (ms) and the debug views it offers. profiling: true turns the timings on first (wait a second and ask again). Needs a game run from the editor.", READ,
		{"profiling": S.boolean("Turn profiling on (true) or off")}, [], _stats, {"editor_only": true})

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
	if not values.set_all(target, {str(args.property): args.value}):
		ResourceLoader.load(look.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
		return ctx.fail("bad_value", values.error, "mds_class_info lists its properties.")
	var err := ResourceSaver.save(look, look.resource_path)
	if err != OK:
		return ctx.fail("save_failed", "Could not save %s: %s." % [look.resource_path, error_string(err)])
	ctx.host.resource_written(look.resource_path)
	return {"path": look.resource_path, "pass": which, "property": args.property}

func _add_light(args: Dictionary, report: Callable) -> Dictionary:
	var given := {}
	for k in ["radius", "color", "energy", "flicker", "pulse", "shadows"]:
		if args.has(k):
			given[k] = args[k]
	return await _node_add(_given({"world": args.get("world"), "room": args.get("room"), "scene": args.get("scene"), "class": "MDSLight",
		"name": args.get("name", "Light"), "parent": args.get("parent", "."), "pos": args.pos, "set": given,
		"on_unsaved": args.get("on_unsaved", "refuse")}), report)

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
		"name": args.get("name", "LookVolume"), "set": given, "on_unsaved": args.get("on_unsaved", "refuse")}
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
