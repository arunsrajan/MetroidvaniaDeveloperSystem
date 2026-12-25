@tool
class_name MDS25DAtmosphere
extends Resource
## The light and air of a place in 2.5D: its painted sky, sun, the soft light from the sky, haze, what stands far behind (a backdrop),
## colours, a light that stays by the player, light shafts, gusts of wind that can be seen, and what
## drifts in the air (seeds, petals, snow, embers...). One resource for each area gives each its own
## hour and mood; [MDS25DView] blends from one to the next as the player walks over.
##
## Name it with the value [code]atmosphere_25d[/code] on a room, its area or the world: a path, or a
## list of [code]{"when": conditions, "use": path}[/code] of which the first that is met counts (a
## valley that brightens for good once its wind is back):
## [codeblock]
## "atmosphere_25d": [{"when": "wind_fen", "use": "res://areas/fen/fen_awake.tres"}, {"use": "res://areas/fen/fen.tres"}]
## [/codeblock]
## Or set [member MDS25DView.atmosphere] for the whole game.

const ROOM_KEY := "atmosphere_25d"
const SKY_SHADER := preload("res://addons/MDS25D/shaders/painted/mds25d_painted_sky.gdshader")
## What can drift in the air ([MDS25DAir]).
const DRIFTS := ["none", "seeds", "petals", "leaves", "dust", "mist", "embers", "spores", "snow", "rain", "sparks"]

@export_group("Sky")
@export var sky_high := Color(0.36, 0.42, 0.70)
@export var sky_mid := Color(0.93, 0.62, 0.58)
@export var sky_low := Color(1.0, 0.80, 0.55)
@export var cloud_dark := Color(0.80, 0.52, 0.62)
@export var cloud_light := Color(1.0, 0.88, 0.70)
@export_range(0.0, 1.0, 0.01) var clouds := 0.75
@export_range(0.0, 1.0, 0.01) var stars := 0.0
## How brightly the sun (or moon) glows in the sky (0: it isn't seen).
@export_range(0.0, 3.0, 0.01) var sun_glow := 1.0
@export var sun_disc := Color(1.0, 0.86, 0.60)
@export_group("Light")
@export var sun_color := Color(1.0, 0.75, 0.48)
@export_range(0.0, 8.0, 0.01) var sun_energy := 2.3
## Degrees down from level, and degrees from straight behind the camera toward the right (150: low in
## front of the camera, behind the room).
@export var sun_angles := Vector2(20.0, 152.0)
## The light from the rest of the sky, from the camera's side, with no shadows.
@export var fill_color := Color(0.62, 0.69, 0.94)
@export_range(0.0, 8.0, 0.01) var fill_energy := 0.75
@export var ambient_color := Color(0.56, 0.58, 0.85)
@export_range(0.0, 4.0, 0.01) var ambient_energy := 0.62
## A soft light that stays by the player, so they always read.
@export var player_light := Color(1.0, 0.86, 0.68)
@export_range(0.0, 8.0, 0.01) var player_light_energy := 0.55
@export_range(0.5, 20.0, 0.1) var player_light_range := 4.5
@export_group("Haze")
@export var haze_color := Color(0.93, 0.63, 0.49)
## Where the haze begins and where it is thickest, metres from the camera.
@export var haze_begin := 25.0
@export var haze_end := 135.0
@export_range(0.0, 1.0, 0.01) var haze := 0.8
## How much of the haze lies on the painted distance (mds25d_painted_far).
@export_range(0.0, 1.0, 0.01) var haze_on_far := 0.0
@export_group("Picture")
@export_range(0.1, 4.0, 0.01) var exposure := 1.0
@export_range(0.0, 2.0, 0.01) var saturation := 1.12
@export_range(0.5, 2.0, 0.01) var contrast := 1.10
@export_range(0.0, 4.0, 0.01) var glow := 0.55
@export_group("Distance")
## A 3D scene of what stands far behind every room of the place: hills, a skyline (metres; its origin
## is where the camera looks when it is at [member backdrop_anchor]). [MDS25DDistance] shows it.
@export var backdrop: PackedScene
## The place in the world (metres; down is +) the backdrop was made for, such as the middle of the area.
@export var backdrop_anchor := Vector2.ZERO
## How much of the camera's way it goes along (1: it stays in the picture like the sky; 0: it stands
## still like the rooms), across and up.
@export var backdrop_follow := Vector2(0.9, 0.85)
@export_group("Air")
@export_enum("none", "seeds", "petals", "leaves", "dust", "mist", "embers", "spores", "snow", "rain", "sparks") var drift := "seeds"
@export var drift_color := Color(1.0, 0.93, 0.78)
@export_range(0, 2000, 1) var drift_amount := 260
@export_range(0.1, 5.0, 0.01) var drift_size := 1.0
## How much of the drift still hangs in the air while no wind blows.
@export_range(0.0, 1.0, 0.01) var drift_still := 0.12
## Shafts of light: how strong (0: none), their colour and their lean (degrees).
@export_range(0.0, 2.0, 0.01) var shafts := 0.22
@export var shaft_color := Color(1.0, 0.80, 0.52)
@export_range(-80.0, 80.0, 0.5) var shaft_lean := -24.0
## Gusts that can be seen while the wind blows (0: none).
@export_range(0.0, 2.0, 0.01) var gusts := 0.55
@export var gust_color := Color(1.0, 0.95, 0.84)

