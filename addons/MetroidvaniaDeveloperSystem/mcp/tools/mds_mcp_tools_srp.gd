@tool
class_name MDSMcpToolsSrp
extends MDSMcpToolsObjects
## MDS-SRP: a Look's settings, lights, Look volumes, depth bands, per-object glow and normal maps,
## quality for the graphics card, and the running game's pipeline (debug views, pass timings).
## Scenes are opened, changed and saved as the generic node tools do.

const BANDS := ["far", "near", "world", "actor"]
const READY_MADE_DIR := "res://addons/MetroidvaniaDeveloperSystem/rendering/presets/"
## Quality values for the quality tool: "look" is the Look's own.
const QUALITIES := ["look", "low", "medium", "high", "ultra", "auto"]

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
	_add("mds_srp_stats", "The pipeline of the game run from the editor: its Look, GPU ms per pass, debug views, quality, card. profiling: true turns timings on (ask again a second later).", READ,
		{"profiling": S.boolean()}, [], _stats, {"editor_only": true})
	_add("mds_srp_object", "Adds or changes a sprite's or tile layer's MDSGlow and MDSNormalMap. glow: {profile: player, enemy, boss, pickup, environment or a .tres; tune: {profile values}; mask: texture or \"\"; make_mask: threshold}. normal: {texture or \"\", strength, bevel, detail}.", AUTHOR,
		where.merged({"node": S.text(), "glow": S.any_object(), "normal": S.any_object(), "on_unsaved": _unsaved_schema()}), ["node"], _object)
	_add("mds_srp_look_groups", "A Look's glow groups (glow: {group: preset or .tres, \"\" to stop}) and normal map groups (normal_add, normal_remove). Not on ready-made Looks.", AUTHOR,
		{"path": S.text(), "glow": S.any_object(), "normal_add": S.array(S.text()), "normal_remove": S.array(S.text())}, ["path"], _look_groups)
	_add("mds_srp_quality", "Game quality: a scene's MDSPipeline (node, else the first) and its auto_target_fps, else the world's render_quality. auto: from the card, stepping down when slow. A Look's: mds_srp_set_look_param.", AUTHOR,
		{"world": S.text(), "scene": S.text(), "node": S.text(), "quality": S.choice(QUALITIES), "auto_target_fps": S.number("", 20.0, 240.0), "on_unsaved": _unsaved_schema()}, [], _quality)
	_add("mds_srp_gpu", "This computer's graphics card, Auto's start quality per kind of card, lights per quality; the running game's quality and card (with profiling on).", READ,
		{}, [], _gpu)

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

# --- Per-object glow and normal maps --------------------------------------------------------

const GLOW_KEYS := ["profile", "tune", "mask", "make_mask"]
const NORMAL_KEYS := ["texture", "strength", "bevel", "detail"]

## The node [param path] under [param root] that can take a glow or a normal map, or null (see
## [member MDSMcpContext.error]).
func _glow_host(root: Node, path: String) -> CanvasItem:
	var n := root.get_node_or_null(NodePath(path))
	if n == null:
		ctx.error = ctx.fail("node_not_found", "The scene has no node %s." % path, "mds_scene_tree lists them.")
		return null
	if not (n is Sprite2D or n is AnimatedSprite2D or n is TileMapLayer):
		ctx.error = ctx.fail("bad_arguments", "%s is a %s: a glow or a normal map goes under a Sprite2D, an AnimatedSprite2D or a TileMapLayer." % [path, n.get_class()])
		return null
	return n as CanvasItem

## A glow profile for [param value]: a preset's (its own copy) or a .tres file's. Null: see
## [member MDSMcpContext.error].
func _profile_from(value: String) -> MDSGlowProfile:
	if value in MDSGlowProfile.PRESETS:
		return MDSGlowProfile.preset(value)
	var path := MDSMcpGuard.normalize(value)
	var p := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as MDSGlowProfile if not path.is_empty() and ResourceLoader.exists(path) else null
	if p == null:
		ctx.error = ctx.fail("not_found", "%s is neither a preset (%s) nor an MDSGlowProfile file." % [value, ", ".join(MDSGlowProfile.PRESETS)], "mds_resource_create class MDSGlowProfile makes one.")
	return p

static func _describe_profile(p: MDSGlowProfile) -> String:
	if p == null:
		return "plain"
	if not p.resource_path.is_empty() and not p.resource_path.contains("::"):
		return p.resource_path
	return p.resource_name if not p.resource_name.is_empty() else "own"

