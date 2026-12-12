@tool
class_name MDSGodRayPass
extends MDSRenderPass
## Light shafts through foliage: the emissive layer streaked away from lights. Up to four
## [MDSGodRaySource]s (a sun, lanterns) shine at once, each with its own color; a directional
## one is a sun off the screen. The near band (an [MDSDepthCompositePass] earlier in the Look)
## or an occluder layer blocks the light it covers, so foreground leaves cut the shafts. With no
## source, the pass does nothing. Shares "shafts" (the shafts alone) with later passes.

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
## How much the foreground blocks the light (0 not at all, 1 fully).
@export_range(0.0, 1.0) var occlusion: float = 1.0
## What blocks the light: a shared texture ("band_near", from a depth composite pass) or a
## render layer's name. Empty: nothing.
@export var occluder: StringName = &"band_near"

var _sources: RID
var _shafts: RID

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

func publishes() -> PackedStringArray:
	return PackedStringArray(["shafts"])

func consumes() -> PackedStringArray:
	return PackedStringArray([occluder]) if occluder == &"band_near" else PackedStringArray()

func on_resize(ctx: MDSRenderContext) -> void:
	ctx.trash(_shafts)
	_shafts = ctx.make_texture(ctx.size)
	if not _sources.is_valid():
		_sources = ctx.make_buffer(MDSGodRaySource.MAX * MDSGodRaySource.STRIDE * 4)

## The sources this frame from [param globals]: the pipeline's list, or one set by hand with
## set_global("god_ray_uv", uv) (and "god_ray_strength"). {"data", "count"}.
static func sources_of(globals: Dictionary) -> Dictionary:
	var list: Dictionary = globals.get(&"god_rays", {})
	if int(list.get("count", 0)) > 0:
		return list
	var luv: Vector2 = globals.get(&"god_ray_uv", Vector2(-10, -10))
	if luv.x < -5.0:
		return {"data": PackedFloat32Array(), "count": 0}
	var strength: float = globals.get(&"god_ray_strength", 1.0)
	return {"data": PackedFloat32Array([luv.x, luv.y, 1.0, 1.0, 1.0, strength, 0.0, 0.0]), "count": 1}

## [param data] with each source's color made linear (for an HDR picture).
static func linear_colors(data: PackedFloat32Array, count: int) -> PackedFloat32Array:
	var out := data.duplicate()
	for i in count:
		var o := i * MDSGodRaySource.STRIDE
		var c := Color(out[o + 2], out[o + 3], out[o + 4]).srgb_to_linear()
		out[o + 2] = c.r
		out[o + 3] = c.g
		out[o + 4] = c.b
	return out

func execute(ctx: MDSRenderContext) -> void:
	var from_picture := light_layer == &""
	var light: RID = ctx.src if from_picture else ctx.layers.get(light_layer, RID())
	var list := sources_of(ctx.globals)
	var count := int(list["count"])
	if not light.is_valid() or count == 0 or not _sources.is_valid():
		ctx.copy(ctx.src, ctx.dst)
		return
	ctx.update_buffer(_sources, linear_colors(list["data"], count) if ctx.linear else list["data"])
	var occ: RID = RID()
	if occluder != &"" and occlusion > 0.0:
		var v: Variant = ctx.shared.get(occluder, ctx.layers.get(occluder, RID()))
		if v is RID:
			occ = v
	dispatch(ctx, &"rays", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, light), u_img(2, ctx.dst),
			u_tex(3, ctx, occ if occ.is_valid() else ctx.src), u_buf(4, _sources), u_img(5, _shafts)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, density, decay,
			weight, intensity, samples_at(ctx.quality), threshold,
			tint.r, tint.g, tint.b, 1.0 if from_picture else 0.0,
			count, occlusion, 1.0 if occ.is_valid() else 0.0, 0.0]), ctx.size)
	ctx.shared[&"shafts"] = _shafts

func cleanup(ctx: MDSRenderContext) -> void:
	ctx.trash(_shafts)
	ctx.trash(_sources)
	_shafts = RID()
	_sources = RID()
	super.cleanup(ctx)
