@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_appears.svg")
class_name MDSAppears
extends Node
## What this node is under is only there while all of [member when] is met: a reward that lies there once
## the fight is won, a traveller who has moved on, a sign nobody can read before noon. Until then it is
## not seen, can't be touched and doesn't run, and it comes and goes as the conditions change.
##
## Works under any [Node2D] or [Node3D]: a pickup, an [MDSNPC], an [MDSBench], an [MDSPlatform]. Enemies
## have [member MDSEnemy.appears_when] of their own (they come once, and stay).

## It is there now.
signal came
## It is gone.
signal went

## The conditions: [code]flag:gate_open[/code], [code]item:key[/code], [code]boss:The Warden[/code], an
## ability's id, [code]object:Room_01/Nest[/code] (something broken or collected); [code]![/code] before
## one asks for the opposite.
@export var when: PackedStringArray = []

var there := true
var _mode := Node.PROCESS_MODE_INHERIT
var _kit: MDSGameplay

func _ready() -> void:
	if Engine.is_editor_hint() or when.is_empty():
		return
	var it := get_parent()
	if not (it is Node2D or it is Node3D):
		push_warning("MDSAppears '%s' has to be under a Node2D or a Node3D." % name)
		return
	_mode = it.process_mode
	_kit = MDSGameplay.find_from(self)
	var game := _kit.get_game() if _kit else null
	if _kit:
		_kit.flag_changed.connect(_look.unbind(2))
		_kit.item_changed.connect(_look.unbind(2))
	if game:
		game.ability_gained.connect(_look.unbind(1))
		game.defeated.connect(_look.unbind(2))
		game.completion_changed.connect(_look)
	_look()

## Whether it is there now.
func is_there() -> bool:
	return there

func _look() -> void:
	if not is_inside_tree():
		return
	var on := _kit != null and _kit.are_met(when)
	if on == there:
		return
	there = on
	var it := get_parent()
	it.set(&"visible", on)
	it.process_mode = _mode if on else Node.PROCESS_MODE_DISABLED
	if on:
		came.emit()
	else:
		went.emit()
