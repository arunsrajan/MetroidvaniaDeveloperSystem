@tool
class_name MDSPosterizePass
extends MDSRenderPass
## Fewer colors: each channel cut to [member levels] steps, or every pixel turned into the
## nearest color of a [member palette], with ordered dithering between colors. A handheld
## console's greens, a 16-color computer, a comic's flat inks. Goes after the grade pass.

## Steps per color channel when there is no palette (2-32).
@export_range(2, 32) var levels: int = 6
## A row of colors to use (an image W x 1, up to 64 colors; rendering/palettes/ has some).
## Empty: [member levels] steps per channel.
@export var palette: Texture2D
## Ordered dithering between colors (0 none, 1 full): smooth gradients with few colors.
@export_range(0.0, 1.0) var dither: float = 0.5
## Dither cell size in screen pixels: the pixel size of an [MDSPixelatePass] before it.
@export_range(1, 16) var dither_cell: int = 1
## How much of the effect shows (0 none, 1 all).
@export_range(0.0, 1.0) var strength: float = 1.0

func _get_kernels() -> Dictionary:
	return {&"posterize": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/posterize.glsl"}

func is_display_space() -> bool:
	return true

func gather(globals: Dictionary) -> void:
	if palette:
		globals[global_key("palette")] = rd_texture(palette)

## The number of palette colors used (0: no palette).
func palette_colors() -> int:
	return mini(palette.get_width(), 64) if palette else 0

func execute(ctx: MDSRenderContext) -> void:
	var pal: RID = ctx.globals.get(global_key("palette"), RID())
	var colors := palette_colors() if pal.is_valid() else 0
	dispatch(ctx, &"posterize", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst), u_tex(2, ctx, pal if colors > 0 else ctx.src)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, float(levels), float(colors), dither, float(dither_cell), strength, 0.0]), ctx.size)
