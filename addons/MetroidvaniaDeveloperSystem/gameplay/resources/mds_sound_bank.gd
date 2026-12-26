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

## The events the kit asks for by itself, and what each is for. Four kinds can have more of their
## own, which win when the bank has them: [code]player_footstep_<surface>[/code] and
## [code]player_land_<surface>[/code] (the [code]surface[/code] of the ground, such as
## [member MDSPlatform.surface]), [code]player_<state>[/code] (any state of the player, by its name)
## and [code]dialogue_blip_<speaker>[/code] (a voice for each speaker; the player's is
## [code]dialogue_blip_player[/code]).
const DEFAULT_EVENTS := {
	&"player_jump": "The player jumps from the ground.",
	&"player_double_jump": "The player jumps again in the air.",
	&"player_land": "The player lands on the ground.",
	&"player_footstep": "A step while running (per animation frame, or every stride).",
	&"player_dash": "The player dashes, on the ground or in the air.",
	&"player_ledge_grab": "The player catches a ledge.",
	&"player_ledge_climb": "The player pulls itself up over a ledge.",
	&"player_wall_run": "The player runs up a wall (a looping sound lasts as long as it does).",
	&"player_wall_slide": "The player slides down a wall (a looping sound lasts as long as it does).",
	&"player_wall_jump": "The player jumps off a wall.",
	&"player_slide": "The player slides or rolls.",
	&"player_swim": "The player swims (a looping sound lasts as long as it does).",
	&"player_climb": "The player climbs a ladder or a vine (a looping sound lasts as long as it does).",
	&"player_heal": "The player is healed.",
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
	&"locked": "A switch is tried that needs something else first.",
	&"door": "A gate or an arena door opens or shuts.",
	&"rewind": "An object begins going back (MDSRewindable).",
	&"rewind_done": "It is back where it was.",
	&"object_falls": "An object falls: what a rewind held up, a falling platform.",
	&"time_caught": "A loop in time is broken (MDSTimeLoop).",
	&"puzzle_solved": "A puzzle is solved (MDSPuzzle).",
	&"puzzle_wrong": "A mistake in a sequence (MDSSequence).",
	&"ground_moves": "Ground rises or sinks (MDSRisingGround; a looping sound lasts as long as it moves). ground_moves_wood: ground whose surface is wood.",
	&"current": "A current runs (MDSCurrent; a looping sound lasts as long as it runs).",
	&"current_enter": "The player gets into a current.",
	&"pour": "Something is poured from one vessel into another (MDSPour).",
	&"plane_shift": "The player steps into another plane of the room (MDSPlane).",
	&"plane_refused": "The player tries to, and something is in the way there.",
	&"anchor": "Something is held still in time (MDSAnchorable).",
	&"anchor_ends": "It goes on.",
	&"anchor_refused": "Nothing to hold is near.",
	&"pendulum": "A pendulum goes through the bottom of its swing (MDSPendulum).",
	&"cracks": "Something tall is struck and is about to fall (MDSToppling).",
	&"topples": "It lands across the way.",
	&"seesaw": "An end of a see-saw comes down (MDSSeesaw).",
	&"wheel": "A great wheel turns by one more bucket (MDSWheel).",
	&"basin_tips": "A basin tips over (MDSTippingBasin).",
	&"wave": "Its water runs along the floor (MDSWave).",
	&"gate_swings": "A gate is struck and swings round its post (MDSSwingGate).",
	&"gate_shuts": "It shuts the other way.",
	&"turntable": "A great arm sets off round its axle (MDSTurntable).",
	&"turntable_stops": "It comes to rest on the other side.",
	&"geyser_struck": "A fountain is struck and is about to come (MDSGeyser).",
	&"geyser": "Its water shoots up.",
	&"board_bends": "A bough bends under somebody (MDSSpringboard).",
	&"board_throws": "It throws them up.",
	&"jar_cut": "A great glass bell is cut loose (MDSBellJar).",
	&"jar_lands": "It comes down on the floor.",
	&"jar_bursts": "It bursts.",
	&"roller": "A heavy roller is struck and rolls off (MDSRoller).",
	&"roller_hits": "It knocks an enemy aside.",
	&"roller_stops": "It comes to rest.",
	&"gong": "A gong is struck (MDSGong).",
	&"arena_wave": "A wave of enemies comes (MDSWaveArena).",
	&"arena_won": "The last of them has fallen.",
	&"platform_leaves": "An elevator sets off.",
	&"platform_arrives": "An elevator gets there.",
	&"spring": "A spring throws the player.",
	&"checkpoint": "A checkpoint is reached.",
	&"read": "A tablet or a map board is read.",
	&"talk": "The player speaks to someone.",
	&"shop_buy": "Something is bought.",
	&"boss_wakes": "A boss fight starts.",
	&"boss_phase": "A boss goes into its next phase.",
	&"boss_staggered": "A boss is staggered.",
	&"boss_guards": "A boss's guard shuts again (MDSBoss, open_when).",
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
	elif n.begins_with("dialogue_blip"):
		e.bus = &"UI"
		e.positional = false
		e.cooldown = 0.04
		e.max_voices = 2
	elif n.begins_with("player_footstep"):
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
