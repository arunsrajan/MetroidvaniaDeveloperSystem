@tool
class_name MDSGradePass
extends MDSRenderPass
## Color grading, the film look: tonemapping, exposure, contrast, saturation, tint and a vignette.
## Keep it LAST in the pass list: it turns the linear HDR picture into the screen's sRGB.

@export_range(0.0, 4.0) var exposure: float = 1.0
@export_range(0.5, 2.0) var contrast: float = 1.05
@export var tint: Color = Color(1.0, 0.98, 0.95)
@export_range(0.0, 2.0) var saturation: float = 1.1
@export_range(0.0, 1.0) var vignette: float = 0.35
@export_range(0.0, 0.5) var vignette_softness: float = 0.3
## Convert to sRGB at the end. Only applies when the world layer is HDR (linear); an LDR world is
## already sRGB. Too dark or washed out: toggle it.
@export var convert_to_srgb: bool = true
enum Tonemap { NONE, SOFT_HIGHLIGHTS, ACES }

## How HDR values above 1 (glows) come back into the screen's range. Soft highlights: colors
## under 0.6 untouched, brighter ones roll off smoothly (keeps the art's darks). ACES: the film
## curve, more contrast, darker shadows. Only applies when the world layer is HDR.
@export var tonemap: Tonemap = Tonemap.SOFT_HIGHLIGHTS

func _get_kernels() -> Dictionary:
	return {&"grade": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/grade.glsl"}

func execute(ctx: MDSRenderContext) -> void:
	dispatch(ctx, &"grade", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst)], params(ctx), ctx.size)

func params(ctx: MDSRenderContext) -> PackedFloat32Array:
	return PackedFloat32Array([ctx.size.x, ctx.size.y, exposure, contrast,
		tint.r, tint.g, tint.b, saturation,
		vignette, vignette_softness, 1.0 if convert_to_srgb and ctx.linear else 0.0,
		float(tonemap) if ctx.linear else 0.0])
