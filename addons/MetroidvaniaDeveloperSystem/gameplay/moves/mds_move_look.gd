@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_attack_data.svg")
class_name MDSMoveLook
extends MDSFightFX
## How one move looks ([member MDSMove.look]): what its zones, beams, shockwaves and trails are made
## of ([member area]: fire, ice, lava, acid...), what its shots are ([member shot]: fireballs, acid
## bubbles, ice shards...), and, as an [MDSFightFX], which [MDSAttackFX] effects it plays and in
## which colors. Each part is a shader in [code]gameplay/shaders/moves/[/code] or
## [code]gameplay/shaders/attacks/[/code], so any look goes on any move.
##
## A move with no look of its own takes the look of the move that holds it (a sequence's look is
## all its moves'), else the fighter's [member MDSEnemy.fight_fx], else plain shapes. What a look
## leaves empty comes from there too. Presets ([constant PRESETS]) fill one in:
## [codeblock]
## var spit := MDSMoveLibrary.make("acid_spit")         # already in its own look (acid)
## spit.look = MDSMoveLook.make("ice")                  # now frost
## spit.look.shot = "fireball"                          # with fireballs
## boss_phase.moves.look = MDSMoveLook.make("lava")     # a whole tree at once
## [/codeblock]

## The looks of [member area], in the order of the area shader's styles.
const AREAS: PackedStringArray = ["laser", "fire", "ice", "lava", "acid", "lightning", "void", "water", "earth_spikes", "wind"]
## The looks of [member shot], in the order of the shot shader's styles.
const SHOTS: PackedStringArray = ["orb", "fireball", "acid_bubble", "ice_shard", "rock", "spark_orb", "void_orb", "blade"]
## How an area warns before it hurts.
const WARNINGS: PackedStringArray = ["stripes", "pulse", "dashed"]
## Ready-made looks ([method make]).
const PRESETS: PackedStringArray = ["energy", "laser", "fire", "ice", "lava", "acid", "lightning", "void", "water", "earth", "wind"]
## What each preset sets. "energy" has no colors: it takes the fighter's.
const PRESET_VALUES := {
	"energy": {"area": "laser", "shot": "orb", "cast": "charge_burst", "zone": "shockwave_ring", "heavy": "shockwave_ring", "hit": "impact_star"},
	"laser": {"area": "laser", "shot": "orb", "cast": "charge_burst", "zone": "crit_flash", "heavy": "shockwave_ring", "hit": "crit_flash", "warning": "dashed", "color": Color(1, 1, 1), "glow": Color(1.0, 0.25, 0.35)},
	"fire": {"area": "fire", "shot": "fireball", "cast": "charge_burst", "zone": "fire_burst", "heavy": "fire_burst", "hit": "fire_burst", "color": Color(1, 0.95, 0.6), "glow": Color(1, 0.45, 0.1)},
	"ice": {"area": "ice", "shot": "ice_shard", "cast": "charge_burst", "zone": "ice_shatter", "heavy": "ice_shatter", "hit": "ice_shatter", "warning": "pulse", "color": Color(0.95, 1, 1), "glow": Color(0.45, 0.8, 1)},
	"lava": {"area": "lava", "shot": "fireball", "cast": "charge_burst", "zone": "fire_burst", "heavy": "fire_burst", "hit": "fire_burst", "color": Color(1, 0.9, 0.4), "glow": Color(1, 0.35, 0.05)},
	"acid": {"area": "acid", "shot": "acid_bubble", "cast": "poison_cloud", "zone": "poison_cloud", "heavy": "poison_cloud", "hit": "poison_cloud", "warning": "pulse", "color": Color(0.95, 1, 0.7), "glow": Color(0.5, 0.95, 0.15)},
	"lightning": {"area": "lightning", "shot": "spark_orb", "cast": "charge_burst", "zone": "lightning_strike", "heavy": "lightning_strike", "hit": "lightning_strike", "warning": "dashed", "color": Color(0.97, 0.95, 1), "glow": Color(0.55, 0.5, 1)},
	"void": {"area": "void", "shot": "void_orb", "cast": "void_rift", "zone": "void_rift", "heavy": "void_rift", "hit": "void_rift", "vanish": "void_rift", "warning": "pulse", "color": Color(1, 0.7, 1), "glow": Color(0.6, 0.2, 1)},
	"water": {"area": "water", "shot": "acid_bubble", "cast": "water_splash", "zone": "water_splash", "heavy": "water_splash", "hit": "water_splash", "color": Color(0.9, 1, 1), "glow": Color(0.2, 0.6, 1)},
	"earth": {"area": "earth_spikes", "shot": "rock", "cast": "spark_burst", "zone": "ground_slam", "heavy": "ground_slam", "hit": "spark_burst", "color": Color(1, 0.9, 0.7), "glow": Color(0.62, 0.47, 0.32)},
	"wind": {"area": "wind", "shot": "blade", "cast": "wind_cut", "zone": "wind_cut", "heavy": "wind_cut", "hit": "wind_cut", "dash": "dash_streak", "color": Color(1, 1, 1), "glow": Color(0.6, 1, 0.85)},
}

