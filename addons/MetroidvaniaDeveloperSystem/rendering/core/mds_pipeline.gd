@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSPipeline
extends Node
## MDS-SRP's 2D render pipeline: runs an [MDSPipelineAsset] (a "Look") on the game's picture.
##
## Each render layer of the asset is a SubViewport sharing the game's World2D and drawing only
## the CanvasItems on its cull mask (see [MDSRenderLayers]); every frame, on the render thread,
## the asset's passes (compute shaders) process the "world" layer in a ping-pong chain, and the
## result is shown full-screen on a [CanvasLayer] ([member output_canvas_layer]). The screen
## itself then draws only the UI layer, so HUDs and menus on higher CanvasLayers stay sharp.
##
## Add one to the game scene (or let [MDSWorldGame] add it from the world's Look) and swap
## [member asset] at any time: per area, per room, or with an [MDSPipelineZone].
##
## Needs the Forward+ or Mobile renderer; with Compatibility (or headless) it does nothing and
## the game draws as usual. Nothing runs in the editor.

## Emitted after [member asset] changed (null: off).
signal asset_changed(asset: MDSPipelineAsset)
## Emitted when a crossfade between Looks ends.
signal transition_finished
## The Auto quality stepped to [param quality] (an [enum MDSPipelineAsset.Quality]).
signal quality_changed(quality: int)
## The render layers' SubViewports were made again (a Look with other layers): add-ons that put
## nodes into them ([method get_layer_viewport]) do it again.
signal layers_rebuilt

const GROUP := &"mds_pipeline"

## The Look run. Null: the pipeline is off and the game draws as usual.
@export var asset: MDSPipelineAsset:
	set(v):
		asset = v
		if _started:
			_switch_to(v, _next_fade if _next_fade >= 0.0 else transition_time)
		_next_fade = -1.0
## Seconds a new Look takes to fade in over the old one (0: at once). The first Look of a run
## always shows at once.
@export_range(0.0, 5.0, 0.05) var transition_time := 0.8
## The CanvasLayer the picture is shown on. Keep HUDs on higher layers: CanvasLayers below it
## are covered.
@export var output_canvas_layer: int = 0
## Overrides the Look's quality (a graphics option): 0 the Look's, 1 low, 2 medium, 3 high,
## 4 ultra, 5 auto (picked from the graphics card by [MDSGpuTier], stepped down while frames
## run slower than [member auto_target_fps]).
@export_enum("Look's", "Low", "Medium", "High", "Ultra", "Auto") var quality := 0
## Frames per second the Auto quality keeps.
@export_range(20.0, 240.0, 1.0) var auto_target_fps := 60.0
## Puts everything drawn on CanvasLayers (HUDs, menus) on the UI layer, and gives the parents of
## emissive and distortion items those bits, as nodes enter the tree.
@export var auto_tag := true
## Nodes of these groups are put on the Actor render layer (rim light, outlines that read it) while
## the Look draws that layer. A node in the group "mds_no_actor" is left alone.
@export var actor_groups: PackedStringArray = ["player", "enemy", "enemies", "npc"]
## Render layers whose SubViewport also draws the 3D world (with a Camera3D an add-on puts in it, see
## [method get_layer_viewport]), under the 2D items, so the Look's passes run over 3D too. MDS draws
## no 3D itself: this is for add-ons such as MDS 2.5D. Empty: no layer draws 3D.
@export var layers_3d: PackedStringArray = []:
	set(v):
		layers_3d = v
		for layer_name: StringName in _layers:
			(_layers[layer_name] as SubViewport).disable_3d = not draws_3d(layer_name)
@export_group("Debugging")
## Measures what each pass costs on the GPU ([method get_stats], the [MDSPipelineStats] overlay).
@export var profiling := false
## Shows something other than the finished picture: "" (the picture), "layer:<name>" (a render
## layer: layer:emissive), "shared:<name>" (what a pass made for later ones: shared:light_buffer),
## "pass:<n>" (the picture after pass n, counted from 0), "luminance" (brightness as a heat map).
## [method get_debug_views] lists what the running Look offers.
@export var debug_view := ""
## A key that shows and hides the stats overlay in debug builds (KEY_NONE: none).
@export var stats_key: Key = KEY_F9
## Time the passes see, in seconds (negative: the real clock). Fixed for tests and screenshots, so
## grain, flicker and drifting fog hold still (and every frame steps 1/60 s, for eye adaptation).
@export var fixed_time := -1.0

var _rd: RenderingDevice
var _ctx: MDSRenderContext
var _active: MDSPipelineAsset
var _layers: Dictionary = {} ## StringName -> SubViewport
var _output_tex: Texture2DRD
var _output_layer: CanvasLayer
var _rect: TextureRect
var _globals: Dictionary = {}
var _persistent: Dictionary = {}
var _started := false
var _root_mask_before := -1
var _background: Texture2D
var _background_srgb := true
var _screen: MDSScreenPass
var _fade_from: MDSPipelineAsset ## the old Look, still running while the new one fades in
var _fade_time := 0.0
var _fade_left := 0.0
var _off_after_fade := false
var _next_fade := -1.0
var _last_ticks := 0
var _stats: Dictionary = {}
var _stats_overlay: Node
var _overrides: Dictionary = {} ## id -> {override, weight, target, speed, priority}
var _bases: Dictionary = {} ## Look copy -> {key: its own value before overrides}
var _choices: Dictionary = {} ## Look copy -> {key: true} for settings that switch (enums, flags)
var _blend_sig := ""
var _actor_check := 0.0
var _gpu: Dictionary = {}
var _governor: MDSGpuTier.Governor
## The gameplay screen effects drawn over the picture: see [MDSScreenEffects]
## ([code]MDSScreenEffects.of(node)[/code] finds them from anywhere).
var effects := MDSScreenEffects.new()
var _wind_sent := false
var _stats_sent_at := 0
static var _warned := false

