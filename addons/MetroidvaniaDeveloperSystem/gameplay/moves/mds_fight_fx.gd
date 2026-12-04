@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_attack_data.svg")
class_name MDSFightFX
extends Resource
## How a fighter's moves look: which [MDSAttackFX] shader effect each kind of moment plays, and in
## which colors. Set on an [MDSEnemy] ([member MDSEnemy.fight_fx]), it lights up every move it does:
## a cut swings [member swing], a dash streaks [member dash], a landing slam bursts [member heavy],
## firing a shot, throwing a blade, calling an add or a gust flares [member cast], a zone, beam or
## shockwave going off plays [member zone], vanishing and coming back plays [member vanish], a guard
## [member guard] and a roar [member roar]. Its hits land with [member hit]. Its zones and shots are
## drawn in its colors ([member tint_hazards]). Each combat style has one
## ([method MDSCombatStyles.fx_of]). An effect left empty plays nothing.
## [codeblock]
## var fx := MDSFightFX.new()
## fx.color = Color("#fff1a8")
## fx.glow = Color("#ff6a1a")
## fx.swing = "spin_slash"
## fx.zone = "fire_burst"
## enemy.fight_fx = fx
## [/codeblock]

## The moments of a fight that play an effect.
enum Kind { SWING, DASH, HEAVY, CAST, ZONE, VANISH, GUARD, ROAR, HIT }

## Melee cuts and armed dashes ([MDSMoveStrike], [MDSMoveDash]): played as it swings.
@export var swing := ""
## Behind a dash, following it.
@export var dash := ""
## A landing slam, an eruption from the floor, a shockwave set off.
@export var heavy := ""
## At the fighter or the muzzle as it fires, throws, calls an add or a gust.
@export var cast := ""
## Where a zone, a beam or a bomb's blast goes off.
@export var zone := ""
## Where it vanishes and comes back, digs in and bursts out.
@export var vanish := ""
## As it goes on guard.
@export var guard := ""
## A roar, an enrage, a phase's opening shake.
@export var roar := ""
## Where its hits land (empty: by the damage type, see [method MDSAttackFX.hit_for]).
@export var hit := ""
## The hot middle of its effects (transparent: an enemy's, or the effect's own)...
@export var color := Color(0, 0, 0, 0)
## ...and the light round them.
@export var glow := Color(0, 0, 0, 0)
## How strongly they glow (their shaders' intensity).
@export_range(0.0, 4.0, 0.05) var intensity := 1.0
## Its zones' warnings and its shots are drawn in [member glow].
@export var tint_hazards := true

func _validate_property(property: Dictionary) -> void:
	if property.name in [&"swing", &"dash", &"heavy", &"cast", &"zone", &"vanish", &"guard", &"roar", &"hit"]:
		property.hint = PROPERTY_HINT_ENUM_SUGGESTION
		property.hint_string = ",".join(PackedStringArray(MDSAttackFX.EFFECTS.keys()))

## A theme from a list: [code]{swing, dash, heavy, cast, zone, vanish, guard, roar, hit, color,
## glow, intensity}[/code], each optional.
static func of(values: Dictionary) -> MDSFightFX:
	var fx := MDSFightFX.new()
	for key: String in values:
		var v: Variant = values[key]
		if key in ["color", "glow"] and v is String:
			v = Color(v)
		fx.set(key, v)
	return fx

## The effect id of [param kind] ("" for none).
func id_of(kind: Kind) -> String:
	match kind:
		Kind.SWING: return swing
		Kind.DASH: return dash
		Kind.HEAVY: return heavy
		Kind.CAST: return cast
		Kind.ZONE: return zone
		Kind.VANISH: return vanish
		Kind.GUARD: return guard
		Kind.ROAR: return roar
		Kind.HIT: return hit
	return ""

## Its colors as [code][core, glow][/code] for [method MDSAttackFX.play] (empty: none of its own).
func colors() -> Array:
	if color.a <= 0.0 and glow.a <= 0.0:
		return []
	return [color, glow]

## [param base], a zone's or a shot's color, in its glow (the alpha stays), when it tints them.
func tint(base: Color) -> Color:
	if not tint_hazards or glow.a <= 0.0:
		return base
	return Color(glow, base.a)

## Plays the effect of [param kind] for [param fighter] at [param at] (global), facing
## [param facing], [param size] times its size; following [param follow] when given. Plays
## nothing when the effect is empty or effects are off. Returns it.
func play(kind: Kind, fighter: Node2D, at: Vector2, facing := 1.0, size := 1.0, follow: Node2D = null) -> MDSAttackFX:
	var id := id_of(kind)
	if id.is_empty() or not MDSAttackFX.EFFECTS.has(id) or not MDSAttackFX.enabled():
		return null
	if not is_instance_valid(fighter) or not fighter.is_inside_tree():
		return null
	var parent: Node = follow if follow else fighter.get_parent()
	if not parent:
		return null
	var fx := MDSAttackFX.play(id, parent, at, facing if facing != 0.0 else 1.0, MDSAttackFX.Team.ENEMY, size, follow, colors())
	if fx:
		fx.set_intensity(intensity)
	return fx

## [param attack] with its effects: its swing and hit, colors and glow, where the attack has none
## of its own (a copy when it changes anything).
func style(attack: MDSAttackData) -> MDSAttackData:
	if not attack:
		return attack
	var a := attack.duplicate() as MDSAttackData
	if a.swing_fx.is_empty() and not swing.is_empty():
		a.swing_fx = swing
	if a.hit_fx.is_empty() and not hit.is_empty():
		a.hit_fx = hit
	if a.fx_color.a <= 0.0 and color.a > 0.0:
		a.fx_color = color
	if a.fx_glow.a <= 0.0 and glow.a > 0.0:
		a.fx_glow = glow
	if is_equal_approx(a.fx_intensity, 1.0):
		a.fx_intensity = intensity
	return a
