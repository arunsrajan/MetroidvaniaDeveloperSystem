@tool
class_name MDS25DWind
extends RefCounted
## The wind of a 2.5D game: how much it blows where the player is, from 0 (still) to 1, given to every
## shader as [code]mds25d_wind[/code] (the painted grass and leaves sway, clouds drift, wind lines
## show), with where the player is as [code]mds25d_player[/code] (grass parts round them).
## [MDS25DView] has one ([member MDS25DView.wind]) and moves it every frame.
##
## The value [code]wind_25d[/code] on a room, its area or the world says how it blows:
## [codeblock]
## "wind_25d": 0.4                                          # always so much
## "wind_25d": {"flag": "bell_rung", "still": 0.0, "strength": 1.0, "rise_time": 2.5, "delay": 0.9}
## [/codeblock]
## With a [code]flag[/code] (any MDS condition, or several with commas) it is [code]still[/code] until
## that is met, then rises to [code]strength[/code] over [code]rise_time[/code] seconds,
## [code]delay[/code] seconds later. Coming back to a place already woken finds it blowing.
##
## Nodes in the group [constant LISTENERS] are told each change: [code]set_wind(value: float)[/code].

signal changed(value: float)

const ROOM_KEY := "wind_25d"
const LISTENERS := &"mds25d_wind_listener"
const WIND := &"mds25d_wind"
const PLAYER := &"mds25d_player"
const HAZE := &"mds25d_haze"
## The shader globals MDS 2.5D's shaders use, as Project Settings has them.
const GLOBALS := {
	"mds25d_wind": {"type": "float", "value": 0.0},
	"mds25d_player": {"type": "vec3", "value": Vector3(0, -100000, 0)},
	"mds25d_haze": {"type": "color", "value": Color(1, 1, 1, 0)},
}

## How much it blows now (0 to 1, or its strength).
var value := 0.0
var _wanted := 0.0
var _rise := 2.5
var _wait := 0.0
var _settings := {}
var _began := false
var _sent := -1.0

## Adds the shader globals the project lacks for as long as the game runs.
static func ensure_globals() -> void:
	for k: String in GLOBALS:
		if ProjectSettings.has_setting("shader_globals/" + k) or RenderingServer.global_shader_parameter_get_list().has(StringName(k)):
			continue
		var type: int = {"float": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "vec3": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "color": RenderingServer.GLOBAL_VAR_TYPE_COLOR}[GLOBALS[k].type]
		RenderingServer.global_shader_parameter_add(k, type, GLOBALS[k].value)

## Writes the shader globals into Project Settings (the add-on does it when enabled), so the editor
## and exported games know them. True when something was added.
static func add_project_globals() -> bool:
	var added := false
	for k: String in GLOBALS:
		if not ProjectSettings.has_setting("shader_globals/" + k):
			ProjectSettings.set_setting("shader_globals/" + k, GLOBALS[k])
			added = true
	return added

## The wind settings of a room's value [param v]: a number, a Dictionary, or nothing.
static func read(v: Variant) -> Dictionary:
	var out := {"flag": "", "still": 0.0, "strength": 1.0, "rise_time": 2.5, "delay": 0.0}
	if v is float or v is int:
		out.strength = clampf(float(v), 0.0, 1.0)
	elif v is Dictionary:
		for k: String in out:
			if (v as Dictionary).has(k):
				out[k] = str(v[k]) if k == "flag" else maxf(float(v[k]), 0.0)
	else:
		out.strength = 0.0
	return out

## Whether [param s] (from [method read]) has its wind blowing.
static func blows(s: Dictionary, kit: MDSGameplay) -> bool:
	var flag := str(s.get("flag", ""))
	return flag.is_empty() or (kit != null and kit.are_met(conditions(flag)))

## A flag, or conditions with commas, as MDS conditions: "bell_rung" is "flag:bell_rung".
static func conditions(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part in text.split(",", false):
		var p := part.strip_edges()
		var no := p.begins_with("!")
		if no:
			p = p.substr(1)
		if not ":" in p:
			p = "flag:" + p
		out.append(("!" if no else "") + p)
	return out

## Takes the settings of the place the player is in ([method read]).
func use(settings: Dictionary) -> void:
	_settings = settings

## Moves on by [param delta] seconds and tells the shaders. The first time it starts as it should be.
func tick(tree: SceneTree, kit: MDSGameplay, delta: float) -> void:
	if not _settings.is_empty():
		var on := blows(_settings, kit)
		var want := float(_settings.strength) if on else float(_settings.still)
		if not is_equal_approx(want, _wanted):
			_wait = float(_settings.delay) if on and not str(_settings.flag).is_empty() and want > _wanted else 0.0
			_wanted = want
		_rise = maxf(float(_settings.rise_time), 0.01)
	if not _began:
		_began = true
		_wait = 0.0
		value = _wanted
	if _wait > 0.0:
		_wait -= delta
	else:
		value = move_toward(value, _wanted, delta / _rise)
	if not is_equal_approx(value, _sent):
		_sent = value
		RenderingServer.global_shader_parameter_set(WIND, smoothstep(0.0, 1.0, value))
		if tree:
			tree.call_group(LISTENERS, &"set_wind", value)
		changed.emit(value)

## Tells the shaders where the player is.
static func set_player(at: Vector3) -> void:
	RenderingServer.global_shader_parameter_set(PLAYER, at)
