@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSDistortionMask
extends Node2D
## Bends what is behind it through the running [MDSPipeline] (its [MDSDistortionPass]): heat
## rising over lava, water, or a shockwave ring ([method pulse]). It draws a direction map on the
## distortion layer (visibility layer 3), so it is never seen itself; without a pipeline it draws
## nothing. In the editor it shows as an outline.

enum Mode { HEAT_HAZE, WATER_RIPPLE, SHOCKWAVE }

@export var mode: Mode = Mode.HEAT_HAZE:
	set(v):
		mode = v
		_update()
## The rectangle it covers, from its position (its top-left corner). A shockwave fills it from
## the middle.
@export var size := Vector2(256, 256):
	set(v):
		size = v
		_update()
@export_range(0.0, 1.0) var amount := 1.0:
	set(v):
		amount = v
		_update()
## Scale of the pattern: higher is finer.
@export_range(0.1, 8.0) var frequency := 1.0:
	set(v):
		frequency = v
		_update()
@export_range(0.0, 8.0) var speed := 1.0:
	set(v):
		speed = v
		_update()
## Share of the rectangle its edges fade over.
@export_range(0.0, 0.5) var edge_fade := 0.2:
	set(v):
		edge_fade = v
		_update()
## Shockwave: seconds a [method pulse] takes to spread.
@export_range(0.05, 5.0) var pulse_time := 0.6
## Shockwave: pulse when it enters the tree.
@export var pulse_on_ready := false

static var _shader: Shader
var _quad: Polygon2D
var _mat: ShaderMaterial
var _ring := 1.0
var _pulsing := false

func _ready() -> void:
	visibility_layer = MDSRenderLayers.DISTORTION
	if not _shader:
		_shader = load("res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/distortion_mask.gdshader")
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_quad = Polygon2D.new()
	_quad.material = _mat
	_quad.visibility_layer = MDSRenderLayers.DISTORTION
	add_child(_quad, false, Node.INTERNAL_MODE_BACK)
	MDSRenderLayers.carry_to_parents(self)
	_update()
	if pulse_on_ready and not Engine.is_editor_hint():
		pulse()

## Shockwave: sends a ring out from the middle.
func pulse() -> void:
	_ring = 0.0
	_pulsing = true

func _process(delta: float) -> void:
	if not _quad:
		return
	var pipeline := MDSPipeline.get_active(get_tree()) if not Engine.is_editor_hint() else null
	_quad.visible = pipeline != null and pipeline.is_running() and (mode != Mode.SHOCKWAVE or _pulsing)
	if _pulsing:
		_ring = minf(_ring + delta / pulse_time, 1.0)
		_mat.set_shader_parameter("ring", _ring)
		if _ring >= 1.0:
			_pulsing = false

func _update() -> void:
	if not _mat:
		return
	_quad.polygon = PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	_mat.set_shader_parameter("mode", int(mode))
	_mat.set_shader_parameter("rect_size", size)
	_mat.set_shader_parameter("frequency", frequency)
	_mat.set_shader_parameter("speed", speed)
	_mat.set_shader_parameter("amount", amount)
	_mat.set_shader_parameter("edge_fade", edge_fade)
	_mat.set_shader_parameter("ring", _ring if mode == Mode.SHOCKWAVE else 0.0)
	_quad.visible = false
	queue_redraw()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.4, 0.8, 1.0, 0.7), false, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(6, 18), ["Heat haze", "Water ripple", "Shockwave"][mode], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.4, 0.8, 1.0, 0.9))
