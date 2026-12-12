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
var debug: MDSRenderPass ## the pass that draws a debug view
var stats_ready: Callable ## main thread: receives the pass timings (deferred)
## Textures (or Arrays of them) a pass publishes for later passes of the same frame, by name
## ([method MDSRenderPass.publishes]): "bloom", "bloom_mips", "light_buffer", "exposure"...
## Cleared at the start of every frame; a pass reading a missing entry falls back.
var shared: Dictionary = {}
var background: RID ## the backdrop drawn under the world layer this frame (invalid: none)
var background_srgb := true ## [member background] holds sRGB color
var clear_color := Color(0, 0, 0, 1) ## the game's clear color, linear when [member linear]
var delta := 0.0 ## real seconds since the last frame
var _garbage: Array[RID] = []
var _buffer_sizes: Dictionary = {}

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

## A texture passes can sample, write, and copy: 16-bit float RGBA unless [param format] says
## otherwise (DATA_FORMAT_R16_SFLOAT for a mask, R16G16_SFLOAT for two values).
func make_texture(sz: Vector2i, format := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT) -> RID:
	var f := RDTextureFormat.new()
	f.format = format
	f.width = maxi(sz.x, 1)
	f.height = maxi(sz.y, 1)
	f.usage_bits = (RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		| RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT)
	return rd.texture_create(f, RDTextureView.new())

## A storage buffer of [param bytes] bytes (zeros), for lists sent to a shader (lights, water
## surfaces, light sources). Free it with [method trash].
func make_buffer(bytes: int) -> RID:
	var data := PackedByteArray()
	data.resize(maxi(bytes, 16))
	var rid := rd.storage_buffer_create(data.size(), data)
	_buffer_sizes[rid] = data.size()
	return rid

## Writes [param values] at the start of [param buffer] (no more than it holds).
func update_buffer(buffer: RID, values: PackedFloat32Array) -> void:
	if not buffer.is_valid() or values.is_empty():
		return
	var bytes := values.to_byte_array()
	var cap: int = _buffer_sizes.get(buffer, bytes.size())
	if bytes.size() > cap:
		bytes.resize(cap)
	rd.buffer_update(buffer, 0, bytes.size(), bytes)

## [member size] scaled by [param scale] (0.5: half resolution), at least 1 x 1.
func scaled_size(scale: float) -> Vector2i:
	return scaled(size, scale)

static func scaled(sz: Vector2i, scale: float) -> Vector2i:
	return Vector2i(maxi(int(sz.x * scale), 1), maxi(int(sz.y * scale), 1))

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
			_buffer_sizes.erase(rid)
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
