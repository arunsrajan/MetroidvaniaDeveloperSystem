class_name MDS25DLook
extends RefCounted
## How an area, or a room, is lit in MDS 2.5D: its [code]look_3d[/code] value in the world
## ([constant MDS25DView.LOOK_KEY]), a dictionary of any of [constant KEYS]; a room's goes over its
## area's, and what neither names is as the [MDS25DView] has it. Going from one to another, the light
## turns into the new one in [code]time[/code] seconds.
## [codeblock]
## {"sun_color": "#ffe2a8", "sun_energy": 1.6, "sun_down": 72, "sky": "#f3d9a0", "ambient": "#c9b48a",
##  "ambient_energy": 0.9, "fog": "#f0d8a8", "fog_density": 0.004, "time": 2.0}
## [/codeblock]
## In an area that is a ring ([method MDSWorld.get_area_ring]) the sun turns with the view, so it
## stands on the same side all the way round.
## [br][br]
## It is the short way to light a place. An [MDS25DAtmosphere] does far more (sky, air, what drifts by):
## while one shows, looks are not used.

## Each key, and what it is worth before anything sets it: the sun (its colour, strength, degrees down
## from level, degrees from behind the camera toward the right), the colour behind everything, the light
## that comes from all round, fog (with density 0 there is none), how bright the picture is, how much
## bright things glow, and the seconds it takes to come.
const KEYS := {"sun_color": Color(1.0, 0.95, 0.85), "sun_energy": 1.1, "sun_down": 50.0, "sun_side": -35.0,
	"sky": Color("#10141c"), "ambient": Color("#8090b0"), "ambient_energy": 0.55, "fog": Color("#8090b0"),
	"fog_density": 0.0, "exposure": 1.0, "glow": 0.0, "time": 1.0}

## What of [param v] is a look: its known keys, colours read. Null keys and others are left out.
static func read(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for k: String in KEYS:
		if not (v as Dictionary).has(k) or v[k] == null:
			continue
		if KEYS[k] is Color:
			if v[k] is Color or Color.html_is_valid(str(v[k])):
				out[k] = v[k] if v[k] is Color else Color(str(v[k]))
		elif v[k] is float or v[k] is int:
			out[k] = float(v[k])
	return out

## The keys of [param v] that are none of a look's, or have no value one can have.
static func wrong_keys(v: Dictionary) -> PackedStringArray:
	var ok := read(v)
	var out := PackedStringArray()
	for k: Variant in v:
		if not ok.has(k):
			out.append(str(k))
	return out

## The light of a [param sun] (null: none) and an [param env] (null: none) as they are now.
static func of(sun: DirectionalLight3D, env: Environment) -> Dictionary:
	var out := KEYS.duplicate()
	if sun:
		out.sun_color = sun.light_color
		out.sun_energy = sun.light_energy
		out.sun_down = -sun.rotation_degrees.x
		out.sun_side = sun.rotation_degrees.y
	if env:
		out.sky = env.background_color
		out.ambient = env.ambient_light_color
		out.ambient_energy = env.ambient_light_energy
		out.fog = env.fog_light_color
		out.fog_density = env.fog_density if env.fog_enabled else 0.0
		out.exposure = env.tonemap_exposure
		out.glow = env.glow_intensity if env.glow_enabled else 0.0
	return out

## The look [param k] (0 to 1) of the way from [param a] to [param b] (whole ones: every key).
static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key: String in KEYS:
		if key == "sun_side":
			out[key] = rad_to_deg(lerp_angle(deg_to_rad(float(a[key])), deg_to_rad(float(b[key])), k))
		else:
			out[key] = lerp(a[key], b[key], k)
	return out

## Lights [param sun] and [param env] as [param look] (every key) says. [param heading] (radians)
## turns the sun with the play plane.
static func apply(look: Dictionary, sun: DirectionalLight3D, env: Environment, heading := 0.0) -> void:
	if sun:
		sun.light_color = look.sun_color
		sun.light_energy = look.sun_energy
		aim(look, sun, heading)
	if env:
		env.background_color = look.sky
		env.ambient_light_color = look.ambient
		env.ambient_light_energy = look.ambient_energy
		env.fog_enabled = float(look.fog_density) > 0.0
		env.fog_light_color = look.fog
		env.fog_density = look.fog_density
		env.tonemap_exposure = look.exposure
		env.glow_enabled = float(look.glow) > 0.0
		env.glow_intensity = look.glow

## Points [param sun] as [param look] says, turned by [param heading] (radians).
static func aim(look: Dictionary, sun: DirectionalLight3D, heading: float) -> void:
	sun.rotation = Vector3(-deg_to_rad(look.sun_down), deg_to_rad(look.sun_side) + heading, 0.0)
