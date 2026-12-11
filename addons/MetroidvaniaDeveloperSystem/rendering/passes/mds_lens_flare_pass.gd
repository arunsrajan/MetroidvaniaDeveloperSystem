@tool
class_name MDSLensFlarePass
extends MDSRenderPass
## Lens flare: ghosts of what glows mirrored through the screen's centre, and a halo ring, with
## colored fringes. Reads the glow an [MDSBloomPass] before it shares ("bloom_mips"; a Wide bloom
## gives the softest ghosts); without one it does nothing. Off at Low quality.

## How bright the flare is (keep it small: 0.05 to 0.3).
@export_range(0.0, 2.0) var intensity: float = 0.15
## Ghosts along the line through the centre.
@export_range(0, 8) var ghosts: int = 4
## How far apart the ghosts are.
@export_range(0.05, 1.0) var spacing: float = 0.35
## Radius of the halo ring (0.5: half the screen).
@export_range(0.0, 1.0) var halo_width: float = 0.45
## How bright the halo is, against the ghosts.
@export_range(0.0, 2.0) var halo: float = 0.5
## Color split at the ghosts' edges.
@export_range(0.0, 0.05) var chromatic: float = 0.006
@export var tint: Color = Color(1.0, 0.9, 0.8)
## Which copy of the bloom chain to mirror (larger: blurrier ghosts).
@export_range(0, 7) var mip: int = 2

func _get_kernels() -> Dictionary:
	return {&"flare": "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/lens_flare.glsl"}

func consumes() -> PackedStringArray:
	return PackedStringArray(["bloom_mips"])

## The glow it mirrors from [param chain] (largest first): [member mip], or the smallest there is.
func pick(chain: Array) -> RID:
	if chain.is_empty():
		return RID()
	return chain[clampi(mip, 0, chain.size() - 1)]

func execute(ctx: MDSRenderContext) -> void:
	var glow := pick(ctx.shared.get(&"bloom_mips", []))
	if not glow.is_valid() or ctx.quality == MDSPipelineAsset.Quality.LOW or intensity <= 0.0:
		ctx.copy(ctx.src, ctx.dst)
		return
	dispatch(ctx, &"flare", [u_tex(0, ctx, ctx.src), u_tex(1, ctx, glow), u_img(2, ctx.dst)],
		PackedFloat32Array([ctx.size.x, ctx.size.y, intensity, ghosts,
			spacing, halo_width, halo, chromatic, tint.r, tint.g, tint.b, 1.0]), ctx.size)
