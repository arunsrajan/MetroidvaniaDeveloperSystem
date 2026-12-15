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
	"storybook": "Picture book: warm graded colors, soft glow, dark outlines around outlined characters",
	"old_film": "Old film: sepia, grain, lens color split, dark corners",
	"retro_crt": "Arcade TV: chunky pixels, scanlines, a curved glass screen, glow",
	"handheld_green": "Handheld console: four greens, dithered, big pixels",
	"luminous_grove": "Painted glowing forest: blurred distance, dark foreground leaves, lamplight, rim light, lit haze",
	"glowshroom_hollow": "Dark cave of glowing fungi: very low light, cyan haze around every glow, eyes adapting",
	"misty_marsh": "Fog lying on the water: thick drifting mist, soft light shafts the reeds cut, muted greens",
	"drowned_sanctum": "Flooded temple: water that mirrors and ripples, caustics, teal light, slow wind",
	"ashen_heights": "Volcanic peaks: ember light, heat haze, orange glowing ash in the air, smudged lens",
	"stormy_ridge": "Storm on the heights: cold and grey, strong gusting wind, fast mist (pair with lightning)",
}
## The painted Looks: built from depth bands, lights, atmosphere and water (see [method _painted]).
const PAINTED := ["luminous_grove", "glowshroom_hollow", "misty_marsh", "drowned_sanctum", "ashen_heights", "stormy_ridge"]
## Ready-made Look overrides ([MDSLookOverride]): id -> description. A Look volume, a room's
## look_override or [MDSLookBlendByFlag] blends one into any Look.
const OVERRIDES := {
	"withered": "Drained: grey, dim, cold, little glow (a region before it is healed)",
	"restored": "Alive again: rich color, warm light, strong glow",
	"nightfall": "Night: dark, blue, dim ambient light",
	"golden_hour": "Low sun: warm, glowing, soft contrast",
}
const OVERRIDE_DIR := "res://addons/MetroidvaniaDeveloperSystem/rendering/presets/overrides/"
## Where the ready-made color lookup tables and palettes are.
const LUT_DIR := "res://addons/MetroidvaniaDeveloperSystem/rendering/luts/"
const PALETTE_DIR := "res://addons/MetroidvaniaDeveloperSystem/rendering/palettes/"

## The .tres path of Look [param id].
## Looks whose player, enemies, bosses and pickups glow ([member MDSPipelineAsset.glow_by_group]).
const GLOWING := ["luminous_grove", "glowshroom_hollow", "spirit_forest"]

## The usual glowing groups: the player, enemies, bosses and pickups, with
## [method MDSGlowProfile.preset]'s profiles.
static func glow_groups() -> Dictionary[StringName, MDSGlowProfile]:
	var out: Dictionary[StringName, MDSGlowProfile] = {}
	for g: String in ["player", "enemy", "boss", "pickup"]:
		out[StringName(g)] = MDSGlowProfile.preset(g)
	return out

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
	var after: Array[MDSRenderPass] = [] ## display-space passes, after the grade
	if id in PAINTED:
		a.layers = _layers(true, true)
		passes.append_array(_painted(id, a, grade))
		passes.append(grade)
		a.passes = passes
		if id in GLOWING:
			a.glow_by_group = glow_groups()
			# Lamps shade the player, enemies and bosses by which way they face.
			for p in a.passes:
				if p is MDSLightPass:
					p.normal_mapping = true
					a.normal_groups = PackedStringArray(["player", "enemy", "boss"])
		return a
	match id:
		"crisp_pixels":
			a.layers = _layers(false, false)
			grade.contrast = 1.1
			grade.saturation = 1.15
			grade.vignette = 0.0
			grade.tint = Color.WHITE
		"storybook":
			a.layers = _layers(true, false)
			var bloom := MDSBloomPass.new()
			bloom.intensity = 0.9
			bloom.tint = Color(1.0, 0.9, 0.75)
			passes.append(bloom)
			grade.lut = load(LUT_DIR + "lut_warm_sunset.png")
			grade.lut_strength = 0.7
			grade.saturation = 1.15
			grade.vignette = 0.3
			var outline := MDSOutlinePass.new()
			outline.color = Color(0.13, 0.08, 0.06)
			outline.width = 2.5
			after.append(outline)
			a.fog_color = Color(0.85, 0.72, 0.55)
		"old_film":
			a.layers = _layers(true, false)
			var bloom := MDSBloomPass.new()
			bloom.intensity = 0.7
			passes.append(bloom)
			grade.lut = load(LUT_DIR + "lut_sepia.png")
			grade.grain = 0.12
			grade.aberration = 0.6
			grade.contrast = 1.1
			grade.vignette = 0.6
			grade.vignette_softness = 0.4
			a.fog_color = Color(0.55, 0.45, 0.35)
			a.fog_desaturate = 0.8
		"retro_crt":
			a.layers = _layers(true, false)
			var bloom := MDSBloomPass.new()
			bloom.intensity = 1.2
			bloom.radius = 1.5
			passes.append(bloom)
			grade.saturation = 1.2
			grade.contrast = 1.08
			grade.vignette = 0.0
			var pix := MDSPixelatePass.new()
			pix.pixel_size = 3
			var crt := MDSCRTPass.new()
			crt.line_height = 3.0
			after.append(pix)
			after.append(crt)
		"handheld_green":
			a.layers = _layers(false, false)
			grade.saturation = 1.0
			grade.contrast = 1.15
			grade.vignette = 0.0
			grade.tint = Color.WHITE
			var pix := MDSPixelatePass.new()
			pix.pixel_size = 4
			var post := MDSPosterizePass.new()
			post.palette = load(PALETTE_DIR + "palette_handheld_green_4.png")
			post.dither = 0.6
			post.dither_cell = 4
			after.append(pix)
			after.append(post)
		_:
			a.layers = _layers(true, true)
			var distortion := MDSDistortionPass.new()
			var bloom := MDSBloomPass.new()
			var rays := MDSGodRayPass.new()
			match id:
				"spirit_forest":
					a.glow_by_group = glow_groups()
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
	passes.append_array(after)
	a.passes = passes
	return a

