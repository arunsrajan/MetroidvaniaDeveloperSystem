class_name MDSWind
extends RefCounted
## Wind for foliage, from the running Look ([member MDSPipelineAsset.wind_direction],
## [member MDSPipelineAsset.wind_strength], [member MDSPipelineAsset.gust]; Look volumes blend
## them). The [MDSPipeline] sends it each frame as global shader parameters every canvas shader
## can read, with the player's position and speed so plants bend away as it passes:
## [codeblock]
## global uniform vec4 mds_wind;   // direction xy, strength, gust
## global uniform vec4 mds_player; // world position xy, velocity xy
## [/codeblock]
## [code]rendering/shaders/sway.gdshader[/code] uses them: [method make_sway] puts it on a sprite,
## a Polygon2D or a tree (its bottom stays put, its top sways). [MDSSwayingGrass] and
## [MDSHangingMoss] follow the Look's wind too. Pure canvas shaders: any renderer.

const WIND := &"mds_wind"
const PLAYER := &"mds_player"
const SWAY_SHADER := "res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/sway.gdshader"

static var _declared := false
static var _last := Vector4.ZERO

## Declares the global shader parameters (once; the plugin also writes them in the project
## settings so the editor knows them).
static func ensure_globals() -> void:
	if _declared:
		return
	_declared = true
	var have := ProjectSettings.has_setting("shader_globals/" + WIND)
	if not have:
		RenderingServer.global_shader_parameter_add(WIND, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	if not ProjectSettings.has_setting("shader_globals/" + PLAYER):
		RenderingServer.global_shader_parameter_add(PLAYER, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -100000, 0, 0))

## Writes the two globals into the project settings (an editor action: the plugin calls it).
static func write_project_settings() -> bool:
	var changed := false
	for k: StringName in [WIND, PLAYER]:
		var key := "shader_globals/" + k
		if not ProjectSettings.has_setting(key):
			ProjectSettings.set_setting(key, {"type": "vec4", "value": Vector4.ZERO})
			changed = true
	return changed

## The wind [param look] asks for: direction xy (unit), strength, gust. No Look: none.
static func of_look(look: MDSPipelineAsset) -> Vector4:
	if look == null or look.wind_strength <= 0.0:
		return Vector4.ZERO
	var d := look.wind_direction.normalized() if look.wind_direction != Vector2.ZERO else Vector2.RIGHT
	return Vector4(d.x, d.y, look.wind_strength, look.gust)

## Sends [param wind] (see [method of_look]) to the shaders.
static func publish(wind: Vector4) -> void:
	ensure_globals()
	_last = wind
	RenderingServer.global_shader_parameter_set(WIND, wind)

## Sends where the player is and how fast it moves (world px and px/s).
static func publish_player(at: Vector2, velocity: Vector2) -> void:
	ensure_globals()
	RenderingServer.global_shader_parameter_set(PLAYER, Vector4(at.x, at.y, velocity.x, velocity.y))

## No wind (the pipeline stopped or has no Look).
static func clear() -> void:
	publish(Vector4.ZERO)

## The wind sent last (what the shaders see).
static func current() -> Vector4:
	return _last

## Puts the sway shader on [param item] (its own material is replaced); [param amount] px of sway
## at full wind for its top. Returns the material.
static func make_sway(item: CanvasItem, amount := 6.0) -> ShaderMaterial:
	ensure_globals()
	var m := ShaderMaterial.new()
	m.shader = load(SWAY_SHADER)
	m.set_shader_parameter(&"sway_amount", amount)
	item.material = m
	return m
