@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_status_effect.svg")
class_name MDSStatusEffect
extends Resource
## A status that lasts a while: poison or burn hurt a little every tick, slow cuts speed, freeze
## holds still. [method MDSHealth.apply_status] puts one on the player, an enemy or a boss, scaled
## by its resistance to [member damage_type] ([member MDSCombatStats.resistances]: 0 is immune).
## An [MDSAttackData]'s [member MDSAttackData.status] and an [MDSHazard]'s [member MDSHazard.status]
## apply one when they hit. Statuses end at a bench and on death, and [MDSCureEffect] clears them.
##
## The built-ins are in [code]gameplay/data/status/[/code] ([method preset] makes them in code).

enum Stacking {
	REFRESH, ## Applied again, its time starts over.
	EXTEND, ## Applied again, its full time is added to what is left.
	STACK, ## Applied again, it hurts once more per tick (up to [member max_stacks]) and starts over.
	IGNORE, ## Applied again while it lasts, nothing happens.
}

## Its id: [method MDSHealth.has_status], [MDSCureEffect], the sound played.
@export var id := "poison"
# l10n: game
@export var display_name := ""
## The resistance that scales it (and that makes a target immune at 0).
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, MDSDamageInfo.TYPES) var damage_type := "poison"
## Damage every [member tick_interval] seconds (0: none, as for slow and freeze).
@export var damage_per_tick := 1
@export var tick_interval := 1.0
## Seconds it lasts.
@export var duration := 4.0
## Speed while it lasts (1: unchanged, 0.5: half speed). The player's running and the enemy's
## moves.
@export_range(0.0, 1.0, 0.05) var speed_factor := 1.0
## Holds the target still while it lasts: the player can't move, an enemy's moves stop.
@export var freeze := false
@export var stacking: Stacking = Stacking.REFRESH
@export var max_stacks := 3
## The colour the target is tinted while it lasts (alpha: how strongly).
@export var tint := Color(0.55, 1.0, 0.45, 0.6)
## Shown on the HUD with its time left (empty: a square of [member tint]).
@export var icon: Texture2D
## Particles around the target while it lasts (an emitting scene). Empty: small motes of
## [member tint], with [member show_particles].
@export var particles: PackedScene
@export var show_particles := true
## The sound event played when it lands on the player ([MDSSfx]). Empty: [code]status_<id>[/code].
@export var sound_event: StringName = &""

## Its name as the player reads it, in their language.
func get_display_name() -> String:
	return MDSGameText.t(display_name) if not display_name.is_empty() else MDSGameText.t(id.capitalize())

## The sound event it plays.
func get_sound_event() -> StringName:
	return sound_event if sound_event != &"" else StringName("status_" + id)

## The ids of the built-ins: [method preset].
const PRESETS: PackedStringArray = ["poison", "burn", "freeze", "slow"]
## Their names, in the same order.
# l10n: game
const PRESET_NAMES: PackedStringArray = ["Poison", "Burn", "Freeze", "Slowed"]

## A built-in status: poison (1 a second for 5s), burn (1 every half second for 2s), freeze (still
## for 1.5s), slow (half speed for 4s). Null for another id.
static func preset(p_id: String) -> MDSStatusEffect:
	var s := MDSStatusEffect.new()
	s.id = p_id
	match p_id:
		"poison":
			s.display_name = PRESET_NAMES[0]
			s.damage_type = "poison"
			s.damage_per_tick = 1
			s.tick_interval = 1.0
			s.duration = 5.0
			s.stacking = Stacking.STACK
			s.tint = Color(0.55, 1.0, 0.45, 0.6)
		"burn":
			s.display_name = PRESET_NAMES[1]
			s.damage_type = "fire"
			s.damage_per_tick = 1
			s.tick_interval = 0.5
			s.duration = 2.0
			s.stacking = Stacking.REFRESH
			s.tint = Color(1.0, 0.55, 0.25, 0.65)
		"freeze":
			s.display_name = PRESET_NAMES[2]
			s.damage_type = "ice"
			s.damage_per_tick = 0
			s.duration = 1.5
			s.speed_factor = 0.0
			s.freeze = true
			s.stacking = Stacking.IGNORE
			s.tint = Color(0.6, 0.85, 1.0, 0.75)
		"slow":
			s.display_name = PRESET_NAMES[3]
			s.damage_type = "ice"
			s.damage_per_tick = 0
			s.duration = 4.0
			s.speed_factor = 0.5
			s.stacking = Stacking.REFRESH
			s.tint = Color(0.55, 0.65, 1.0, 0.5)
		_:
			return null
	return s

## What is wrong with it, one line each (empty: nothing).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id.strip_edges().is_empty():
		out.append("it has no id")
	if duration <= 0.0:
		out.append("its duration is 0, so it never lasts")
	if damage_per_tick > 0 and tick_interval <= 0.0:
		out.append("it deals damage but its tick interval is 0")
	if damage_per_tick <= 0 and is_equal_approx(speed_factor, 1.0) and not freeze:
		out.append("it does nothing: no damage, no slow, no freeze")
	return out
