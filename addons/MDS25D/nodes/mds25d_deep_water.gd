@tool
@icon("res://addons/MDS25D/icons/mds25d_deep_water.svg")
class_name MDS25DDeepWater
extends MDSHazard
## Deep water that a player who can't swim yet is put back from, and that is no hazard at all once
## they can. Lay it over an [MDSWater] with [member MDSWater.swimmable] on, its top a little under the
## surface so wading is safe. It works for any other place that needs something first: thin air, a
## gale, the cold. [member MDSHazard.control] is its own.
##
## Water that goes on into the next room ([member MDSWorldGame.stream_rooms]) stays water: a player
## swimming across the border goes on swimming.

## Conditions that make it safe (all of them): an ability, [code]flag:...[/code], [code]item:...[/code].
@export var safe_with: PackedStringArray = ["swim"]

var _asked: MDSGameplay

func _init() -> void:
	mode = Mode.RESPAWN
	look = Look.NONE
	sound = false
	damage = 1

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_asked = MDSGameplay.find_from(self)
	if _asked:
		_asked.flag_changed.connect(func(_f: String, _v: Variant) -> void: check())
		_asked.item_changed.connect(func(_id: String, _n: int) -> void: check())
		_asked.equipment_changed.connect(check)
		if _asked.get_game():
			_asked.get_game().ability_gained.connect(func(_a: String) -> void: check())
			_asked.get_game().room_loaded.connect(_swim_on.unbind(1))
	check()

## Whether it is safe now.
func is_safe() -> bool:
	return _asked != null and _asked.are_met(safe_with)

## Turns it on or off as things stand.
func check() -> void:
	if is_safe():
		turn_off()
	else:
		turn_on()

## A new room makes the player forget the water it is in; the zones it is still in are given back.
func _swim_on() -> void:
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if not is_inside_tree() or not get_parent():
		return
	for z in get_parent().find_children("*", "MDSSwimZone", true, false):
		for b in (z as Area2D).get_overlapping_bodies():
			if b is MDSPlayer and not (b as MDSPlayer).water_zones.has(z):
				(b as MDSPlayer).water_zones.append(z)
