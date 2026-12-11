class_name MDSRenderContext
extends RefCounted
## What the passes of an [MDSPipeline] share on the render thread: the RenderingDevice, a linear
## sampler, the ping-pong textures ([member src] read, [member dst] written), the stable
## [member output] the screen shows, this frame's layer textures and globals. Textures given to
## [method trash] are freed a frame later, so the screen never shows a freed texture.

var rd: RenderingDevice
var size: Vector2i = Vector2i.ZERO
var sampler: RID
var a: RID ## ping
var b: RID ## pong
var output: RID ## stable texture shown on screen
var fade_from: RID ## the old Look's picture while a crossfade runs
var src: RID ## what the current pass reads
var dst: RID ## what the current pass writes
var layers: Dictionary = {} ## StringName -> RD texture RID (this frame)
var globals: Dictionary = {} ## values sent from the main thread (light position, time...)
var quality: int = MDSPipelineAsset.Quality.HIGH
var linear := true ## the world layer holds linear (HDR) color
var output_texture: Texture2DRD ## shows [member output] on screen (set from the main thread)
var blit: MDSRenderPass ## the pass that copies the world layer in
var output_ready: Callable ## main thread: shows the output (deferred)
var _garbage: Array[RID] = []

func _init(p_rd: RenderingDevice) -> void:
	rd = p_rd

## RENDER thread, once: makes the sampler.
func init_gpu() -> void:
	var s := RDSamplerState.new()
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	s.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	sampler = rd.sampler_create(s)

## A 16-bit float RGBA texture passes can sample, write, and copy.
func make_texture(sz: Vector2i) -> RID:
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.width = maxi(sz.x, 1)
	f.height = maxi(sz.y, 1)
	f.usage_bits = (RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		| RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT)
	return rd.texture_create(f, RDTextureView.new())

func resize(sz: Vector2i) -> void:
	trash(a)
	trash(b)
	trash(output)
	trash(fade_from)
	size = sz
	a = make_texture(sz)
	b = make_texture(sz)
	output = make_texture(sz)
	fade_from = make_texture(sz)

## Frees [param rid] next frame.
func trash(rid: RID) -> void:
	if rid.is_valid():
		_garbage.append(rid)

## Frees what was trashed. Called at the START of a frame.
func collect_garbage() -> void:
	for rid in _garbage:
		if rid.is_valid():
			rd.free_rid(rid)
	_garbage.clear()

func swap() -> void:
	var t := src
	src = dst
	dst = t

## Copies [param from] into [param to] (both [member size]): a pass that has nothing to do keeps
## the chain intact with it.
func copy(from: RID, to: RID) -> void:
	rd.texture_copy(from, to, Vector3.ZERO, Vector3.ZERO, Vector3(size.x, size.y, 1), 0, 0, 0, 0)

func free_all() -> void:
	trash(a)
	trash(b)
	trash(output)
	trash(fade_from)
	trash(sampler)
	collect_garbage()
	a = RID()
	b = RID()
	output = RID()
	fade_from = RID()
	sampler = RID()