const AREA_SHADER := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/shaders/moves/area.gdshader")
const SHOT_SHADER := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/shaders/moves/shot.gdshader")

## The preset it was made from ([method apply_preset]), for the editor. Changing it changes nothing
## else.
@export var preset := ""
## What its zones, beams, shockwaves and trails are made of (empty: plain shapes).
@export var area := ""
## What its shots are (empty: plain glowing balls).
@export var shot := ""
## How its areas warn before they hurt.
@export var warning := "stripes"
## How fast its areas flow and burn.
@export_range(0.0, 4.0, 0.05) var flow := 1.0
## How fine the grain of fire, ice, lava and acid is.
@export_range(0.25, 4.0, 0.05) var grain := 1.0
## How ragged the edges of its areas are.
@export_range(0.0, 1.0, 0.05) var edge := 0.5

func _validate_property(property: Dictionary) -> void:
	super(property)
	var list := ""
	match property.name:
		&"preset":
			list = ",".join(PRESETS)
		&"area":
			list = ",".join(AREAS)
		&"shot":
			list = ",".join(SHOTS)
		&"warning":
			list = ",".join(WARNINGS)
	if not list.is_empty():
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = list

## A look made from preset [param preset_name] (one of [constant PRESETS]); a plain one for any
## other name.
static func make(preset_name: String) -> MDSMoveLook:
	var look := MDSMoveLook.new()
	look.apply_preset(preset_name)
	return look

## Sets every part of it from preset [param preset_name], over what it had.
func apply_preset(preset_name: String) -> void:
	var blank := MDSMoveLook.new()
	for p: Dictionary in blank.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_STORAGE:
			set(p["name"], blank.get(p["name"]))
	var values: Dictionary = PRESET_VALUES.get(preset_name, {})
	for key: String in values:
		set(key, values[key])
	preset = preset_name if PRESET_VALUES.has(preset_name) else ""