## The .tres path of override [param id].
static func override_path_of(id: String) -> String:
	return OVERRIDE_DIR + id + ".tres"

## Ready-made override [param id] built in code (null: unknown id).
static func build_override(id: String) -> MDSLookOverride:
	if not OVERRIDES.has(id):
		return null
	var o := MDSLookOverride.new()
	o.resource_name = id
	match id:
		"withered":
			o.set_value("MDSGradePass", "saturation", 0.35)
			o.set_value("MDSGradePass", "tint", Color(0.92, 0.95, 1.0))
			o.set_value("MDSGradePass", "exposure", 0.85)
			o.set_value("MDSGradePass", "contrast", 1.12)
			o.set_value("MDSBloomPass", "intensity", 0.4)
			o.set_value("look", "fog_color", Color(0.45, 0.47, 0.5))
			o.set_value("look", "fog_desaturate", 0.8)
			o.set_value("look", "ambient_level", 0.75)
		"restored":
			o.set_value("MDSGradePass", "saturation", 1.3)
			o.set_value("MDSGradePass", "tint", Color(1.04, 1.0, 0.94))
			o.set_value("MDSGradePass", "exposure", 1.08)
			o.set_value("MDSBloomPass", "intensity", 1.8)
			o.set_value("look", "fog_color", Color(0.55, 0.78, 0.85))
			o.set_value("look", "fog_desaturate", 0.15)
		"nightfall":
			o.set_value("MDSGradePass", "exposure", 0.7)
			o.set_value("MDSGradePass", "tint", Color(0.8, 0.9, 1.15))
			o.set_value("MDSGradePass", "saturation", 0.8)
			o.set_value("MDSGradePass", "vignette", 0.55)
			o.set_value("look", "fog_color", Color(0.12, 0.16, 0.3))
			o.set_value("look", "ambient_color", Color(0.55, 0.65, 1.0))
			o.set_value("look", "ambient_level", 0.45)
		"golden_hour":
			o.set_value("MDSGradePass", "tint", Color(1.12, 0.98, 0.82))
			o.set_value("MDSGradePass", "contrast", 0.97)
			o.set_value("MDSGradePass", "saturation", 1.15)
			o.set_value("MDSBloomPass", "intensity", 1.6)
			o.set_value("MDSBloomPass", "tint", Color(1.0, 0.85, 0.6))
			o.set_value("MDSGodRayPass", "tint", Color(1.0, 0.8, 0.5))
			o.set_value("look", "fog_color", Color(0.85, 0.65, 0.45))
			o.set_value("look", "ambient_color", Color(1.0, 0.88, 0.7))
	return o

## The override a field names: an override id or a path to an MDSLookOverride. Null: none, "none"
## or not found.
static func resolve_override(value: String) -> MDSLookOverride:
	value = value.strip_edges()
	if value.is_empty() or value == "none":
		return null
	if OVERRIDES.has(value):
		var p := override_path_of(value)
		if ResourceLoader.exists(p):
			var r := load(p) as MDSLookOverride
			if r:
				return r
		return build_override(value)
	if ResourceLoader.exists(value):
		return load(value) as MDSLookOverride
	return null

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

