@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSNormalMap
extends Node
## Gives the object it is under a shape for the lights of an [MDSLightPass] with
## [member MDSLightPass.normal_mapping]: lamps light the side that faces them and leave the far
## side darker, so a sprite looks round instead of flat. Add it under a [Sprite2D], an
## [AnimatedSprite2D] or a [TileMapLayer] (Scenes > Rendering > Selection: normal map), or let the
## Look add it to whole groups ([member MDSPipelineAsset.normal_groups]).
##
## [b]Which way the surface faces[/b]: a normal map painted like the sprite sheet (OpenGL style,
## green up), named like the sheet with "_n" or "_normal" added (hero.png and hero_n.png), or set
## in [member normal_texture]. Without one a sprite's is made from its art: the outline rounded
## off ([member strength]) and the brightness as small bumps ([member detail]). A tile layer needs
## a painted one (its tiles sit side by side in the sheet, so the outline can't be found).
##
## Like [MDSGlow] it draws a copy of the object, kept in step every frame, on the Normal render
## layer only, so the object itself is untouched. Without a pipeline it draws nothing.

## The name the pipeline gives the normal maps it adds itself.
const AUTO_NAME := "MDSAutoNormal"
## The group of the normal maps the pipeline added.
const AUTO_GROUP := &"mds_auto_normal"
const SHADER_PATH := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/normal.gdshader"

## A painted normal map. Empty: the sheet's "_n" or "_normal" file if there is one, else made from
## the art.
@export var normal_texture: Texture2D
## Made from the art: how round the outline looks (0: flat).
@export_range(0.0, 8.0, 0.05) var strength := 2.0
## Made from the art: how far in from the outline it rounds off, in sheet pixels.
@export_range(1, 8) var bevel := 4
## Made from the art: how much its brightness shows as bumps (0: none; 1: dark is low, bright high).
@export_range(0.0, 1.0, 0.01) var detail := 0.3
## The object. Empty: the node it is under.
@export var target: NodePath

## True for one the pipeline added from the Look's [member MDSPipelineAsset.normal_groups].
var auto := false

static var _shader: Shader
static var _map_cache: Dictionary = {} ## sheet path -> Texture2D (or null)

var _target: CanvasItem
var _proxy: CanvasItem
var _mat: ShaderMaterial
var _found: Texture2D
var _found_for: Texture2D
var _tiles_copied := PackedByteArray()
var _tiles_check := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_target = (get_node_or_null(target) if not target.is_empty() else get_parent()) as CanvasItem
	if not (_target is Sprite2D or _target is AnimatedSprite2D or _target is TileMapLayer):
		push_warning("MDSNormalMap %s: put it under a Sprite2D, an AnimatedSprite2D or a TileMapLayer." % get_path())
		_target = null
		return
	if _shader == null:
		_shader = load(SHADER_PATH) as Shader
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	if _target is TileMapLayer:
		var t := TileMapLayer.new()
		t.collision_enabled = false
		t.navigation_enabled = false
		t.occlusion_enabled = false
		_proxy = t
		_copy_tiles()
	else:
		_proxy = MDSGlow.Copy.new()
	_proxy.name = "NormalCopy"
	_proxy.material = _mat
	_proxy.z_as_relative = false
	_proxy.visibility_layer = MDSRenderLayers.NORMAL
	_proxy.visible = false
	# Under this plain Node the copy is a canvas item of its own, on the Normal layer alone.
	add_child(_proxy, false, Node.INTERNAL_MODE_BACK)
	_sync()

func _process(delta: float) -> void:
	if _proxy is TileMapLayer:
		_tiles_check -= delta
		if _tiles_check <= 0.0:
			_tiles_check = 0.5
			if (_target as TileMapLayer).tile_map_data != _tiles_copied:
				_copy_tiles()
	_sync()

## The normal map in use (set, or found beside the sheet), or null (made from the art).
func get_map() -> Texture2D:
	return normal_texture if normal_texture else _found

## True while it draws (a running pipeline and a visible object).
func is_drawing() -> bool:
	return _proxy != null and _proxy.visible

