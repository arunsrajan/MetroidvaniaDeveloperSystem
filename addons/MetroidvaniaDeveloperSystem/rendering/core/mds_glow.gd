@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSGlow
extends Node
## Makes the object it is under glow, part by part, through the running [MDSPipeline]: the
## player's eyes and a soft halo around them, an enemy's markings, a boss's aura, glowing plants
## and lamps. Add it under a [Sprite2D], an [AnimatedSprite2D] or a [TileMapLayer] (Scenes >
## Rendering > Selection: glow), or let the Look add it to whole groups
## ([member MDSPipelineAsset.glow_by_group]).
##
## [b]Which parts glow[/b]: a glow mask, a copy of the sprite sheet keeping only the glowing parts
## (eyes, lanterns, runes) and transparent elsewhere, named like the sheet with "_glow" added
## (hero.png and hero_glow.png) or set in [member mask]. Without one, the brightest pixels glow
## ([member MDSGlowProfile.bright_threshold]).
##
## It draws a copy of the object, kept in step every frame (animation frame, flip, position), on
## the emissive layer only, so the object itself stays exactly as painted and only its glowing
## parts bloom; the aura is drawn outside the outline. Without a pipeline (the Compatibility
## renderer, or no Look) it adds a softer glow straight over the picture instead, so a game still
## glows everywhere ([member MDSGlowProfile.fallback]).

## The name the pipeline gives the glows it adds itself (and removes when the Look changes).
const AUTO_NAME := "MDSAutoGlow"
## The group of the glows the pipeline added.
const AUTO_GROUP := &"mds_auto_glow"
const SHADER_PATH := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/glow.gdshader"
const ADD_SHADER_PATH := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/glow_add.gdshader"

enum Mode { OFF, PIPELINE, FALLBACK }

## How it glows. Empty: a plain profile (the brightest pixels, no aura).
@export var profile: MDSGlowProfile
## Which parts glow, painted like the sprite sheet. Empty: the sheet's "_glow" file if there is
## one, else the brightest pixels.
@export var mask: Texture2D
## The object that glows. Empty: the node it is under.
@export var target: NodePath

## True for a glow the pipeline added from the Look's [member MDSPipelineAsset.glow_by_group].
var auto := false

static var _shaders: Array[Shader] = []
static var _mask_cache: Dictionary = {} ## sheet path -> Texture2D (or null)

var _target: CanvasItem
var _proxy: CanvasItem
var _mat: ShaderMaterial
var _light: MDSLight
var _mode := -1
var _phase := 0.0
var _found_mask: Texture2D
var _mask_for: Texture2D
var _tiles_copied := PackedByteArray()
var _tiles_check := 0.0

## A drawing of one frame of a sprite (larger than the frame, for the halo).
class Copy extends Node2D:
	var tex: Texture2D
	var dest := Rect2()
	var src := Rect2()

	func _draw() -> void:
		if tex:
			draw_texture_rect_region(tex, dest, src)

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_target = (get_node_or_null(target) if not target.is_empty() else get_parent()) as CanvasItem
	if not (_target is Sprite2D or _target is AnimatedSprite2D or _target is TileMapLayer):
		push_warning("MDSGlow %s: put it under a Sprite2D, an AnimatedSprite2D or a TileMapLayer." % get_path())
		_target = null
		return
	if not _shaders:
		_shaders = [load(SHADER_PATH) as Shader, load(ADD_SHADER_PATH) as Shader]
	_phase = float(hash(String(_target.name)) % 1000) * 0.00628
	_mat = ShaderMaterial.new()
	_mat.shader = _shaders[0]
	if _target is TileMapLayer:
		var t := TileMapLayer.new()
		t.collision_enabled = false
		t.navigation_enabled = false
		t.occlusion_enabled = false
		_proxy = t
		_copy_tiles()
		(_target as TileMapLayer).changed.connect(_copy_tiles)
	else:
		_proxy = Copy.new()
	_proxy.name = "GlowCopy"
	_proxy.material = _mat
	_proxy.z_as_relative = false
	_proxy.visible = false
	# Under this plain Node the copy is a canvas item of its own: it doesn't need the object's
	# layers, so the object is never put on the emissive layer whole.
	add_child(_proxy, false, Node.INTERNAL_MODE_BACK)
	_sync()

