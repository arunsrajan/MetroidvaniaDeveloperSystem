@tool
class_name MDSPixelatePass
extends MDSRenderPass
## Shows the finished picture in big square pixels: a low-resolution look over any art, or a
## retro filter. Goes after the grade pass. With a [MDSPosterizePass] after it, set that one's
## dither cell to the same size.

## The size of a pixel on screen, in screen pixels (1: off).
@export_range(1, 16) var pixel_size: int = 3

func _get_kernels() -> Dictionary:
	return {&"pixelate": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/pixelate.glsl"}

func is_display_space() -> bool:
	return true

func execute(ctx: MDSRenderContext) -> void:
	if pixel_size <= 1:
		ctx.copy(ctx.src, ctx.dst)
		return
	dispatch(ctx, &"pixelate", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, float(pixel_size), 0.0]), ctx.size)
