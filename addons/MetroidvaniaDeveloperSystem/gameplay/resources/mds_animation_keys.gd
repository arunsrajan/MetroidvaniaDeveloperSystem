@tool
class_name MDSAnimationKeys
extends RefCounted
## The names animations go by, and what stands in for one a character lacks: a state's name in
## snake_case ("air_dash"), a kind of move ("strike"), a player's attack ("attack_slash_1").

## The kinds of move with an animation of their own.
const MOVES: Array[StringName] = [&"strike", &"dash", &"leap", &"fly", &"vanish", &"shoot", &"zones", &"summon", &"guard", &"wait"]
## Moves that only play an animation made for them, and otherwise leave what is playing.
const EXACT: Array[StringName] = [&"wait", &"vanish", &"cue"]
## A player's animations that aren't states or attacks.
const PLAYER_EXTRAS: Array[StringName] = [&"parry", &"attack_spell", &"attack_throw", &"shadow_step"]
## What these show happens once, not over and over.
const ONE_SHOTS: Array[StringName] = [&"jump", &"wall_jump", &"air_dash", &"dash", &"ledge_climb", &"shadow_step", &"hurt", &"dead", &"parry", &"attack", &"strike", &"leap", &"shoot", &"zones", &"summon", &"vanish", &"swipe", &"slam", &"volley", &"reveal", &"turn", &"fire", &"windup", &"phase_change"]
## What plays instead of each, when it is missing. Anything else: idle.
const NEXT := {
	&"run": &"walk", &"walk": &"run", &"jump": &"fall", &"fall": &"jump", &"wall_jump": &"jump",
	&"air_dash": &"dash", &"dash": &"run", &"slide": &"crouch", &"wall_slide": &"fall",
	&"ledge_grab": &"wall_slide", &"wall_cling": &"wall_slide", &"wall_climb": &"wall_cling", &"wall_cling_slide": &"wall_cling", &"fly_end": &"fly", &"wall_run": &"wall_climb", &"wall_run_side": &"run", &"swing": &"grapple", &"shadow_step": &"dash", &"ledge_climb": &"climb", &"climb": &"wall_slide",
	&"swim": &"fall", &"glide": &"fall", &"grapple": &"jump", &"ground_pound": &"fall",
	&"parry": &"attack", &"rest": &"crouch", &"dead": &"hurt", &"stunned": &"hurt",
	&"phase_change": &"stagger", &"stagger": &"hurt",
	&"patrol": &"walk", &"chase": &"walk", &"turn": &"walk", &"retreat": &"walk", &"return": &"fly",
	&"hover": &"fly", &"fly": &"hover", &"swoop": &"dash", &"charge": &"dash", &"windup": &"aim",
	&"fire": &"shoot", &"hidden": &"dormant", &"reveal": &"attack",
	&"swipe": &"strike", &"slam": &"leap", &"volley": &"shoot", &"strike": &"attack",
	&"shoot": &"strike", &"zones": &"shoot", &"summon": &"shoot", &"leap": &"jump",
}

## The animation of state [param state_name].
static func of_state(state_name: StringName) -> StringName:
	return StringName(String(state_name).to_snake_case())

## The animation of a player's attack.
static func of_attack(attack: MDSAttackData) -> StringName:
	return StringName("attack_" + attack.id) if attack else &"attack"

## What plays when [param key] is missing.
static func next_of(key: StringName) -> StringName:
	if NEXT.has(key):
		return NEXT[key]
	return &"attack" if String(key).begins_with("attack_") else &"idle"

static func is_one_shot(key: StringName) -> bool:
	return key in ONE_SHOTS or String(key).begins_with("attack_")
