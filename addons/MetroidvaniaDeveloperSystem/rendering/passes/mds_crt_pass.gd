@tool
class_name MDSCRTPass
extends MDSRenderPass
## An old TV: a curved screen, scanlines, a phosphor mask, darker corners and a faint flicker.
## Goes after the grade pass (and after a pixelate or posterize pass). Flicker and mask are off
## at Low quality.

## How much the screen bulges (0 flat, 0.1 gentle, 0.3 a fishbowl).
@export_range(0.0, 0.4) var curvature: float = 0.08
## How dark the gaps between scanlines are (0 none, 1 black).
@export_range(0.0, 1.0) var scanlines: float = 0.45
## Scanline height in screen pixels (match an MDSPixelatePass's pixel size for one line a pixel).
@export_range(1.0, 12.0) var line_height: float = 3.0
## The red, green and blue stripes of the screen (0 none, 1 strong).
@export_range(0.0, 1.0) var phosphor_mask: float = 0.25
## Darker corners.
@export_range(0.0, 1.0) var vignette: float = 0.5
## A faint, fast brightness flicker (0 none).
@export_range(0.0, 1.0) var flicker: float = 0.3
## Brightens the picture to make up for the dark lines.
@export_range(0.5, 2.0) var brightness: float = 1.2

func _get_kernels() -> Dictionary:
	return {&"crt": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/crt.glsl"}

func is_display_space() -> bool:
	return true

func execute(ctx: MDSRenderContext) -> void:
	var low := ctx.quality == MDSPipelineAsset.Quality.LOW
	dispatch(ctx, &"crt", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, curvature, scanlines, line_height, 0.0 if low else phosphor_mask,
			vignette, 0.0 if low else flicker, float(ctx.globals.get(&"time", 0.0)), brightness, 0.0, 0.0]), ctx.size)
