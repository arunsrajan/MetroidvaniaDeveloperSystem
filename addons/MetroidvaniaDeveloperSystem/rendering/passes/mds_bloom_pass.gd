@tool
class_name MDSBloomPass
extends MDSRenderPass
## Glow. With an emissive layer only what is on it glows (sprites on visibility layer 2, see
## [MDSRenderLayers]); without one (or with [member mask_layer] empty) everything brighter than
## [member threshold] does. Worked at half resolution: what glows, blurred, added on top. For a
## stronger glow give an emissive sprite a modulate above 1 (3, 3, 3): HDR layers keep it.
##
## [b]Classic[/b] blurs with Gaussians (the original look). [b]Wide[/b] goes down a chain of
## smaller and smaller copies and back up: a soft, wide halo that stays steady as things move,
## for glowing forests and spirit light. Shares "bloom" (the glow) and "bloom_mips" (what glows,
## at half size and then smaller and smaller, largest first; Classic: the half-size glow only)
## with later passes (a lens flare, the atmosphere).

enum Mode { CLASSIC, WIDE }

## Classic: Gaussian blur rounds. Wide: the mip chain ([member scatter], [member mips]).
@export var mode: Mode = Mode.CLASSIC
## The layer that says what glows. Empty: a brightness threshold instead.
@export var mask_layer: StringName = &"emissive"
## Without a mask: how bright a color must be to glow (1 = white).
@export_range(0.0, 4.0) var threshold: float = 1.0
## Without a mask, Wide: how softly the threshold starts (0 a hard edge).
@export_range(0.0, 1.0) var knee: float = 0.0
## No pixel glows brighter than this (stops single bright pixels flickering). 0: no limit.
@export_range(0.0, 64.0) var clamp_max: float = 0.0
@export_range(0.0, 4.0) var intensity: float = 1.2
## Classic: how far the glow spreads.
@export_range(0.5, 4.0) var radius: float = 1.5
## Classic: blur rounds, more is softer and wider. Low quality uses one.
@export_range(1, 4) var iterations: int = 2
## Wide: how far the glow spreads (0 tight round the light, 1 across the screen).
@export_range(0.0, 1.0) var scatter: float = 0.7
## Wide: copies in the chain (each half the last); more reaches further. Low quality uses 4.
@export_range(2, 8) var mips: int = 6
## Wide: streaks sideways like an anamorphic lens (0 none, 1 long streaks).
@export_range(0.0, 1.0) var anamorphic: float = 0.0
## Color of the glow.
@export var tint: Color = Color.WHITE
@export_group("Lens dirt")
## A smudged-glass texture the glow lights up (screen-sized, mostly black). None: no dirt.
@export var lens_dirt: Texture2D
@export_range(0.0, 8.0) var dirt_intensity: float = 2.0

var _h1: RID
var _h2: RID
var _half := Vector2i.ONE
var _down: Array[RID] = [] ## the chain down; [0] is _h1
var _up: Array[RID] = [] ## the chain up; [i] matches _down[i]
var _sizes: Array[Vector2i] = []

func _get_kernels() -> Dictionary:
	var dir := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/"
	return {&"threshold": dir + "bloom_threshold.glsl",
		&"blur": dir + "blur.glsl", &"combine": dir + "bloom_combine.glsl",
		&"down": dir + "bloom_down.glsl", &"up": dir + "bloom_up.glsl"}

func publishes() -> PackedStringArray:
	return PackedStringArray(["bloom", "bloom_mips"])

func gather(globals: Dictionary) -> void:
	if lens_dirt and dirt_intensity > 0.0:
		globals[global_key("dirt")] = rd_texture(lens_dirt)

