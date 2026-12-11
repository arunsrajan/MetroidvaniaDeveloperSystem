@tool
class_name MDSWaterPass
extends MDSRenderPass
## Draws the [MDSWaterSurface]s on the screen (up to [constant MDSWaterSurface.MAX]): reflection,
## refraction, depth tint, caustics, ripples and a glowing surface line. Goes after the
## distortion pass and before the bloom (so the line glows). Without surfaces it does nothing.

## Scales every surface's reflection (0: none in this Look).
@export_range(0.0, 2.0) var reflection: float = 1.0
## Scales every surface's caustics.
@export_range(0.0, 2.0) var caustics: float = 1.0
## Scales every surface's line glow.
@export_range(0.0, 4.0) var surface_glow: float = 1.0

var _buf: RID

func _get_kernels() -> Dictionary:
	return {&"water": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/water.glsl"}

const FLOATS := MDSWaterSurface.MAX * (MDSWaterSurface.STRIDE + MDSWaterSurface.COLS)

## True when the running pipeline's Look draws water ([MDSWater] then leaves it to the pipeline).
static func is_running(tree: SceneTree) -> bool:
	var pl := MDSPipeline.get_active(tree) if tree else null
	var look := pl.get_active_asset() if pl and pl.is_running() else null
	if look == null:
		return false
	for p in look.passes:
		if p is MDSWaterPass and p.enabled:
			return true
	return false

## [param data] (from [method MDSWaterSurface.collect]) with this Look's scales applied and
## colors made linear when [param linear].
func prepare_surfaces(data: PackedFloat32Array, count: int, linear: bool) -> PackedFloat32Array:
	var out := data.duplicate()
	for i in count:
		var o := i * MDSWaterSurface.STRIDE
		out[o + 12] *= reflection
		out[o + 14] *= surface_glow
		out[o + 15] *= caustics
		if linear:
			for at in [4, 8, 20]:
				var c := Color(out[o + at], out[o + at + 1], out[o + at + 2]).srgb_to_linear()
				out[o + at] = c.r
				out[o + at + 1] = c.g
				out[o + at + 2] = c.b
	return out

func on_resize(ctx: MDSRenderContext) -> void:
	if not _buf.is_valid():
		_buf = ctx.make_buffer(FLOATS * 4)

func execute(ctx: MDSRenderContext) -> void:
	var water: Dictionary = ctx.globals.get(&"water", {})
	var count := int(water.get("count", 0))
	if count == 0 or not _buf.is_valid():
		ctx.copy(ctx.src, ctx.dst)
		return
	ctx.update_buffer(_buf, prepare_surfaces(water["data"], count, ctx.linear))
	var x: Transform2D = ctx.globals.get(&"screen_to_world", Transform2D.IDENTITY)
	dispatch(ctx, &"water", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst), u_buf(2, _buf)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, float(ctx.globals.get(&"time", 0.0)), count,
			x.x.x, x.x.y, x.y.x, x.y.y, x.origin.x, x.origin.y, 0.0, 0.0]), ctx.size)

func cleanup(ctx: MDSRenderContext) -> void:
	ctx.trash(_buf)
	_buf = RID()
	super.cleanup(ctx)
