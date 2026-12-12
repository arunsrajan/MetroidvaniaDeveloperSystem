@tool
class_name MDSRenderPass
extends Resource
## Base of every MDS-SRP effect. A pass lists its compute kernels ([method _get_kernels]), whose
## shader files are loaded on the main thread ([method prepare]) and made into pipelines on the
## render thread ([method setup]). It makes its own textures when the screen size changes
## ([method on_resize]) and records its GPU work each frame in [method execute], reading
## [member MDSRenderContext.src] and writing [member MDSRenderContext.dst].
##
## To add an effect: extend this, return {"kernel": "res://.../shader.glsl"} from
## [method _get_kernels], and call [method dispatch] in [method execute]. A pass that skips its
## work must still fill dst ([method MDSRenderContext.copy]).

## Where in the chain a pass belongs, in order: [b]COMPOSITE[/b] builds the picture from the
## layers (depth bands, lights, rim light), [b]HDR[/b] works on the linear HDR picture
## (distortion, water, bloom, atmosphere, light shafts), [b]GRADE[/b] turns it into the screen's
## colors, [b]DISPLAY[/b] works on the finished picture (outline, pixelate, posterize, CRT).
enum Stage { COMPOSITE, HDR, GRADE, DISPLAY }

## Off: the pipeline skips it (the picture passes through unchanged).
@export var enabled: bool = true

var _files: Dictionary = {} ## kernel name -> RDShaderFile (main thread)
var _kernels: Dictionary = {} ## kernel name -> {"shader": RID, "pipeline": RID}
var _is_set_up := false

## Override: return { "kernel_name": "res://path/to/shader.glsl" }.
func _get_kernels() -> Dictionary:
	return {}

## MAIN thread, every frame: put what the render thread can't fetch itself (the RD texture of a
## Texture2D, say) into [param globals], under a key of this pass ([method global_key]).
func gather(_globals: Dictionary) -> void:
	pass

## A key of [param what] in the globals that no other pass uses.
func global_key(what: String) -> StringName:
	return StringName("%s_%d" % [what, get_instance_id()])

## The RD texture of [param tex] for the render thread (call in [method gather]). Invalid: none.
static func rd_texture(tex: Texture2D) -> RID:
	return RenderingServer.texture_get_rd_texture(tex.get_rid()) if tex else RID()

## True for passes that work on the finished, graded picture (pixelate, posterize, CRT, outline):
## they go after the grade pass.
func is_display_space() -> bool:
	return false

## Where it goes in the chain ([enum Stage]). By default HDR, or DISPLAY for a display-space pass.
func stage() -> Stage:
	return Stage.DISPLAY if is_display_space() else Stage.HDR

## Names of what it puts in [member MDSRenderContext.shared] for later passes.
func publishes() -> PackedStringArray:
	return PackedStringArray()

## Names of what it reads from [member MDSRenderContext.shared] (it falls back when missing).
## The Look reports a problem when a later pass publishes one of them.
func consumes() -> PackedStringArray:
	return PackedStringArray()

## The pass's class name (its script's), for messages and stats.
func pass_name() -> String:
	var sc := get_script() as Script
	return String(sc.get_global_name()) if sc and sc.get_global_name() != &"" else "MDSRenderPass"

## Render layers this pass needs whatever the Look lists (an outline pass, its outline layer).
func required_layers() -> Array[MDSLayerDef]:
	return []

## MAIN thread: loads the shader files.
func prepare() -> void:
	var k := _get_kernels()
	for kernel_name: StringName in k:
		_files[kernel_name] = load(k[kernel_name])

## RENDER thread, once: compiles the kernels.
func setup(ctx: MDSRenderContext) -> void:
	for kernel_name: StringName in _files:
		var file := _files[kernel_name] as RDShaderFile
		if file == null:
			push_error("MDS-SRP %s: shader file missing" % kernel_name)
			continue
		var spirv: RDShaderSPIRV = file.get_spirv()
		if spirv.compile_error_compute != "":
			push_error("MDS-SRP %s: %s" % [kernel_name, spirv.compile_error_compute])
			continue
		var sh := ctx.rd.shader_create_from_spirv(spirv)
		if not sh.is_valid():
			continue
		_kernels[kernel_name] = {"shader": sh, "pipeline": ctx.rd.compute_pipeline_create(sh)}
	_is_set_up = true

## True once [method setup] ran (the pipeline skips a pass that isn't).
func is_set_up() -> bool:
	return _is_set_up

## RENDER thread: the screen size changed ([member MDSRenderContext.size]).
func on_resize(_ctx: MDSRenderContext) -> void:
	pass

## RENDER thread, every frame.
func execute(_ctx: MDSRenderContext) -> void:
	pass

## RENDER thread: frees what [method setup] and [method on_resize] made.
func cleanup(ctx: MDSRenderContext) -> void:
	for k: Dictionary in _kernels.values():
		if k["shader"].is_valid():
			ctx.rd.free_rid(k["shader"]) # frees its pipeline too
	_kernels.clear()
	_is_set_up = false

# ---------- helpers ----------

## Runs [param kernel] over [param grid] pixels (8x8 groups) with [param uniforms] in set 0 and
## [param params] as push constants (padded to a multiple of 16 bytes).
func dispatch(ctx: MDSRenderContext, kernel: StringName, uniforms: Array[RDUniform],
		params: PackedFloat32Array, grid: Vector2i) -> void:
	if not _kernels.has(kernel):
		return
	var k: Dictionary = _kernels[kernel]
	var rd := ctx.rd
	var uset := UniformSetCacheRD.get_cache(k["shader"], 0, uniforms)
	params = pad_params(params)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, k["pipeline"])
	rd.compute_list_bind_uniform_set(cl, uset, 0)
	rd.compute_list_set_push_constant(cl, params.to_byte_array(), params.size() * 4)
	rd.compute_list_dispatch(cl, ceili(grid.x / 8.0), ceili(grid.y / 8.0), 1)
	rd.compute_list_end()

## [param params] grown with zeros to a multiple of 4 floats (push constants: 16-byte multiple).
static func pad_params(params: PackedFloat32Array) -> PackedFloat32Array:
	var out := params.duplicate()
	while out.size() % 4 != 0:
		out.append(0.0)
	return out

## A sampled texture uniform (layer textures are only ever sampled, never written).
static func u_tex(binding: int, ctx: MDSRenderContext, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(ctx.sampler)
	u.add_id(tex)
	return u

## A storage buffer uniform ([method MDSRenderContext.make_buffer]).
static func u_buf(binding: int, buffer: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u.binding = binding
	u.add_id(buffer)
	return u

## A storage image uniform: only textures the context or a pass made.
static func u_img(binding: int, img: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(img)
	return u
