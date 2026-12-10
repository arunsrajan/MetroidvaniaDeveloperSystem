@tool
class_name MDSLooks
extends RefCounted
## Ready-made Looks ([MDSPipelineAsset]s), built in code and saved as .tres in
## rendering/presets/ (tools/srp/make_presets.gd writes them). A Look field takes either a .tres
## path or one of these ids.

const DIR := "res://addons/MetroidvaniaDeveloperSystem/rendering/presets/"
const DEFAULT := "default"
## Id -> description, in menu order.
const LOOKS := {
	"default": "Clean grade with a soft vignette",
}

## The .tres path of Look [param id].
static func path_of(id: String) -> String:
	return DIR + id + ".tres"

## True when [param value] (a Look field) is one of [constant LOOKS].
static func is_id(value: String) -> bool:
	return LOOKS.has(value.strip_edges())

## Look [param id] built in code (null: unknown id).
static func build(id: String) -> MDSPipelineAsset:
	var a := MDSPipelineAsset.new()
	a.resource_name = id
	a.layers = _layers(false, false)
	var passes: Array[MDSRenderPass] = []
	match id:
		"default":
			passes.append(MDSGradePass.new())
		_:
			return null
	a.passes = passes
	return a

## The Look a field names: a Look id, or a path to an MDSPipelineAsset. Null: none, "none", or
## not found.
static func resolve(value: String) -> MDSPipelineAsset:
	value = value.strip_edges()
	if value.is_empty() or value == "none":
		return null
	if is_id(value):
		var p := path_of(value)
		if ResourceLoader.exists(p):
			var r := load(p) as MDSPipelineAsset
			if r:
				return r
		return build(value)
	if ResourceLoader.exists(value):
		return load(value) as MDSPipelineAsset
	return null

static func _layers(emissive: bool, distortion: bool) -> Array[MDSLayerDef]:
	var out: Array[MDSLayerDef] = [MDSLayerDef.make(&"world", MDSRenderLayers.WORLD, false, true)]
	if emissive:
		out.append(MDSLayerDef.make(&"emissive", MDSRenderLayers.EMISSIVE, true, true))
	if distortion:
		out.append(MDSLayerDef.make(&"distortion", MDSRenderLayers.DISTORTION, true, false))
	return out
