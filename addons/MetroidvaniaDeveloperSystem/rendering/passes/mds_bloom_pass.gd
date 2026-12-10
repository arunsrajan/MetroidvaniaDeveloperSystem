@tool
class_name MDSBloomPass
extends MDSRenderPass
## Glow. With an emissive layer only what is on it glows (sprites on visibility layer 2, see
## [MDSRenderLayers]); without one (or with [member mask_layer] empty) everything brighter than
## [member threshold] does. Worked at half resolution: what glows, blurred, added on top. For a
## stronger glow give an emissive sprite a modulate above 1 (3, 3, 3): HDR layers keep it.

## The layer that says what glows. Empty: a brightness threshold instead.
@export var mask_layer: StringName = &"emissive"
## Without a mask: how bright a color must be to glow (1 = white).
@export_range(0.0, 4.0) var threshold: float = 1.0
@export_range(0.0, 4.0) var intensity: float = 1.2
## How far the glow spreads.
@export_range(0.5, 4.0) var radius: float = 1.5
## Blur rounds: more is softer and wider. Low quality uses one.
@export_range(1, 4) var iterations: int = 2
## Color of the glow.
@export var tint: Color = Color.WHITE

var _h1: RID
var _h2: RID
var _half := Vector2i.ONE

func _get_kernels() -> Dictionary:
	var dir := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/"
	return {&"threshold": dir + "bloom_threshold.glsl",
		&"blur": dir + "blur.glsl", &"combine": dir + "bloom_combine.glsl"}

func on_resize(ctx: MDSRenderContext) -> void:
	ctx.trash(_h1)
	ctx.trash(_h2)
	_half = Vector2i(maxi(ctx.size.x / 2, 1), maxi(ctx.size.y / 2, 1))
	_h1 = ctx.make_texture(_half)
	_h2 = ctx.make_texture(_half)

## Blur rounds at [param quality].
func iterations_at(quality: int) -> int:
	return 1 if quality == MDSPipelineAsset.Quality.LOW else iterations

func execute(ctx: MDSRenderContext) -> void:
	if not _h1.is_valid():
		ctx.copy(ctx.src, ctx.dst)
		return
	var mask: RID = ctx.layers.get(mask_layer, RID()) if mask_layer != &"" else RID()
	var use_mask := mask.is_valid()
	dispatch(ctx, &"threshold",
		[u_tex(0, ctx, ctx.src), u_tex(1, ctx, mask if use_mask else ctx.src), u_img(2, _h1)],
		PackedFloat32Array([_half.x, _half.y, threshold, 1.0 if use_mask else 0.0]), _half)
	for i in iterations_at(ctx.quality):
		var r := radius * (1.0 + i)
		dispatch(ctx, &"blur", [u_tex(0, ctx, _h1), u_img(1, _h2)],
			PackedFloat32Array([_half.x, _half.y, r, 0.0]), _half)
		dispatch(ctx, &"blur", [u_tex(0, ctx, _h2), u_img(1, _h1)],
			PackedFloat32Array([_half.x, _half.y, 0.0, r]), _half)
	dispatch(ctx, &"combine", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, _h1), u_img(2, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, intensity, 0.0, tint.r, tint.g, tint.b, 1.0]), ctx.size)

func cleanup(ctx: MDSRenderContext) -> void:
	ctx.trash(_h1)
	ctx.trash(_h2)
	_h1 = RID()
	_h2 = RID()
	super.cleanup(ctx)
