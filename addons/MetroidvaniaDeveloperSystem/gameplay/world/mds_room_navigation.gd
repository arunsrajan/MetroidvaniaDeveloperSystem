@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_room_navigation.svg")
class_name MDSRoomNavigation
extends NavigationRegion2D
## A room's navigation, built from its collision when the game runs: the same solids the room
## check copies (tile layers, solid freeform shapes, static bodies; see
## [method MDSRoomCheck.solid_polygons]) are the walls, and the room's open space between them,
## kept [member agent_radius] away from the walls, is where enemies may go. Flyers and walkers
## steer along it ([method MDSEnemy.steer_toward]) to reach the player around walls; without it they
## head straight for the player, as before.
##
## [MDSWorldGame] gives every room with enemies or spawners one when the room loads (see
## [member MDSWorldGame.room_navigation]). Add one to a room yourself to set its numbers. It must
## be a child of the room's root.

## How far from walls a path keeps, in pixels (about half an enemy's size).
@export_range(0.0, 128.0, 1.0, "suffix:px") var agent_radius := 20.0
## The open space to navigate, in the room's coordinates. Empty: the box around the room's
## solids, grown by [member margin].
@export var bounds := Rect2()
## How far past its solids an automatic [member bounds] reaches, in pixels.
@export_range(0.0, 1024.0, 1.0, "suffix:px") var margin := 32.0

## Emitted once the navigation is built.
signal built

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	rebuild.call_deferred()

## Builds the navigation from the room's collision now. Returns whether there is open space to go.
func rebuild() -> bool:
	var room := get_parent()
	if not room:
		return false
	transform = Transform2D.IDENTITY
	var solids := MDSRoomCheck.new().solid_polygons(room)
	var area := bounds
	if area.size == Vector2.ZERO:
		for poly in solids:
			var b := MDSGeometry.bounds(poly)
			area = b if area.size == Vector2.ZERO else area.merge(b)
		area = area.grow(margin)
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return false
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(MDSGeometry.rect_polygon(area))
	for poly in solids:
		source.add_obstruction_outline(poly)
	var nav := NavigationPolygon.new()
	nav.agent_radius = agent_radius
	NavigationServer2D.bake_from_source_geometry_data(nav, source)
	navigation_polygon = nav
	built.emit()
	return nav.get_polygon_count() > 0

## The room's navigation, made under [param room] when it has none.
static func ensure(room: Node) -> MDSRoomNavigation:
	for c in room.get_children():
		if c is MDSRoomNavigation:
			return c
	var n := MDSRoomNavigation.new()
	n.name = "Navigation"
	room.add_child(n)
	return n

## Whether [param node]'s world has navigation to steer by.
static func available(node: Node2D) -> bool:
	if not node.is_inside_tree():
		return false
	var map := node.get_world_2d().navigation_map
	return map.is_valid() and not NavigationServer2D.map_get_regions(map).is_empty() and NavigationServer2D.map_get_iteration_id(map) > 0