## The running pipeline of [param tree] (the first in the group), or null.
static func get_active(tree: SceneTree) -> MDSPipeline:
	return tree.get_first_node_in_group(GROUP) as MDSPipeline if tree else null

## True when this renderer has a RenderingDevice (Forward+ or Mobile).
static func is_supported() -> bool:
	return RenderingServer.get_rendering_device() != null

func _ready() -> void:
	add_to_group(GROUP)
	if Engine.is_editor_hint():
		return
	_link_debugger()
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		if not _warned and DisplayServer.get_name() != "headless":
			_warned = true
			push_warning("MDS-SRP needs the Forward+ or Mobile renderer; the pipeline is off and the game draws as usual.")
		return
	_create_output()
	_ctx = MDSRenderContext.new(_rd)
	_ctx.output_texture = _output_tex
	_ctx.output_ready = _show_output
	_ctx.blit = MDSBlitPass.new()
	_ctx.blit.prepare()
	_ctx.stats_ready = _on_stats
	_screen = MDSScreenPass.new()
	_screen.prepare()
	_ctx.debug = MDSDebugPass.new()
	_ctx.debug.prepare()
	RenderingServer.call_on_render_thread(MDSPipeline._rt_init.bind(_ctx, _screen))
	_started = true
	if auto_tag:
		get_tree().node_added.connect(_on_node_added)
	_switch_to(asset, 0.0)

## Runs Look [param look], fading it in over [param fade_time] seconds (negative: the
## [member transition_time]). Null: off (fading out to the plain picture).
func switch_look(look: MDSPipelineAsset, fade_time := -1.0) -> void:
	_next_fade = fade_time
	asset = look

## True while a crossfade between Looks runs.
func is_transitioning() -> bool:
	return _fade_from != null

## The [member quality] value for Auto.
const QUALITY_AUTO := 5

## [member quality] for a setting's text ("low", "medium", "high", "ultra", "auto"; anything else:
## the Look's).
static func quality_index(text: String) -> int:
	return ["low", "medium", "high", "ultra", "auto"].find(text.strip_edges().to_lower()) + 1

## The quality the passes run at (an [enum MDSPipelineAsset.Quality]).
func get_quality() -> int:
	if quality == QUALITY_AUTO:
		return get_governor().quality
	if quality > 0:
		return quality - 1
	return int(_active.quality) if _active else MDSPipelineAsset.Quality.HIGH

## The graphics card (see [method MDSGpuTier.detect]), read once.
func get_gpu() -> Dictionary:
	if _gpu.is_empty():
		_gpu = MDSGpuTier.detect()
	return _gpu

## What steps the Auto quality: starts at the card's tier.
func get_governor() -> MDSGpuTier.Governor:
	if _governor == null:
		var tier: int = get_gpu()["tier"]
		_governor = MDSGpuTier.Governor.new(tier, tier)
	_governor.target_fps = auto_target_fps
	return _governor

func _step_auto(delta: float) -> void:
	if quality != QUALITY_AUTO or fixed_time >= 0.0:
		return
	if get_governor().update(delta):
		quality_changed.emit(_governor.quality)

## True while it draws the game (a supported renderer and a Look).
func is_running() -> bool:
	return _started and _active != null

## The running copy of the Look: change its passes' settings here at run time.
func get_active_asset() -> MDSPipelineAsset:
	return _active

## What each pass cost in the last measured frame, with [member profiling] on: pass label
## ("3 MDSBloomPass") -> milliseconds on the GPU, "total" for the whole chain, "frame" the frame it
## was measured in. Empty while profiling is off or before the first result.
func get_stats() -> Dictionary:
	return _stats

## The views [member debug_view] can show for the running Look.
func get_debug_views() -> PackedStringArray:
	var out := PackedStringArray(["", "luminance"])
	if not _active:
		return out
	for def in _active.get_all_layers():
		out.append("layer:%s" % def.layer_name)
	for p in _active.passes:
		if p:
			for n in p.publishes():
				if not out.has("shared:%s" % n):
					out.append("shared:%s" % n)
	for i in _active.passes.size():
		out.append("pass:%d" % i)
	return out

## Shows or hides the [MDSPipelineStats] overlay (and turns [member profiling] on with it).
func toggle_stats() -> void:
	if is_instance_valid(_stats_overlay):
		_stats_overlay.queue_free()
		_stats_overlay = null
		return
	profiling = true
	_stats_overlay = MDSPipelineStats.new()
	(_stats_overlay as MDSPipelineStats).pipeline = self
	add_child(_stats_overlay)

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and stats_key != KEY_NONE and k.keycode == stats_key and OS.is_debug_build():
		toggle_stats()

## Puts the members of [member actor_groups] on the Actor layer when the running Look draws it.
## Returns how many CanvasItems changed. Runs twice a second by itself.
func tag_actors() -> int:
	if not _active or not is_inside_tree():
		return 0
	var wanted := false
	for def in _active.get_all_layers():
		if def.cull_mask & MDSRenderLayers.ACTOR:
			wanted = true
	if not wanted:
		return 0
	var n := 0
	for g in actor_groups:
		for node in get_tree().get_nodes_in_group(g):
			if node is CanvasItem and not node.is_in_group(&"mds_no_actor") and not MDSRenderLayers.is_on_canvas_layer(node):
				n += MDSRenderLayers.mark_actor(node)
	return n

