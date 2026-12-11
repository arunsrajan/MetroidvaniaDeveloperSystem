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
## A second LUT blended over the first by [member lut_mix]: what a Look volume sets while it
## blends one grade into another (a LUT itself can't be blended by halves).
@export var lut_b: Texture2D
## How much of [member lut_b] shows (0 none, 1 all of it).
@export_range(0.0, 1.0) var lut_mix: float = 0.0
@export_group("Exposure")
## Multiply by the adapted exposure an [MDSExposurePass] earlier in the Look measures (eyes
## getting used to the dark). Without one, nothing changes.
@export var auto_exposure := true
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

func consumes() -> PackedStringArray:
	return PackedStringArray(["exposure"])

func gather(globals: Dictionary) -> void:
	if lut and lut_strength > 0.0 and not is_lut_size(lut.get_width(), lut.get_height()) and not _warned_lut:
		_warned_lut = true
		push_warning("MDS-SRP grade: %s is %dx%d, not a LUT strip (N tiles of N x N: 256x16, 1024x32...); it is ignored." % [lut.resource_path, lut.get_width(), lut.get_height()])
	if lut and lut_strength > 0.0:
		globals[global_key("lut")] = rd_texture(lut)
	if lut_b and lut_mix > 0.0 and is_lut_size(lut_b.get_width(), lut_b.get_height()):
		globals[global_key("lut_b")] = rd_texture(lut_b)

func execute(ctx: MDSRenderContext) -> void:
	var lut_rid: RID = ctx.globals.get(global_key("lut"), RID())
	var has_lut := lut_rid.is_valid() and lut != null and is_lut_size(lut.get_width(), lut.get_height())
	var lut_b_rid: RID = ctx.globals.get(global_key("lut_b"), RID())
	var has_b := lut_b_rid.is_valid() and lut_b != null and lut_mix > 0.0
	var exp_rid: RID = ctx.shared.get(&"exposure", RID()) if auto_exposure else RID()
	# Missing textures: the picture itself is bound in their place (the shader doesn't read it then).
	dispatch(ctx, &"grade", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst), u_tex(2, ctx, lut_rid if has_lut else ctx.src),
		u_tex(3, ctx, lut_b_rid if has_b else ctx.src), u_tex(4, ctx, exp_rid if exp_rid.is_valid() else ctx.src)],
		params(ctx, lut.get_height() if has_lut else 0, lut_b.get_height() if has_b else 0, exp_rid.is_valid()), ctx.size)

## Its push constants: 20 floats. [param lut_n]: the LUT's tile size (0: no LUT); [param lut_b_n]
## the second LUT's; [param auto_exp]: an adapted exposure is bound.
func params(ctx: MDSRenderContext, lut_n := 0, lut_b_n := 0, auto_exp := false) -> PackedFloat32Array:
	# A second LUT with no first: it blends from the ungraded picture at full strength.
	var strength := lut_strength if lut_n > 1 else (lut_strength if lut_b_n > 1 else 0.0)
	return PackedFloat32Array([ctx.size.x, ctx.size.y, exposure, contrast,
		tint.r, tint.g, tint.b, saturation,
		vignette, vignette_softness, 1.0 if convert_to_srgb and ctx.linear else 0.0,
		float(tonemap) if ctx.linear else 0.0,
		strength, float(lut_n), grain, aberration,
		float(ctx.globals.get(&"time", 0.0)), float(lut_b_n), lut_mix if lut_b_n > 1 else 0.0, 1.0 if auto_exp else 0.0])