const _TEXTS := ["drift"]

## This one a share [param t] of the way to [param to] (0: this, 1: that).
func blended(to: MDS25DAtmosphere, t: float) -> MDS25DAtmosphere:
	var out := MDS25DAtmosphere.new()
	for p in get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (int(p.usage) & PROPERTY_USAGE_STORAGE):
			continue
		var a: Variant = get(p.name)
		var b: Variant = to.get(p.name)
		if int(p.type) == TYPE_OBJECT or p.name in _TEXTS:
			out.set(p.name, b if t >= 0.5 else a)
		elif a is int:
			out.set(p.name, roundi(lerpf(a, b, t)))
		else:
			out.set(p.name, lerp(a, b, t))
	return out

## An Environment as this says, with a painted sky.
func make_environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.radiance_size = Sky.RADIANCE_SIZE_32
	e.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	var m := ShaderMaterial.new()
	m.shader = SKY_SHADER
	e.sky.sky_material = m
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 1.6
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_curve = 0.8
	e.fog_sky_affect = 0.0
	e.fog_sun_scatter = 0.1
	e.glow_enabled = true
	e.glow_bloom = 0.03
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.set_glow_level(1, 0.6)
	e.set_glow_level(3, 1.0)
	e.set_glow_level(5, 0.8)
	e.adjustment_enabled = true
	apply_to(e)
	return e

## Sets [param e] (made by [method make_environment]) as this says.
func apply_to(e: Environment) -> void:
	var m := e.sky.sky_material as ShaderMaterial if e.sky else null
	if m:
		m.set_shader_parameter(&"high", sky_high)
		m.set_shader_parameter(&"mid", sky_mid)
		m.set_shader_parameter(&"low", sky_low)
		m.set_shader_parameter(&"cloud_dark", cloud_dark)
		m.set_shader_parameter(&"cloud_light", cloud_light)
		m.set_shader_parameter(&"clouds", clouds)
		m.set_shader_parameter(&"stars", stars)
		m.set_shader_parameter(&"sun_glow", sun_glow)
		m.set_shader_parameter(&"sun_tint", sun_disc)
		m.set_shader_parameter(&"sun_dir", sun_direction())
	e.ambient_light_color = ambient_color
	e.ambient_light_energy = ambient_energy
	e.fog_light_color = haze_color
	e.fog_light_energy = 0.95
	e.fog_density = haze
	e.fog_depth_begin = haze_begin
	e.fog_depth_end = maxf(haze_end, haze_begin + 0.1)
	e.tonemap_exposure = exposure
	e.glow_intensity = glow
	e.adjustment_saturation = saturation
	e.adjustment_contrast = contrast

## Where the sun stands in the sky, seen from the ground.
func sun_direction() -> Vector3:
	return Basis.from_euler(Vector3(-deg_to_rad(sun_angles.x), deg_to_rad(sun_angles.y), 0.0)).z

## The atmosphere a room's value [param v] names, or null: a path, a resource, or a list of
## {when, use} (the first met).
static func pick(v: Variant, kit: MDSGameplay) -> MDS25DAtmosphere:
	if v is MDS25DAtmosphere:
		return v
	if v is String:
		return load(v) as MDS25DAtmosphere if not (v as String).is_empty() and ResourceLoader.exists(v) else null
	if v is Array:
		for one: Variant in v:
			if not one is Dictionary:
				continue
			var when := str((one as Dictionary).get("when", ""))
			if when.is_empty() or (kit and kit.are_met(MDS25DWind.conditions(when))):
				return pick(one.get("use", ""), null)
	return null