## Gives the members of the running Look's [member MDSPipelineAsset.glow_by_group] their glow
## (an [MDSGlow] named [constant MDSGlow.AUTO_NAME]) and takes it from those no longer in a glowing
## group. Returns how many glows were added or removed. Runs twice a second by itself.
func apply_glows() -> int:
	if not is_inside_tree():
		return 0
	# Without a RenderingDevice (Compatibility) the Look doesn't run, but its glows still do: they
	# draw straight over the picture.
	var look := _active if _started else asset
	var groups: Dictionary = look.glow_by_group if look else {}
	var n := 0
	var kept := {}
	for g: StringName in groups:
		var prof: MDSGlowProfile = groups[g]
		if prof == null:
			continue
		for node in get_tree().get_nodes_in_group(g):
			if node.is_in_group(&"mds_no_glow"):
				continue
			var art := glow_target(node)
			if art == null or kept.has(art) or _has_own_glow(art):
				continue
			kept[art] = true
			var glow := art.get_node_or_null(MDSGlow.AUTO_NAME) as MDSGlow
			if glow and glow.profile != prof:
				glow.profile = prof
				glow.refresh()
			elif glow == null:
				glow = MDSGlow.new()
				glow.name = MDSGlow.AUTO_NAME
				glow.auto = true
				glow.profile = prof
				glow.add_to_group(MDSGlow.AUTO_GROUP)
				art.add_child(glow, false, Node.INTERNAL_MODE_BACK)
				n += 1
	for glow: Node in _auto_glows():
		if not kept.has(glow.get_parent()):
			glow.queue_free()
			glow.name = "%s_gone" % MDSGlow.AUTO_NAME
			n += 1
	return n + apply_normals()

## Adds an [MDSNormalMap] to the sprites of the running Look's
## [member MDSPipelineAsset.normal_groups] and removes the ones it added that no longer belong.
## Only while the pipeline runs (without it they draw nothing). Returns how many changed.
func apply_normals() -> int:
	if not is_inside_tree():
		return 0
	var groups: PackedStringArray = _active.normal_groups if _started and _active else PackedStringArray()
	var n := 0
	var kept := {}
	for g in groups:
		for node in get_tree().get_nodes_in_group(StringName(g)):
			if node.is_in_group(&"mds_no_normal"):
				continue
			var art := glow_target(node)
			if art == null or kept.has(art) or _has_own_normal(art):
				continue
			kept[art] = true
			if art.get_node_or_null(MDSNormalMap.AUTO_NAME) == null:
				var nm := MDSNormalMap.new()
				nm.name = MDSNormalMap.AUTO_NAME
				nm.auto = true
				nm.add_to_group(MDSNormalMap.AUTO_GROUP)
				art.add_child(nm, false, Node.INTERNAL_MODE_BACK)
				n += 1
	for nm in get_tree().get_nodes_in_group(MDSNormalMap.AUTO_GROUP):
		if (nm as MDSNormalMap).auto and not nm.is_queued_for_deletion() and not kept.has(nm.get_parent()):
			nm.queue_free()
			nm.name = "%s_gone" % MDSNormalMap.AUTO_NAME
			n += 1
	return n

static func _has_own_normal(art: Node) -> bool:
	for c in art.get_children():
		if c is MDSNormalMap and not (c as MDSNormalMap).auto:
			return true
	return false

## The CanvasItem of [param node] a glow goes on: the node itself if it is a sprite or a tile
## layer, else its first visible Sprite2D or AnimatedSprite2D (looking two levels down), or null.
static func glow_target(node: Node) -> CanvasItem:
	if node is Sprite2D or node is AnimatedSprite2D or node is TileMapLayer:
		return node as CanvasItem
	var level: Array[Node] = [node]
	for depth in 2:
		var next: Array[Node] = []
		for l in level:
			next.append_array(l.get_children())
		for c in next:
			if (c is Sprite2D or c is AnimatedSprite2D) and (c as CanvasItem).visible:
				return c as CanvasItem
		level = next
	return null

static func _has_own_glow(art: Node) -> bool:
	for c in art.get_children():
		if c is MDSGlow and not (c as MDSGlow).auto:
			return true
	return false

func _auto_glows() -> Array[Node]:
	var out: Array[Node] = []
	for glow in get_tree().get_nodes_in_group(MDSGlow.AUTO_GROUP):
		if (glow as MDSGlow).auto and not glow.is_queued_for_deletion():
			out.append(glow)
	return out

# ------------------------------------------------------------------ overrides and volumes

## Blends [param override] into the running Look under [param id], up to [param weight] (0..1),
## over [param fade_time] real seconds: a storm rolling in, a boss phase, time of day. Calling it
## again with the same id changes its weight (or its override). Higher [param priority] applies
## over lower; [MDSLookVolume]s default to 0, so scripted overrides win.
func set_override(id: StringName, override: MDSLookOverride, weight := 1.0, fade_time := 0.0, priority := 100) -> void:
	var o: Dictionary = _overrides.get(id, {"weight": 0.0})
	o["override"] = override
	o["target"] = clampf(weight, 0.0, 1.0)
	o["priority"] = priority
	o["speed"] = INF if fade_time <= 0.0 else absf(o["target"] - float(o["weight"])) / fade_time
	if fade_time <= 0.0:
		o["weight"] = o["target"]
	_overrides[id] = o

