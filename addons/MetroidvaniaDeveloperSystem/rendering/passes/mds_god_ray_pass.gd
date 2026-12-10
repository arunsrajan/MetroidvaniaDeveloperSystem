@tool
class_name MDSGodRayPass
extends MDSRenderPass
## Light shafts through foliage: the emissive layer streaked away from a light. An
## [MDSGodRaySource] at the sun or a lamp sends its screen position each frame (the global
## "god_ray_uv"); with none, the pass does nothing.

## The layer the light comes from. Empty: the picture's parts brighter than
## [member threshold] (a bright sky shining through foliage: the leaves block it).
@export var light_layer: StringName = &"emissive"
## With no light layer: how bright a color must be to shine.
@export_range(0.0, 4.0) var threshold: float = 0.8
## How far the streaks reach (1: to the light).
@export_range(0.0, 2.0) var density: float = 0.9
## How quickly they fade along their length.
@export_range(0.8, 1.0) var decay: float = 0.96
@export_range(0.0, 1.0) var weight: float = 0.035
@export_range(0.0, 4.0) var intensity: float = 1.0
@export var tint: Color = Color(1.0, 0.95, 0.85)
## Samples along each streak at High quality (Medium: two thirds, Low: a third).
@export_range(8, 96) var samples: int = 48

## Samples at [param quality].
func samples_at(quality: int) -> int:
	match quality:
		MDSPipelineAsset.Quality.LOW:
			return maxi(samples / 3, 8)
		MDSPipelineAsset.Quality.MEDIUM:
			return maxi(samples * 2 / 3, 8)
	return samples

func _get_kernels() -> Dictionary:
	return {&"rays": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/god_rays.glsl"}

func execute(ctx: MDSRenderContext) -> void:
	var from_picture := light_layer == &""
	var light: RID = ctx.src if from_picture else ctx.layers.get(light_layer, RID())
	var luv: Vector2 = ctx.globals.get(&"god_ray_uv", Vector2(-10, -10))
	if not light.is_valid() or luv.x < -5.0:
		ctx.copy(ctx.src, ctx.dst)
		return
	var strength: float = ctx.globals.get(&"god_ray_strength", 1.0)
	dispatch(ctx, &"rays", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, light), u_img(2, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, luv.x, luv.y,
			density, decay, weight, intensity * strength,
			tint.r, tint.g, tint.b, samples_at(ctx.quality),
			threshold, 1.0 if from_picture else 0.0, 0.0, 0.0]), ctx.size)
