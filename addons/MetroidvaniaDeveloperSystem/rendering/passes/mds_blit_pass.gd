@tool
class_name MDSBlitPass
extends MDSRenderPass
## Copies a layer into a pipeline texture, the start of every frame. [MDSPipeline] runs it
## itself; it isn't listed in an asset's passes.

func _get_kernels() -> Dictionary:
	return {&"blit": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/blit.glsl"}

## Copies [param from] into [param to]; with a valid [param background], the layer goes over it.
func run(ctx: MDSRenderContext, from: RID, to: RID, background := RID(), background_srgb := false) -> void:
	var use_bg := background.is_valid()
	dispatch(ctx, &"blit", [u_tex(0, ctx, from), u_tex(1, ctx, background if use_bg else from), u_img(2, to)],
		params(ctx.size, use_bg, use_bg and background_srgb and ctx.linear), ctx.size)

static func params(size: Vector2i, use_bg: bool, bg_to_linear: bool) -> PackedFloat32Array:
	return PackedFloat32Array([size.x, size.y, 1.0 if use_bg else 0.0, 1.0 if bg_to_linear else 0.0])