## Fades override [param id] out over [param fade_time] seconds, then forgets it.
func clear_override(id: StringName, fade_time := 0.0) -> void:
	if not _overrides.has(id):
		return
	var o: Dictionary = _overrides[id]
	if fade_time <= 0.0:
		_overrides.erase(id)
		return
	o["target"] = 0.0
	o["speed"] = float(o["weight"]) / fade_time

## The weight override [param id] has now (0: none).
func get_override_weight(id: StringName) -> float:
	return float(_overrides.get(id, {}).get("weight", 0.0))

## Where the camera looks: the middle of the screen, in the world. Volumes weigh from here.
func get_camera_center() -> Vector2:
	var vp := get_viewport()
	return vp.canvas_transform.affine_inverse() * (vp.get_visible_rect().size / 2.0)

## What blends into the Look now: [{override, weight, priority}], in the order applied.
func get_contributions() -> Array:
	var out: Array = []
	var centre := get_camera_center()
	var order := 0
	for n in get_tree().get_nodes_in_group(MDSLookVolume.GROUP):
		var v := n as MDSLookVolume
		if v == null:
			continue
		var w := v.weight_at(centre)
		if w > 0.0:
			out.append({"override": v.override, "weight": w, "priority": v.priority, "order": order})
			order += 1
	for id: StringName in _overrides:
		var o: Dictionary = _overrides[id]
		if o["override"] and float(o["weight"]) > 0.0:
			out.append({"override": o["override"], "weight": float(o["weight"]), "priority": int(o["priority"]), "order": order})
			order += 1
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["priority"] < b["priority"] or (a["priority"] == b["priority"] and a["order"] < b["order"]))
	return out

func _step_overrides(delta: float) -> void:
	for id: StringName in _overrides.keys():
		var o: Dictionary = _overrides[id]
		o["weight"] = move_toward(float(o["weight"]), float(o["target"]), float(o["speed"]) * delta) if o["speed"] != INF else o["target"]
		if float(o["target"]) <= 0.0 and float(o["weight"]) <= 0.0:
			_overrides.erase(id)

## The (key, value, weight) entries an override's [param key] stands for: the grade's LUT fades
## through its second LUT, everything else is itself.
static func _expand(key: String, value: Variant, w: float) -> Array:
	if key == "MDSGradePass/lut":
		return [["MDSGradePass/lut_b", value, 1.0], ["MDSGradePass/lut_mix", 1.0, w]]
	return [[key, value, w]]

## Writes the blended overrides into [param look] (its own values kept aside, and put back when
## nothing overrides them any more). Returns how many settings changed.
func apply_overrides(look: MDSPipelineAsset, contributions: Array) -> int:
	if look == null:
		return 0
	var bases: Dictionary = _bases.get(look, {})
	var choices: Dictionary = _choices.get(look, {})
	var values := {}
	for c: Dictionary in contributions:
		var ov: MDSLookOverride = c["override"]
		for key: String in ov.values:
			for e: Array in _expand(key, ov.values[key], float(c["weight"])):
				var k: String = e[0]
				if not bases.has(k):
					var t := MDSLookOverride.targets(look, k)
					if t.is_empty():
						continue
					var prop := MDSLookOverride.property_of(k)
					bases[k] = (t[0] as Object).get(prop)
					if MDSLookOverride.is_choice(t[0], prop):
						choices[k] = true
				values[k] = MDSLookOverride.blend(values.get(k, bases[k]), e[1], e[2], choices.has(k))
	var changed := 0
	for k: String in bases.keys():
		var v: Variant = values.get(k, bases[k])
		for t: Object in MDSLookOverride.targets(look, k):
			var prop := MDSLookOverride.property_of(k)
			if t.get(prop) != v:
				t.set(prop, v)
				changed += 1
		if not values.has(k):
			bases.erase(k)
	if bases.is_empty():
		_bases.erase(look)
		_choices.erase(look)
	else:
		_bases[look] = bases
		_choices[look] = choices
	return changed

func _apply_blends(delta: float) -> void:
	_step_overrides(delta)
	var contributions := get_contributions()
	var sig := "%d|%d" % [_active.get_instance_id() if _active else 0, _fade_from.get_instance_id() if _fade_from else 0]
	for c: Dictionary in contributions:
		sig += "|%d:%.4f" % [(c["override"] as Object).get_instance_id(), c["weight"]]
	if sig == _blend_sig:
		return
	_blend_sig = sig
	for look: MDSPipelineAsset in _bases.keys():
		if look != _active and look != _fade_from:
			_bases.erase(look)
			_choices.erase(look)
	apply_overrides(_active, contributions)
	if _fade_from:
		apply_overrides(_fade_from, contributions)

## The SubViewport of render layer [param layer_name], or null.
func get_layer_viewport(layer_name: StringName) -> SubViewport:
	return _layers.get(layer_name) as SubViewport

## Sends a value to the passes ([member MDSRenderContext.globals]). Unless [param persistent],
## it lasts one frame: set it every frame (as [MDSGodRaySource] does).
func set_global(key: StringName, value: Variant, persistent := false) -> void:
	if persistent:
		_persistent[key] = value
	else:
		_globals[key] = value