## Where [param sheet]'s normal map is looked for: "<sheet>_n" then "<sheet>_normal", .png or .webp.
static func map_paths(sheet: Texture2D) -> PackedStringArray:
	var out := PackedStringArray()
	if sheet == null or sheet.resource_path.is_empty() or sheet.resource_path.contains("::"):
		return out
	var base := sheet.resource_path.get_basename()
	for suffix in ["_n", "_normal"]:
		for ext in ["png", "webp"]:
			out.append("%s%s.%s" % [base, suffix, ext])
	return out

## The sheet's normal map beside it, or null.
static func find_map(sheet: Texture2D) -> Texture2D:
	if sheet == null or sheet.resource_path.is_empty():
		return null
	var path := sheet.resource_path
	if _map_cache.has(path):
		return _map_cache[path]
	var found: Texture2D = null
	for p in map_paths(sheet):
		if ResourceLoader.exists(p):
			found = load(p) as Texture2D
			break
	_map_cache[path] = found
	return found

## The screen directions of the sheet's x and y for an object with [param xform] drawn
## [param flip]ped: (x.x, x.y, y.x, y.y), each of length 1.
static func basis_of(xform: Transform2D, flip: Vector2i) -> Vector4:
	var x := xform.x.normalized() * (-1.0 if flip.x else 1.0)
	var y := xform.y.normalized() * (-1.0 if flip.y else 1.0)
	return Vector4(x.x, x.y, y.x, y.y)

func _sync() -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var pipeline := MDSPipeline.get_active(get_tree())
	var shown := pipeline != null and pipeline.is_running() and _target.is_visible_in_tree()
	var sheet: Texture2D
	var flip := Vector2i.ZERO
	if shown and _proxy is MDSGlow.Copy:
		var copy := _proxy as MDSGlow.Copy
		var frame := MDSGlow.frame_of(_target)
		shown = not frame.is_empty()
		if shown:
			sheet = frame.texture
			var g := MDSGlow.grown(frame, 0.0)
			if copy.tex != sheet or copy.src != g.src or copy.dest != g.dest:
				copy.tex = sheet
				copy.src = g.src
				copy.dest = g.dest
				copy.queue_redraw()
			_mat.set_shader_parameter(&"frame_uv", g.frame_uv)
			flip = frame.flip
	elif shown and _proxy is TileMapLayer:
		sheet = _tile_sheet()
	_proxy.visible = shown
	if not shown:
		return
	var n2 := _target as Node2D
	(_proxy as Node2D).global_transform = n2.global_transform
	_proxy.z_index = clampi(MDSGlow._z_of(_target), RenderingServer.CANVAS_ITEM_Z_MIN, RenderingServer.CANVAS_ITEM_Z_MAX)
	_proxy.texture_filter = MDSGlow._filter_of(_target)
	if sheet != _found_for:
		_found_for = sheet
		_found = find_map(sheet)
	var m := get_map()
	if m == null and _proxy is TileMapLayer:
		_proxy.visible = false # flat anyway: nothing to draw
		return
	_mat.set_shader_parameter(&"normal_map", m)
	_mat.set_shader_parameter(&"has_map", m != null)
	_mat.set_shader_parameter(&"generate", _proxy is MDSGlow.Copy)
	_mat.set_shader_parameter(&"strength", strength)
	_mat.set_shader_parameter(&"detail", detail)
	_mat.set_shader_parameter(&"bevel", bevel)
	_mat.set_shader_parameter(&"basis", basis_of(n2.global_transform, flip))

func _copy_tiles() -> void:
	var src := _target as TileMapLayer
	var t := _proxy as TileMapLayer
	if src == null or t == null:
		return
	t.tile_set = src.tile_set
	_tiles_copied = src.tile_map_data
	t.tile_map_data = _tiles_copied
	if src.tile_set:
		for cell in t.get_used_cells():
			if not src.tile_set.get_source(t.get_cell_source_id(cell)) is TileSetAtlasSource:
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