func _exit_tree() -> void:
	if _target is TileMapLayer and is_instance_valid(_target) and (_target as TileMapLayer).changed.is_connected(_copy_tiles):
		(_target as TileMapLayer).changed.disconnect(_copy_tiles)

func _process(delta: float) -> void:
	if _proxy is TileMapLayer:
		# A tile layer says nothing when its cells change: look twice a second.
		_tiles_check -= delta
		if _tiles_check <= 0.0:
			_tiles_check = 0.5
			if (_target as TileMapLayer).tile_map_data != _tiles_copied:
				_copy_tiles()
	_sync()

## The profile in use (a plain one when none is set).
func get_profile() -> MDSGlowProfile:
	if not profile:
		profile = MDSGlowProfile.new()
	return profile

## Applies a changed [member profile] (its light, its layers) on the next frame.
func refresh() -> void:
	_mode = -1

## How it draws now: off, through the pipeline, or straight over the picture.
func get_mode() -> Mode:
	return maxi(_mode, 0) as Mode

## The glow mask in use (set, or found beside the sheet), or null.
func get_mask() -> Texture2D:
	return mask if mask else _found_mask

## The mode it should draw in for [param pipeline_running] and [param p] (pure: tested).
static func mode_for(pipeline_running: bool, p: MDSGlowProfile) -> Mode:
	if pipeline_running:
		return Mode.PIPELINE
	return Mode.FALLBACK if p.fallback else Mode.OFF

## Where [param sheet]'s glow mask goes: "<sheet>_glow.png" beside it ("" for a sheet that isn't
## a file).
static func mask_path(sheet: Texture2D) -> String:
	if sheet == null or sheet.resource_path.is_empty() or sheet.resource_path.contains("::"):
		return ""
	return "%s_glow.png" % sheet.resource_path.get_basename()

## A glow mask to start from: [param src] keeping only the pixels at least [param threshold]
## bright (0: all of it), transparent elsewhere.
static func mask_image(src: Image, threshold: float) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0 or (threshold > 0.0 and maxf(c.r, maxf(c.g, c.b)) < threshold):
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return img

## The sheets [param ci] draws from: a sprite's texture, every frame of an animated sprite, a
## tile layer's atlases (AtlasTextures followed to their sheet).
static func sheets_of(ci: CanvasItem) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var add := func(t: Texture2D) -> void:
		if t is AtlasTexture and (t as AtlasTexture).atlas:
			t = (t as AtlasTexture).atlas
		if t and not out.has(t):
			out.append(t)
	if ci is Sprite2D:
		add.call((ci as Sprite2D).texture)
	elif ci is AnimatedSprite2D and (ci as AnimatedSprite2D).sprite_frames:
		var sf := (ci as AnimatedSprite2D).sprite_frames
		for anim in sf.get_animation_names():
			for i in sf.get_frame_count(anim):
				add.call(sf.get_frame_texture(anim, i))
	elif ci is TileMapLayer and (ci as TileMapLayer).tile_set:
		var ts := (ci as TileMapLayer).tile_set
		for i in ts.get_source_count():
			var s := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
			if s:
				add.call(s.texture)
	return out

## The sheet's glow mask: "<sheet>_glow.png" beside it (or .webp), or null.
static func find_mask(sheet: Texture2D) -> Texture2D:
	if sheet == null or sheet.resource_path.is_empty():
		return null
	var path := sheet.resource_path
	if _mask_cache.has(path):
		return _mask_cache[path]
	var found: Texture2D = null
	for ext in ["png", "webp"]:
		var p := "%s_glow.%s" % [path.get_basename(), ext]
		if ResourceLoader.exists(p):
			found = load(p) as Texture2D
			break
	_mask_cache[path] = found
	return found