## Draws [param texture] behind the world layer (an [MDSBackdropView]'s distance, which is a
## world of its own the layers can't see). Null: none. [param srgb]: the texture holds sRGB color.
func set_background(texture: Texture2D, srgb := true) -> void:
	_background = texture
	_background_srgb = srgb

func get_background() -> Texture2D:
	return _background

# ------------------------------------------------------------------ main thread

func _switch_to(v: MDSPipelineAsset, fade_time: float) -> void:
	var old := _active
	if _governor:
		_governor.hold()
	var shown := _output_tex != null and _output_tex.texture_rd_rid.is_valid() and _output_layer.visible
	var fade := fade_time > 0.0 and shown and (old != null or v != null)
	var to := copy_asset(v) if v else null
	if to:
		for p in to.passes:
			p.prepare()
		for problem in to.get_problems():
			push_warning("MDS-SRP Look %s: %s" % [v.resource_path if v.resource_path else v.resource_name, problem])
	var released: Array = []
	if _fade_from:
		# A new Look while fading: the one fading out goes; the one fading in is the new "from".
		released.append_array(_fade_from.passes)
		_fade_from = null
	if fade:
		_fade_from = old if old else passthrough(to)
		_active = to if to else passthrough(old)
		_off_after_fade = to == null
		_fade_time = fade_time
		_fade_left = fade_time
	else:
		if old:
			released.append_array(old.passes)
		_active = to
		_off_after_fade = false
	_set_root_mask()
	_rebuild_layers()
	var new_passes: Array = _active.passes.duplicate() if _active and _active != old else []
	if _fade_from and _fade_from != old:
		new_passes.append_array(_fade_from.passes) # a pass-through "from" needs setting up too
	RenderingServer.call_on_render_thread(MDSPipeline._rt_switch.bind(_ctx, released, new_passes))
	if _output_layer:
		# The last picture stays up until the new Look's first one (no flash between Looks).
		_output_layer.visible = _active != null and _output_tex.texture_rd_rid.is_valid()
	if auto_tag and _active:
		_tag_tree(get_tree().root)
	apply_glows()
	asset_changed.emit(v)

## A Look that shows the picture as the game draws it without a pipeline (a neutral grade), to
## fade from or to "none". Its world layer is [param like]'s, so both share it.
static func passthrough(like: MDSPipelineAsset) -> MDSPipelineAsset:
	var a := MDSPipelineAsset.new()
	a.resource_name = "passthrough"
	var world := like.get_layer(&"world") if like else null
	var layers: Array[MDSLayerDef] = [world if world else MDSLayerDef.make(&"world", MDSRenderLayers.WORLD, false, false)]
	a.layers = layers
	if like:
		a.ui_cull_mask = like.ui_cull_mask
	var g := MDSGradePass.new()
	g.exposure = 1.0
	g.contrast = 1.0
	g.saturation = 1.0
	g.tint = Color.WHITE
	g.vignette = 0.0
	g.tonemap = MDSGradePass.Tonemap.NONE
	var passes: Array[MDSRenderPass] = [g]
	a.passes = passes
	g.prepare()
	return a

func _end_fade() -> void:
	var released: Array = _fade_from.passes.duplicate()
	_fade_from = null
	if _off_after_fade:
		released.append_array(_active.passes)
		_active = null
		_off_after_fade = false
		_set_root_mask()
		if _output_layer:
			_output_layer.visible = false
	_rebuild_layers()
	RenderingServer.call_on_render_thread(MDSPipeline._rt_switch.bind(_ctx, released, []))
	transition_finished.emit()

## [param v] with passes of its own (they hold GPU state; the original may be shared).
static func copy_asset(v: MDSPipelineAsset) -> MDSPipelineAsset:
	var a := v.duplicate() as MDSPipelineAsset
	var passes: Array[MDSRenderPass] = []
	for p in v.passes:
		if p:
			passes.append(p.duplicate() as MDSRenderPass)
	a.passes = passes
	return a

func _set_root_mask() -> void:
	var root_vp := get_viewport()
	if _active:
		if _root_mask_before < 0:
			_root_mask_before = root_vp.canvas_cull_mask
		root_vp.canvas_cull_mask = _active.ui_cull_mask
	elif _root_mask_before >= 0:
		root_vp.canvas_cull_mask = _root_mask_before
		_root_mask_before = -1

func _rebuild_layers() -> void:
	var wanted: Array[MDSLayerDef] = []
	var names := {}
	for a in [_active, _fade_from]:
		if a:
			for def in (a as MDSPipelineAsset).get_all_layers():
				if not names.has(def.layer_name):
					names[def.layer_name] = true
					var mask := (a as MDSPipelineAsset).effective_cull_mask(def)
					if mask != def.cull_mask:
						def = MDSLayerDef.make(def.layer_name, mask, def.transparent, def.hdr)
					wanted.append(def)
	# Layers that stay the same are kept (no blank frame while Looks change).
	var kept := {}
	for def in wanted:
		var vp: SubViewport = _layers.get(def.layer_name)
		if vp and vp.canvas_cull_mask == def.cull_mask and vp.use_hdr_2d == def.hdr and vp.transparent_bg == def.transparent:
			kept[def.layer_name] = vp
	for layer_name: StringName in _layers:
		if not kept.has(layer_name):
			(_layers[layer_name] as SubViewport).queue_free()
	_layers = kept
	var root_vp := get_viewport()
	for def in wanted:
		if _layers.has(def.layer_name):
			continue
		var vp := SubViewport.new()
		vp.name = "MDSLayer_%s" % def.layer_name
		vp.world_2d = root_vp.world_2d # same world: the level isn't duplicated
		vp.disable_3d = not draws_3d(def.layer_name)
		vp.canvas_cull_mask = def.cull_mask
		vp.transparent_bg = def.transparent
		vp.use_hdr_2d = def.hdr
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.canvas_item_default_texture_filter = root_vp.canvas_item_default_texture_filter
		vp.canvas_item_default_texture_repeat = root_vp.canvas_item_default_texture_repeat
		vp.snap_2d_transforms_to_pixel = root_vp.snap_2d_transforms_to_pixel
		vp.snap_2d_vertices_to_pixel = root_vp.snap_2d_vertices_to_pixel
		vp.msaa_2d = root_vp.msaa_2d
		vp.size = _screen_size()
		add_child(vp)
		_layers[def.layer_name] = vp
	layers_rebuilt.emit()