## A look from [param spec]: a preset's name, or [code]{preset, area, shot, warning, flow, grain,
## edge, swing, dash, heavy, cast, zone, vanish, guard, roar, hit, color, glow, intensity}[/code],
## each optional (colors as "#rrggbb"). Null for "", "none", [code]{preset: "none"}[/code] or null.
## A String: why it is wrong.
static func from_spec(spec: Variant) -> Variant:
	if spec == null or (spec is String and (spec == "" or spec == "none")):
		return null
	if spec is Dictionary and str((spec as Dictionary).get("preset", "")) == "none":
		return null if (spec as Dictionary).size() == 1 else "A look with preset none has nothing else."
	if spec is String:
		if not PRESET_VALUES.has(spec):
			return "No look preset %s: one of %s." % [spec, ", ".join(PRESETS)]
		return make(spec)
	if not spec is Dictionary:
		return "A look is a preset's name or {preset, area, shot, ...}."
	var values := spec as Dictionary
	var name := str(values.get("preset", ""))
	if not name.is_empty() and not PRESET_VALUES.has(name):
		return "No look preset %s: one of %s." % [name, ", ".join(PRESETS)]
	var look := make(name)
	var known := {}
	for p: Dictionary in look.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			known[String(p["name"])] = int(p["type"])
	for key: String in values:
		if key == "preset":
			continue
		if not known.has(key):
			return "A look has no %s." % key
		var v: Variant = values[key]
		match key:
			"area":
				if not str(v).is_empty() and not str(v) in AREAS:
					return "area is one of %s, or \"\"." % ", ".join(AREAS)
			"shot":
				if not str(v).is_empty() and not str(v) in SHOTS:
					return "shot is one of %s, or \"\"." % ", ".join(SHOTS)
			"warning":
				if not str(v) in WARNINGS:
					return "warning is one of %s." % ", ".join(WARNINGS)
			"swing", "dash", "heavy", "cast", "zone", "vanish", "guard", "roar", "hit":
				if not str(v).is_empty() and not MDSAttackFX.EFFECTS.has(str(v)):
					return "%s is an effect of mds_catalog attack_fx, or \"\"." % key
		if known[key] == TYPE_COLOR:
			if not Color.html_is_valid(str(v)):
				return "%s is a color as \"#rrggbb\"." % key
			v = Color.html(str(v))
		elif known[key] == TYPE_FLOAT:
			v = float(v)
		elif known[key] == TYPE_BOOL:
			v = bool(v)
		else:
			v = str(v)
		look.set(key, v)
	return look

## What it is, as [method from_spec] reads it back: its preset and every part that is set.
func spec() -> Dictionary:
	var out := {}
	if not preset.is_empty():
		out["preset"] = preset
	for p: Dictionary in get_property_list():
		var key := String(p["name"])
		if not int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE or key == "preset":
			continue
		var v: Variant = get(key)
		if v is Color:
			if (v as Color).a > 0.0:
				out[key] = "#" + (v as Color).to_html((v as Color).a < 1.0)
		elif v is String:
			if not (v as String).is_empty():
				out[key] = v
		else:
			out[key] = v
	return out

## Its colors for an area or a shot as [code][core, glow][/code]: its own, or made from
## [param base] (the zone's or the shot's color) where it has none.
func colors_over(base: Color) -> Array:
	var g := glow if glow.a > 0.0 else Color(base, 1.0)
	var c := color if color.a > 0.0 else g.lerp(Color.WHITE, 0.7)
	return [c, g]

# --- Drawing ---------------------------------------------------------------------------------------

## A quad that draws its [member area], [param size] big, centred on where it is put: a circle
## ([param circle]: [param size].x across) or a box whose long way runs along x
## ([param axis] 0), up from the floor (1) or down from the ceiling (2). It shows the warning
## first ([method set_warning]). [param base]: the color to use where it has none.
func make_area(size: Vector2, circle: bool, axis: int, base: Color, p_seed := 0.0) -> Polygon2D:
	var box := Vector2(size.x, size.x) if circle else size
	var length := box.x if axis == 0 else box.y
	var width := box.y if axis == 0 else box.x
	var m := ShaderMaterial.new()
	m.shader = AREA_SHADER
	m.set_shader_parameter("style", maxi(0, AREAS.find(area)))
	m.set_shader_parameter("shape", 1 if circle else 0)
	m.set_shader_parameter("warn", 1.0)
	m.set_shader_parameter("warn_style", maxi(0, WARNINGS.find(warning)))
	var c := colors_over(base)
	m.set_shader_parameter("core_color", c[0])
	m.set_shader_parameter("glow_color", c[1])
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("flow", flow)
	m.set_shader_parameter("grain", grain)
	m.set_shader_parameter("edge", edge)
	m.set_shader_parameter("seed", p_seed)
	m.set_shader_parameter("rect_size", Vector2(length, width))
	m.set_shader_parameter("box_size", box)
	m.set_shader_parameter("axis", 0 if circle else axis)
	return _quad("LookArea", Rect2(-box * 0.5, box), m)

