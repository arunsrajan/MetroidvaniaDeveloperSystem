@tool
class_name MDSDistortionPass
extends MDSRenderPass
## Bends the picture by the distortion layer (heat haze, water, shockwaves): sprites on visibility
## layer 3 draw a direction map there (red and green: the x and y offset, 0.5 none; alpha: the
## strength). [MDSDistortionMask] draws one for you. The layer must be LDR (hdr off) so 0.5 stays
## 0.5. Put it first, so glow and rays aren't bent twice. Off at Low quality.

@export var mask_layer: StringName = &"distortion"
## How far a full offset moves the picture, as a share of the screen.
@export_range(0.0, 0.1) var strength: float = 0.02
## Splits the colors along the bend (0 none): a glassy, underwater edge.
@export_range(0.0, 1.0) var aberration: float = 0.0

func _get_kernels() -> Dictionary:
	return {&"distort": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/distortion.glsl"}

func execute(ctx: MDSRenderContext) -> void:
	var mask: RID = ctx.layers.get(mask_layer, RID())
	if not mask.is_valid() or ctx.quality == MDSPipelineAsset.Quality.LOW:
		ctx.copy(ctx.src, ctx.dst) # keep the chain intact
		return
	dispatch(ctx, &"distort", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, mask), u_img(2, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, strength, aberration]), ctx.size)