## Whether the SubViewport of render layer [param layer_name] draws 3D ([member layers_3d]).
func draws_3d(layer_name: StringName) -> bool:
	return layers_3d.has(String(layer_name))

func _create_output() -> void:
	_output_tex = Texture2DRD.new()
	_output_layer = CanvasLayer.new()
	_output_layer.name = "MDSPipelineOutput"
	_output_layer.layer = output_canvas_layer
	_output_layer.visible = false
	add_child(_output_layer)
	_rect = TextureRect.new()
	_rect.name = "Picture"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.texture = _output_tex
	_rect.visibility_layer = MDSRenderLayers.UI | MDSRenderLayers.WORLD
	_output_layer.add_child(_rect)

## The player went into another room: passes that start afresh there do
## ([member MDSExposurePass.reset_on_room_change]).
func room_changed() -> void:
	if not _active:
		return
	for p in _active.passes:
		if p is MDSExposurePass and (p as MDSExposurePass).reset_on_room_change:
			(p as MDSExposurePass).reset_adaptation()

func _screen_size() -> Vector2i:
	return Vector2i(get_viewport().get_visible_rect().size)

func _process(_delta: float) -> void:
	# Effects and fades run in real time (slow motion and hit-stop don't stretch them).
	var now := Time.get_ticks_msec()
	var real := clampf((now - _last_ticks) / 1000.0, 0.0, 0.1) if _last_ticks > 0 else 0.0
	_last_ticks = now
	var fx := effects.step(real, get_viewport().canvas_transform, Vector2(_screen_size()))
	if not _started and asset and not Engine.is_editor_hint():
		_actor_check -= real
		if _actor_check <= 0.0:
			_actor_check = 0.5
			apply_glows()
	if not _started or not _active:
		if _wind_sent:
			_wind_sent = false
			MDSWind.clear()
		return
	var fade := 0.0
	if _fade_from:
		_fade_left -= real
		if _fade_left <= 0.0:
			_end_fade()
			if not _active:
				return
		else:
			fade = smoothstep(0.0, 1.0, _fade_left / _fade_time)
	_apply_blends(real)
	_step_auto(real)
	_publish_wind()
	_actor_check -= real
	if _actor_check <= 0.0:
		_actor_check = 0.5
		tag_actors()
		apply_glows()
	var root_vp := get_viewport()
	var sz := _screen_size()
	if sz.x <= 0 or sz.y <= 0:
		return
	var world_def := _active.get_layer(&"world")
	var rids: Dictionary = {}
	for layer_name: StringName in _layers:
		var vp: SubViewport = _layers[layer_name]
		if vp.size != sz:
			vp.size = sz
		vp.canvas_transform = root_vp.canvas_transform # follow the Camera2D
		if layer_name == &"world":
			vp.transparent_bg = (world_def != null and world_def.transparent) or _background != null or _active.has_bands()
		rids[layer_name] = RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid())
	var bg := RID()
	if _background:
		bg = RenderingServer.texture_get_rd_texture(_background.get_rid())
	var globals := _persistent.duplicate()
	globals.merge(_globals, true)
	globals[&"time"] = fixed_time if fixed_time >= 0.0 else now / 1000.0
	globals[&"delta"] = 1.0 / 60.0 if fixed_time >= 0.0 else real # a fixed time steps evenly too
	globals[MDSScreenPass.FADE] = fade
	globals[MDSScreenPass.FX] = fx
	globals[&"screen_to_world"] = root_vp.canvas_transform.affine_inverse()
	globals[&"zoom"] = root_vp.canvas_transform.get_scale().x
	globals[&"lights"] = MDSLights.collect(get_tree(), root_vp.canvas_transform, Vector2(sz), globals[&"time"],
		MDSLights.cap_at(get_quality()))
	globals[&"god_rays"] = MDSGodRaySource.collect(get_tree(), root_vp.canvas_transform, Vector2(sz))
	globals[&"water"] = MDSWaterSurface.collect(get_tree(), root_vp.canvas_transform, Vector2(sz))
	_look_globals(_active, globals)
	_globals.clear()
	var from_passes: Array = _fade_from.passes.duplicate() if _fade_from else []
	for p in _active.passes:
		if p:
			p.gather(globals)
	for p: MDSRenderPass in from_passes:
		if p:
			p.gather(globals)
	var frame := {
		"size": sz, "layers": rids, "globals": globals, "passes": _active.passes.duplicate(),
		"from_passes": from_passes, "screen": _screen, "bg": bg, "bg_srgb": _background_srgb,
		"quality": get_quality(), "linear": world_def.hdr if world_def else true,
		"clear": RenderingServer.get_default_clear_color(), "profiling": profiling,
		"debug": debug_view.strip_edges(),
	}
	RenderingServer.call_on_render_thread(MDSPipeline._rt_render.bind(_ctx, frame))