## The passes before the grade of painted Look [param id]; sets its grade and fields too.
static func _painted(id: String, a: MDSPipelineAsset, grade: MDSGradePass) -> Array[MDSRenderPass]:
	var bands := MDSDepthCompositePass.new()
	var light := MDSLightPass.new()
	var rim := MDSRimLightPass.new()
	var distortion := MDSDistortionPass.new()
	var water := MDSWaterPass.new()
	var bloom := MDSBloomPass.new()
	bloom.mode = MDSBloomPass.Mode.WIDE
	bloom.clamp_max = 16.0
	var rays := MDSGodRayPass.new()
	var air := MDSAtmospherePass.new()
	air.fog_height = 420.0
	air.fog_falloff = 260.0
	var exposure := MDSExposurePass.new()
	var out: Array[MDSRenderPass] = []
	match id:
		"luminous_grove":
			bands.far_blur = 5.0
			bands.near_blur = 8.0
			bands.near_silhouette = 0.7
			bands.silhouette_color = Color(0.03, 0.05, 0.08)
			a.ambient_color = Color(0.62, 0.76, 0.92)
			a.ambient_level = 0.55
			a.fog_color = Color(0.45, 0.70, 0.80)
			rim.intensity = 1.0
			bloom.intensity = 1.4
			bloom.tint = Color(0.8, 1.0, 0.95)
			rays.tint = Color(1.0, 0.92, 0.75)
			air.fog_density = 0.22
			air.fog_color_low = Color(0.40, 0.62, 0.70)
			air.fog_color_high = Color(0.62, 0.82, 0.90)
			air.scatter = 1.0
			grade.lut = load(LUT_DIR + "lut_warm_sunset.png")
			grade.lut_strength = 0.35
			grade.saturation = 1.15
			grade.vignette = 0.35
			a.wind_strength = 0.25
			out = [bands, light, rim, distortion, bloom, rays, air]
		"glowshroom_hollow":
			bands.far_blur = 4.0
			bands.near_silhouette = 0.8
			a.ambient_color = Color(0.40, 0.50, 0.85)
			a.ambient_level = 0.12
			a.fog_color = Color(0.10, 0.25, 0.35)
			bloom.intensity = 1.8
			bloom.scatter = 0.8
			bloom.tint = Color(0.6, 1.0, 1.0)
			air.fog_density = 0.2
			air.fog_noise = 0.6
			air.fog_color_low = Color(0.05, 0.12, 0.16)
			air.fog_color_high = Color(0.08, 0.18, 0.22)
			air.scatter = 2.0
			air.light_scatter = 1.0
			exposure.max_ev = 1.0
			exposure.key = 0.12
			grade.tint = Color(0.9, 1.0, 1.08)
			grade.vignette = 0.5
			out = [bands, light, rim, distortion, bloom, air, exposure]
		"misty_marsh":
			bands.far_blur = 7.0
			bands.far_fog = 0.3
			bands.near_silhouette = 0.5
			a.fog_color = Color(0.62, 0.70, 0.66)
			bloom.intensity = 0.9
			rays.intensity = 0.7
			rays.tint = Color(0.95, 0.97, 0.85)
			air.fog_density = 0.6
			air.fog_noise = 0.8
			air.fog_height = 380.0
			air.fog_falloff = 300.0
			air.fog_color_low = Color(0.58, 0.64, 0.60)
			air.fog_color_high = Color(0.75, 0.80, 0.78)
			air.fog_wind = Vector2(10, 0)
			grade.saturation = 0.8
			grade.tint = Color(0.97, 1.02, 0.96)
			a.wind_strength = 0.15
			out = [bands, distortion, bloom, rays, air]
		"drowned_sanctum":
			a.fog_color = Color(0.15, 0.40, 0.45)
			distortion.strength = 0.012
			bloom.intensity = 1.2
			bloom.tint = Color(0.6, 1.0, 0.95)
			rays.tint = Color(0.7, 1.0, 0.95)
			rays.decay = 0.97
			air.fog_density = 0.3
			air.fog_color_low = Color(0.08, 0.30, 0.34)
			air.fog_color_high = Color(0.20, 0.45, 0.50)
			air.scatter = 0.8
			grade.lut = load(LUT_DIR + "lut_teal_orange.png")
			grade.lut_strength = 0.3
			grade.tint = Color(0.85, 1.0, 1.0)
			a.wind_strength = 0.1
			out = [distortion, water, bloom, rays, air]
		"ashen_heights":
			bands.far_blur = 4.0
			bands.far_fog = 0.25
			a.ambient_color = Color(1.0, 0.75, 0.6)
			a.ambient_level = 0.6
			a.fog_color = Color(0.55, 0.30, 0.22)
			distortion.strength = 0.03
			distortion.aberration = 0.15
			bloom.intensity = 1.5
			bloom.tint = Color(1.0, 0.7, 0.45)
			bloom.lens_dirt = _lens_dirt()
			bloom.dirt_intensity = 1.5
			air.fog_density = 0.3
			air.fog_color_low = Color(0.35, 0.20, 0.15)
			air.fog_color_high = Color(0.55, 0.35, 0.28)
			air.scatter = 1.5
			grade.tint = Color(1.08, 0.96, 0.86)
			grade.contrast = 1.12
			a.wind_strength = 0.4
			a.wind_direction = Vector2(1, -0.2)
			out = [bands, light, distortion, bloom, air]
		"stormy_ridge":
			bands.far_blur = 5.0
			bands.far_fog = 0.35
			a.fog_color = Color(0.45, 0.50, 0.58)
			bloom.mode = MDSBloomPass.Mode.CLASSIC
			bloom.intensity = 0.8
			rays.intensity = 0.4
			rays.tint = Color(0.75, 0.82, 1.0)
			air.fog_density = 0.3
			air.fog_noise = 0.7
			air.fog_wind = Vector2(60, 0)
			air.fog_color_low = Color(0.42, 0.46, 0.52)
			air.fog_color_high = Color(0.60, 0.64, 0.70)
			grade.lut = load(LUT_DIR + "lut_cold_night.png")
			grade.lut_strength = 0.4
			grade.saturation = 0.7
			grade.contrast = 1.1
			grade.vignette = 0.45
			a.wind_strength = 1.2
			a.gust = 0.8
			out = [bands, distortion, bloom, rays, air]
	return out

