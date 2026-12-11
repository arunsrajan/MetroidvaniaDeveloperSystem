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
## Overrides the Look's quality (a graphics option): 0 the Look's, 1 low, 2 medium, 3 high.
@export_enum("Look's", "Low", "Medium", "High") var quality := 0
## Puts everything drawn on CanvasLayers (HUDs, menus) on the UI layer, and gives the parents of
## emissive and distortion items those bits, as nodes enter the tree.
@export var auto_tag := true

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
## The gameplay screen effects drawn over the picture: see [MDSScreenEffects]
## ([code]MDSScreenEffects.of(node)[/code] finds them from anywhere).
var effects := MDSScreenEffects.new()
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
	_screen = MDSScreenPass.new()
	_screen.prepare()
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

## [member quality] for a setting's text ("low", "medium", "high"; anything else: the Look's).
static func quality_index(text: String) -> int:
	return ["low", "medium", "high"].find(text.strip_edges().to_lower()) + 1

## The quality the passes run at (an [enum MDSPipelineAsset.Quality]).
func get_quality() -> int:
	if quality > 0:
		return quality - 1
	return int(_active.quality) if _active else MDSPipelineAsset.Quality.HIGH

## True while it draws the game (a supported renderer and a Look).
func is_running() -> bool:
	return _started and _active != null

## The running copy of the Look: change its passes' settings here at run time.
func get_active_asset() -> MDSPipelineAsset:
	return _active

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
		vp.disable_3d = true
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

func _screen_size() -> Vector2i:
	return Vector2i(get_viewport().get_visible_rect().size)

func _process(_delta: float) -> void:
	# Effects and fades run in real time (slow motion and hit-stop don't stretch them).
	var now := Time.get_ticks_msec()
	var real := clampf((now - _last_ticks) / 1000.0, 0.0, 0.1) if _last_ticks > 0 else 0.0
	_last_ticks = now
	var fx := effects.step(real)
	if not _started or not _active:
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
			vp.transparent_bg = (world_def != null and world_def.transparent) or _background != null
		rids[layer_name] = RenderingServer.texture_get_rd_texture(vp.get_texture().get_rid())
	var bg := RID()
	if _background:
		bg = RenderingServer.texture_get_rd_texture(_background.get_rid())
	var globals := _persistent.duplicate()
	globals.merge(_globals, true)
	globals[&"time"] = now / 1000.0
	globals[MDSScreenPass.FADE] = fade
	globals[MDSScreenPass.FX] = fx
	_globals.clear()
	var from_passes: Array = _fade_from.passes.duplicate() if _fade_from else []
	for p in _active.passes:
		if p:
			p.gather(globals)
	for p: MDSRenderPass in from_passes:
		if p:
			p.gather(globals)
	RenderingServer.call_on_render_thread(MDSPipeline._rt_render.bind(_ctx, sz, rids, globals, _active.passes.duplicate(),
		from_passes, _screen, bg, _background_srgb, get_quality(), world_def.hdr if world_def else true))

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
	elif ci.visibility_layer & MDSRenderLayers.MASKS:
		MDSRenderLayers.carry_to_parents(ci)

func _exit_tree() -> void:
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

static func _rt_render(ctx: MDSRenderContext, sz: Vector2i, layer_rids: Dictionary, globals: Dictionary,
		passes: Array, from_passes: Array, screen: MDSScreenPass, bg: RID, bg_srgb: bool, quality: int, linear: bool) -> void:
	if ctx.rd == null:
		return
	ctx.collect_garbage()
	if sz != ctx.size:
		ctx.resize(sz)
		for p: MDSRenderPass in passes + from_passes:
			if p.is_set_up():
				p.on_resize(ctx)
	ctx.layers = layer_rids
	ctx.globals = globals
	ctx.quality = quality
	ctx.linear = linear
	var world: RID = layer_rids.get(&"world", RID())
	if not world.is_valid():
		return
	if not from_passes.is_empty():
		# The old Look's picture, for the crossfade.
		_rt_chain(ctx, world, from_passes, bg, bg_srgb)
		ctx.copy(ctx.src, ctx.fade_from)
	_rt_chain(ctx, world, passes, bg, bg_srgb)
	if screen.is_set_up() and not MDSScreenPass.is_idle(globals):
		screen.execute(ctx)
		ctx.swap()
	ctx.copy(ctx.src, ctx.output)
	if ctx.output_ready.is_valid():
		ctx.output_ready.call_deferred(ctx.output)

## The world layer through [param passes]; the result is in [member MDSRenderContext.src].
static func _rt_chain(ctx: MDSRenderContext, world: RID, passes: Array, bg: RID, bg_srgb: bool) -> void:
	(ctx.blit as MDSBlitPass).run(ctx, world, ctx.a, bg, bg_srgb)
	ctx.src = ctx.a
	ctx.dst = ctx.b
	for p: MDSRenderPass in passes:
		if p.enabled and p.is_set_up():
			p.execute(ctx)
			ctx.swap()

## Frees the GPU state on the render thread.
static func _release_gpu(ctx: MDSRenderContext, passes: Array) -> void:
	if ctx == null:
		return
	ctx.output_ready = Callable()
	RenderingServer.call_on_render_thread(func() -> void:
		if ctx.rd == null:
			return
		ctx.blit.cleanup(ctx)
		for pass_res: MDSRenderPass in passes:
			pass_res.cleanup(ctx)
		ctx.free_all()
		ctx.rd = null)
