@tool
class_name MDSLightPass
extends MDSRenderPass
## 2D lighting: the world in the Look's ambient light ([member MDSPipelineAsset.ambient_color] x
## [member MDSPipelineAsset.ambient_level]: white at 1 is the art as painted; low in caves and at
## night) brightened by lights: [MDSLight]s (soft round lights, hundreds are cheap), shapes on the
## Light render layer ([MDSLightShape], glowing things marked to light their surroundings), with
## shadows from occluders (render layer 8) for lights that ask for them. Glowing things stay
## bright in the dark. With depth bands, far layers get [member far_light_share] of the light and
## the near foreground [member near_light_share].
##
## Goes after an [MDSDepthCompositePass] (if any), before the HDR effects. Publishes the light
## buffer ("light_buffer") for rim light and lit fog.
##
## Up to 256 lights (64 at Low quality, 128 at Medium): the buffer is cut into 16x16 tiles and each
## pixel only goes through the lights that reach its tile. At Ultra quality shadows are soft
## ([member soft_shadow_size]) and take half again as many samples, and glowing things light what
## is around them ([member bounce_light]).
##
## [b]Normal mapping[/b] ([member normal_mapping]): sprites with an [MDSNormalMap] (or in the
## Look's [member MDSPipelineAsset.normal_groups]) are lit on the side facing each light and darker
## on the far side. At Ultra the light buffer is then full size, for crisp shading.

## How strongly lights light the world.
@export_range(0.0, 8.0, 0.01) var strength := 1.0
## Share of the light the far band gets (with bands).
@export_range(0.0, 1.0, 0.01) var far_light_share := 0.3
## Share the near band gets (0: foreground silhouettes stay dark).
@export_range(0.0, 1.0, 0.01) var near_light_share := 0.0
## The light buffer's size, a share of the screen's (0.5: half, cheaper and softer).
@export_range(0.25, 1.0, 0.25) var resolution_scale := 0.5
## Light shapes are drawn from this render layer. Empty: lights only (no extra layer).
@export var light_layer: StringName = &"light"
## Shadows: the occluder layer read. Empty: no shadows (and no extra layer).
@export var occluder_layer: StringName = &""
## Samples along each shadow ray at High quality (Medium: two thirds; Low: no shadows).
@export_range(4, 64) var shadow_steps := 24
## Lights that cast shadows, at most (the nearest the screen's middle).
@export_range(0, 16) var max_shadowed := 8
## At Ultra quality: how big lights are for soft shadows, in screen pixels (their shadows blur
## more the farther they fall from what casts them). 0: hard shadows at Ultra too.
@export_range(0.0, 64.0, 0.5) var soft_shadow_size := 10.0
## Normal mapping: lights shade sprites by which way their surface faces (the Normal render
## layer, drawn by [MDSNormalMap]s). Off at Low quality.
@export var normal_mapping := false
## The layer the facing is read from.
@export var normal_layer: StringName = &"normal"
## How high lights hang over the picture, in screen pixels: low lights rake across surfaces
## (strong shading), high ones light them more evenly.
@export_range(4.0, 400.0, 1.0) var light_height := 48.0
## How much the facing counts (0: not at all, 1: fully).
@export_range(0.0, 1.0, 0.01) var normal_strength := 1.0
## At Ultra quality: how strongly glowing things (the emissive layer, blurred wide) light what is
## around them, like light bouncing off them. Not stopped by occluders. 0: off.
@export_range(0.0, 4.0, 0.01) var bounce_light := 1.5
## How far bounce light spreads (blur steps, in bounce texels of an eighth of the screen).
@export_range(0.5, 6.0, 0.1) var bounce_spread := 2.0
## Each tile of the buffer goes only through the lights that reach it. Off: every pixel goes
## through every light (slower, the same picture).
@export var tile_culling := true

## Light buffer pixels per side of a tile.
const TILE := 16
## Lights a tile lists, at most (more: the tile goes through every light).
const PER_TILE := 64

var _buf: RID
var _lights: RID
var _tiles: RID
var _tile_grid := Vector2i.ONE
var _size := Vector2i.ONE
var _scale_used := 0.0
var _bounce_size := Vector2i.ONE
var _bounce_a: RID
var _bounce_b: RID

func stage() -> MDSRenderPass.Stage:
	return Stage.COMPOSITE

func publishes() -> PackedStringArray:
	return PackedStringArray(["light_buffer"])

func consumes() -> PackedStringArray:
	return PackedStringArray(["band_near"])

func required_layers() -> Array[MDSLayerDef]:
	var out: Array[MDSLayerDef] = []
	if light_layer != &"":
		out.append(MDSLayerDef.make(light_layer, MDSRenderLayers.LIGHT, true, true))
	if occluder_layer != &"":
		out.append(MDSLayerDef.make(occluder_layer, MDSRenderLayers.OCCLUDER, true, false))
	if normal_mapping and normal_layer != &"":
		out.append(MDSLayerDef.make(normal_layer, MDSRenderLayers.NORMAL, true, false))
	return out

