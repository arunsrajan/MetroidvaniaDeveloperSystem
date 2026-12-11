@tool
class_name MDSAtmospherePass
extends MDSRenderPass
## The air between the camera and the world: height fog that lies low and thins upward, drifts
## with the wind and glows around lights (it catches the bloom and the light buffer), a painted
## sky gradient over the picture, and dust that shows only where light falls ([MDSDustMotes]).
## Put it after the bloom and light shafts, before the grade. Every field blends in a Look
## volume (misty marsh: fog_density 0.6; clear peak: 0).

@export_group("Height fog")
## How thick the fog is at its densest (0 none, 1 opaque).
@export_range(0.0, 1.0) var fog_density: float = 0.25
## World y of the fog's top: below it the fog is at full density, above it thins.
@export var fog_height: float = 0.0
## How fast it thins above [member fog_height] (px; larger: taller fog).
@export_range(1.0, 4000.0) var fog_falloff: float = 200.0
## Fog color at the bottom and at the top (two falloffs above [member fog_height]).
@export var fog_color_low: Color = Color(0.55, 0.62, 0.68)
@export var fog_color_high: Color = Color(0.72, 0.80, 0.86)
## Drifting mist: how much the noise thins and thickens the fog (0 even).
@export_range(0.0, 1.0) var fog_noise: float = 0.5
## Size of the mist's clumps (smaller: bigger clumps).
@export_range(0.0005, 0.05) var noise_scale: float = 0.006
## How fast the mist drifts (px per second).
@export var fog_wind: Vector2 = Vector2(18, 0)
## The fog lit by what glows and the lights around it (0 not at all).
@export_range(0.0, 4.0) var scatter: float = 0.6
## How much of the light buffer's light the fog catches, against the glow's.
@export_range(0.0, 4.0) var light_scatter: float = 0.5
## Fog over the far band, extra (1: twice as thick). Needs an [MDSDepthCompositePass].
@export_range(0.0, 4.0) var far_boost: float = 1.0
## Fog cleared over the near band (1: none in the foreground).
@export_range(0.0, 1.0) var near_clear: float = 0.8
@export_group("Sky gradient")
## Top, middle and bottom of a screen-high color ramp.
@export var sky_top: Color = Color(0.82, 0.88, 1.0)
@export var sky_mid: Color = Color(1.0, 1.0, 1.0)
@export var sky_bottom: Color = Color(1.0, 0.92, 0.82)
## How much the picture is multiplied by the ramp (0 not at all).
@export_range(0.0, 1.0) var sky_multiply: float = 0.0
## How much of the ramp is added (a glow over the whole picture).
@export_range(0.0, 1.0) var sky_add: float = 0.0
@export_group("Dust")
## The layer of dust motes ([MDSRenderLayers.DUST]). Empty: no dust.
@export var dust_layer: StringName = &"dust"
## How bright dust in light is.
@export_range(0.0, 8.0) var dust_gain: float = 1.5
## How much dust shows with no light on it.
@export_range(0.0, 1.0) var dust_base: float = 0.02
## Which copy of the bloom chain lights the fog (larger: wider haloes).
@export_range(0, 7) var glow_mip: int = 3

const FLOATS := 52

var _params: RID