## Look-level values the passes read: ambient light, fog... (see [MDSPipelineAsset]).
static func _look_globals(look: MDSPipelineAsset, globals: Dictionary) -> void:
	globals[&"fog_color"] = look.fog_color
	# Ambient light: its color (sRGB), alpha its level.
	globals[&"ambient"] = Color(look.ambient_color.r, look.ambient_color.g, look.ambient_color.b, look.ambient_level)

func _on_stats(stats: Dictionary) -> void:
	_stats = stats
	if EngineDebugger.is_active() and not Engine.is_editor_hint():
		var now := Time.get_ticks_msec()
		if now - _stats_sent_at > 500:
			_stats_sent_at = now
			EngineDebugger.send_message("mds_srp:stats", [{"look": _active.resource_name if _active else "",
				"stats": stats, "debug_view": debug_view, "debug_views": Array(get_debug_views()),
				"quality": {"in_use": MDSGpuTier.QUALITY_NAMES[clampi(get_quality(), 0, MDSGpuTier.QUALITY_NAMES.size() - 1)],
					"setting": ["Look's", "Low", "Medium", "High", "Ultra", "Auto"][clampi(quality, 0, 5)], "auto_target_fps": auto_target_fps},
				"gpu": get_gpu()}])

## The editor's MCP tools reach the running pipeline through the debugger (MDSSrpDebugger).
func _link_debugger() -> void:
	if Engine.is_editor_hint() or not EngineDebugger.is_active() or EngineDebugger.has_capture("mds_srp"):
		return
	EngineDebugger.register_message_capture("mds_srp", func(message: String, data: Array) -> bool:
		var p := MDSPipeline.get_active(get_tree()) if is_inside_tree() else null
		if p == null or data.is_empty():
			return false
		match message:
			"debug_view":
				p.debug_view = str(data[0])
			"profiling":
				p.profiling = bool(data[0])
			_:
				return false
		return true)

func _show_output(rid: RID) -> void:
	if not _started or not is_instance_valid(_output_tex):
		return
	if _output_tex.texture_rd_rid != rid:
		_output_tex.texture_rd_rid = rid
	_output_layer.visible = _active != null and rid.is_valid()

func _on_node_added(n: Node) -> void:
	if _active and n is CanvasItem:
		_tag(n as CanvasItem)

func _tag_tree(n: Node) -> void:
	if n is CanvasItem:
		_tag(n as CanvasItem)
	for c in n.get_children():
		_tag_tree(c)

func _tag(ci: CanvasItem) -> void:
	if MDSRenderLayers.is_on_canvas_layer(ci):
		ci.visibility_layer |= _active.ui_cull_mask
		return
	# Something added inside a depth band (or under an actor) is in it too.
	var parent := ci.get_parent() as CanvasItem
	if parent:
		var pv := parent.visibility_layer
		if pv & MDSRenderLayers.BANDS and not pv & MDSRenderLayers.WORLD and ci.visibility_layer & MDSRenderLayers.WORLD:
			ci.visibility_layer = (ci.visibility_layer & ~MDSRenderLayers.WORLD) | (pv & MDSRenderLayers.BANDS)
		if pv & MDSRenderLayers.ACTOR:
			ci.visibility_layer |= MDSRenderLayers.ACTOR
	if ci.visibility_layer & MDSRenderLayers.MASKS:
		MDSRenderLayers.carry_to_parents(ci)

## Sends the Look's wind and the player's place to foliage shaders ([MDSWind]).
func _publish_wind() -> void:
	var w := MDSWind.of_look(_active)
	if w != MDSWind.current() or not _wind_sent:
		MDSWind.publish(w)
		_wind_sent = true
	if w != Vector4.ZERO:
		var p := get_tree().get_first_node_in_group(&"player") as Node2D
		if p:
			var v: Vector2 = p.get("velocity") if "velocity" in p else Vector2.ZERO
			MDSWind.publish_player(p.global_position, v)

func _exit_tree() -> void:
	for glow in _auto_glows():
		glow.queue_free()
	for nm in get_tree().get_nodes_in_group(MDSNormalMap.AUTO_GROUP):
		if (nm as MDSNormalMap).auto:
			nm.queue_free()
	if _wind_sent:
		_wind_sent = false
		MDSWind.clear()
	if not _started:
		return
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if _root_mask_before >= 0:
		get_viewport().canvas_cull_mask = _root_mask_before
		_root_mask_before = -1
	var passes: Array = _active.passes.duplicate() if _active else []
	if _fade_from:
		passes.append_array(_fade_from.passes)
		_fade_from = null
	passes.append(_screen)
	_release_gpu(_ctx, passes)
	_ctx = null
	_active = null
	_started = false

# ------------------------------------------------------------------ render thread
# Static, holding the context rather than the node: a callable queued for the render thread
# stays valid if the node is freed before it runs.

static func _rt_init(ctx: MDSRenderContext, screen: MDSScreenPass) -> void:
	ctx.init_gpu()
	ctx.blit.setup(ctx)
	ctx.debug.setup(ctx)
	screen.setup(ctx)