## The glow mask file beside [param sheet], if there is one ("" if not).
static func _mask_beside(sheet: Texture2D) -> String:
	var path := MDSGlow.mask_path(sheet)
	if path.is_empty():
		return ""
	for p in [path, path.get_basename() + ".webp"]:
		if FileAccess.file_exists(p) or ResourceLoader.exists(p):
			return p
	return ""

## Why [param spec] (a glow or normal argument) can't be used, or "".
static func _spec_problem(spec: Variant, keys: Array, what: String) -> String:
	if not spec is Dictionary:
		return "%s must be an object." % what
	for k: String in spec:
		if not k in keys:
			return "%s has no %s: it takes %s." % [what, k, ", ".join(PackedStringArray(keys))]
	return ""

## Sets texture property [param key] of [param node] from a path ("" clears it). Returns a
## failure, or {}.
func _set_texture(node: Object, key: String, value: String) -> Dictionary:
	if value.is_empty():
		node.set(key, null)
		return {}
	var path := MDSMcpGuard.normalize(value)
	var tex := ResourceLoader.load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	if tex == null:
		return ctx.fail("not_found", "%s isn't a texture in the project." % value)
	node.set(key, tex)
	return {}

func _object(args: Dictionary, _report: Callable) -> Dictionary:
	if not args.has("glow") and not args.has("normal"):
		return ctx.fail("bad_arguments", "Give glow, normal or both.")
	for pair in [["glow", GLOW_KEYS], ["normal", NORMAL_KEYS]]:
		if args.has(pair[0]):
			var problem := _spec_problem(args[pair[0]], pair[1], pair[0])
			if not problem.is_empty():
				return ctx.fail("bad_arguments", problem)
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var host := _glow_host(root, str(args.node))
	if host == null:
		return _drop_scene(opened, ctx.error)
	var out := {"scene": opened.path}
	if args.has("glow"):
		var r := _set_glow(root, host, args.glow)
		if r.has("_error"):
			return _drop_scene(opened, r)
		out["glow"] = r
	if args.has("normal"):
		var r := _set_normal(root, host, args.normal)
		if r.has("_error"):
			return _drop_scene(opened, r)
		out["normal"] = r
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else out

## Adds or changes the glow under [param host]. Returns what it is now, or a failure.
func _set_glow(root: Node, host: CanvasItem, spec: Dictionary) -> Dictionary:
	var found := host.find_children("*", "MDSGlow", false, false)
	var g: MDSGlow = found[0] if not found.is_empty() else null
	var added := g == null
	if added:
		g = MDSGlow.new()
		g.name = "Glow"
		g.profile = MDSGlowProfile.preset("environment")
		host.add_child(g, true)
		g.owner = root
	if spec.has("profile"):
		var p := _profile_from(str(spec.profile))
		if p == null:
			return ctx.error
		g.profile = p
	if spec.has("tune"):
		if not spec.tune is Dictionary:
			return ctx.fail("bad_arguments", "glow.tune must be an object.")
		var own := (g.profile.duplicate() if g.profile else MDSGlowProfile.new()) as MDSGlowProfile
		var values := MDSMcpValues.new()
		if not values.set_all(own, spec.tune):
			return ctx.fail("bad_value", values.error, "mds_class_info MDSGlowProfile lists its properties.")
		g.profile = own
	if spec.has("mask"):
		var bad := _set_texture(g, "mask", str(spec.mask))
		if not bad.is_empty():
			return bad
	var out := {"node": str(root.get_path_to(g)), "added": added, "profile": _describe_profile(g.profile)}
	if spec.has("make_mask"):
		var made := _make_masks(host, clampf(float(spec.make_mask), 0.0, 1.0))
		if made.has("_error"):
			return made
		out.merge(made)
	var mask := g.mask.resource_path if g.mask else ""
	if mask.is_empty():
		for sheet in MDSGlow.sheets_of(host):
			mask = _mask_beside(sheet)
			if not mask.is_empty():
				break
	out["mask"] = mask if not mask.is_empty() else "none: pixels at least %s bright glow" % (g.profile.bright_threshold if g.profile else 0.75)
	return out

