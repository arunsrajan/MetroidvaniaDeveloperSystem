@tool
class_name MDSRimLightPass
extends MDSRenderPass
## Rim light: a bright line along the edges of the player, enemies and NPCs (the Actor render
## layer, bit 9) on the side the light comes from, so characters stand out from painted
## backgrounds. The direction comes from the light buffer of an earlier [MDSLightPass] (lights to
## the left light the left edge) and [member key_direction]; [member backlight] adds a glow all
## round a character standing darker than what is behind it (against a bright sky).
##
## The [MDSPipeline] puts the members of its [member MDSPipeline.actor_groups] on the Actor layer.
## Goes after the light pass.

## Line width in screen pixels.
@export_range(0.5, 12.0, 0.5) var width := 2.5
@export_range(0.0, 8.0, 0.01) var intensity := 1.2
## Tints the rim (multiplies the lights' color).
@export var color := Color(1.0, 0.95, 0.85)
## The rim takes the color of the lights near it (else white, tinted).
@export var color_from_lights := true
## A light from a fixed direction (screen: x right, y down), like a low sun: (-1, -0.3) lights
## the left edges from a little above.
@export var key_direction := Vector2(-0.7, -0.7)
## How strong the key light is (0: lights only).
@export_range(0.0, 4.0, 0.01) var key_strength := 0.35
## A glow all round a character darker than what is behind it.
@export_range(0.0, 4.0, 0.01) var backlight := 0.8
## How far apart the light buffer is read to find which way the light falls, in pixels.
@export_range(4.0, 128.0, 1.0) var light_reach := 24.0
## The layer read: what gets a rim.
@export var actor_layer: StringName = &"actor"

func stage() -> MDSRenderPass.Stage:
	return Stage.COMPOSITE

func consumes() -> PackedStringArray:
	return PackedStringArray(["light_buffer"])

func required_layers() -> Array[MDSLayerDef]:
	return [MDSLayerDef.make(actor_layer, MDSRenderLayers.ACTOR, true, false)]

func _get_kernels() -> Dictionary:
	return {&"rim": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/rim.glsl"}

func execute(ctx: MDSRenderContext) -> void:
	var mask: RID = ctx.layers.get(actor_layer, RID())
	if not mask.is_valid() or intensity <= 0.0:
		ctx.copy(ctx.src, ctx.dst)
		return
	var light: RID = ctx.shared.get(&"light_buffer", RID())
	dispatch(ctx, &"rim", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, mask), u_tex(2, ctx, light if light.is_valid() else mask), u_img(3, ctx.dst)],
		params(ctx, light.is_valid()), ctx.size)

## Its push constants (16 floats).
func params(ctx: MDSRenderContext, has_light: bool) -> PackedFloat32Array:
	var c := color.srgb_to_linear() if ctx.linear else color
	var k := key_direction.normalized() if key_direction.length() > 0.0 else Vector2.ZERO
	return PackedFloat32Array([ctx.size.x, ctx.size.y, width, intensity,
		c.r, c.g, c.b, 1.0 if color_from_lights else 0.0,
		k.x, k.y, key_strength, 1.0 if has_light else 0.0,
		backlight, light_reach, 0.0, 0.0])
