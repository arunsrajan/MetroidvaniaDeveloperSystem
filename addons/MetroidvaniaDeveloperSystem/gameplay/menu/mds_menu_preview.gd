@tool
class_name MDSMenuPreview
extends Control
## A menu theme shown as the pause menu shows it, without a game: its tabs, its map with rooms of a
## world on it, its inventory with items to look at, and what stands over the game itself
## ([MDSMenuGamePreview]). The Menu themes dialog puts it in a viewport.

## Items to show the look with: [name, category, count, description].
# l10n: skip
const SAMPLE_ITEMS := [
	["Gate key", 0, 1, "Opens a gate somewhere below."], ["Old coin", 0, 1, "Worn smooth by many hands."], ["Feather", 0, 1, "Light enough to fly by itself."],
	["Red flask", 1, 3, "Restores some health."], ["Salve", 1, 2, "Cures burning."], ["Bread", 1, 5, "Still warm."],
	["Heart", 3, 1, "One more heart."], ["Glass shard", 3, 2, "Four of these make something whole."],
	["Torn page", 4, 7, "Someone wrote on both sides."], ["Journal", 4, 1, "Its last entry is missing."], ["Lantern eye", 4, 1, "It looks back."]]

var tabs: TabContainer
var map: MDSWorldMapView
var inventory: MDSMenuInventory
var skin: MDSMenuSkin
var in_game: MDSMenuGamePreview
var _title: Label
var _pin: Button
var _hint: Label

func _init() -> void:
	size = Vector2(1152, 648)
	skin = MDSMenuSkin.new()
	add_child(skin)
	tabs = TabContainer.new()
	tabs.set_anchors_preset(Control.PRESET_FULL_RECT)
	tabs.offset_left = 40.0
	tabs.offset_top = 32.0
	tabs.offset_right = -40.0
	tabs.offset_bottom = -32.0
	add_child(tabs)
	var map_box := VBoxContainer.new()
	_title = MDSGameplayUi.label(map_box, "43% complete  ·  Items 12 / 31  ·  Bosses 2 / 6", MDSGameplayUi.BASE_FONT_SIZE, MDSGameplayUi.GOLD) # l10n: skip
	map = MDSWorldMapView.new()
	map.zoomable = true
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_box.add_child(map)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 14)
	_pin = MDSGameplayUi.button(row, "Pin where I am") # l10n: skip
	_hint = MDSGameplayUi.label(row, "Wheel, LT / RT: zoom   Drag, right stick: move", 14, MDSGameplayUi.DIM) # l10n: skip
	map_box.add_child(row)
	inventory = MDSMenuInventory.new()
	for i in MDSPauseMenu.TAB_NAMES.size():
		var page: Control = map_box if i == MDSPauseMenu.Tab.MAP else (inventory if i == MDSPauseMenu.Tab.INVENTORY else Control.new())
		page.name = MDSPauseMenu.TAB_NAMES[i]
		tabs.add_child(page)
	in_game = MDSMenuGamePreview.new()
	in_game.visible = false
	add_child(in_game)

## Shows theme [param theme_data] (again after a change to it).
func show_theme(theme_data: MDSMenuTheme) -> void:
	var picked := focused_item()
	skin.setup(tabs, theme_data)
	for i in tabs.get_tab_count():
		tabs.set_tab_title(i, theme_data.heading(MDSPauseMenu.TAB_NAMES[i]))
	map.menu_theme = theme_data
	map.queue_redraw()
	inventory.setup(theme_data)
	inventory.show_entries(sample_entries())
	pick_item(picked)
	in_game.show_theme(theme_data)

## What stands over the game: health, dialogue, a notice, a prompt, a boss.
func show_game() -> void:
	in_game.visible = true
	tabs.visible = false
	skin.visible = false

## The Map tab or the Inventory tab.
func show_tab(tab: MDSPauseMenu.Tab) -> void:
	in_game.visible = false
	tabs.visible = true
	skin.visible = true
	tabs.current_tab = tab
	pick_item(focused_item())

func focused_item() -> int:
	if inventory.items:
		for s in inventory.items.slots:
			if s.has_focus():
				return s.index
	return 3