func _get_kernels() -> Dictionary:
	var dir := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/"
	return {&"accum": dir + "light_accum.glsl", &"apply": dir + "light_apply.glsl", &"tiles": dir + "light_tiles.glsl",
		&"blur": dir + "blur_rgba.glsl"}

func setup(ctx: MDSRenderContext) -> void:
	super.setup(ctx)
	_lights = ctx.make_buffer(MDSLights.MAX * MDSLights.STRIDE * 4)

func on_resize(ctx: MDSRenderContext) -> void:
	_make_buffers(ctx, scale_at(ctx.quality))

func _make_buffers(ctx: MDSRenderContext, scale: float) -> void:
	ctx.trash(_buf)
	ctx.trash(_tiles)
	ctx.trash(_bounce_a)
	ctx.trash(_bounce_b)
	_scale_used = scale
	_size = ctx.scaled_size(scale)
	_bounce_size = Vector2i(maxi(_size.x / 4, 1), maxi(_size.y / 4, 1))
	_bounce_a = ctx.make_texture(_bounce_size)
	_bounce_b = ctx.make_texture(_bounce_size)
	_buf = ctx.make_texture(_size)
	_tile_grid = tile_grid(_size)
	_tiles = ctx.make_buffer(_tile_grid.x * _tile_grid.y * (PER_TILE + 1) * 4)

## Tiles across and down a light buffer of [param size].
static func tile_grid(size: Vector2i) -> Vector2i:
	return Vector2i(ceili(size.x / float(TILE)), ceili(size.y / float(TILE)))

## The lights (indices into [param data], in order) that reach tile [param tile] of a light buffer
## of [param size] on a [param screen]-sized screen: what the GPU's tile step lists (an empty
## list with [code]full[/code] true: more than [constant PER_TILE], so every light).
static func tile_lights(data: PackedFloat32Array, count: int, tile: Vector2i, size: Vector2i, screen: Vector2) -> Dictionary:
	var scale := screen / Vector2(size)
	var first := Vector2(tile * TILE)
	var last := Vector2(mini(tile.x * TILE + TILE, size.x), mini(tile.y * TILE + TILE, size.y)) - Vector2.ONE
	var lo := (first + Vector2(0.5, 0.5)) * scale
	var hi := (last + Vector2(0.5, 0.5)) * scale
	var out := PackedInt32Array()
	for i in count:
		var b := i * MDSLights.STRIDE
		var at := Vector2(data[b], data[b + 1])
		if at.clamp(lo, hi).distance_to(at) >= data[b + 2] + 0.5:
			continue
		if out.size() == PER_TILE:
			return {"lights": PackedInt32Array(), "full": true}
		out.append(i)
	return {"lights": out, "full": false}

## The light buffer's size (a share of the screen's) at [param quality]: full size at Ultra with
## normal mapping, else [member resolution_scale].
func scale_at(quality: int) -> float:
	return 1.0 if normal_mapping and quality >= MDSPipelineAsset.Quality.ULTRA else resolution_scale

## Whether normals shade the light at [param quality].
func normals_at(quality: int) -> bool:
	return normal_mapping and quality > MDSPipelineAsset.Quality.LOW

## Bounce light's strength at [param quality] (Ultra only).
func bounce_at(quality: int) -> float:
	return bounce_light if quality >= MDSPipelineAsset.Quality.ULTRA else 0.0

## Soft shadow size at [param quality] (0: hard).
func soft_shadow_at(quality: int) -> float:
	return soft_shadow_size if quality >= MDSPipelineAsset.Quality.ULTRA else 0.0

## Shadow samples at [param quality].
func shadow_steps_at(quality: int) -> int:
	match quality:
		MDSPipelineAsset.Quality.LOW:
			return 0
		MDSPipelineAsset.Quality.MEDIUM:
			return maxi(shadow_steps * 2 / 3, 4)
		MDSPipelineAsset.Quality.ULTRA:
			return mini(shadow_steps * 3 / 2, 96)
	return shadow_steps

## The lights' data with no more than [member max_shadowed] of them casting shadows, their colors
## made linear for an HDR (linear) picture.
func prepare_lights(data: PackedFloat32Array, count: int, linear: bool) -> PackedFloat32Array:
	var out := data.duplicate()
	var left := max_shadowed
	for i in count:
		var base := i * MDSLights.STRIDE
		if linear:
			var c := Color(out[base + 4], out[base + 5], out[base + 6]).srgb_to_linear()
			out[base + 4] = c.r
			out[base + 5] = c.g
			out[base + 6] = c.b
		var k := base + 8
		if out[k] > 0.5:
			if left > 0:
				left -= 1
			else:
				out[k] = 0.0
	return out

