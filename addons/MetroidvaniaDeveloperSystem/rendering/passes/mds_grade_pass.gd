@tool
class_name MDSGradePass
extends MDSRenderPass
## Color grading, the film look: tonemapping, exposure, contrast, saturation, tint, a vignette,
## a color lookup table (LUT), film grain and lens color split. Put it after the other effects
## (only display-space passes like pixelate, posterize and CRT go after it): it turns the linear
## HDR picture into the screen's sRGB.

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
@export_group("Color lookup (LUT)")
## A color lookup table, the way artists grade in Photoshop, Krita or GIMP: a strip of N tiles of
## N x N pixels (256 x 16, 1024 x 32, 4096 x 64). Grade a screenshot with
## rendering/luts/lut_neutral_32.png pasted in, crop the LUT back out, and use it here. Ready-made
## ones are in rendering/luts/. Applied after the other grading.
@export var lut: Texture2D
## How much of the LUT's grade shows (0 none, 1 all of it).
@export_range(0.0, 1.0) var lut_strength: float = 1.0
@export_group("Film")
## Film grain: moving noise, strongest in the mid-tones (0 none; 0.05 subtle, 0.15 old film).
@export_range(0.0, 0.5) var grain: float = 0.0
## Lens color split at the screen's edges (0 none; 0.5 a cheap lens, 2 a broken one).
@export_range(0.0, 3.0) var aberration: float = 0.0

var _warned_lut := false

func stage() -> MDSRenderPass.Stage:
	return Stage.GRADE

func _get_kernels() -> Dictionary:
	return {&"grade": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/grade.glsl"}

## True for a LUT strip's size: N tiles of N x N, so width = height x height.
static func is_lut_size(w: int, h: int) -> bool:
	return h >= 2 and w == h * h

func gather(globals: Dictionary) -> void:
	if lut and lut_strength > 0.0 and not is_lut_size(lut.get_width(), lut.get_height()) and not _warned_lut:
		_warned_lut = true
		push_warning("MDS-SRP grade: %s is %dx%d, not a LUT strip (N tiles of N x N: 256x16, 1024x32...); it is ignored." % [lut.resource_path, lut.get_width(), lut.get_height()])
	if lut and lut_strength > 0.0:
		globals[global_key("lut")] = rd_texture(lut)

func execute(ctx: MDSRenderContext) -> void:
	var lut_rid: RID = ctx.globals.get(global_key("lut"), RID())
	var has_lut := lut_rid.is_valid() and lut != null and is_lut_size(lut.get_width(), lut.get_height())
	# No LUT: the picture itself is bound in its place (the shader doesn't read it then).
	dispatch(ctx, &"grade", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst), u_tex(2, ctx, lut_rid if has_lut else ctx.src)],
		params(ctx, lut.get_height() if has_lut else 0), ctx.size)

## Its push constants: 20 floats. [param lut_n]: the LUT's tile size (0: no LUT).
func params(ctx: MDSRenderContext, lut_n := 0) -> PackedFloat32Array:
	return PackedFloat32Array([ctx.size.x, ctx.size.y, exposure, contrast,
		tint.r, tint.g, tint.b, saturation,
		vignette, vignette_softness, 1.0 if convert_to_srgb and ctx.linear else 0.0,
		float(tonemap) if ctx.linear else 0.0,
		lut_strength if lut_n > 1 else 0.0, float(lut_n), grain, aberration,
		float(ctx.globals.get(&"time", 0.0)), 0.0, 0.0, 0.0])