func _get_kernels() -> Dictionary:
	return {&"air": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/atmosphere.glsl"}

func consumes() -> PackedStringArray:
	return PackedStringArray(["band_far", "band_near", "bloom_mips", "light_buffer", "shafts"])

func required_layers() -> Array[MDSLayerDef]:
	if dust_layer == &"":
		return []
	return [MDSLayerDef.make(dust_layer, MDSRenderLayers.DUST, true, true)]

## How thick the fog is at world height [param world_y], before noise and bands (what the shader
## does): [member fog_density] below [member fog_height], thinning exponentially above it.
func fog_at(world_y: float) -> float:
	var h := world_y - fog_height
	return clampf(fog_density * (1.0 if h >= 0.0 else exp(h / maxf(fog_falloff, 1.0))), 0.0, 1.0)

## The parameters for the shader ([constant FLOATS] floats). [param has] says which textures are
## bound: "far", "near", "glow", "light", "shafts", "dust".
func params(size: Vector2i, time: float, screen_to_world: Transform2D, linear: bool, has: Dictionary) -> PackedFloat32Array:
	var v := PackedFloat32Array()
	v.resize(FLOATS)
	var x := screen_to_world
	var vals := [size.x, size.y, time, fog_density, fog_height, fog_falloff, fog_noise, noise_scale,
		fog_wind.x, fog_wind.y, scatter, far_boost, near_clear,
		_f(has, "far"), _f(has, "near"), _f(has, "glow"),
		x.x.x, x.x.y, x.y.x, x.y.y, x.origin.x, x.origin.y, _f(has, "light"), _f(has, "shafts")]
	for i in vals.size():
		v[i] = vals[i]
	var cols := [fog_color_low, fog_color_high, sky_top, sky_mid, sky_bottom]
	for i in cols.size():
		var c: Color = cols[i]
		if linear and i < 2:
			c = c.srgb_to_linear() # fog colors are colors; the sky ramp is a multiplier
		v[24 + i * 4] = c.r
		v[25 + i * 4] = c.g
		v[26 + i * 4] = c.b
		v[27 + i * 4] = 1.0
	v[44] = sky_multiply
	v[45] = sky_add
	v[46] = dust_gain
	v[47] = dust_base
	v[48] = _f(has, "dust")
	v[49] = light_scatter
	return v

static func _f(has: Dictionary, k: String) -> float:
	return 1.0 if has.get(k, false) else 0.0

func on_resize(ctx: MDSRenderContext) -> void:
	if not _params.is_valid():
		_params = ctx.make_buffer(FLOATS * 4)

func execute(ctx: MDSRenderContext) -> void:
	if not _params.is_valid():
		ctx.copy(ctx.src, ctx.dst)
		return
	var tex := {}
	for k: String in ["band_far", "band_near", "light_buffer", "shafts"]:
		var v: Variant = ctx.shared.get(StringName(k), RID())
		if v is RID and (v as RID).is_valid():
			tex[k] = v
	var mips: Array = ctx.shared.get(&"bloom_mips", [])
	if not mips.is_empty():
		tex["glow"] = mips[clampi(glow_mip, 0, mips.size() - 1)]
	var dust: RID = ctx.layers.get(dust_layer, RID()) if dust_layer != &"" and dust_gain > 0.0 else RID()
	if dust.is_valid():
		tex["dust"] = dust
	var has := {"far": tex.has("band_far"), "near": tex.has("band_near"), "glow": tex.has("glow"),
		"light": tex.has("light_buffer"), "shafts": tex.has("shafts"), "dust": tex.has("dust")}
	var s2w: Transform2D = ctx.globals.get(&"screen_to_world", Transform2D.IDENTITY)
	ctx.update_buffer(_params, params(ctx.size, float(ctx.globals.get(&"time", 0.0)), s2w, ctx.linear, has))
	var none := ctx.src # bound where a texture is missing (the shader doesn't read it then)
	dispatch(ctx, &"air", [u_tex(0, ctx, ctx.src), u_img(1, ctx.dst),
			u_tex(2, ctx, tex.get("band_far", none)), u_tex(3, ctx, tex.get("band_near", none)),
			u_tex(4, ctx, tex.get("glow", none)), u_tex(5, ctx, tex.get("light_buffer", none)),
			u_tex(6, ctx, tex.get("shafts", none)), u_tex(7, ctx, tex.get("dust", none)),
			u_buf(8, _params)], PackedFloat32Array([ctx.size.x, ctx.size.y]), ctx.size)

func cleanup(ctx: MDSRenderContext) -> void:
	ctx.trash(_params)
	_params = RID()
	super.cleanup(ctx)