static func _rt_switch(ctx: MDSRenderContext, old_passes: Array, new_passes: Array) -> void:
	if ctx.rd == null:
		return
	for p: MDSRenderPass in old_passes:
		p.cleanup(ctx)
	for p: MDSRenderPass in new_passes:
		p.setup(ctx)
		if ctx.size != Vector2i.ZERO:
			p.on_resize(ctx)

static func _rt_render(ctx: MDSRenderContext, frame: Dictionary) -> void:
	if ctx.rd == null:
		return
	var sz: Vector2i = frame["size"]
	var passes: Array = frame["passes"]
	var from_passes: Array = frame["from_passes"]
	var screen: MDSScreenPass = frame["screen"]
	ctx.collect_garbage()
	if sz != ctx.size:
		ctx.resize(sz)
		for p: MDSRenderPass in passes + from_passes:
			if p.is_set_up():
				p.on_resize(ctx)
	ctx.layers = frame["layers"]
	ctx.globals = frame["globals"]
	ctx.quality = frame["quality"]
	ctx.linear = frame["linear"]
	ctx.background = frame["bg"]
	ctx.background_srgb = frame["bg_srgb"]
	ctx.delta = float(ctx.globals.get(&"delta", 0.0))
	var clear: Color = frame["clear"]
	ctx.clear_color = clear.srgb_to_linear() if ctx.linear else clear
	var profiling: bool = frame["profiling"]
	if profiling:
		_rt_read_stats(ctx)
	var world: RID = ctx.layers.get(&"world", RID())
	if not world.is_valid():
		return
	var debug: String = frame["debug"]
	var stop_after := -1
	if debug.begins_with("pass:"):
		stop_after = debug.trim_prefix("pass:").to_int()
	if not from_passes.is_empty():
		# The old Look's picture, for the crossfade.
		_rt_chain(ctx, world, from_passes, false, -1)
		ctx.copy(ctx.src, ctx.fade_from)
	if profiling:
		ctx.rd.capture_timestamp("mds|start")
	_rt_chain(ctx, world, passes, profiling, stop_after)
	if profiling:
		ctx.rd.capture_timestamp("mds|end")
	if debug.begins_with("layer:") or debug.begins_with("shared:") or debug == "luminance":
		_rt_debug(ctx, debug)
	elif screen.is_set_up() and not MDSScreenPass.is_idle(ctx.globals):
		screen.execute(ctx)
		ctx.swap()
	ctx.copy(ctx.src, ctx.output)
	if ctx.output_ready.is_valid():
		ctx.output_ready.call_deferred(ctx.output)

## The world layer through [param passes]; the result is in [member MDSRenderContext.src].
## [param stop_after] >= 0: only the passes up to that one.
static func _rt_chain(ctx: MDSRenderContext, world: RID, passes: Array, profiling := false, stop_after := -1) -> void:
	ctx.shared.clear()
	(ctx.blit as MDSBlitPass).run(ctx, world, ctx.a, ctx.background, ctx.background_srgb)
	ctx.src = ctx.a
	ctx.dst = ctx.b
	for i in passes.size():
		if stop_after >= 0 and i > stop_after:
			break
		var p: MDSRenderPass = passes[i]
		if p.enabled and p.is_set_up():
			p.execute(ctx)
			ctx.swap()
			if profiling:
				ctx.rd.capture_timestamp("mds|%d %s" % [i, p.pass_name()])

## Replaces the picture with what [param view] names (see [member debug_view]).
static func _rt_debug(ctx: MDSRenderContext, view: String) -> void:
	var tex := RID()
	var mode := 0
	if view == "luminance":
		tex = ctx.src
		mode = 1
	elif view.begins_with("layer:"):
		tex = ctx.layers.get(StringName(view.trim_prefix("layer:")), RID())
	else:
		var v: Variant = ctx.shared.get(StringName(view.trim_prefix("shared:")))
		if v is Array and not (v as Array).is_empty():
			v = (v as Array)[0]
		if v is RID:
			tex = v
	if not tex.is_valid():
		return
	(ctx.debug as MDSDebugPass).show(ctx, tex, mode)
	ctx.swap()

## Turns the GPU timestamps of an earlier frame into [method get_stats] (on the main thread).
static func _rt_read_stats(ctx: MDSRenderContext) -> void:
	var n := ctx.rd.get_captured_timestamps_count()
	if n <= 0:
		return
	var stats := {}
	var prev := -1
	var start := -1
	for i in n:
		var label := ctx.rd.get_captured_timestamp_name(i)
		if not label.begins_with("mds|"):
			continue
		var t := ctx.rd.get_captured_timestamp_gpu_time(i)
		label = label.trim_prefix("mds|")
		if label == "start":
			start = t
		elif label == "end":
			if start >= 0:
				stats["total"] = (t - start) / 1000.0
		elif prev >= 0:
			stats[label] = (t - prev) / 1000.0
		prev = t
	if stats.is_empty():
		return
	stats["frame"] = ctx.rd.get_captured_timestamps_frame()
	if ctx.stats_ready.is_valid():
		ctx.stats_ready.call_deferred(stats)

## Frees the GPU state on the render thread.
static func _release_gpu(ctx: MDSRenderContext, passes: Array) -> void:
	if ctx == null:
		return
	ctx.output_ready = Callable()
	RenderingServer.call_on_render_thread(func() -> void:
		if ctx.rd == null:
			return
		ctx.blit.cleanup(ctx)
		ctx.debug.cleanup(ctx)
		for pass_res: MDSRenderPass in passes:
			pass_res.cleanup(ctx)
		ctx.free_all()
		ctx.rd = null)