## The frame [param ci] draws now: {"texture": the sheet, "src": the frame in it (pixels),
## "dest": where it is drawn, in the object's space, with a negative size where flipped}. Empty
## when it draws nothing. An AtlasTexture is followed to its sheet, so a mask is painted like the
## sheet.
static func frame_of(ci: CanvasItem) -> Dictionary:
	var tex: Texture2D
	var src := Rect2()
	var offset := Vector2.ZERO
	var centered := true
	var flip := Vector2i.ZERO
	if ci is Sprite2D:
		var s := ci as Sprite2D
		tex = s.texture
		if tex == null:
			return {}
		var base := s.region_rect if s.region_enabled else Rect2(Vector2.ZERO, tex.get_size())
		var fs := base.size / Vector2(maxi(s.hframes, 1), maxi(s.vframes, 1))
		src = Rect2(base.position + fs * Vector2(s.frame_coords), fs)
		offset = s.offset
		centered = s.centered
		flip = Vector2i(int(s.flip_h), int(s.flip_v))
	elif ci is AnimatedSprite2D:
		var a := ci as AnimatedSprite2D
		var sf := a.sprite_frames
		if sf == null or not sf.has_animation(a.animation) or a.frame >= sf.get_frame_count(a.animation):
			return {}
		tex = sf.get_frame_texture(a.animation, a.frame)
		if tex == null:
			return {}
		src = Rect2(Vector2.ZERO, tex.get_size())
		offset = a.offset
		centered = a.centered
		flip = Vector2i(int(a.flip_h), int(a.flip_v))
	else:
		return {}
	var size := src.size
	if tex is AtlasTexture and (tex as AtlasTexture).atlas:
		var at := tex as AtlasTexture
		if ci is AnimatedSprite2D:
			src.size = at.region.size
		src.position += at.region.position
		tex = at.atlas
	var dest := Rect2(offset - (size / 2.0 if centered else Vector2.ZERO), size)
	return {"texture": tex, "src": src, "dest": dest, "flip": flip}

## [param frame] grown by [param margin] sheet pixels on every side (room for the halo), flipped
## as the object is: {"src", "dest", "frame_uv"} for drawing it.
static func grown(frame: Dictionary, margin: float) -> Dictionary:
	var tex: Texture2D = frame.texture
	var src: Rect2 = frame.src
	var dest: Rect2 = frame.dest
	var ts := Vector2(tex.get_size())
	var scale := dest.size / src.size if src.size.x > 0.0 and src.size.y > 0.0 else Vector2.ONE
	var uv := Vector4(src.position.x / ts.x, src.position.y / ts.y, src.end.x / ts.x, src.end.y / ts.y)
	src = src.grow(margin)
	dest = dest.grow_individual(margin * scale.x, margin * scale.y, margin * scale.x, margin * scale.y)
	var flip: Vector2i = frame.flip
	if flip.x:
		dest.size.x = -dest.size.x
	if flip.y:
		dest.size.y = -dest.size.y
	return {"src": src, "dest": dest, "frame_uv": uv}

