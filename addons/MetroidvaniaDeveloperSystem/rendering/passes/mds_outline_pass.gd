@tool
class_name MDSOutlinePass
extends MDSRenderPass
## Draws a line around everything on the outline render layer (bit 4): the player, enemies and
## pickups stand out from busy backgrounds, a storybook or cel-shaded look. Mark them with
## Scenes > Rendering > Selection: outlined (or [method MDSRenderLayers.mark_outline]). The Look
## gets the outline layer by itself. Goes after the grade pass, so the color is exact.

## The layer read: what the line goes around ("actor": the player, enemies and NPCs the pipeline
## puts on the Actor layer, the same as rim light).
@export var mask_layer: StringName = &"outline"
@export var color: Color = Color(0.05, 0.04, 0.06)
## Line width in screen pixels.
@export_range(0.5, 8.0, 0.5) var width: float = 2.0
## Soft edge (0 a hard line, 1 soft).
@export_range(0.0, 1.0) var softness: float = 0.3

func _get_kernels() -> Dictionary:
	return {&"outline": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/outline.glsl"}

func is_display_space() -> bool:
	return true

func required_layers() -> Array[MDSLayerDef]:
	return [MDSLayerDef.make(mask_layer, MDSRenderLayers.ACTOR if mask_layer == &"actor" else MDSRenderLayers.OUTLINE, true, false)]

func execute(ctx: MDSRenderContext) -> void:
	var mask: RID = ctx.layers.get(mask_layer, RID())
	if not mask.is_valid() or color.a <= 0.0:
		ctx.copy(ctx.src, ctx.dst)
		return
	dispatch(ctx, &"outline", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, mask), u_img(2, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, width, softness, color.r, color.g, color.b, color.a]), ctx.size)
