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
	"default": "Distortion, glow, light shafts and a soft grade: a balanced start",
	"spirit_forest": "Luminous forest: strong cyan glow, warm light shafts, cool and saturated",
	"ember_depths": "Volcanic: orange glow, heat bending the air, warm and contrasty",
	"moonlit_caves": "Night caves: dim, blue, soft glow, heavy vignette",
	"sunken_ruins": "Underwater: rippling water with split colors, teal, soft glow",
	"haunted_crypt": "Dread: washed-out greens, hard contrast, dark corners",
	"crisp_pixels": "Pixel art: grade only, no blur, punchy colors",
}

## The .tres path of Look [param id].
static func path_of(id: String) -> String:
	return DIR + id + ".tres"

## True when [param value] (a Look field) is one of [constant LOOKS].
static func is_id(value: String) -> bool:
	return LOOKS.has(value.strip_edges())

## Look [param id] built in code (null: unknown id).
static func build(id: String) -> MDSPipelineAsset:
	if not LOOKS.has(id):
		return null
	var a := MDSPipelineAsset.new()
	a.resource_name = id
	var passes: Array[MDSRenderPass] = []
	var grade := MDSGradePass.new()
	match id:
		"crisp_pixels":
			a.layers = _layers(false, false)
			grade.contrast = 1.1
			grade.saturation = 1.15
			grade.vignette = 0.0
			grade.tint = Color.WHITE
		_:
			a.layers = _layers(true, true)
			var distortion := MDSDistortionPass.new()
			var bloom := MDSBloomPass.new()
			var rays := MDSGodRayPass.new()
			match id:
				"spirit_forest":
					bloom.intensity = 1.6
					bloom.radius = 2.0
					bloom.iterations = 3
					bloom.tint = Color(0.75, 0.95, 1.0)
					rays.intensity = 1.3
					rays.tint = Color(1.0, 0.92, 0.75)
					grade.tint = Color(0.93, 1.0, 1.06)
					grade.saturation = 1.2
					grade.vignette = 0.4
					a.fog_color = Color(0.45, 0.72, 0.85)
				"ember_depths":
					distortion.strength = 0.03
					distortion.aberration = 0.15
					bloom.intensity = 1.4
					bloom.tint = Color(1.0, 0.7, 0.45)
					rays.tint = Color(1.0, 0.6, 0.3)
					grade.tint = Color(1.08, 0.96, 0.86)
					grade.contrast = 1.12
					a.fog_color = Color(0.55, 0.30, 0.22)
				"moonlit_caves":
					bloom.intensity = 1.0
					bloom.tint = Color(0.7, 0.85, 1.0)
					rays.intensity = 0.6
					rays.tint = Color(0.7, 0.8, 1.0)
					grade.exposure = 0.85
					grade.tint = Color(0.86, 0.93, 1.1)
					grade.saturation = 0.85
					grade.vignette = 0.55
					a.fog_color = Color(0.20, 0.26, 0.40)
				"sunken_ruins":
					distortion.strength = 0.012
					distortion.aberration = 0.35
					bloom.tint = Color(0.6, 1.0, 0.95)
					rays.tint = Color(0.7, 1.0, 0.95)
					rays.decay = 0.97
					grade.tint = Color(0.82, 1.0, 1.0)
					grade.saturation = 0.95
					a.fog_color = Color(0.15, 0.40, 0.45)
				"haunted_crypt":
					bloom.intensity = 0.9
					bloom.tint = Color(0.7, 1.0, 0.75)
					rays.intensity = 0.5
					grade.tint = Color(0.92, 1.0, 0.9)
					grade.saturation = 0.55
					grade.contrast = 1.18
					grade.vignette = 0.6
					a.fog_color = Color(0.25, 0.30, 0.25)
			passes.append(distortion)
			passes.append(bloom)
			passes.append(rays)
	passes.append(grade)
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