func pick_item(i: int) -> void:
	if tabs.current_tab == MDSPauseMenu.Tab.INVENTORY and is_inside_tree() and i < inventory.get_buttons().size():
		inventory.get_buttons()[i].grab_focus.call_deferred()

static func sample_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Array in SAMPLE_ITEMS:
		out.append({"id": str(e[0]).to_snake_case(), "name": e[0], "raw_name": e[0], "category": e[1], "count": e[2], "category_name": MDSInventoryScreen.CATEGORY_NAMES[e[1]], "description": e[3], "icon": null, "usable": e[1] == 1})
	return out

## Puts [param world] on the map, most of it explored; a world made up for it when it has no rooms.
func show_world(world: MDSWorld) -> void:
	var w := world if world and world.get_room_ids().size() >= 3 else sample_world()
	map.set_save_data({})
	map.world = w
	var start: String = w.data.get("start_room", "")
	if not w.has_room(start):
		start = w.get_room_ids()[0]
	map.layer = w.get_room_layer(start)
	var i := 0
	for id in w.get_room_ids():
		if w.get_room_layer(id) != map.layer:
			continue
		map.mapped_areas[w.get_room_area(id)] = true
		if i % 6 != 4 or id == start:
			map.visited_rooms[id] = true
		i += 1
	var middle := func(id: String) -> Vector2: return w.get_room_bounds(id).get_center() - w.get_origin(id)
	map.set_player(start, middle.call(start))
	# A bench, a boss and a key by the start, to see their marks.
	var near: Array = map.visited_rooms.keys()
	var at := w.get_room_bounds(start).get_center()
	near.sort_custom(func(a: String, b: String) -> bool: return w.get_room_bounds(a).get_center().distance_squared_to(at) < w.get_room_bounds(b).get_center().distance_squared_to(at))
	if near.size() > 2:
		map.mark_save_point(near[2], middle.call(near[2]))
	if near.size() > 5:
		map.set_pin("boss", w.get_room_bounds(near[5]).get_center(), map.layer, "boss")
	if near.size() > 8:
		map.set_pin("key", w.get_room_bounds(near[8]).get_center(), map.layer, "key")
	map.reset_view()
	_zoom_in.call_deferred()

## Near enough to see how rooms are drawn.
func _zoom_in() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or map._fit_scale <= 0.0:
		return
	var heights: Array = []
	for id in map.world.get_room_ids():
		heights.append(map.world.get_room_bounds(id).size.y)
	heights.sort()
	map.set_zoom(clampf(50.0 / maxf(float(heights[heights.size() / 2]) * map._fit_scale, 0.01), 1.0, 30.0))
	map.max_zoom = maxf(map.max_zoom, map.zoom)
	map.center_on(map.world.get_room_bounds(map.current_room).get_center())

## A small world of three areas, for a project that has none yet.
static func sample_world() -> MDSWorld:
	var w := MDSWorld.new()
	for a: Array in [["Old Garden", "#5a9a4c"], ["Deep Well", "#3d8fa0"], ["High Hall", "#b0763a"]]:
		w.add_area(a[0], Color.html(a[1]))
	var n := 0
	for r: Array in [[0, 0, 0, 2, 1], [0, 2, 0, 1, 2], [0, 0, 1, 2, 1], [0, 3, 0, 2, 1], [0, 3, 1, 1, 1], [0, 4, 1, 1, 1], [1, 1, 2, 1, 2], [1, 2, 2, 2, 1], [1, 2, 3, 1, 1], [1, 3, 3, 2, 1], [1, 0, 3, 1, 1], [1, 4, 2, 1, 1],
			[2, 5, 0, 1, 2], [2, 6, 0, 2, 1], [2, 6, 1, 1, 1], [2, 7, 1, 1, 2], [2, 5, 2, 2, 1]]:
		n += 1
		w.add_room("Room_%02d" % n, Rect2(r[1] * 1152.0, r[2] * 648.0, r[3] * 1152.0, r[4] * 648.0), 0, ["Old Garden", "Deep Well", "High Hall"][r[0]])
	w.auto_gates_between_touching()
	w.set_start_room("Room_08")
	return w
