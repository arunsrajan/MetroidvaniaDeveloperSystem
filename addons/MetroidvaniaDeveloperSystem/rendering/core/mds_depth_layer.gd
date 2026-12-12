@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSDepthLayer
extends Parallax2D
## A parallax layer with depth fog: the farther it is ([member depth] 0 near, 1 far), the more it
## fades into the fog color and the greyer it gets, the way distance looks through air. One number
## per layer; the color comes from the running Look ([member MDSPipelineAsset.fog_color]), so a
## new area's Look recolors every layer. Works with or without a pipeline (it is a canvas shader),
## and shows in the editor.
##
## Typical depths: far background 0.6 to 0.8, middle 0.35, the gameplay layer 0, a foreground in
## front of the player below 0 (-0.3). Its CanvasItem children draw with its material (Use Parent
## Material is set on those without one of their own).
##
## With MDS-SRP it is also drawn in a depth band ([member band]): a Look with an
## [MDSDepthCompositePass] blurs the Far band (soft distance) and darkens the Near one (foreground
## silhouettes). Without a pipeline, [member blur] softens the layer's pictures instead.

## Which depth band it is in: Auto from [member depth] (from [constant FAR_DEPTH] Far, below 0
## Near, else the world).
enum Band { AUTO, FAR, WORLD, NEAR }
## Depths from this are in the Far band (Auto).
const FAR_DEPTH := 0.25

## 0: no fog (the gameplay layer). 1: as far as it gets. Below 0: in front of the gameplay.
@export_range(-1.0, 1.0, 0.01) var depth := 0.5:
	set(v):
		depth = v
		_apply()
## The MDS-SRP depth band it is drawn in.
@export var band: Band = Band.AUTO:
	set(v):
		band = v
		_apply_band()
## Softens its pictures (0 sharp), for when there is no pipeline doing depth of field: blurs the
## pictures' own mipmaps (turn on Mipmaps in their import settings).
@export_range(0.0, 6.0, 0.1) var blur := 0.0:
	set(v):
		blur = v
		_apply()
## The most fog a layer at depth 1 gets.
@export_range(0.0, 1.0, 0.01) var max_fog := 0.7:
	set(v):
		max_fog = v
		_apply()
## Take the fog color from the running Look. Off (or no pipeline, and in the editor): use
## [member fog_color].
@export var use_look_fog := true
@export var fog_color := Color(0.55, 0.70, 0.85):
	set(v):
		fog_color = v
		_apply()
## How grey a layer at depth 1 gets (with a Look: its fog_desaturate).
@export_range(0.0, 1.0, 0.01) var desaturate := 0.3:
	set(v):
		desaturate = v
		_apply()
## Also sets [member Parallax2D.scroll_scale] from the depth (1 - depth: far layers move slowly).
@export var scroll_from_depth := false:
	set(v):
		scroll_from_depth = v
		_apply()

static var _shader: Shader
var _mat: ShaderMaterial
var _color := Color(0, 0, 0, 0)
var _desat := -1.0

func _ready() -> void:
	if not _shader:
		_shader = load("res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/layer_fog.gdshader")
	if not (material is ShaderMaterial and (material as ShaderMaterial).shader == _shader):
		_mat = ShaderMaterial.new()
		_mat.shader = _shader
		material = _mat
	else:
		_mat = material
	child_entered_tree.connect(_share_material)
	for c in get_children():
		_share_material(c)
	_apply()
	_apply_band()

## The render-layer bit of its band.
func band_bit() -> int:
	match band:
		Band.FAR:
			return MDSRenderLayers.FAR
		Band.WORLD:
			return MDSRenderLayers.WORLD
		Band.NEAR:
			return MDSRenderLayers.NEAR
	return band_for_depth(depth)

## The band Auto picks at [param p_depth].
static func band_for_depth(p_depth: float) -> int:
	if p_depth >= FAR_DEPTH:
		return MDSRenderLayers.FAR
	if p_depth < 0.0:
		return MDSRenderLayers.NEAR
	return MDSRenderLayers.WORLD

## Puts it and what it holds in its band (in the game only: the editor keeps the layers as saved).
func _apply_band() -> void:
	if is_inside_tree() and not Engine.is_editor_hint():
		MDSRenderLayers.set_band(self, band_bit())

## The fog a layer at [param p_depth] gets with [param p_max_fog]: 0..1.
static func fog_at(p_depth: float, p_max_fog: float) -> float:
	return clampf(p_depth, 0.0, 1.0) * p_max_fog

func _share_material(n: Node) -> void:
	if n is CanvasItem and (n as CanvasItem).material == null:
		(n as CanvasItem).use_parent_material = true
	if n is CanvasItem and n.get_parent() == self and not Engine.is_editor_hint() and is_inside_tree():
		# Added later: in the band too (after its own _ready, which may set its layers).
		MDSRenderLayers.set_band.call_deferred(n, band_bit())
	for c in n.get_children():
		_share_material(c)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not use_look_fog:
		return
	var pipeline := MDSPipeline.get_active(get_tree())
	var look := pipeline.get_active_asset() if pipeline else null
	var c := look.fog_color if look else fog_color
	var d := look.fog_desaturate if look else desaturate
	if c != _color or d != _desat:
		_set_fog(c, d)

func _apply() -> void:
	if blur > 0.0 and texture_filter == TEXTURE_FILTER_PARENT_NODE:
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS # blur reads the pictures' mipmaps
	if scroll_from_depth:
		var s := 1.0 - clampf(depth, 0.0, 0.95)
		scroll_scale = Vector2(s, s)
	if _mat:
		_set_fog(fog_color, desaturate)

func _set_fog(c: Color, d: float) -> void:
	_color = c
	_desat = d
	_mat.set_shader_parameter("fog_color", c)
	_mat.set_shader_parameter("fog_amount", fog_at(depth, max_fog))
	_mat.set_shader_parameter("desaturate", clampf(depth, 0.0, 1.0) * d)
	_mat.set_shader_parameter("blur", blur)

## The fog color in use (for tests and tools).
func get_fog_color() -> Color:
	return _color