## Writes a glow mask beside each sheet [param host] draws that has none. Returns
## {masks_written, masks_kept, masks_skipped}, or a failure.
func _make_masks(host: CanvasItem, threshold: float) -> Dictionary:
	var written := []
	var kept := []
	var skipped := []
	for sheet in MDSGlow.sheets_of(host):
		var to := MDSGlow.mask_path(sheet)
		if not _mask_beside(sheet).is_empty():
			kept.append(_mask_beside(sheet))
			continue
		var img := sheet.get_image() if not to.is_empty() else null
		if img == null:
			skipped.append(sheet.resource_path if sheet.resource_path else "a texture inside a scene")
			continue
		if img.is_compressed():
			img.decompress()
		if not ctx.touch(to):
			return ctx.error
		var err := MDSGlow.mask_image(img, threshold).save_png(to)
		if err != OK:
			return ctx.fail("save_failed", "Could not write %s: %s." % [to, error_string(err)])
		ctx.host.resource_written(to)
		written.append(to)
	if written.is_empty() and kept.is_empty() and skipped.is_empty():
		return ctx.fail("bad_arguments", "%s draws no sheet to make a mask from." % host.name)
	return {"masks_written": written, "masks_kept": kept, "masks_skipped": skipped}

## Adds or changes the normal map under [param host]. Returns what it is now, or a failure.
func _set_normal(root: Node, host: CanvasItem, spec: Dictionary) -> Dictionary:
	var found := host.find_children("*", "MDSNormalMap", false, false)
	var nm: MDSNormalMap = found[0] if not found.is_empty() else null
	var added := nm == null
	if added:
		nm = MDSNormalMap.new()
		nm.name = "NormalMap"
		host.add_child(nm, true)
		nm.owner = root
	if spec.has("texture"):
		var bad := _set_texture(nm, "normal_texture", str(spec.texture))
		if not bad.is_empty():
			return bad
	if spec.has("strength"):
		nm.strength = clampf(float(spec.strength), 0.0, 8.0)
	if spec.has("bevel"):
		nm.bevel = clampi(int(spec.bevel), 1, 8)
	if spec.has("detail"):
		nm.detail = clampf(float(spec.detail), 0.0, 1.0)
	var map := nm.normal_texture.resource_path if nm.normal_texture else ""
	if map.is_empty():
		for sheet in MDSGlow.sheets_of(host):
			for p in MDSNormalMap.map_paths(sheet):
				if FileAccess.file_exists(p) or ResourceLoader.exists(p):
					map = p
					break
			if not map.is_empty():
				break
	if map.is_empty():
		map = "none: a tile layer needs a painted one, so it draws nothing yet" if host is TileMapLayer else "made from the art"
	return {"node": str(root.get_path_to(nm)), "added": added, "map": map, "strength": nm.strength, "bevel": nm.bevel, "detail": nm.detail,
		"hint": "Lights shade it only with a light pass that has normal_mapping on."}

# --- Looks: groups and quality --------------------------------------------------------------

## The Look file at [param path_arg] to change. Null: see [member MDSMcpContext.error].
func _edit_look(path_arg: String) -> MDSPipelineAsset:
	var path := MDSMcpGuard.normalize(path_arg)
	if path.begins_with(READY_MADE_DIR):
		ctx.error = ctx.fail("read_only", "%s is a ready-made Look of the plugin." % path, "Copy it with mds_resource_copy and change the copy.")
		return null
	var res := _open_resource(path_arg)
	if res == null:
		return null
	var look := res as MDSPipelineAsset
	if look == null:
		ctx.error = ctx.fail("bad_arguments", "%s isn't a Look (MDSPipelineAsset)." % path_arg)
		return null
	if not ctx.touch(look.resource_path):
		return null
	return look