## Sizes of the Wide chain from half of [param sz]: each half the last, [param count] at most,
## none below 2 x 2.
static func chain_sizes(sz: Vector2i, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := Vector2i(maxi(sz.x / 2, 1), maxi(sz.y / 2, 1))
	out.append(s)
	while out.size() < count:
		s = Vector2i(s.x / 2, s.y / 2)
		if s.x < 2 or s.y < 2:
			break
		out.append(s)
	return out

## Weights of the 13-tap step down (centre, corners x4, edges x4, inner x4): they sum to 1, so
## going down the chain keeps the glow's brightness.
const DOWN_WEIGHTS := [0.125, 0.03125, 0.03125, 0.03125, 0.03125, 0.0625, 0.0625, 0.0625, 0.0625,
	0.125, 0.125, 0.125, 0.125]
## Weights of the 3x3 tent of the step up (sum to 1).
const UP_WEIGHTS := [4.0 / 16.0, 2.0 / 16.0, 2.0 / 16.0, 2.0 / 16.0, 2.0 / 16.0,
	1.0 / 16.0, 1.0 / 16.0, 1.0 / 16.0, 1.0 / 16.0]

## Wide at Ultra quality: the first step down weighs bright specks less (a Karis average), so
## a few bright pixels on moving sprites don't make the glow flicker.
func steady_at(quality: int) -> bool:
	return quality >= MDSPipelineAsset.Quality.ULTRA

## Copies in the Wide chain at [param quality].
func mips_at(quality: int) -> int:
	return mini(mips, 4) if quality == MDSPipelineAsset.Quality.LOW else mips

## Stretch of the Wide chain's taps (x wider, y narrower) for [member anamorphic].
func stretch() -> Vector2:
	return Vector2(1.0 + anamorphic * 3.0, 1.0 - anamorphic * 0.75)

func on_resize(ctx: MDSRenderContext) -> void:
	_free_textures(ctx)
	_half = Vector2i(maxi(ctx.size.x / 2, 1), maxi(ctx.size.y / 2, 1))
	_h1 = ctx.make_texture(_half)
	_h2 = ctx.make_texture(_half)
	_sizes = chain_sizes(ctx.size, 8)
	_down = [_h1]
	_up = [ctx.make_texture(_half)]
	for i in range(1, _sizes.size()):
		_down.append(ctx.make_texture(_sizes[i]))
		_up.append(ctx.make_texture(_sizes[i]))

## Blur rounds at [param quality].
func iterations_at(quality: int) -> int:
	return 1 if quality == MDSPipelineAsset.Quality.LOW else iterations

func execute(ctx: MDSRenderContext) -> void:
	if not _h1.is_valid():
		ctx.copy(ctx.src, ctx.dst)
		return
	var mask: RID = ctx.layers.get(mask_layer, RID()) if mask_layer != &"" else RID()
	var use_mask := mask.is_valid()
	var wide := mode == Mode.WIDE
	dispatch(ctx, &"threshold",
		[u_tex(0, ctx, ctx.src), u_tex(1, ctx, mask if use_mask else ctx.src), u_img(2, _h1)],
		PackedFloat32Array([_half.x, _half.y, threshold, 1.0 if use_mask else 0.0,
			knee if wide else 0.0, clamp_max, 0.0, 0.0]), _half)
	var glow := _h1
	var chain: Array = [_h1]
	if wide:
		glow = _wide(ctx)
		chain = _down.slice(0, mini(mips_at(ctx.quality), _down.size()))
	else:
		for i in iterations_at(ctx.quality):
			var r := radius * (1.0 + i)
			dispatch(ctx, &"blur", [u_tex(0, ctx, _h1), u_img(1, _h2)],
				PackedFloat32Array([_half.x, _half.y, r, 0.0]), _half)
			dispatch(ctx, &"blur", [u_tex(0, ctx, _h2), u_img(1, _h1)],
				PackedFloat32Array([_half.x, _half.y, 0.0, r]), _half)
	ctx.shared[&"bloom"] = glow
	ctx.shared[&"bloom_mips"] = chain
	var dirt: RID = ctx.globals.get(global_key("dirt"), RID()) if lens_dirt and dirt_intensity > 0.0 else RID()
	dispatch(ctx, &"combine", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, glow), u_img(2, ctx.dst),
			u_tex(3, ctx, dirt if dirt.is_valid() else glow)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, intensity, 0.0, tint.r, tint.g, tint.b, 1.0,
			dirt_intensity, 1.0 if dirt.is_valid() else 0.0, 0.0, 0.0]), ctx.size)

## The Wide chain: down from _h1, back up; returns the top of the way up.
func _wide(ctx: MDSRenderContext) -> RID:
	var n := mini(mips_at(ctx.quality), _down.size())
	if n < 2:
		return _h1
	var st := stretch()
	var steady := steady_at(ctx.quality)
	for i in range(1, n):
		var src_sz := _sizes[i - 1]
		dispatch(ctx, &"down", [u_tex(0, ctx, _down[i - 1]), u_img(1, _down[i])],
			PackedFloat32Array([_sizes[i].x, _sizes[i].y, 1.0 / src_sz.x, 1.0 / src_sz.y, st.x, st.y,
				1.0 if steady and i == 1 else 0.0, 0.0]), _sizes[i])
	var low: RID = _down[n - 1]
	for i in range(n - 2, -1, -1):
		var low_sz := _sizes[i + 1]
		dispatch(ctx, &"up", [u_tex(0, ctx, _down[i]), u_tex(1, ctx, low), u_img(2, _up[i])],
			PackedFloat32Array([_sizes[i].x, _sizes[i].y, 1.0 / low_sz.x, 1.0 / low_sz.y, st.x, st.y, scatter]), _sizes[i])
		low = _up[i]
	return _up[0]

func _free_textures(ctx: MDSRenderContext) -> void:
	for t in _down:
		if t != _h1:
			ctx.trash(t)
	for t in _up:
		ctx.trash(t)
	ctx.trash(_h1)
	ctx.trash(_h2)
	_down.clear()
	_up.clear()
	_h1 = RID()
	_h2 = RID()

func cleanup(ctx: MDSRenderContext) -> void:
	_free_textures(ctx)
	super.cleanup(ctx)