func _sync() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var p := get_profile()
	var pipeline := MDSPipeline.get_active(get_tree())
	var mode := mode_for(pipeline != null and pipeline.is_running(), p)
	if mode != _mode:
		_set_mode(mode, p)
	var shown := mode != Mode.OFF and _target.is_visible_in_tree()
	var sheet: Texture2D
	if shown and _proxy is Copy:
		var copy := _proxy as Copy
		var frame := frame_of(_target)
		shown = not frame.is_empty()
		if shown:
			sheet = frame.texture
			var g := grown(frame, ceilf(p.aura_size) + 1.0 if p.aura > 0.0 else 0.0)
			if copy.tex != sheet or copy.src != g.src or copy.dest != g.dest:
				copy.tex = sheet
				copy.src = g.src
				copy.dest = g.dest
				copy.queue_redraw()
			_mat.set_shader_parameter(&"frame_uv", g.frame_uv)
	elif shown and _proxy is TileMapLayer:
		sheet = _tile_sheet()
	_proxy.visible = shown
	if _light:
		_light.visible = shown
	if not shown:
		return
	var n2 := _target as Node2D
	(_proxy as Node2D).global_transform = n2.global_transform
	_proxy.z_index = clampi(_z_of(_target), RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
	_proxy.texture_filter = _filter_of(_target)
	if sheet != _mask_for:
		_mask_for = sheet
		_found_mask = find_mask(sheet)
	var m := get_mask()
	var tint := _modulate_of(_target)
	var level := p.intensity_at(MDSLights.time_of(get_tree()), _phase) * tint.a
	var fallback := mode == Mode.FALLBACK
	_mat.set_shader_parameter(&"glow_mask", m)
	_mat.set_shader_parameter(&"has_mask", m != null)
	_mat.set_shader_parameter(&"glow_color", p.color)
	_mat.set_shader_parameter(&"strength", p.strength * (p.fallback_strength if fallback else 1.0))
	_mat.set_shader_parameter(&"art_color", p.art_color)
	_mat.set_shader_parameter(&"bright_threshold", p.bright_threshold)
	_mat.set_shader_parameter(&"aura", p.aura * (p.fallback_strength * 3.0 if fallback else 1.0) if _proxy is Copy else 0.0)
	_mat.set_shader_parameter(&"aura_px", p.aura_size)
	_mat.set_shader_parameter(&"intensity", level)
	_mat.set_shader_parameter(&"tint", Color(tint, 1.0))
	_mat.set_shader_parameter(&"additive", fallback)
	if _light:
		var centre := n2.global_transform * ((_proxy as Copy).dest.get_center() if _proxy is Copy else Vector2.ZERO)
		_light.global_position = centre
		_light.radius = p.light_radius
		_light.color = p.color
		_light.energy = p.light_energy * level

func _set_mode(mode: Mode, p: MDSGlowProfile) -> void:
	_mode = mode
	match mode:
		Mode.PIPELINE:
			_mat.shader = _shaders[0]
			_proxy.visibility_layer = MDSRenderLayers.EMISSIVE | (MDSRenderLayers.LIGHT if p.self_lit else 0)
		Mode.FALLBACK:
			_mat.shader = _shaders[1]
			_proxy.visibility_layer = MDSRenderLayers.band_of(_target)
	var want_light := mode == Mode.PIPELINE and p.light_radius > 0.0
	if want_light and not _light:
		_light = MDSLight.new()
		_light.name = "GlowLight"
		_light.counts_for_gameplay = false
		add_child(_light, false, Node.INTERNAL_MODE_BACK)
	elif not want_light and _light:
		_light.queue_free()
		_light = null

func _copy_tiles() -> void:
	var src := _target as TileMapLayer
	var t := _proxy as TileMapLayer
	if src == null or t == null:
		return
	t.tile_set = src.tile_set
	_tiles_copied = src.tile_map_data
	t.tile_map_data = _tiles_copied
	# Scene tiles would make a second copy of their scenes (with their gameplay): leave them out.
	if src.tile_set:
		for cell in t.get_used_cells():
			var source := src.tile_set.get_source(t.get_cell_source_id(cell))
			if not source is TileSetAtlasSource:
				t.erase_cell(cell)

func _tile_sheet() -> Texture2D:
	var ts := (_target as TileMapLayer).tile_set
	if ts == null:
		return null
	for i in ts.get_source_count():
		var s := ts.get_source(ts.get_source_id(i)) as TileSetAtlasSource
		if s and s.texture:
			return s.texture
	return null

static func _z_of(ci: CanvasItem) -> int:
	var z := 0
	var n: Node = ci
	while n is CanvasItem:
		z += (n as CanvasItem).z_index
		if not (n as CanvasItem).z_as_relative:
			break
		n = n.get_parent()
	return z

static func _filter_of(ci: CanvasItem) -> CanvasItem.TextureFilter:
	var n: Node = ci
	while n is CanvasItem:
		if (n as CanvasItem).texture_filter != CanvasItem.TEXTURE_FILTER_PARENT_NODE:
			return (n as CanvasItem).texture_filter
		n = n.get_parent()
	return CanvasItem.TEXTURE_FILTER_PARENT_NODE

static func _modulate_of(ci: CanvasItem) -> Color:
	var c := ci.self_modulate
	var n: Node = ci
	while n is CanvasItem:
		c *= (n as CanvasItem).modulate
		n = n.get_parent()
	return c
