@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_map_station.svg")
class_name MDSMapStation
extends Area2D
## A map board in the world: pressing interact at it shows the map of [member area] (empty: the
## area of the room it is in) and, with [member open_map], opens the pause menu on the map. It can
## be used again (it stays), unlike an [MDSMapPickup].

signal used(area: String)

## The area whose map it shows (as named on the world map). Empty: the area it stands in.
@export var area := ""
## Opens the pause menu on the map after using it.
@export var open_map := true
# l10n: game
@export var prompt := "Read map"
@export var size := Vector2(48, 56):
	set(v):
		size = v
		queue_redraw()
@export var board_color := Color(0.72, 0.6, 0.4):
	set(v):
		board_color = v
		queue_redraw()

var _inside: Node2D
var _label: Label

func _ready() -> void:
	queue_redraw()
	if Engine.is_editor_hint():
		return
	add_to_group(&"mds_map_station")
	add_to_group(&"mds_stands")
	collision_layer = MDSGameplaySetup.bit("interact")
	collision_mask = MDSGameplaySetup.player_detect_mask()
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D).is_empty():
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = size + Vector2(32, 0)
		cs.position = Vector2(0, -size.y * 0.5)
		cs.shape = r
		add_child(cs)
	body_entered.connect(func(b: Node) -> void:
		if b.is_in_group(&"player") and b is Node2D:
			_inside = b
			_show_prompt(true))
	body_exited.connect(func(b: Node) -> void:
		if b == _inside:
			_inside = null
			_show_prompt(false))

## The area it maps: [member area], else the area of the room it stands in.
func get_area() -> String:
	if not area.is_empty():
		return area
	var game := MDSWorldGame.instance
	if not game or not game.world:
		return ""
	var room := game.object_id(self).get_slice("/", 0)
	return game.world.get_room_area(room) if game.world.has_room(room) else game.current_area

func _unhandled_input(event: InputEvent) -> void:
	if not _inside:
		return
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact", false, true):
		get_viewport().set_input_as_handled()
		use()

## Shows the area's map (and opens the map, with [member open_map]).
func use() -> void:
	var game := MDSWorldGame.instance
	var a := get_area()
	if game and not a.is_empty():
		var fresh := not game.is_area_mapped(a)
		game.map_area(a)
		var kit := MDSGameplay.find_from(self)
		if kit and fresh:
			kit.notice.emit(MDSGameText.tf("Map of %s", MDSGameText.t(a)))
	used.emit(a)
	if open_map and is_inside_tree():
		var menu := get_tree().get_first_node_in_group(&"mds_pause_menu")
		if menu and menu.has_method(&"open"):
			menu.call(&"open", 0) # MDSPauseMenu.Tab.MAP

func _draw() -> void:
	var r := Rect2(-size.x * 0.5, -size.y, size.x, size.y * 0.75)
	draw_line(Vector2(-size.x * 0.3, -size.y * 0.25), Vector2(-size.x * 0.3, 0), board_color.darkened(0.5), 3.0)
	draw_line(Vector2(size.x * 0.3, -size.y * 0.25), Vector2(size.x * 0.3, 0), board_color.darkened(0.5), 3.0)
	draw_rect(r, board_color)
	draw_rect(r, board_color.darkened(0.4), false, 2.0)
	var inner := r.grow(-6.0)
	draw_rect(Rect2(inner.position, inner.size * Vector2(0.45, 0.5)), board_color.darkened(0.25))
	draw_rect(Rect2(inner.position + inner.size * Vector2(0.5, 0.35), inner.size * Vector2(0.5, 0.65)), board_color.darkened(0.25))

func _show_prompt(on: bool) -> void:
	if on and not _label:
		_label = Label.new()
		_label.text = MDSGameText.t(prompt)
		_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.position = Vector2(-60, -size.y - 28)
		_label.size = Vector2(120, 20)
		_label.add_theme_color_override(&"font_color", MDSGameplayUi.GOLD)
		_label.add_theme_font_size_override(&"font_size", 14)
		add_child(_label)
		MDSMenuSkin.dress_prompt(_label, self)
		MDSMenuSkin.place_prompt(_label, Vector2(0, -size.y - 6))
	elif not on and _label:
		_label.queue_free()
		_label = null
