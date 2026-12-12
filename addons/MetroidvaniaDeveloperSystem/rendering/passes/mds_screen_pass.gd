@tool
class_name MDSScreenPass
extends MDSRenderPass
## The pipeline's own last step (not part of a Look): the crossfade between Looks and the
## gameplay screen effects of [MDSScreenEffects]. [MDSPipeline] runs it after the Look's passes.

## Global keys: the crossfade amount (float) and the effects' parameters (PackedFloat32Array of
## [constant MDSScreenEffects.FLOATS], see [method MDSScreenEffects.step]).
const FADE := &"screen_fade"
const FX := &"screen_fx"

func _get_kernels() -> Dictionary:
	return {&"screen": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/screen_fx.glsl"}

## True when there is nothing to do this frame (no crossfade, no effect).
static func is_idle(globals: Dictionary) -> bool:
	if float(globals.get(FADE, 0.0)) > 0.0:
		return false
	var fx: PackedFloat32Array = globals.get(FX, PackedFloat32Array())
	if fx.size() < 10:
		return true
	if fx[3] > 0.0 or fx[7] > 0.0 or fx[8] > 0.0 or fx[9] > 0.0:
		return false
	if fx.size() < MDSScreenEffects.FLOATS:
		return true
	return fx[10] <= 0.0 and fx[11] == 0.0 and fx[14] <= 0.0 and fx[15] <= 0.0 and fx[18] <= 0.0 and fx[19] <= 0.0

## Its push constants for [param globals] (4 + [constant MDSScreenEffects.FLOATS] floats).
static func params(sz: Vector2i, globals: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array([sz.x, sz.y, float(globals.get(FADE, 0.0)), float(globals.get(&"time", 0.0))])
	var fx: PackedFloat32Array = globals.get(FX, PackedFloat32Array())
	fx = fx.duplicate()
	fx.resize(MDSScreenEffects.FLOATS)
	out.append_array(fx)
	return out

func execute(ctx: MDSRenderContext) -> void:
	var from := ctx.fade_from if float(ctx.globals.get(FADE, 0.0)) > 0.0 else ctx.src
	dispatch(ctx, &"screen", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, from), u_img(2, ctx.dst)],
		params(ctx.size, ctx.globals), ctx.size)