func _look_groups(args: Dictionary, _report: Callable) -> Dictionary:
	var look := _edit_look(str(args.path))
	if look == null:
		return ctx.error
	var glow: Dictionary = args.get("glow", {})
	var profiles := {}
	for g: String in glow:
		if str(glow[g]).is_empty():
			profiles[g] = null
			continue
		var p := _profile_from(str(glow[g]))
		if p == null:
			ResourceLoader.load(look.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
			return ctx.error
		profiles[g] = p
	for g: String in profiles:
		if profiles[g] == null:
			look.glow_by_group.erase(StringName(g))
		else:
			look.glow_by_group[StringName(g)] = profiles[g]
	var normals := look.normal_groups
	for g: String in args.get("normal_add", []):
		if not g in normals:
			normals.append(g)
	for g: String in args.get("normal_remove", []):
		var i := normals.find(g)
		if i >= 0:
			normals.remove_at(i)
	look.normal_groups = normals
	var err := ResourceSaver.save(look, look.resource_path)
	if err != OK:
		return ctx.fail("save_failed", "Could not save %s: %s." % [look.resource_path, error_string(err)])
	ctx.host.resource_written(look.resource_path)
	var out_glow := {}
	for g: StringName in look.glow_by_group:
		out_glow[String(g)] = _describe_profile(look.glow_by_group[g])
	var out := {"path": look.resource_path, "glow_by_group": out_glow, "normal_groups": Array(look.normal_groups)}
	if not look.normal_groups.is_empty() and not _has_normal_mapping(look):
		out["hint"] = "The Look's MDSLightPass has normal_mapping off (or it has no light pass): turn it on with mds_srp_set_look_param."
	return out

static func _has_normal_mapping(look: MDSPipelineAsset) -> bool:
	for p in look.passes:
		if p is MDSLightPass and (p as MDSLightPass).normal_mapping:
			return true
	return false

func _quality(args: Dictionary, _report: Callable) -> Dictionary:
	if args.has("scene"):
		return _pipeline_quality(args)
	if args.has("node") or args.has("auto_target_fps"):
		return ctx.fail("bad_arguments", "node and auto_target_fps are a scene's MDSPipeline's: give scene.")
	if not args.has("quality"):
		return ctx.fail("bad_arguments", "Give quality.")
	var world := ctx.edit_world(args)
	if world == null:
		return ctx.error
	var q := "" if args.quality == "look" else str(args.quality)
	world.set_setting("render_quality", q)
	var bad := ctx.save_world(world)
	return bad if not bad.is_empty() else {"world": world.path, "render_quality": q if not q.is_empty() else "the Look's"}

func _pipeline_quality(args: Dictionary) -> Dictionary:
	var opened := _edit_scene(args)
	if opened.is_empty():
		return ctx.error
	var root: Node = opened.root
	var p: MDSPipeline
	if args.has("node"):
		p = root.get_node_or_null(NodePath(str(args.node))) as MDSPipeline
	else:
		var all := root.find_children("*", "MDSPipeline", true, false)
		p = (root if root is MDSPipeline else (all[0] if not all.is_empty() else null)) as MDSPipeline
	if p == null:
		return _drop_scene(opened, ctx.fail("node_not_found", "The scene has no MDSPipeline%s." % (" " + str(args.node) if args.has("node") else ""), "Add one with mds_node_add, or leave out scene to set the world's render_quality."))
	if args.has("quality"):
		p.quality = MDSPipeline.quality_index(str(args.quality))
	if args.has("auto_target_fps"):
		p.auto_target_fps = float(args.auto_target_fps)
	var out := {"scene": opened.path, "node": str(root.get_path_to(p)), "quality": QUALITIES[p.quality], "auto_target_fps": p.auto_target_fps}
	var bad := _save_scene(opened)
	return bad if not bad.is_empty() else out

func _gpu(_args: Dictionary, _report: Callable) -> Dictionary:
	var here := MDSGpuTier.detect()
	var tier: int = here["tier"]
	here["auto_starts_at"] = MDSGpuTier.QUALITY_NAMES[tier]
	here.erase("tier")
	if str(here.get("name", "")).is_empty():
		here["note"] = "No graphics card (headless): Auto starts at High."
	var tiers := {}
	for t in [MDSGpuTier.TYPE_DISCRETE, MDSGpuTier.TYPE_INTEGRATED, MDSGpuTier.TYPE_OTHER, MDSGpuTier.TYPE_VIRTUAL, MDSGpuTier.TYPE_CPU]:
		tiers[MDSGpuTier.TYPE_NAMES[t]] = MDSGpuTier.QUALITY_NAMES[MDSGpuTier.tier_for(t)]
	tiers["mobile renderer"] = "at most High"
	var lights := {}
	for q in MDSGpuTier.QUALITY_NAMES.size():
		lights[MDSGpuTier.QUALITY_NAMES[q]] = MDSLights.cap_at(q)
	var out := {"this_computer": here, "auto_by_card": tiers, "lights_by_quality": lights}
	var live := ctx.host.live_srp()
	if live.has("quality"):
		out["game"] = {"quality": live.quality, "gpu": live.get("gpu", {})}
	else:
		out["game_hint"] = "Nothing heard from a game: run one from the editor (mds_play) and turn profiling on (mds_srp_stats profiling: true), then ask again."
	return out