## Switches an area drawn by [method make_area] from its warning to the real thing (or back).
static func set_warning(node: CanvasItem, on: bool) -> void:
	if is_instance_valid(node) and node.material is ShaderMaterial:
		(node.material as ShaderMaterial).set_shader_parameter("warn", 1.0 if on else 0.0)

## A quad that draws its [member shot] for a shot of [param radius], flying right (turn it with
## the shot's velocity). [param base]: the color to use where it has none.
func make_shot(radius: float, base: Color, p_seed := 0.0) -> Polygon2D:
	var h := maxf(radius, 2.0) * 4.4
	var m := ShaderMaterial.new()
	m.shader = SHOT_SHADER
	m.set_shader_parameter("style", maxi(0, SHOTS.find(shot)))
	var c := colors_over(base)
	m.set_shader_parameter("core_color", c[0])
	m.set_shader_parameter("glow_color", c[1])
	m.set_shader_parameter("intensity", intensity)
	m.set_shader_parameter("wobble", 1.0 if shot == "acid_bubble" else 0.0)
	m.set_shader_parameter("seed", p_seed)
	m.set_shader_parameter("height", h)
	return _quad("LookShot", Rect2(Vector2(-1.5 * h, -0.5 * h), Vector2(2.0 * h, h)), m)

static func _quad(node_name: String, r: Rect2, m: ShaderMaterial) -> Polygon2D:
	var quad := Polygon2D.new()
	quad.name = node_name
	quad.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	quad.material = m
	return quad

# --- Library moves ---------------------------------------------------------------------------------

## The preset for library move [param id], built as [param move]: from the damage type of its hits,
## else its name, else "energy".
static func preset_for(id: String, move: MDSMove) -> String:
	for e: Dictionary in MDSMoveTree.walk(move):
		var m := e["res"] as MDSMove
		if m and m.attack:
			match m.attack.damage_type:
				"fire":
					return "lava" if "lava" in id or "magma" in id else "fire"
				"ice":
					return "ice"
				"acid", "poison":
					return "acid"
				"lightning", "shock":
					return "lightning"
				"wind":
					return "wind"
				"earth":
					return "earth"
				"void", "dark", "shadow":
					return "void"
				"water":
					return "water"
	for pair: Array in _WORDS:
		for word: String in pair[1]:
			if word in id:
				return pair[0]
	return "energy"

## Words in a library move's id, and the preset they mean (first match wins).
const _WORDS := [
	["lava", ["lava", "magma", "ember"]],
	["fire", ["fire", "flame", "meteor", "burn", "nova"]],
	["ice", ["ice", "frost", "icicle", "freeze", "hail"]],
	["acid", ["acid", "venom", "spit", "egg", "brood", "mine"]],
	["lightning", ["lightning", "thunder", "spark", "bolt", "storm", "pillar_chase"]],
	["water", ["flood", "water", "tide"]],
	["wind", ["wind", "gust", "gale", "tornado", "cyclone", "swirl", "devil", "vortex"]],
	["void", ["void", "shadow", "phantom", "decoy", "blink", "vanish", "teleport", "rune", "orb"]],
	["earth", ["rock", "earth", "spike", "quake", "stomp", "sand", "burrow", "pillar_eruption", "crush", "slam", "splash", "thorn", "ceiling", "boulder", "skull"]],
	["laser", ["laser", "beam", "sniper", "lance"]],
]
