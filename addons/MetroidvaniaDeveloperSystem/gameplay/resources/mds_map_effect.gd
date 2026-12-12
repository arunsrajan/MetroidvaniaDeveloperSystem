@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_map_effect.svg")
class_name MDSMapEffect
extends MDSItemEffect
## Shows the map of [member area] ([method MDSWorldGame.map_area]): put it on an upgrade item an
## [MDSShop] sells (Hollow Knight's Cornifer), or on an item used from the inventory. Empty
## [member area]: the area the player is in. Does nothing (and isn't used up) when that map is
## already known.

## The area whose map it shows (as named on the world map). Empty: the area the player is in.
@export var area := ""

func apply(_target: Node) -> bool:
	var game := MDSWorldGame.instance
	if not game:
		return false
	var a := area if not area.is_empty() else game.current_area
	if a.is_empty() or game.is_area_mapped(a):
		return false
	game.map_area(a)
	return true
