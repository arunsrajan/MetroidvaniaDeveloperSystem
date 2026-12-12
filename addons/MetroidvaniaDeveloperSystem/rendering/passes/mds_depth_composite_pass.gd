@tool
class_name MDSDepthCompositePass
extends MDSRenderPass
## Depth of field for a layered 2D world. The far background (render layer Far, bit 5) and the
## foreground in front of the gameplay (Near, bit 6) are drawn apart from the world, blurred, and
## put back together back to front: soft, hazy distance; sharp gameplay; dark, out-of-focus
## foreground framing. Put [MDSDepthLayer]s and parallax layers in a band (their Band setting, or
## Scenes > Rendering > Selection: far / near band). The first pass of a Look.
##
## A Look with this pass draws the bands apart; a Look without it draws them as part of the world.

@export_group("Far band")
## Blur of the distance, in screen pixels (0: sharp).
@export_range(0.0, 64.0, 0.5) var far_blur := 6.0
## How much the distance fades into the Look's fog color, on top of each layer's own fog.
@export_range(0.0, 1.0, 0.01) var far_fog := 0.15
## How grey the distance turns.
@export_range(0.0, 1.0, 0.01) var far_desaturate := 0.15
@export_group("Near band")
## Blur of the foreground, in screen pixels.
@export_range(0.0, 64.0, 0.5) var near_blur := 10.0
## How far the foreground darkens toward [member silhouette_color] (1: a flat silhouette).
@export_range(0.0, 1.0, 0.01) var near_silhouette := 0.6
@export var silhouette_color := Color(0.02, 0.025, 0.035)
@export_range(0.0, 1.0, 0.01) var near_desaturate := 0.3
@export_group("Focus")
## Blur grows as the camera zooms in (a close-up has a shallower focus).
@export var focus_follows_zoom := false

var _far: Array[RID] = [] ## half-size ping-pong
var _near: Array[RID] = []
var _half := Vector2i.ONE

const FAR_LAYER := &"band_far"
const NEAR_LAYER := &"band_near"

func stage() -> MDSRenderPass.Stage:
	return Stage.COMPOSITE

func required_layers() -> Array[MDSLayerDef]:
	return [MDSLayerDef.make(FAR_LAYER, MDSRenderLayers.FAR, true, true),
		MDSLayerDef.make(NEAR_LAYER, MDSRenderLayers.NEAR, true, true)]

func publishes() -> PackedStringArray:
	return PackedStringArray(["band_far", "band_near"])

func _get_kernels() -> Dictionary:
	var dir := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/"
	return {&"resample": dir + "resample.glsl", &"blur": dir + "blur_rgba.glsl", &"composite": dir + "band_composite.glsl"}

func on_resize(ctx: MDSRenderContext) -> void:
	for r in _far + _near:
		ctx.trash(r)
	_half = ctx.scaled_size(0.5)
	_far = [ctx.make_texture(_half), ctx.make_texture(_half)]
	_near = [ctx.make_texture(_half), ctx.make_texture(_half)]

## Blur rounds at [param quality] for a blur of [param px] screen pixels.
static func rounds_at(px: float, quality: int) -> int:
	if px < 0.5:
		return 0
	return 1 if quality == MDSPipelineAsset.Quality.LOW else (2 if px <= 24.0 else 3)

## [param px] scaled by the camera zoom when the focus follows it.
func blur_px(px: float, zoom: float) -> float:
	return px * clampf(zoom, 0.25, 4.0) if focus_follows_zoom else px

func execute(ctx: MDSRenderContext) -> void:
	var world: RID = ctx.layers.get(&"world", RID())
	if not world.is_valid() or _far.is_empty():
		ctx.copy(ctx.src, ctx.dst)
		return
	var zoom := float(ctx.globals.get(&"zoom", 1.0))
	var far := _blurred(ctx, ctx.layers.get(FAR_LAYER, RID()), _far, blur_px(far_blur, zoom))
	var near := _blurred(ctx, ctx.layers.get(NEAR_LAYER, RID()), _near, blur_px(near_blur, zoom))
	ctx.shared[&"band_far"] = far
	ctx.shared[&"band_near"] = near
	var fog: Color = ctx.globals.get(&"fog_color", Color(0.55, 0.70, 0.85))
	if ctx.linear:
		fog = fog.srgb_to_linear()
	var sil := silhouette_color.srgb_to_linear() if ctx.linear else silhouette_color
	var bg := ctx.background
	dispatch(ctx, &"composite", [u_tex(0, ctx, world), u_tex(1, ctx, far if far.is_valid() else world),
		u_tex(2, ctx, near if near.is_valid() else world), u_tex(3, ctx, bg if bg.is_valid() else world), u_img(4, ctx.dst)],
		params(ctx, far.is_valid(), near.is_valid(), fog, sil), ctx.size)

## Its push constants (20 floats).
func params(ctx: MDSRenderContext, has_far: bool, has_near: bool, fog: Color, sil: Color) -> PackedFloat32Array:
	var c := ctx.clear_color
	return PackedFloat32Array([ctx.size.x, ctx.size.y, 1.0 if has_far else 0.0, 1.0 if has_near else 0.0,
		fog.r, fog.g, fog.b, far_fog, sil.r, sil.g, sil.b, near_silhouette,
		c.r, c.g, c.b, 1.0 if ctx.background.is_valid() else 0.0,
		far_desaturate, near_desaturate, 1.0 if ctx.background_srgb and ctx.linear else 0.0, 0.0])

## [param layer] blurred by [param px] screen pixels into [param tex] (half size); the layer itself
## when it needs no blur; invalid without the layer.
func _blurred(ctx: MDSRenderContext, layer: RID, tex: Array[RID], px: float) -> RID:
	if not layer.is_valid():
		return RID()
	var rounds := rounds_at(px, ctx.quality)
	if rounds == 0:
		return layer
	dispatch(ctx, &"resample", [u_tex(0, ctx, layer), u_img(1, tex[0])], PackedFloat32Array([_half.x, _half.y, 0, 0]), _half)
	# Each round reaches 4 taps of step r: px screen pixels in all, spread over the rounds.
	var step := px * 0.5 / 4.0 / sqrt(float(rounds))
	for i in rounds:
		dispatch(ctx, &"blur", [u_tex(0, ctx, tex[0]), u_img(1, tex[1])], PackedFloat32Array([_half.x, _half.y, step, 0.0]), _half)
		dispatch(ctx, &"blur", [u_tex(0, ctx, tex[1]), u_img(1, tex[0])], PackedFloat32Array([_half.x, _half.y, 0.0, step]), _half)
	return tex[0]

func cleanup(ctx: MDSRenderContext) -> void:
	for r in _far + _near:
		ctx.trash(r)
	_far.clear()
	_near.clear()
	super.cleanup(ctx)
