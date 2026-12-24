@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_enemy_data.svg")
class_name MDSEnemyData
extends Resource
## An enemy's definition ([MDSEnemy]): its stats, what it drops, its currency and XP, and its
## bestiary entry (the pause menu's Bestiary lists the enemies defeated).

@export var id := ""
@export var display_name := ""
@export var stats: MDSCombatStats
@export var drops: MDSDropTable
## Currency dropped: between x and y.
@export var currency_drop := Vector2i(2, 5)
## Experience given, with the LEVELS progression.
@export var xp := 0
@export_multiline var bestiary_text := ""
## Its sound when hurt (empty: the bank's [code]enemy_hurt[/code]; see [MDSSfx]).
@export var hurt_sound: MDSSoundEvent
## Its sound when it dies (empty: the bank's [code]enemy_death[/code]).
@export var death_sound: MDSSoundEvent
## A sound for each of its states ([code]Windup[/code], [code]Attack[/code], [code]Swoop[/code]...),
## as it goes into it, and for each of its fight moves, by the name of the [member MDSMove.animation]
## it plays. A looping stream follows it and lasts as long as the state or the move does.
@export var state_sounds: Dictionary[StringName, MDSSoundEvent] = {}
## Its steps, on the ground: one every [member step_stride] px.
@export var step_sound: MDSSoundEvent
@export_range(8.0, 400.0, 1.0, "suffix:px") var step_stride := 64.0
## What it says to itself while nothing happens to it...
@export var call_sound: MDSSoundEvent
## ...after between x and y seconds, again and again.
@export var call_every := Vector2(4.0, 9.0)

func get_display_name() -> String:
	return MDSGameText.t(display_name) if not display_name.is_empty() else id.capitalize()
