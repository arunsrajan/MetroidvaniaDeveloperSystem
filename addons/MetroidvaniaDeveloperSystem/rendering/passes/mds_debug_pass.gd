@tool
class_name MDSDebugPass
extends MDSRenderPass
## Draws a debug view in place of the picture ([member MDSPipeline.debug_view]): a render layer
## or a texture a pass shared (over a dark checkerboard, so transparent parts show), or the
## picture's brightness as a heat map. [MDSPipeline] runs it itself; it isn't listed in a Look.

func _get_kernels() -> Dictionary:
	return {&"debug": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/debug.glsl"}

## Draws [param tex] into [member MDSRenderContext.dst]. [param mode]: 0 the texture, 1 heat map.
func show(ctx: MDSRenderContext, tex: RID, mode: int) -> void:
	dispatch(ctx, &"debug", [u_tex(0, ctx, tex), u_img(1, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, float(mode), 1.0 if ctx.linear else 0.0]), ctx.size)