## A smudged-glass texture for lens dirt (generated: soft blotches, mostly dark).
static func _lens_dirt() -> Texture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.012
	n.seed = 7
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 144
	t.noise = n
	t.invert = true
	var g := Gradient.new()
	g.set_color(0, Color.BLACK)
	g.set_color(1, Color(0.6, 0.55, 0.5))
	g.add_point(0.75, Color.BLACK)
	t.color_ramp = g
	return t

static func _layers(emissive: bool, distortion: bool) -> Array[MDSLayerDef]:
	var out: Array[MDSLayerDef] = [MDSLayerDef.make(&"world", MDSRenderLayers.WORLD, false, true)]
	if emissive:
		out.append(MDSLayerDef.make(&"emissive", MDSRenderLayers.EMISSIVE, true, true))
	if distortion:
		out.append(MDSLayerDef.make(&"distortion", MDSRenderLayers.DISTORTION, true, false))
	return out

## The project's own Look files (MDSPipelineAsset .tres, outside the plugin's presets), sorted. In
## the editor from its file system, else by walking res://.
static func find_in_project() -> PackedStringArray:
	var out := PackedStringArray()
	if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface"):
		var fs: Object = Engine.get_singleton(&"EditorInterface").get_resource_filesystem()
		_find_in_dir(fs.get_filesystem(), out)
	else:
		_walk("res://", out)
	out.sort()
	return out

static func _find_in_dir(dir: Object, out: PackedStringArray) -> void:
	if dir == null:
		return
	for i in dir.get_file_count():
		var path: String = dir.get_file_path(i)
		if path.ends_with(".tres") and is_look_file(path):
			out.append(path)
	for i in dir.get_subdir_count():
		var sub: Object = dir.get_subdir(i)
		if not _is_presets_dir(sub.get_path()):
			_find_in_dir(sub, out)

static func _walk(path: String, out: PackedStringArray) -> void:
	if _is_presets_dir(path) or path.begins_with("res://.godot"):
		return
	for f in DirAccess.get_files_at(path):
		var p := path.path_join(f)
		if f.ends_with(".tres") and is_look_file(p):
			out.append(p)
	for d in DirAccess.get_directories_at(path):
		if not d.begins_with("."):
			_walk(path.path_join(d), out)

static func _is_presets_dir(path: String) -> bool:
	return (path.trim_suffix("/") + "/").begins_with(DIR)

## True when the .tres at [param path] is an MDSPipelineAsset (read from its first line, without
## loading it).
static func is_look_file(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	return f != null and f.get_line().contains('script_class="MDSPipelineAsset"')