func execute(ctx: MDSRenderContext) -> void:
	if _buf.is_valid() and scale_at(ctx.quality) != _scale_used:
		_make_buffers(ctx, scale_at(ctx.quality)) # the quality changed (Auto)
	if not _buf.is_valid():
		ctx.copy(ctx.src, ctx.dst)
		return
	var lights: Dictionary = ctx.globals.get(&"lights", {})
	var count: int = mini(int(lights.get("count", 0)), MDSLights.MAX)
	if count > 0:
		ctx.update_buffer(_lights, prepare_lights(lights["data"], count, ctx.linear))
	var shapes: RID = ctx.layers.get(light_layer, RID()) if light_layer != &"" else RID()
	var occ: RID = ctx.layers.get(occluder_layer, RID()) if occluder_layer != &"" else RID()
	var normals: RID = ctx.layers.get(normal_layer, RID()) if normals_at(ctx.quality) and normal_layer != &"" else RID()
	var emissive_in: RID = ctx.layers.get(&"emissive", RID())
	var bounce := bounce_at(ctx.quality) if emissive_in.is_valid() else 0.0
	if bounce > 0.0:
		var r := bounce_spread
		dispatch(ctx, &"blur", [u_tex(0, ctx, emissive_in), u_img(1, _bounce_a)], PackedFloat32Array([_bounce_size.x, _bounce_size.y, r, 0.0]), _bounce_size)
		dispatch(ctx, &"blur", [u_tex(0, ctx, _bounce_a), u_img(1, _bounce_b)], PackedFloat32Array([_bounce_size.x, _bounce_size.y, 0.0, r]), _bounce_size)
		dispatch(ctx, &"blur", [u_tex(0, ctx, _bounce_b), u_img(1, _bounce_a)], PackedFloat32Array([_bounce_size.x, _bounce_size.y, r * 2.0, 0.0]), _bounce_size)
		dispatch(ctx, &"blur", [u_tex(0, ctx, _bounce_a), u_img(1, _bounce_b)], PackedFloat32Array([_bounce_size.x, _bounce_size.y, 0.0, r * 2.0]), _bounce_size)
	var tiled := tile_culling and count > 0 and _tiles.is_valid()
	if tiled:
		dispatch(ctx, &"tiles", [u_buf(0, _lights), u_buf(1, _tiles)],
			PackedFloat32Array([_tile_grid.x, _tile_grid.y, _size.x, _size.y, ctx.size.x, ctx.size.y, count, 0.0]), _tile_grid)
	dispatch(ctx, &"accum", [u_tex(0, ctx, shapes if shapes.is_valid() else ctx.src), u_tex(1, ctx, occ if occ.is_valid() else ctx.src),
		u_img(2, _buf), u_buf(3, _lights), u_buf(4, _tiles), u_tex(5, ctx, normals if normals.is_valid() else ctx.src),
		u_tex(6, ctx, _bounce_b)],
		PackedFloat32Array([_size.x, _size.y, ctx.size.x, ctx.size.y, count, 1.0 if shapes.is_valid() else 0.0,
			1.0 if occ.is_valid() else 0.0, shadow_steps_at(ctx.quality), soft_shadow_at(ctx.quality),
			_tile_grid.x if tiled else 0.0, 1.0 if normals.is_valid() else 0.0, light_height, normal_strength, bounce,
			0.0, 0.0]), _size)
	ctx.shared[&"light_buffer"] = _buf
	var world: RID = ctx.layers.get(&"world", RID())
	var near: RID = ctx.shared.get(&"band_near", RID())
	if not near.is_valid():
		near = ctx.layers.get(MDSDepthCompositePass.NEAR_LAYER, RID())
	var emissive: RID = ctx.layers.get(&"emissive", RID())
	var has_bands := ctx.layers.has(MDSDepthCompositePass.FAR_LAYER) or ctx.layers.has(MDSDepthCompositePass.NEAR_LAYER)
	dispatch(ctx, &"apply", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, _buf), u_tex(2, ctx, world),
		u_tex(3, ctx, near if near.is_valid() else world), u_tex(4, ctx, emissive if emissive.is_valid() else world), u_img(5, ctx.dst)],
		params(ctx, has_bands, near.is_valid(), emissive.is_valid()), ctx.size)

## The ambient light (rgb, linear when the picture is) from the Look's color and level.
static func ambient_of(globals: Dictionary, linear: bool) -> Color:
	var amb: Color = globals.get(&"ambient", Color(1, 1, 1, 1))
	var c := Color(amb.r, amb.g, amb.b).srgb_to_linear() if linear else Color(amb.r, amb.g, amb.b)
	return Color(c.r * amb.a, c.g * amb.a, c.b * amb.a, amb.a)

## The apply step's push constants (12 floats).
func params(ctx: MDSRenderContext, has_bands: bool, has_near: bool, has_emissive: bool) -> PackedFloat32Array:
	var amb := ambient_of(ctx.globals, ctx.linear)
	return PackedFloat32Array([ctx.size.x, ctx.size.y, strength, 1.0 if has_bands else 0.0,
		amb.r, amb.g, amb.b, amb.a, far_light_share, near_light_share, 1.0 if has_near else 0.0,
		1.0 if has_emissive else 0.0])

func cleanup(ctx: MDSRenderContext) -> void:
	ctx.trash(_buf)
	ctx.trash(_lights)
	ctx.trash(_tiles)
	ctx.trash(_bounce_a)
	ctx.trash(_bounce_b)
	_buf = RID()
	_lights = RID()
	_tiles = RID()
	_bounce_a = RID()
	_bounce_b = RID()
	super.cleanup(ctx)
