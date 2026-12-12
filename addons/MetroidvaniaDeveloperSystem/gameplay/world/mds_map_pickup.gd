@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_map_pickup.svg")
class_name MDSMapPickup
extends MDSPickup
## The map of an area, to pick up: taking it shows every room of [member area] on the map, dimmed
## until visited ([method MDSWorldGame.map_area]), and it is gone for good. Empty [member area]: the
## area of the room it is in. It counts as an item toward completion ([MDSCollectibles]).

## The area whose map it is (as named on the world map). Empty: the area it lies in.
@export var area := ""

func _init() -> void:
	super()
	color = Color(0.98, 0.84, 0.32)
	persistent = true

func get_grant() -> String:
	return ""

## The area it maps: [member area], else the area of the room it is in.
func get_area() -> String:
	if not area.is_empty():
		return area
	var game := MDSWorldGame.instance
	if not game or not game.world:
		return ""
	var room := game.object_id(self).get_slice("/", 0)
	return game.world.get_room_area(room) if game.world.has_room(room) else game.current_area

func _give(kit: MDSGameplay) -> void:
	var game := MDSWorldGame.instance
	var a := get_area()
	if game and not a.is_empty():
		game.map_area(a)
	kit.notice.emit(MDSGameText.tf("Map of %s", MDSGameText.t(a)) if not a.is_empty() else MDSGameText.t("Map found"))

func _draw_shape(c: Vector2) -> void:
	var r := radius
	var page := PackedVector2Array([c + Vector2(-r, -r * 0.7), c + Vector2(-r * 0.33, -r * 0.9), c + Vector2(r * 0.33, -r * 0.7),
		c + Vector2(r, -r * 0.9), c + Vector2(r, r * 0.7), c + Vector2(r * 0.33, r * 0.9), c + Vector2(-r * 0.33, r * 0.7), c + Vector2(-r, r * 0.9)])
	draw_colored_polygon(page, color)
	draw_polyline(page + PackedVector2Array([page[0]]), color.darkened(0.45), 1.5)
	draw_line(c + Vector2(-r * 0.33, -r * 0.9), c + Vector2(-r * 0.33, r * 0.7), color.darkened(0.3), 1.0)
	draw_line(c + Vector2(r * 0.33, -r * 0.7), c + Vector2(r * 0.33, r * 0.9), color.darkened(0.3), 1.0)
