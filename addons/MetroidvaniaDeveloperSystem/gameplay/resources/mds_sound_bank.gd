@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sound_bank.svg")
class_name MDSSoundBank
extends Resource
## The game's sound effects by name: each name ([code]player_jump[/code], [code]enemy_hurt[/code],
## [code]ui_confirm[/code]...) is an [MDSSoundEvent]. [MDSSfx] asks for the names in
## [constant DEFAULT_EVENTS] as things happen; any other name works too, from code
## ([method MDSSfx.play]) or an animation frame ([member MDSAnimationClip.frame_sounds]).
##
## A new bank ([method make_default]) has every default event, all silent: give an event a stream
## and the game plays it, with nothing else to wire up. Set the game's bank in Project Settings
## ([code]metroidvania_developer_system/gameplay/audio/sound_bank[/code]) or on the [MDSSfx] node.

## The events the kit asks for by itself, and what each is for.
const DEFAULT_EVENTS := {
	&"player_jump": "The player jumps from the ground.",
	&"player_double_jump": "The player jumps again in the air.",
	&"player_land": "The player lands on the ground.",
	&"player_footstep": "A step while running (per animation frame, or every stride).",
	&"player_dash": "The player dashes, on the ground or in the air.",
	&"player_hurt": "The player takes damage.",
	&"player_death": "The player dies.",
	&"attack_swing": "An attack starts (an attack's own swing sound wins).",
	&"attack_hit": "An attack lands (an attack's own hit sound wins).",
	&"parry": "The player parries a hit.",
	&"enemy_hurt": "An enemy takes damage (its data's own hurt sound wins).",
	&"enemy_death": "An enemy dies (its data's own death sound wins).",
	&"pickup_item": "An item is picked up.",
	&"pickup_currency": "Currency is picked up.",
	&"ability_gained": "An ability is gained.",
	&"break_wall": "A breakable breaks.",
	&"secret_found": "A secret cover opens as the player walks in.",
	&"status_poison": "The player is poisoned (a status, MDSStatusEffect).",
	&"status_burn": "The player catches fire (a status).",
	&"status_freeze": "The player is frozen (a status).",
	&"status_slow": "The player is slowed (a status).",
	&"switch": "A switch is flipped.",
	&"door": "A gate or an arena door opens or shuts.",
	&"bench_save": "The player rests at a bench.",
	&"ui_move": "The focus moves in a menu.",
	&"ui_confirm": "A menu button is pressed.",
	&"ui_back": "A menu closes.",
	&"dialogue_blip": "Letters appear in a dialogue box.",
}

## Each name's sound.
@export var events: Dictionary[StringName, MDSSoundEvent] = {}:
	set(v):
		events = v
		emit_changed()

## The event called [param event_name] (null: the bank has none).
func get_event(event_name: StringName) -> MDSSoundEvent:
	return events.get(event_name)

func has_event(event_name: StringName) -> bool:
	return events.has(event_name) and events[event_name] != null

## Names of its events that have no stream to play.
func silent_events() -> PackedStringArray:
	var out := PackedStringArray()
	for n in events:
		var e: MDSSoundEvent = events[n]
		if not e or e.is_silent():
			out.append(str(n))
	out.sort()
	return out

## Adds the default events it lacks (silent). Returns how many were added.
func add_missing_defaults() -> int:
	var added := 0
	var all := events.duplicate()
	for n: StringName in DEFAULT_EVENTS:
		if not all.has(n) or all[n] == null:
			all[n] = default_event(n)
			added += 1
	if added > 0:
		events = all
	return added

## A new silent event set up for [param event_name]: menu events play everywhere on the UI bus,
## steps and letters have a short cooldown.
static func default_event(event_name: StringName) -> MDSSoundEvent:
	var e := MDSSoundEvent.new()
	var n := str(event_name)
	if n.begins_with("ui_"):
		e.bus = &"UI"
		e.positional = false
		e.max_voices = 2
	elif n == "dialogue_blip":
		e.bus = &"UI"
		e.positional = false
		e.cooldown = 0.04
		e.max_voices = 2
	elif n == "player_footstep":
		e.cooldown = 0.08
		e.max_voices = 2
		e.pitch_min = 0.95
		e.pitch_max = 1.05
	return e

## A bank with every default event, all silent.
static func make_default() -> MDSSoundBank:
	var b := MDSSoundBank.new()
	b.add_missing_defaults()
	return b
