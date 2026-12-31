@tool
class_name MDSWorldPanel
extends Control
## Non-linear mode: draw rooms freely on a world map, place scenes on it, connect them
## with Hollow Knight-style gates and group them into areas. Data lives in a
## [code].mdsworld.json[/code] file ([MDSWorld]); MetSys is not needed.

## The room value naming a room's own 3D scene (MDS 2.5D's [code]MDS25DView.ROOM_SCENE_KEY[/code]).
const ROOM_SCENE_3D := "scene_3d"
## The files a room's Scene 3D field offers.
## The room value saying how its 3D scene's own animations play (MDS 2.5D, MDS25DView.ROOM_ANIM_KEY):
## {play, speed, clips: {clip: {play, loop, speed, flag}}}.
const ROOM_ANIMATIONS_3D := "scene_3d_animations"
const SCENE_3D_FILTERS: PackedStringArray = ["*.tscn, *.scn ; Scenes", "*.glb, *.gltf ; glTF", "*.blend ; Blender", "*.fbx ; FBX"]
const DEFAULT_FILTERS: PackedStringArray = ["Save Points", "Bosses", "Collectibles", "Teleporters", "Shops", "Enemies"]
const DEFAULT_FILTERS_ON: PackedStringArray = ["Save Points", "Bosses"]
const EXPORT_DIR := "res://mds_exports"
const SETTING_WORLD_FILE := "metroidvania_developer_system/world_file"

# l10n: text
const SECTION_TOOLS := "Map tools"
# l10n: text
const SECTION_DISPLAY := "Map display"
# l10n: text
const SECTION_MARKERS := "Markers"
# l10n: text
const SECTION_ROOM := "Room painting"
# l10n: text
const SECTION_FULL := "Full view"

enum WorldItem { NEW = 1000, OPEN, IMPORT_METSYS, RELOAD, IMPORT_IMAGE }
enum ViewItem { LABELS, AREA_LABELS, TERRAIN, PREVIEWS, GATES, MARKERS, PINS, ISSUES, GRID, LEGEND, EXPLORED }
enum ExportItem { JSON, PNG, DOT, MARKDOWN, GAME_TEXT }
enum ScenesItem { RESCAN, ADD_SCENES, AUTO_CONNECT, SETTINGS, GAME_SCENE, AUTO_DOORS, SOUND_BANK, MENU_THEMES }
enum ContextItem { OPEN, PLAY_HERE, RUN_SCENE, CREATE_SCENE, ASSIGN_SCENE, FIT, SET_START, ROUTE, LINK, DUPLICATE, DELETE, ADD_ROOM, ADD_PIN, REMOVE_PIN, ADD_GATE, COPY_ID, PAINT_ROOM, GENERATE_AREA, SELECT_AREA, AREA_CAVES, EDIT_ROOMS, MERGE_ROOMS, EDIT_AREA, MERGE_AREA, IMPORT_IMAGE, FULL_VIEW, MERGE_NEIGHBOURS }

# Data
var world_path := ""
var world: MDSWorld
var analysis: MDSAnalysis
var graph: MDSGraph
var scene_database: Dictionary = {}
var issues: Array = []
var current_filters: Dictionary = {}

# UI
## The host inserts the mode switch at the start of this box (the World section).
var toolbar: Container
var side_panel: MDSSidePanel
var side_tabs_check: CheckBox
var canvas: MDSWorldCanvas
var world_picker: OptionButton
var tool_buttons: Array[Button] = []
## The map tools' drawing mode (see [enum MDSWorldCanvas.DrawMode]).
var draw_mode_option: OptionButton
const DRAW_MODE_META := "map_draw_mode"
var layer_picker: OptionButton
var color_picker: OptionButton
var style_picker: OptionButton
var brush_spin: SpinBox
var palette: ItemList
var palette_folder: LineEdit
var palette_hide_placed: CheckBox
var view_menu: MenuButton
var scenes_menu: MenuButton
var export_menu: MenuButton
var zoom_label: Label
var route_button: Button
var undo_button: Button
var redo_button: Button
var filter_box: HFlowContainer
var sidebar: TabContainer
var room_search: LineEdit
var room_tree: Tree
var inspector_scroll: ScrollContainer
var inspector: VBoxContainer
var area_tree: Tree
var area_box: VBoxContainer
var views: MDSAnalysisViews
var status_label: Label
var progress_bar: ProgressBar
var context_menu: PopupMenu
var file_dialog: EditorFileDialog
var pin_dialog: ConfirmationDialog
var pin_text: LineEdit
var pin_kind: OptionButton
var settings_dialog: AcceptDialog
var menu_theme_dialog: MDSMenuThemeDialog
var generate_dialog: MDSAreaGenerateDialog
var dungeon_dialog: MDSDungeonGenerateDialog
var world_dialog: MDSWorldGenerateDialog
var rename_dialog: ConfirmationDialog
var rename_edit: LineEdit
var _rename_area := ""
var caves_dialog: ConfirmationDialog
var merge_dialog: MDSMergeRoomsDialog
var import_dialog: MDSMapImportDialog
var _caves_text: Label
var _caves_skip: CheckBox
var _caves_area := ""
var _caves_rooms: Array[String] = []
var game_scene_dialog: ConfirmationDialog
var game_scene_path_edit: LineEdit
var game_scene_kit_check: CheckBox

# State
var _files_ready := false ## the editor finished its startup scan and imports
var _scanner: MDSSceneScanner
var _save_timer: Timer
var _mcp_shown: Dictionary = {} ## what the Room view showed before an MCP tool wrote rooms
var _refresh_timer: Timer
var _file_timer: Timer
var _last_modified := 0
var _dialog_action := ""
var _dialog_room := ""
var _context_room := ""
var _context_pos := Vector2.ZERO
var _pending_pin_pos := Vector2.ZERO
var _link_source := ""
var _inspector_room := ""
var _inspector_signature := ""
var _inspector_info: RichTextLabel
var _selected_area := ""
var _filling_list := false
var _export_viewport: SubViewport
var room_view: MDSRoomView
## Gate nodes are added to room scenes when gates are added or connected on the map.
var _gate_state: Dictionary = {} ## room -> {gate: "to|to_gate"} at the last change
var _gate_rooms: Dictionary = {} ## rooms waiting for their gate nodes
var _gate_timer: Timer
var _gate_log: Array = [] ## automatic writes to saved scenes, for undo
var map_view_button: Button
var full_view_button: Button
var room_view_button: Button
## Physics checks of the room scenes (Issues > Geometry), in the background.
var geometry_checker: MDSGeometryChecker

func _ready() -> void:
	if is_part_of_edited_scene():
		return
	_build_ui()
	_setup_filters()
	geometry_checker = MDSGeometryChecker.new()
	add_child(geometry_checker)
	geometry_checker.progress.connect(func(current: int, total: int, path: String) -> void:
		_set_status("Checking room geometry %d/%d: %s" % [current, total, path.get_file()]))
	geometry_checker.finished.connect(func(paths: Array) -> void:
		_refresh_timer.start()
		_set_status("Checked the geometry of %d room(s): see Issues > Geometry." % paths.size()))
	_save_timer = _make_timer(0.5, _save_world)
	_refresh_timer = _make_timer(0.2, _refresh)
	_file_timer = _make_timer(1.5, _check_world_file_changed)
	_gate_timer = _make_timer(0.4, _sync_gate_nodes)
	_file_timer.one_shot = false
	_file_timer.start()
	_refresh_world_list()
	var last: String = ProjectSettings.get_setting(SETTING_WORLD_FILE, "")
	if not last.is_empty() and FileAccess.file_exists(last):
		load_world(last)
	elif world_picker.get_item_count() > 0 and world_picker.get_item_metadata(0) is String and not str(world_picker.get_item_metadata(0)).is_empty():
		load_world(world_picker.get_item_metadata(0))
	else:
		_rebuild_inspector()
		_set_status("No world yet. Use the world picker: New world... or Import from MetSys map...")

func _make_timer(wait: float, callback: Callable) -> Timer:
	var t := Timer.new()
	t.wait_time = wait
	t.one_shot = true
	t.timeout.connect(callback)
	add_child(t)
	return t

# --- UI ----------------------------------------------------------------------------------

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	# Like MetSys' editor: tools on the left, the map in the middle, tabs on the right.
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(main)
	side_panel = MDSSidePanel.new()
	main.add_child(side_panel)

	# World: mode switch (added by the host), world file, scenes, export.
	toolbar = side_panel.add_section("World")
	world_picker = OptionButton.new()
	MDSL10n.raw(world_picker) # world files, not words of the panel
	world_picker.fit_to_longest_item = false
	world_picker.clip_text = true
	world_picker.tooltip_text = "World file (.mdsworld.json)"
	world_picker.item_selected.connect(_on_world_picked)
	toolbar.add_child(world_picker)

	scenes_menu = MDSUi.menu_button("Scenes", "Scan, place and connect scenes")
	var sp := scenes_menu.get_popup()
	sp.add_item("Rescan world scenes", ScenesItem.RESCAN)
	sp.add_item("Add scenes to map...", ScenesItem.ADD_SCENES)
	sp.add_item("Add doors between touching rooms", ScenesItem.AUTO_DOORS)
	sp.add_item("Auto-connect facing gates", ScenesItem.AUTO_CONNECT)
	sp.add_separator()
	sp.add_item("Create game scene (MDSWorldGame)...", ScenesItem.GAME_SCENE)
	sp.add_item("World settings...", ScenesItem.SETTINGS)
	sp.add_item("Sound bank", ScenesItem.SOUND_BANK)
	sp.add_item("Menu themes (menus, health bar, dialogue)...", ScenesItem.MENU_THEMES)
	sp.set_item_tooltip(sp.get_item_index(ScenesItem.SOUND_BANK), "Make or open the game's sound effects (MDSSoundBank) in the Inspector: every event the game asks for, silent until you give it a sound")
	# MDS-SRP's tools (the same as Project > Tools > MDS Rendering).
	var rendering := MDSRenderingTools.make_menu(_set_status)
	sp.add_submenu_node_item("Rendering (MDS-SRP)", rendering)
	sp.id_pressed.connect(_on_scenes_menu)
	export_menu = MDSUi.menu_button("Export")
	var ep := export_menu.get_popup()
	ep.add_item("World + analysis (JSON)", ExportItem.JSON)
	ep.add_item("Map image (PNG)", ExportItem.PNG)
	ep.add_item("Room graph (Graphviz .dot)", ExportItem.DOT)
	ep.add_item("Design document (Markdown)", ExportItem.MARKDOWN)
	ep.add_separator()
	ep.add_item("Game text to translate (.pot)", ExportItem.GAME_TEXT)
	ep.set_item_tooltip(ep.get_item_index(ExportItem.GAME_TEXT), "Every text the player reads, the kit's and the game's, in one template for translators")
	ep.id_pressed.connect(_on_export_menu)
	MDSSidePanel.row(toolbar, [scenes_menu, export_menu])

	# View: the map, every room at its actual size, or the rooms selected.
	var view_section := side_panel.add_section("View")
	var view_grid := MDSSidePanel.grid(view_section, 2)
	var view_group := ButtonGroup.new()
	map_view_button = MDSUi.button("Map view", "The world map")
	map_view_button.toggle_mode = true
	map_view_button.button_group = view_group
	map_view_button.button_pressed = true
	map_view_button.pressed.connect(show_map_view)
	full_view_button = MDSUi.button("Full view", "Every room of the layer where it is on the map, at its actual size, with its scene: draw rooms (rectangles, ellipses, polygons, curvy outlines) and generate the map from them, move rooms, drop scenes to place them, paint any room. Works on an empty world too")
	full_view_button.toggle_mode = true
	full_view_button.button_group = view_group
	full_view_button.pressed.connect(func() -> void: show_full_view())
	room_view_button = MDSUi.button("Room view", "Paint the rooms selected (on the map or in the Full view), or the selected room or area: their actual contents (terrain, background, decorations)")
	room_view_button.toggle_mode = true
	room_view_button.button_group = view_group
	room_view_button.pressed.connect(_open_room_view)
	view_grid.add_child(MDSSidePanel.fill(map_view_button))
	view_grid.add_child(MDSSidePanel.fill(full_view_button))
	view_grid.add_child(MDSSidePanel.fill(room_view_button))
	side_tabs_check = CheckBox.new()
	side_tabs_check.text = "Side tabs"
	side_tabs_check.button_pressed = true
	side_tabs_check.tooltip_text = "Show the Rooms / Scenes / Inspect... tabs on the right. Hide them for a bigger map"
	side_tabs_check.toggled.connect(func(on: bool) -> void: sidebar.visible = on)
	view_grid.add_child(side_tabs_check)

	# Map tools.
	var tools := side_panel.add_section(SECTION_TOOLS)
	# How the tools draw: free-form (MDS) or on MetSys-style map cells. Kept per project in the
	# editor, not in the world: switching leaves the rooms already drawn as they are.
	draw_mode_option = OptionButton.new()
	for m in MDSWorldCanvas.DRAW_MODE_NAMES:
		draw_mode_option.add_item(m)
	draw_mode_option.tooltip_text = "How the map tools draw. MDS: free-form, on the world grid and paint cells. MetSys: on map cells a screen each, like MetSys' editor (Room: left-drag draws, right-drag erases; Gate: click the border between two cells for a passage, again to remove it; rooms move and resize by whole cells). Switch any time: the rooms already drawn stay as they are"
	draw_mode_option.item_selected.connect(func(idx: int) -> void:
		canvas.set_draw_mode(idx)
		var es := EditorInterface.get_editor_settings() if Engine.is_editor_hint() else null
		if es:
			es.set_project_metadata("mds", DRAW_MODE_META, idx)
		canvas.grab_focus())
	var saved_mode := 0
	if Engine.is_editor_hint() and EditorInterface.get_editor_settings():
		saved_mode = int(EditorInterface.get_editor_settings().get_project_metadata("mds", DRAW_MODE_META, 0))
	saved_mode = clampi(saved_mode, 0, MDSWorldCanvas.DRAW_MODE_NAMES.size() - 1)
	# The canvas is made further down: it takes the mode then.
	draw_mode_option.select(saved_mode)
	MDSSidePanel.field(tools, "Drawing", draw_mode_option)
	var tool_grid := MDSSidePanel.grid(tools, 2)
	var group := ButtonGroup.new()
	# l10n: text
	var short_names := ["Select", "Room", "Extend", "Gate", "Pin", "Paint", "Erase", "Area", "Generate", "Paint area"]
	for i in MDSWorldCanvas.TOOL_NAMES.size():
		var b := MDSUi.button(short_names[i], MDSWorldCanvas.TOOL_NAMES[i] + "\n" + MDSWorldCanvas.TOOL_HINTS[i])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == 0
		b.pressed.connect(func() -> void:
			canvas.set_tool(i)
			canvas.grab_focus())
		tool_buttons.append(b)
		tool_grid.add_child(MDSSidePanel.fill(b))
	brush_spin = SpinBox.new()
	brush_spin.min_value = 1
	brush_spin.max_value = 8
	brush_spin.value = 1
	brush_spin.prefix = "Brush"
	brush_spin.tooltip_text = "Brush size in paint cells ([ and ] on the map)"
	brush_spin.value_changed.connect(func(v: float) -> void:
		if int(v) != canvas.brush_size:
			canvas.set_brush_size(int(v)))
	tool_grid.add_child(MDSSidePanel.fill(brush_spin))
	var auto_doors := CheckBox.new()
	auto_doors.text = "Auto doors"
	auto_doors.button_pressed = true
	auto_doors.tooltip_text = "Paint: a room painted onto an area gets a door to each room of the area it touches. (Generated and painted areas always get their doors; areas dragged against each other with the Area tool connect.)"
	auto_doors.toggled.connect(func(on: bool) -> void: canvas.auto_doors = on)
	tool_grid.add_child(auto_doors)
	var merge := MDSUi.button("Merge rooms", "Merge the rooms selected (Ctrl+click, Ctrl+drag a box) into one room; one room selected merges with the rooms it touches (of its area). They must be side by side. Asks first (which room to keep, what to do with their scenes). Ctrl+M on the map")
	merge.pressed.connect(func() -> void:
		if world:
			canvas.merge_selection()
			canvas.grab_focus())
	tool_grid.add_child(MDSSidePanel.fill(merge))
	var dungeon := MDSUi.button("Dungeon...", "Generate a dungeon beside the map: an area that plays like a metroidvania (Flowing or Interlocked style), with locks, the abilities, keys and levers that open them, saves, loops, shortcuts and a boss. It can always be finished")
	dungeon.pressed.connect(open_dungeon_dialog)
	tool_grid.add_child(MDSSidePanel.fill(dungeon))
	var several := MDSUi.button("World...", "Generate several connected areas beside the map, each a dungeon of its own style: the abilities shared out between them, each area opening off an earlier one through a locked door. The whole world can always be finished")
	several.pressed.connect(open_world_dialog)
	tool_grid.add_child(MDSSidePanel.fill(several))
	undo_button = MDSUi.button("Undo", "Undo (Ctrl+Z on the map)")
	undo_button.pressed.connect(func() -> void:
		if world:
			world.undo())
	redo_button = MDSUi.button("Redo", "Redo (Ctrl+Y on the map)")
	redo_button.pressed.connect(func() -> void:
		if world:
			world.redo())
	MDSSidePanel.row(tools, [undo_button, redo_button])

	# Map display.
	var display := side_panel.add_section(SECTION_DISPLAY)
	layer_picker = OptionButton.new()
	layer_picker.item_selected.connect(func(idx: int) -> void:
		var id := layer_picker.get_item_id(idx)
		if id == 9999:
			_add_layer()
		else:
			_set_layer(id))
	MDSSidePanel.field(display, "Layer", layer_picker)
	style_picker = OptionButton.new()
	style_picker.tooltip_text = "Tileset used to draw rooms (also used by the in-game MDSWorldMapView)"
	style_picker.item_selected.connect(_on_style_picked)
	MDSSidePanel.field(display, "Style", style_picker)
	color_picker = OptionButton.new()
	# l10n: text
	var modes := [[MDSMapCanvas.ColorMode.AREA, "Area"], [MDSMapCanvas.ColorMode.ROOM_TYPE, "Room type"], [MDSMapCanvas.ColorMode.PROGRESSION, "Progression"], [MDSMapCanvas.ColorMode.SAVE_DISTANCE, "Save distance"], [MDSMapCanvas.ColorMode.STATUS, "Build status"], [MDSMapCanvas.ColorMode.PLAYTEST, "Playtest (time and deaths)"]]
	for m in modes:
		color_picker.add_item(m[1], m[0])
	color_picker.item_selected.connect(func(idx: int) -> void:
		canvas.set_color_mode(color_picker.get_item_id(idx))
		if canvas.color_mode == MDSMapCanvas.ColorMode.PLAYTEST and world:
			_set_status(canvas.playtest_summary()))
	MDSSidePanel.field(display, "Color", color_picker)

	view_menu = MDSUi.menu_button("Show on map...")
	var vp := view_menu.get_popup()
	vp.hide_on_checkable_item_selection = false
	# l10n: text
	var view_items := [
		[ViewItem.LABELS, "Room labels", "labels"], [ViewItem.AREA_LABELS, "Area names", "area_labels"],
		[ViewItem.TERRAIN, "Terrain silhouettes", "terrain"], [ViewItem.PREVIEWS, "Scene previews (room pictures, else live)", "previews"],
		[ViewItem.GATES, "Gates && connections", "gates"], [ViewItem.MARKERS, "Markers", "markers"],
		[ViewItem.PINS, "Pins", "pins"], [ViewItem.ISSUES, "Issue badges", "issues"],
		[ViewItem.GRID, "Grid", "grid"], [ViewItem.LEGEND, "Legend", "legend"],
		[ViewItem.EXPLORED, "Explored in the last playtest", "explored"],
	]
	for item in view_items:
		vp.add_check_item(item[1], item[0])
		vp.set_item_metadata(vp.get_item_index(item[0]), item[2])
	vp.id_pressed.connect(func(id: int) -> void:
		var idx := vp.get_item_index(id)
		vp.set_item_checked(idx, not vp.is_item_checked(idx))
		canvas.set_show(vp.get_item_metadata(idx), vp.is_item_checked(idx))
		if vp.get_item_metadata(idx) == "explored" and vp.is_item_checked(idx) and world:
			_set_status(canvas.explored_summary()))
	display.add_child(MDSSidePanel.fill(view_menu))

	var zoom_out := MDSUi.button("-", "Zoom out")
	zoom_out.pressed.connect(func() -> void: canvas.set_zoom(canvas.zoom / 1.25))
	zoom_label = MDSUi.label("")
	zoom_label.custom_minimum_size.x = 44
	zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var zoom_in := MDSUi.button("+", "Zoom in (or mouse wheel over the map)")
	zoom_in.pressed.connect(func() -> void: canvas.set_zoom(canvas.zoom * 1.25))
	var fit := MDSUi.button("Fit", "Fit the layer in view (F)")
	fit.pressed.connect(func() -> void: canvas.fit_to_layer())
	MDSSidePanel.row(display, [zoom_out, zoom_label, zoom_in, fit])
	route_button = MDSUi.button("Clear route", "Clear the highlighted route / highlight (Esc)")
	route_button.visible = false
	route_button.pressed.connect(_clear_route_and_highlight)
	display.add_child(route_button)

	# Marker filters.
	filter_box = HFlowContainer.new()
	side_panel.add_section(SECTION_MARKERS, filter_box)

	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(split)
	canvas = MDSWorldCanvas.new()
	canvas.draw_mode = draw_mode_option.selected if draw_mode_option else MDSWorldCanvas.DrawMode.MDS
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.custom_minimum_size = Vector2(200, 120) * MDSUi.editor_scale()
	canvas.room_selected.connect(_on_canvas_room_selected)
	canvas.room_activated.connect(_on_room_activated)
	canvas.route_requested.connect(_show_route)
	canvas.context_requested.connect(_on_canvas_context)
	canvas.hovered_changed.connect(_on_canvas_hover)
	canvas.pin_requested.connect(_request_pin)
	canvas.scenes_dropped.connect(_on_scenes_dropped)
	canvas.image_dropped.connect(func(path: String, at: Vector2) -> void: open_import_dialog(path, at))
	canvas.status_message.connect(_set_status)
	canvas.tool_changed.connect(func(t: int) -> void: tool_buttons[t].button_pressed = true)
	canvas.area_selected.connect(_on_canvas_area_selected)
	canvas.area_activated.connect(_ask_rename_area)
	canvas.generate_requested.connect(open_generate_dialog)
	canvas.merge_requested.connect(func(ids: Array[String], keep: String) -> void: ask_merge_rooms(ids, keep, "%d rooms" % ids.size(), true))
	canvas.brush_size_changed.connect(func(n: int) -> void: brush_spin.set_value_no_signal(n))
	canvas.view_changed.connect(func() -> void: zoom_label.text = "%d%%" % roundi(canvas.zoom * 100.0 / 0.06))
	# Map view (the world map) and Room view (the room's actual contents) share this spot.
	var view_box := VBoxContainer.new()
	view_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(view_box)
	view_box.add_child(canvas)
	room_view = MDSRoomView.new()
	room_view.visible = false
	room_view.saved.connect(_on_room_saved)
	room_view.status_message.connect(_set_status)
	room_view.room_requested.connect(show_room_view)
	room_view.area_caves_requested.connect(ask_area_caves)
	room_view.rooms_requested.connect(func(ids: Array[String]) -> void: _edit_rooms(ids))
	room_view.scenes_dropped.connect(func(files: PackedStringArray, at: Vector2) -> void:
		_on_scenes_dropped(files, at, true)
		room_view.refresh_full())
	room_view.generate_area_requested.connect(open_generate_dialog)
	room_view.scene_path_for = _default_scene_path
	# One room selected in the Full view: the Inspect tab shows it.
	room_view.full_tools.selection_changed.connect(func() -> void:
		var picked := room_view.full_selection()
		if picked.size() == 1 and world and world.has_room(picked[0]) and picked[0] != canvas.selected_room:
			canvas.selected_room = picked[0]
			canvas.selected_gate = ""
			_rebuild_inspector())
	view_box.add_child(room_view)
	# The Full view's tools and the Room view's brushes and actions live in the tool panel too,
	# shown with them.
	side_panel.add_section(SECTION_FULL, room_view.full_controls)
	side_panel.set_section_visible(SECTION_FULL, false)
	side_panel.add_section(SECTION_ROOM, room_view.controls)
	if Engine.is_editor_hint():
		side_panel.add_section("MCP", MDSMcpSection.new())
	side_panel.set_section_visible(SECTION_ROOM, false)

	sidebar = TabContainer.new()
	sidebar.custom_minimum_size.x = 300 * MDSUi.editor_scale()
	# A small window or a narrow dock: the tool panel collapses and the tabs shrink rather
	# than the panel running off the edge.
	resized.connect(func() -> void: MDSSidePanel.fit_row(size.x, side_panel, canvas, sidebar))
	split.add_child(sidebar)
	_build_rooms_tab()
	_build_palette_tab()
	_build_inspector_tab()
	_build_areas_tab()
	views = MDSAnalysisViews.new(self, sidebar)
	# The Room view's tile palette is a tab, shown with the Room view.
	room_view.palette.name = "Tiles"
	sidebar.add_child(room_view.palette)
	sidebar.set_tab_hidden(sidebar.get_tab_idx_from_control(room_view.palette), true)
	room_view.palette_requested.connect(func() -> void:
		side_tabs_check.button_pressed = true
		sidebar.current_tab = sidebar.get_tab_idx_from_control(room_view.palette))

	var status := HBoxContainer.new()
	root.add_child(status)
	status_label = MDSUi.label("")
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.clip_text = true
	status.add_child(status_label)
	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(160, 0)
	progress_bar.visible = false
	status.add_child(progress_bar)

	context_menu = PopupMenu.new()
	context_menu.id_pressed.connect(_on_context_menu)
	add_child(context_menu)
	file_dialog = EditorFileDialog.new()
	file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
	file_dialog.file_selected.connect(_on_file_dialog_file)
	file_dialog.files_selected.connect(_on_file_dialog_files)
	file_dialog.dir_selected.connect(func(d: String) -> void:
		if _dialog_action == "palette_folder" and world:
			world.set_setting("scene_folder", d)
			palette_folder.text = d
			_refresh_palette())
	add_child(file_dialog)
	_build_pin_dialog()
	_build_settings_dialog()
	_build_game_scene_dialog()
	_build_area_dialogs()
	for i in vp.item_count:
		var key = vp.get_item_metadata(i)
		if key is String:
			vp.set_item_checked(i, canvas.show.get(key, false))

func _build_rooms_tab() -> void:
	var box := VBoxContainer.new()
	box.name = "Rooms"
	sidebar.add_child(box)
	room_search = LineEdit.new()
	room_search.placeholder_text = "Search rooms, areas, bosses, abilities..."
	room_search.clear_button_enabled = true
	room_search.text_changed.connect(func(_t: String) -> void: _refresh_room_list())
	box.add_child(room_search)
	room_tree = Tree.new()
	room_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_tree.hide_root = true
	room_tree.columns = 3
	room_tree.column_titles_visible = true
	room_tree.set_column_title(0, "Room")
	room_tree.set_column_title(1, "Area")
	room_tree.set_column_title(2, "Sphere")
	room_tree.set_column_expand(2, false)
	room_tree.set_column_custom_minimum_width(2, 60)
	room_tree.item_selected.connect(func() -> void:
		if not _filling_list:
			select_room(room_tree.get_selected().get_metadata(0), true))
	room_tree.item_activated.connect(func() -> void: _on_room_activated(room_tree.get_selected().get_metadata(0)))
	box.add_child(room_tree)
	var add := MDSUi.button("Add scenes to map...", "Pick .tscn files to place on the map (or drag them from the FileSystem dock)")
	add.pressed.connect(func() -> void: _on_scenes_menu(ScenesItem.ADD_SCENES))
	box.add_child(add)

func _build_palette_tab() -> void:
	var box := VBoxContainer.new()
	box.name = "Scenes"
	sidebar.add_child(box)
	box.add_child(MDSUi.hint("Drag scenes onto the map: onto a painted room without a scene to fill it, or onto empty space to place it at its own size. Double-click places a scene in the middle of the view."))
	var row := HBoxContainer.new()
	box.add_child(row)
	palette_folder = LineEdit.new()
	palette_folder.placeholder_text = "res://rooms"
	palette_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MDSUi.commit_line(palette_folder, func(t: String) -> void:
		if world:
			world.set_setting("scene_folder", t.strip_edges())
			_refresh_palette())
	row.add_child(palette_folder)
	var browse := MDSUi.button("...", "Pick the scene folder")
	browse.pressed.connect(func() -> void: _open_file_dialog("palette_folder", EditorFileDialog.FILE_MODE_OPEN_DIR, []))
	row.add_child(browse)
	var refresh := MDSUi.button("Refresh", "Reload the scene list")
	refresh.pressed.connect(_refresh_palette)
	row.add_child(refresh)
	palette_hide_placed = CheckBox.new()
	palette_hide_placed.text = "Hide scenes already on the map"
	palette_hide_placed.button_pressed = true
	palette_hide_placed.toggled.connect(func(_on: bool) -> void: _refresh_palette())
	box.add_child(palette_hide_placed)
	palette = ItemList.new()
	palette.size_flags_vertical = Control.SIZE_EXPAND_FILL
	palette.select_mode = ItemList.SELECT_MULTI
	palette.fixed_icon_size = Vector2i(48, 48)
	palette.set_drag_forwarding(_palette_get_drag, Callable(), Callable())
	palette.item_activated.connect(func(i: int) -> void:
		var at := canvas.screen_to_world(canvas.size / 2.0)
		if room_view.visible and room_view.is_full():
			at = room_view.canvas.local_to_world(room_view.canvas.screen_to_local(room_view.canvas.size / 2.0))
		_on_scenes_dropped(PackedStringArray([palette.get_item_metadata(i)]), at)
		if room_view.visible and room_view.is_full():
			room_view.refresh_full())
	box.add_child(palette)

func _refresh_palette() -> void:
	if not palette:
		return
	palette.clear()
	if not world:
		return
	var folder: String = world.get_setting("scene_folder", "res://rooms")
	palette_folder.text = folder
	if not DirAccess.dir_exists_absolute(folder):
		return
	var files: Array[String] = []
	MDSSceneScanner.new().find_scene_files(folder, files)
	var placed: Dictionary = {}
	for id in world.get_room_ids():
		placed[world.get_scene_path(id)] = true
	var previewer := EditorInterface.get_resource_previewer()
	for f in files:
		if palette_hide_placed.button_pressed and placed.has(f):
			continue
		var i := palette.add_item(f.get_file().get_basename())
		palette.set_item_metadata(i, f)
		palette.set_item_tooltip(i, f + (" (already on the map)" if placed.has(f) else ""))
		previewer.queue_resource_preview(f, self, &"_on_palette_preview", f)

func _on_palette_preview(path: String, preview: Texture2D, _thumbnail: Texture2D, _userdata: Variant) -> void:
	if not preview or not palette:
		return
	for i in palette.item_count:
		if palette.get_item_metadata(i) == path:
			palette.set_item_icon(i, preview)

func _palette_get_drag(at_position: Vector2) -> Variant:
	var idx := palette.get_item_at_position(at_position, true)
	if idx < 0:
		return null
	if not palette.is_selected(idx):
		palette.select(idx)
	var files: PackedStringArray = []
	for i in palette.get_selected_items():
		files.append(palette.get_item_metadata(i))
	# Only valid while Godot is starting a drag (not when called directly).
	if palette.get_viewport().gui_is_dragging():
		var preview := Label.new()
		preview.text = ", ".join(Array(files).map(func(f: String) -> String: return f.get_file().get_basename()))
		palette.set_drag_preview(preview)
	return {"type": "files", "files": files}

func _rebuild_style_picker() -> void:
	style_picker.clear()
	var current: String = world.get_setting("map_style", "handdrawn") if world else "handdrawn"
	var ids: PackedStringArray = []
	ids.append_array(MDSMapStyle.BUILTIN)
	for t in MDSMapStyle.find_metsys_themes():
		ids.append("metsys:" + t)
	if not current in ids:
		ids.append(current)
	for sid in ids:
		style_picker.add_item(MDSMapStyle.style_display_name(sid))
		style_picker.set_item_metadata(style_picker.item_count - 1, sid)
		if sid == current:
			style_picker.select(style_picker.item_count - 1)
	style_picker.add_separator()
	style_picker.add_item("Custom tileset PNG...")
	style_picker.set_item_metadata(style_picker.item_count - 1, "__custom__")
	style_picker.add_item("Save tileset template PNG...")
	style_picker.set_item_metadata(style_picker.item_count - 1, "__template__")

func _on_style_picked(idx: int) -> void:
	var sid: String = style_picker.get_item_metadata(idx)
	if not world:
		return
	match sid:
		"__custom__":
			_rebuild_style_picker()
			_open_file_dialog("tileset", EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.png ; Tileset (4 x 5 tiles)"])
		"__template__":
			_rebuild_style_picker()
			_open_file_dialog("template", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.png ; PNG"], world.path.get_base_dir().path_join("map_tileset.png"))
		_:
			world.checkpoint()
			world.set_setting("map_style", sid)
			canvas.redraw()
			_set_status("Map style: %s" % MDSMapStyle.style_display_name(sid))

func _build_inspector_tab() -> void:
	inspector_scroll = ScrollContainer.new()
	inspector_scroll.name = "Inspect"
	inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sidebar.add_child(inspector_scroll)
	inspector = VBoxContainer.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_scroll.add_child(inspector)

func _build_areas_tab() -> void:
	# It scrolls: a long area editor (colors, parallax, backgrounds, music...) runs past the panel's
	# bottom on a short screen.
	var scroll := ScrollContainer.new()
	scroll.name = "Areas"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sidebar.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.add_child(MDSUi.hint("Areas are map zones (Hollow Knight: Crossroads, Greenpath...). Rooms take their color; new rooms drawn with the Room tool join the area marked \"new rooms\"."))
	var row := HBoxContainer.new()
	box.add_child(row)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "New area name"
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_edit)
	var add := MDSUi.button("Add", "Create an area")
	var create := func() -> void:
		if world and not name_edit.text.strip_edges().is_empty():
			world.checkpoint()
			world.add_area(name_edit.text.strip_edges())
			_selected_area = name_edit.text.strip_edges()
			name_edit.text = ""
	add.pressed.connect(create)
	name_edit.text_submitted.connect(func(_t: String) -> void: create.call())
	row.add_child(add)
	var generate := MDSUi.button("Generate...", "Generate an area beside the map: rooms (rectangles and irregular ones) with doors between them. Or drag a box with the Generate tool (N), or paint one with Paint area (M)")
	generate.pressed.connect(func() -> void:
		if world:
			open_generate_dialog(_free_box()))
	row.add_child(generate)
	var dungeon := MDSUi.button("Dungeon...", "Generate a dungeon beside the map: an area that plays like a metroidvania (Flowing or Interlocked style), with locks, saves, loops and a boss")
	dungeon.pressed.connect(open_dungeon_dialog)
	row.add_child(dungeon)
	var several := MDSUi.button("World...", "Generate several connected areas beside the map, each a dungeon of its own style, joined by locked doors")
	several.pressed.connect(open_world_dialog)
	row.add_child(several)
	area_tree = Tree.new()
	area_tree.hide_root = true
	area_tree.custom_minimum_size.y = 160
	area_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area_tree.item_selected.connect(func() -> void:
		_selected_area = area_tree.get_selected().get_metadata(0)
		# Selected on the map too: drag any of its rooms to move the whole area.
		canvas.select_area(_selected_area)
		_rebuild_area_editor()
		canvas.highlight_rooms.clear()
		for id in world.get_area_rooms(_selected_area):
			canvas.highlight_rooms[id] = true
		route_button.visible = true
		canvas.redraw())
	box.add_child(area_tree)
	area_box = VBoxContainer.new()
	box.add_child(area_box)

func _build_pin_dialog() -> void:
	pin_dialog = ConfirmationDialog.new()
	pin_dialog.title = "Add map pin"
	var box := VBoxContainer.new()
	pin_text = LineEdit.new()
	pin_text.placeholder_text = "Pin text"
	pin_text.custom_minimum_size.x = 320
	pin_text.text_submitted.connect(func(_t: String) -> void:
		pin_dialog.hide()
		_confirm_pin())
	pin_kind = OptionButton.new()
	for k in MDSAnnotations.PIN_KINDS:
		pin_kind.add_item(k.capitalize())
	box.add_child(pin_text)
	box.add_child(pin_kind)
	pin_dialog.add_child(box)
	pin_dialog.confirmed.connect(_confirm_pin)
	add_child(pin_dialog)

func _build_area_dialogs() -> void:
	generate_dialog = MDSAreaGenerateDialog.new()
	generate_dialog.generated.connect(func(r: Dictionary) -> void:
		canvas.select_area(r.area)
		if room_view.visible and room_view.is_full():
			room_view.refresh_full()
			room_view.full_tools.select(r.rooms)
		var links: Array = r.get("links", [])
		_set_status("Generated %s: %d room(s), %d door(s)%s. Drag it with the Area tool (A); double-click to rename it." % [r.area, r.rooms.size(), r.doors,
			", connected to %d area(s) it touches" % links.size() if not links.is_empty() else ""]))
	add_child(generate_dialog)
	dungeon_dialog = MDSDungeonGenerateDialog.new()
	dungeon_dialog.generated.connect(_on_dungeon_generated)
	add_child(dungeon_dialog)
	world_dialog = MDSWorldGenerateDialog.new()
	world_dialog.generated.connect(_on_world_generated)
	add_child(world_dialog)
	rename_dialog = ConfirmationDialog.new()
	rename_dialog.title = "Rename area"
	rename_edit = LineEdit.new()
	rename_edit.custom_minimum_size.x = 320
	rename_edit.text_submitted.connect(func(_t: String) -> void:
		rename_dialog.hide()
		_rename_area_now())
	rename_dialog.add_child(rename_edit)
	rename_dialog.confirmed.connect(_rename_area_now)
	add_child(rename_dialog)
	caves_dialog = ConfirmationDialog.new()
	caves_dialog.title = "Generate caves for the area"
	caves_dialog.ok_button_text = "Generate"
	var caves_box := VBoxContainer.new()
	_caves_text = MDSUi.hint("")
	_caves_text.custom_minimum_size.x = 380
	caves_box.add_child(_caves_text)
	_caves_skip = CheckBox.new()
	_caves_skip.text = "Leave rooms already painted alone"
	_caves_skip.tooltip_text = "Rooms whose scene has terrain tiles keep them; only empty and new rooms get a cave"
	caves_box.add_child(_caves_skip)
	MDSUi.scroll_content(caves_dialog, caves_box)
	caves_dialog.confirmed.connect(generate_area_caves_now)
	add_child(caves_dialog)
	merge_dialog = MDSMergeRoomsDialog.new()
	merge_dialog.merge_requested.connect(merge_rooms_now)
	add_child(merge_dialog)
	import_dialog = MDSMapImportDialog.new()
	import_dialog.imported.connect(func(r: Dictionary) -> void:
		var rooms: Array = r.get("rooms", [])
		if rooms.is_empty():
			_set_status("Nothing imported: every cell of the picture is taken on the map.")
			return
		var ids: Array[String] = []
		ids.assign(rooms)
		canvas.select_rooms(ids)
		canvas.redraw()
		_set_status("Imported %d room(s), %d area(s), %d door(s)%s. Ctrl+Z takes it back; right-click the rooms to edit them in the Room view or merge them." % [rooms.size(), r.areas.size(), r.doors,
			", %d cell(s) left out (rooms there already)" % r.skipped_cells if int(r.skipped_cells) > 0 else ""]))
	add_child(import_dialog)

## Opens Import map image (a picture of a map becomes rooms), with the picture [param path] if
## given ([param at]: where it was dropped on the map).
func open_import_dialog(path := "", at := Vector2.INF) -> void:
	if not world:
		_set_status("Open or make a world first, then import a map image into it.")
		return
	import_dialog.open(world, canvas.layer, path, at)

## Asks about merging rooms [param ids] into one ([param keep] first in the list to keep). With
## [param adjacent], rooms that touch none of the others are refused (a merge of the selection).
func ask_merge_rooms(ids: Array[String], keep := "", label := "", adjacent := false) -> void:
	if not world:
		return
	var error := world.merge_error(ids)
	if error.is_empty() and adjacent:
		var apart := MDSAreaTools.apart_from(world, ids)
		if not apart.is_empty():
			error = "%s touch%s none of the other rooms selected: merge rooms side by side (select them with Ctrl+click, or one room to merge it with the rooms it touches)." % [", ".join(apart), "es" if apart.size() == 1 else ""]
	if not error.is_empty():
		_set_status(error)
		return
	merge_dialog.open(world, ids, keep, label)

## Merges rooms [param ids] into [param keep] (see [method MDSWorld.merge_rooms]), then, as
## [param options] say ({content, generate, walls, variation, open}): brings their scenes'
## content into its scene, generates its cave, opens it in the Room view.
func merge_rooms_now(ids: Array[String], keep: String, options: Dictionary) -> void:
	var error := world.merge_error(ids, keep)
	if not error.is_empty():
		_set_status(error)
		return
	# The Room view shows rooms whose scenes change: saved, then shown again after.
	if room_view.visible:
		show_map_view()
	world.checkpoint()
	var r := world.merge_rooms(ids, keep)
	if r.has("error"):
		_set_status(str(r.error))
		return
	var id: String = r.id
	var tiles_path := str(world.get_setting("room_tileset", ""))
	var tiles := MDSTilesetFactory.get_or_create(tiles_path if not tiles_path.is_empty() else MDSRoomView.DEFAULT_TILESET)
	var notes: PackedStringArray = []
	var with_scenes: Array = r.sources.filter(func(src: Dictionary) -> bool: return not str(src.scene_path).is_empty())
	var path := world.get_scene_path(id)
	if bool(options.get("content", true)) and not with_scenes.is_empty():
		if path.is_empty():
			path = _default_scene_path(id)
			if MDSWorldSceneTools.create_scene_for_room(world, id, path) != OK:
				path = ""
		if not path.is_empty():
			var got := MDSWorldSceneTools.combine_room_scenes(world, id, r.sources, tiles)
			if got.error == OK:
				notes.append("%d tile(s), %d item(s), %d node(s) brought into its scene%s" % [got.tiles, got.items, got.nodes, ", %d free tile piece(s) (another tileset or grid)" % got.pieces if got.pieces > 0 else ""])
			else:
				notes.append("their scenes could not be brought in: %s" % MDSWorldSceneTools.last_error)
	if not path.is_empty():
		var drop: PackedStringArray = []
		for d: String in r.dropped:
			if d.begins_with(id + "/"):
				drop.append(d.substr(id.length() + 1))
		if MDSWorldSceneTools.prepare_merged_scene(world, id, drop) != OK:
			notes.append("its scene's gate nodes could not be updated: %s" % MDSWorldSceneTools.last_error)
	if bool(options.get("generate", false)):
		var fills: Dictionary = room_view.generation_fills()
		fills.parts = bool(options.get("walls", true))
		var g := MDSWorldSceneTools.generate_area_caves(world, [id], _default_scene_path, fills, tiles, false, int(options.get("variation", 0)))
		if not g.generated.is_empty():
			notes.append("a cave generated (variation %d)" % int(options.get("variation", 0)))
		for f: String in g.failed:
			notes.append("no cave: %s" % g.failed[f])
	path = world.get_scene_path(id)
	if not path.is_empty():
		EditorInterface.get_resource_filesystem().update_file(path)
		if path in EditorInterface.get_open_scenes():
			EditorInterface.reload_scene_from_path(path)
	canvas.select_rooms([id])
	var renamed: PackedStringArray = []
	for k: String in r.renamed:
		renamed.append("%s -> %s" % [k, r.renamed[k]])
	var text := "Merged %d rooms into %s%s%s. Ctrl+Z on the map takes it back." % [ids.size(), id,
		" (gates renamed: %s)" % ", ".join(renamed) if not renamed.is_empty() else "",
		"; " + "; ".join(notes) if not notes.is_empty() else ""]
	if bool(options.get("open", true)):
		show_room_view(id)
	_set_status(text)
	if not path.is_empty():
		await _scan_paths([path])

## Shows rooms [param ids] together in the Room view (an area, the rooms selected on the map),
## where they are on the map: [param active] is edited, a click on another edits that one, and
## Save saves them all. Rooms without a scene get one.
func show_rooms_view(ids: Array[String], active := "", label := "") -> void:
	if not world:
		return
	var list: Array[String] = []
	for id in ids:
		if world.has_room(id) and world.get_room_layer(id) == world.get_room_layer(ids[0]):
			list.append(id)
	if list.size() < 2:
		show_room_view(list[0] if not list.is_empty() else active)
		return
	var made := 0
	var checkpointed := false
	for id in list:
		if not world.get_scene_path(id).is_empty():
			continue
		if not checkpointed:
			world.checkpoint()
			checkpointed = true
		var path := _default_scene_path(id)
		if MDSWorldSceneTools.create_scene_for_room(world, id, path) == OK:
			EditorInterface.get_resource_filesystem().update_file(path)
			made += 1
	var error := room_view.open_rooms(world, list, active, label)
	if not error.is_empty():
		_set_status(error)
		_press_view(map_view_button)
		return
	canvas.visible = false
	room_view.visible = true
	_press_view(room_view_button)
	_show_room_sections(true)
	_set_status("Room view: %s, %d rooms where they are on the map. Edit %s; click another room to edit it (each keeps its changes and undo); Save saves them all%s." % [label if not label.is_empty() else "%d rooms" % list.size(), list.size(), room_view.room_id,
		"; %d new scene(s)" % made if made > 0 else ""])

## Opens the Generate area dialog for [param box] (paint cells) on the current layer.
func open_generate_dialog(box: Rect2i) -> void:
	if world:
		generate_dialog.open(world, box, canvas.layer, canvas.generator)

## Opens Generate dungeon ([MDSDungeonGenerateDialog]) for an area beside the map.
func open_dungeon_dialog() -> void:
	if world:
		dungeon_dialog.open(world, _free_box().position, canvas.layer)

func _on_dungeon_generated(r: Dictionary) -> void:
	canvas.select_area(r.area)
	canvas.fit_to_layer()
	var plan := MDSProgressionGraph.from_dict(r.plan)
	var locks: Array[String] = []
	for q: String in plan.meta.get("locks", []):
		locks.append(MDSDungeonGenerator.requirement_label(q))
	var dropped: Array = r.get("dropped", [])
	var text := "Generated %s: %d room(s), locks %s, %d loop(s)%s; it can be finished. Ctrl+Z takes it back." % [r.area, r.rooms.size(),
		", ".join(locks) if not locks.is_empty() else "none", plan.loop_count(),
		" (%d left out)" % dropped.size() if not dropped.is_empty() else ""]
	if not r.get("make_scenes", false):
		_set_status(text)
		return
	var ids: Array[String] = []
	ids.assign(r.rooms)
	_make_room_scenes(ids, r.area, text)

## Opens Generate world ([MDSWorldGenerateDialog]) for several areas beside the map.
func open_world_dialog() -> void:
	if world:
		world_dialog.open(world, _free_box().position, canvas.layer)

func _on_world_generated(r: Dictionary) -> void:
	var first: Dictionary = r.areas[0]
	canvas.select_area(first.name)
	canvas.fit_to_layer()
	var names: PackedStringArray = []
	for a: Dictionary in r.areas:
		names.append(a.name)
	var text := "Generated a world of %d areas (%s): %d room(s); it can be finished. Ctrl+Z takes it back." % [r.areas.size(), ", ".join(names), r.rooms.size()]
	if not r.get("make_scenes", false):
		_set_status(text)
		return
	var ids: Array[String] = []
	ids.assign(r.rooms)
	_make_room_scenes(ids, "the world", text)

## Makes the scenes of generated rooms [param ids] ([MDSGeneratedScenes]) and says how it went in
## the status line, after [param text]; [param what] names them there.
func _make_room_scenes(ids: Array[String], what: String, text: String) -> void:
	_set_status(text + " Making the room scenes...")
	await get_tree().process_frame
	if room_view.has_unsaved():
		room_view.save()
	var fills: Dictionary = room_view.generation_fills()
	var tiles_path := str(world.get_setting("room_tileset", ""))
	var tiles := MDSTilesetFactory.get_or_create(tiles_path if not tiles_path.is_empty() else MDSRoomView.DEFAULT_TILESET)
	if room_view.painter:
		room_view.close_room(false)
	# A room at a time, a frame between rooms, so the editor keeps drawing and answering while a
	# world of many rooms is built; the status line counts them.
	var built := {"made": [], "generated": [], "failed": {}, "placed": {}, "issues": {}, "margins": {}}
	for i in ids.size():
		_set_status("%s Making the room scenes: %d of %d (%s)..." % [text, i + 1, ids.size(), ids[i]])
		await get_tree().process_frame
		if not world.has_room(ids[i]):
			continue
		var one: Array[String] = [ids[i]]
		var r := MDSGeneratedScenes.build(world, one, _default_scene_path, fills, tiles, hash(what), self)
		for key in built:
			if built[key] is Array:
				built[key].append_array(r[key])
			else:
				built[key].merge(r[key])
		# The Issues tab's check of the new scene, now, while the editor is busy anyway: else
		# every room is checked again after the build, and the map stutters until all are done.
		if geometry_checks_enabled() and not world.get_scene_path(ids[i]).is_empty():
			await get_tree().process_frame
			if world.has_room(ids[i]):
				geometry_checker.check_job_now(geometry_job(ids[i]))
	var changed: Array = []
	for id in ids:
		if not world.get_scene_path(id).is_empty():
			changed.append(world.get_scene_path(id))
	for path in changed:
		EditorInterface.get_resource_filesystem().update_file(path)
	await _scan_paths(changed)
	var placed := 0
	for id in built.placed:
		placed += (built.placed[id] as Array).size()
	text = "Generated %s: %d room scene(s), %d object(s) placed (benches, pickups, levers, boss arena, door barriers)" % [what, built.generated.size(), placed]
	if not built.issues.is_empty():
		text += ". %d room(s) have problems the Issues tab lists under Geometry: %s" % [built.issues.size(), ", ".join(built.issues.keys())]
	if not built.failed.is_empty():
		var why: PackedStringArray = []
		for id in built.failed:
			why.append("%s: %s" % [id, built.failed[id]])
		text += ". Not done: " + "; ".join(why)
	_set_status(text + ". The map rooms can be taken back with Ctrl+Z; the scenes stay.")

## A box of free space beside the layer's rooms, for an area generated from the Areas tab.
func _free_box() -> Rect2i:
	var cell := world.get_paint_cell()
	var size := Vector2i(16, 10)
	var b := world.get_layer_bounds(canvas.layer)
	if b.size == Vector2.ZERO:
		var center := world.world_to_cell(canvas.screen_to_world(canvas.size / 2.0))
		return Rect2i(center - size / 2, size)
	var start := Vector2i((b.end / cell).ceil()) + Vector2i(1, 0)
	return Rect2i(Vector2i(start.x, int(floorf(b.position.y / cell.y))), size)

func _on_canvas_area_selected(group: String) -> void:
	if group.is_empty() or group.begins_with("#") or not world.has_area(group):
		return
	# Picked in the Areas tab already (this runs from its handler): the list stays as it is.
	if group != _selected_area:
		_selected_area = group
		_refresh_area_list()
	_set_status("%s: %d room(s). Drag any of its rooms (or its name) to move the whole area; it stops against its neighbours and connects to them. Double-click its name to rename it; Delete removes its rooms." % [group, world.get_area_rooms(group).size()])

func _ask_rename_area(area: String) -> void:
	if not world or not world.has_area(area):
		return
	_rename_area = area
	rename_edit.text = area
	MDSUi.popup_fitted(rename_dialog, 360)
	rename_edit.grab_focus()
	rename_edit.select_all()

func _rename_area_now() -> void:
	var new_name := rename_edit.text.strip_edges()
	var old := _rename_area
	if new_name.is_empty() or new_name == old or not world.has_area(old):
		return
	if world.has_area(new_name):
		_set_status("There is an area called %s already." % new_name)
		return
	world.checkpoint()
	if canvas.new_room_area == old:
		canvas.new_room_area = new_name
	world.rename_area(old, new_name)
	_selected_area = new_name
	canvas.select_area(new_name)
	_set_status("Renamed %s to %s." % [old, new_name])

func _build_settings_dialog() -> void:
	settings_dialog = AcceptDialog.new()
	settings_dialog.title = "World settings"
	add_child(settings_dialog)

func _build_game_scene_dialog() -> void:
	game_scene_dialog = ConfirmationDialog.new()
	game_scene_dialog.title = "Create game scene"
	game_scene_dialog.ok_button_text = "Create"
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 90)
	game_scene_dialog.add_child(box)

	var path_row := HBoxContainer.new()
	box.add_child(path_row)
	game_scene_path_edit = LineEdit.new()
	game_scene_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_row.add_child(game_scene_path_edit)
	var browse_btn := Button.new()
	browse_btn.text = "Browse..."
	browse_btn.pressed.connect(func() -> void:
		# Only fills in the path: Create makes the scene.
		_open_file_dialog("game_scene_path", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.tscn ; Scene"], game_scene_path_edit.text))
	path_row.add_child(browse_btn)

	game_scene_kit_check = CheckBox.new()
	game_scene_kit_check.text = "Include gameplay kit"
	game_scene_kit_check.button_pressed = true
	game_scene_kit_check.tooltip_text = "Includes MDSPlayer, gameplay state, HUD, pause menu and dialogue instead of placeholder nodes."
	box.add_child(game_scene_kit_check)

	game_scene_dialog.confirmed.connect(func() -> void:
		create_game_scene(game_scene_path_edit.text, game_scene_kit_check.button_pressed))
	add_child(game_scene_dialog)

func _setup_filters() -> void:
	for child in filter_box.get_children():
		child.queue_free()
	for category in DEFAULT_FILTERS:
		var cb := CheckBox.new()
		cb.text = category
		var on: bool = current_filters.get(category, category in DEFAULT_FILTERS_ON)
		cb.button_pressed = on
		current_filters[category] = on
		cb.toggled.connect(func(pressed: bool) -> void:
			current_filters[category] = pressed
			canvas.redraw())
		filter_box.add_child(cb)
	canvas.marker_filters = current_filters

# --- World files ------------------------------------------------------------------------

func _refresh_world_list() -> void:
	var found: PackedStringArray = []
	_find_world_files("res://", found, 0)
	if not world_path.is_empty() and not world_path in found:
		found.append(world_path)
	world_picker.clear()
	for p in found:
		world_picker.add_item(p.trim_prefix("res://"), world_picker.item_count)
		world_picker.set_item_metadata(world_picker.item_count - 1, p)
	world_picker.add_separator()
	world_picker.add_item("New world...", WorldItem.NEW)
	world_picker.add_item("Open world...", WorldItem.OPEN)
	world_picker.add_item("Import from MetSys map...", WorldItem.IMPORT_METSYS)
	world_picker.add_item("Import map image...", WorldItem.IMPORT_IMAGE)
	world_picker.add_item("Reload", WorldItem.RELOAD)
	_select_world_in_picker()

func _find_world_files(dir_path: String, out: PackedStringArray, depth: int) -> void:
	if depth > 6:
		return
	for f in DirAccess.get_files_at(dir_path):
		if MDSWorld.is_world_file(f):
			out.append(dir_path.path_join(f))
	for d in DirAccess.get_directories_at(dir_path):
		if not d.begins_with(".") and d != "addons" and d != EXPORT_DIR.get_file():
			_find_world_files(dir_path.path_join(d), out, depth + 1)

func _select_world_in_picker() -> void:
	for i in world_picker.item_count:
		if world_picker.get_item_metadata(i) is String and world_picker.get_item_metadata(i) == world_path:
			world_picker.select(i)
			return
	world_picker.select(-1)
	world_picker.text = "(no world)" if world_path.is_empty() else world_path.get_file()

func _on_world_picked(idx: int) -> void:
	var id := world_picker.get_item_id(idx)
	_select_world_in_picker()
	match id:
		WorldItem.NEW:
			_open_file_dialog("new_world", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*%s ; MDS World" % MDSWorld.EXTENSION], "res://world.mdsworld.json")
		WorldItem.OPEN:
			_open_file_dialog("open_world", EditorFileDialog.FILE_MODE_OPEN_FILE, MDSWorld.file_filters())
		WorldItem.IMPORT_METSYS:
			_open_file_dialog("import_metsys", EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.txt ; MetSys map data"], _metsys_map_path())
		WorldItem.RELOAD:
			load_world(world_path)
		WorldItem.IMPORT_IMAGE:
			open_import_dialog()
		_:
			load_world(world_picker.get_item_metadata(idx))

func _open_file_dialog(action: String, mode: int, filters: PackedStringArray, current_path := "") -> void:
	_dialog_action = action
	file_dialog.file_mode = mode
	file_dialog.clear_filters()
	for f in filters:
		file_dialog.add_filter(f.get_slice(";", 0).strip_edges(), f.get_slice(";", 1).strip_edges())
	if not current_path.is_empty():
		file_dialog.current_path = current_path
	file_dialog.popup_file_dialog()

func _on_file_dialog_file(p: String) -> void:
	match _dialog_action:
		"new_world":
			create_world(p)
		"open_world":
			load_world(p)
		"import_metsys":
			import_metsys_map(p)
		"assign_scene":
			if world.has_room(_dialog_room):
				world.checkpoint()
				world.set_room_scene(_dialog_room, p)
				_scan_paths([p])
		"create_scene":
			create_scene_for_room(_dialog_room, p)
		"game_scene":
			create_game_scene(p, game_scene_kit_check.button_pressed if game_scene_kit_check else true)
		"game_scene_path":
			if game_scene_path_edit:
				game_scene_path_edit.text = p
			if game_scene_dialog and not game_scene_dialog.visible:
				MDSUi.popup_fitted(game_scene_dialog, 450)
		"add_scenes":
			_on_file_dialog_files(PackedStringArray([p]))
		"tileset":
			MDSMapStyle.clear_cache()
			world.checkpoint()
			world.set_setting("map_style", "tileset:" + p)
			_rebuild_style_picker()
			canvas.redraw()
			_set_status("Map style: %s. Layout: 4 x 5 square tiles (16 edge masks + 4 inner corners), drawn in white/gray to be tinted by area color." % p.get_file())
		"template":
			var current: String = world.get_setting("map_style", "handdrawn")
			var err := MDSMapStyle.save_template(current, p)
			if Engine.is_editor_hint():
				EditorInterface.get_resource_filesystem().scan()
			_set_status("Saved %s. Edit it, then pick it with Style > Custom tileset PNG..." % p if err == OK else "Could not save %s (error %d)" % [p, err])

func _on_file_dialog_files(paths: PackedStringArray) -> void:
	if _dialog_action == "add_scenes":
		_on_scenes_dropped(paths, canvas.screen_to_world(canvas.size / 2.0))

func create_world(p: String) -> void:
	if not MDSWorld.is_world_file(p):
		p = p.get_basename().get_basename() + MDSWorld.EXTENSION
	var w := MDSWorld.new()
	w.path = p
	w.data.name = MDSWorld.base_name(p).capitalize()
	w.save()
	load_world(p)
	_set_status("Created %s. Press R and drag to draw a room, or drop scenes on the map." % p)

## Converts a MetSys MapData.txt (and its panel annotations) into a world file next to it.
func import_metsys_map(map_path: String) -> void:
	var model := MDSMapModel.load_file(map_path)
	if model.rooms.is_empty():
		_set_status("No rooms found in %s" % map_path)
		return
	var ann := MDSAnnotations.load_for_map(map_path)
	var w := MDSWorld.from_metsys(model, ann, _metsys_cell_size())
	var target := map_path.get_basename() + MDSWorld.EXTENSION
	var n := 2
	while FileAccess.file_exists(target):
		target = "%s_%d%s" % [map_path.get_basename(), n, MDSWorld.EXTENSION]
		n += 1
	w.path = target
	w.save()
	load_world(target)
	_set_status("Imported %d rooms from %s into %s" % [w.get_room_ids().size(), map_path.get_file(), target])

func _metsys_node() -> Node:
	return get_tree().root.get_node_or_null(^"MetSys") if get_tree() else null

func _metsys_map_path() -> String:
	var ms := _metsys_node()
	return ms.settings.map_data_file if ms and ms.get("settings") else "res://MapData.txt"

func _metsys_cell_size() -> Vector2:
	var ms := _metsys_node()
	return ms.settings.in_game_cell_size if ms and ms.get("settings") else Vector2(1152, 648)

func load_world(p: String) -> void:
	if p.is_empty() or not FileAccess.file_exists(p):
		_set_status("World file not found: %s" % p)
		return
	var same := p == world_path
	if world and world.changed.is_connected(_on_world_changed):
		if _save_timer.time_left > 0:
			_save_world()
		world.changed.disconnect(_on_world_changed)
	world_path = p
	world = MDSWorld.load_world(p)
	world.changed.connect(_on_world_changed)
	_gate_state = _gate_signature()
	_gate_rooms.clear()
	_gate_log.clear()
	_last_modified = FileAccess.get_modified_time(p)
	if ProjectSettings.get_setting(SETTING_WORLD_FILE, "") != p:
		ProjectSettings.set_setting(SETTING_WORLD_FILE, p)
		ProjectSettings.save()
	_refresh_world_list()
	_rebuild_layer_picker()
	_rebuild_style_picker()
	_refresh_palette()
	if not same:
		canvas.selected_room = ""
		canvas.route.clear()
		canvas.highlight_rooms.clear()
		canvas.layer = world.get_layers()[0] if not world.get_layers().is_empty() else 0
		_select_layer_in_picker(canvas.layer)
		scene_database = {}
	_refresh()
	if not same:
		_fit_when_ready()
	# The Full view edits the world: it goes on with the one loaded (another world: the map).
	if room_view and room_view.visible and room_view.is_full():
		if same:
			room_view.open_full(world, canvas.layer, room_view.full_selection())
		else:
			show_map_view()
	_rescan_world_scenes(not same)
	_set_status("Opened %s: %d rooms, %d areas" % [p.get_file(), world.get_room_ids().size(), world.get_areas().size()])

func _fit_when_ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	canvas.fit_to_layer()

func _check_world_file_changed() -> void:
	if world_path.is_empty() or not FileAccess.file_exists(world_path) or not is_visible_in_tree():
		return
	var m := FileAccess.get_modified_time(world_path)
	if m != _last_modified and _save_timer.time_left <= 0:
		_last_modified = m
		load_world(world_path)
		_set_status("World file changed on disk, reloaded.")

func _on_world_changed() -> void:
	_save_timer.start()
	_refresh_timer.start()
	canvas.redraw()
	# Once a frame at most: a drag changes the world for each room moved, each step.
	if not _gate_track_pending:
		_gate_track_pending = true
		_track_gate_changes_deferred.call_deferred()
	if room_view and room_view.visible and room_view.is_full():
		room_view.refresh_full_later()

# --- Gate nodes follow the map --------------------------------------------------------------

func _gate_signature() -> Dictionary:
	var out: Dictionary = {}
	if not world:
		return out
	for id in world.get_room_ids():
		var gates: Dictionary = {}
		for g in world.get_gates(id):
			var gd: Dictionary = world.get_gate(id, g)
			gates[g] = "%s|%s" % [gd.get("to", ""), gd.get("to_gate", "")]
		out[id] = gates
	return out

func auto_gate_nodes_enabled() -> bool:
	return world != null and bool(world.get_setting("auto_gate_nodes", true))

var _gate_track_pending := false

func _track_gate_changes_deferred() -> void:
	_gate_track_pending = false
	_track_gate_changes()

## Rooms whose gates were added or re-connected get their MDSGate nodes (batched); gates
## removed again (undo, delete) take back the nodes MDS added, if the scene is unchanged.
func _track_gate_changes() -> void:
	var now := _gate_signature()
	if auto_gate_nodes_enabled():
		for id in now:
			var before: Dictionary = _gate_state.get(id, {})
			for g in now[id]:
				if not before.has(g) or before[g] != now[id][g]:
					_gate_rooms[id] = true
		_take_back_gate_writes(now)
		if not _gate_rooms.is_empty():
			_gate_timer.start()
	_gate_state = now

func _sync_gate_nodes() -> void:
	if not world or not auto_gate_nodes_enabled():
		_gate_rooms.clear()
		return
	var written: PackedStringArray = []
	var paths: Array = []
	for id in _gate_rooms.keys():
		if not world.has_room(id):
			continue
		var path := world.get_scene_path(id)
		if path.is_empty() or not ResourceLoader.exists(path):
			continue # no scene yet: Create scene adds its gates
		var open_root: Node = null
		for r in EditorInterface.get_open_scene_roots():
			if r and r.scene_file_path == path:
				open_root = r
		var names: PackedStringArray
		if open_root:
			names = _ensure_gates_in_open_scene(id, open_root)
		else:
			var before := FileAccess.get_file_as_bytes(path)
			names = MDSWorldSceneTools.ensure_gate_nodes(world, id)
			if names.is_empty() and not MDSWorldSceneTools.last_error.is_empty():
				_set_status(MDSWorldSceneTools.last_error)
			if not names.is_empty():
				_gate_log.append({"room": id, "path": path, "gates": names, "before": before, "after": FileAccess.get_file_as_bytes(path)})
				if _gate_log.size() > 50:
					_gate_log.pop_front()
				EditorInterface.get_resource_filesystem().update_file(path)
				paths.append(path)
		for n in names:
			written.append("%s.%s" % [id, n])
	_gate_rooms.clear()
	if not paths.is_empty():
		_scan_paths(paths)
	if not written.is_empty():
		_set_status("Added MDSGate nodes to the scenes: %s. (Turn this off in World settings > Auto-add gate nodes.)" % ", ".join(written))

## Adds the missing gate nodes to a scene open in the editor, as one undoable action in
## that scene's history (the scene is marked unsaved).
func _ensure_gates_in_open_scene(id: String, root: Node) -> PackedStringArray:
	var changes := MDSWorldSceneTools.gate_node_changes(world, id, root)
	var done: PackedStringArray = []
	if changes.add.is_empty() and changes.convert.is_empty():
		return done
	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("Add MDSGate nodes (%s)" % id, UndoRedo.MERGE_DISABLE, root)
	var container: Node = root.get_node_or_null(^"Gates")
	if not container and not changes.add.is_empty():
		container = Node2D.new()
		container.name = "Gates"
		ur.add_do_method(root, "add_child", container, true)
		ur.add_do_method(container, "set_owner", root)
		ur.add_do_reference(container)
		ur.add_undo_method(root, "remove_child", container)
	for gate_name in changes.add:
		var gate := MDSWorldSceneTools.new_gate_node(world, id, gate_name)
		gate.position = MDSWorldSceneTools.gate_position(world, id, gate_name, container, root)
		ur.add_do_method(container, "add_child", gate, true)
		ur.add_do_method(gate, "set_owner", root)
		for c in gate.get_children():
			ur.add_do_method(c, "set_owner", root)
		ur.add_do_reference(gate)
		ur.add_undo_method(container, "remove_child", gate)
		done.append(gate_name)
	for node: Node2D in changes.convert:
		if node is Area2D:
			ur.add_do_method(node, "set_script", MDSGate)
			ur.add_undo_method(node, "set_script", null)
		else:
			var gate := MDSWorldSceneTools.new_gate_node(world, id, String(node.name))
			gate.transform = node.transform
			ur.add_do_method(node, "replace_by", gate, true)
			ur.add_do_method(gate, "set_owner", root)
			for c in gate.get_children():
				ur.add_do_method(c, "set_owner", root)
			ur.add_do_reference(gate)
			ur.add_undo_method(gate, "replace_by", node, true)
			ur.add_undo_reference(node)
		done.append(String(node.name))
	ur.commit_action()
	return done

## When every gate an automatic write added is gone from the map again (undo or delete)
## and the scene file is still exactly as MDS wrote it, the file is put back.
func _take_back_gate_writes(now: Dictionary) -> void:
	for i in range(_gate_log.size() - 1, -1, -1):
		var e: Dictionary = _gate_log[i]
		var gates: Dictionary = now.get(e.room, {})
		var gone := true
		for g in e.gates:
			gone = gone and not gates.has(g)
		if not gone:
			continue
		if FileAccess.file_exists(e.path) and FileAccess.get_file_as_bytes(e.path) == e.after and not e.path in EditorInterface.get_open_scenes():
			var f := FileAccess.open(e.path, FileAccess.WRITE)
			if f:
				f.store_buffer(e.before)
				f.close()
				ResourceLoader.load(e.path, "", ResourceLoader.CACHE_MODE_REPLACE) # drop the cached copy
				EditorInterface.get_resource_filesystem().update_file(e.path)
				_scan_paths([e.path])
				_set_status("Removed the MDSGate nodes MDS had added to %s." % e.path.get_file())
		_gate_log.remove_at(i)

func _save_world() -> void:
	if not world:
		return
	var err := world.save()
	if err != OK:
		_set_status("Could not save %s (error %d)" % [world.path, err])
	_last_modified = FileAccess.get_modified_time(world_path)

func _rebuild_layer_picker() -> void:
	layer_picker.clear()
	for l in world.get_layers():
		layer_picker.add_item("%d: %s" % [l, world.get_layer_name(l)], l)
	layer_picker.add_item("+ Add layer", 9999)
	_select_layer_in_picker(canvas.layer)

func _select_layer_in_picker(l: int) -> void:
	var idx := layer_picker.get_item_index(l)
	if idx >= 0:
		layer_picker.select(idx)

func _set_layer(l: int) -> void:
	canvas.set_layer(l)
	_select_layer_in_picker(l)
	_refresh_room_list()

func _add_layer() -> void:
	world.checkpoint()
	var names := world.get_layer_names()
	names.append("Layer %d" % names.size())
	world.data.layers = Array(names)
	world._touch()
	_rebuild_layer_picker()
	_set_layer(names.size() - 1)

# --- Scanning ----------------------------------------------------------------------------

func _rescan_world_scenes(full: bool) -> void:
	if not world:
		return
	var paths: Array[String] = []
	for id in world.get_room_ids():
		var p := world.get_scene_path(id)
		if not p.is_empty() and not p in paths and (full or not scene_database.has(p)):
			paths.append(p)
	if not paths.is_empty():
		_scan_paths(paths)

func _scan_paths(paths: Array) -> void:
	var typed: Array[String] = []
	typed.assign(paths)
	if _scanner and _scanner.is_scanning:
		_scanner.cancel()
	_scanner = MDSSceneScanner.new(world.get_default_room_size() if world else Vector2(1152, 648))
	var scanner := _scanner
	await _editor_files_ready()
	if scanner != _scanner:
		return
	_scanner.require_room_instance = false
	_scanner.scan_progress_updated.connect(func(current: int, total: int, file: String) -> void:
		progress_bar.visible = true
		progress_bar.max_value = total
		progress_bar.value = current
		_set_status("Scanning %d/%d: %s" % [current, total, file]))
	var db: Dictionary = await scanner.scan_paths(typed)
	if scanner != _scanner:
		return
	progress_bar.visible = false
	var merged := scene_database.duplicate()
	for p in typed:
		if db.has(p):
			merged[p] = db[p]
		else:
			merged.erase(p)
	scene_database = merged
	# The collectibles index (map item marks, completion) lives in the world file: kept up to
	# date with each scan (saved with the world when it changed).
	if world:
		MDSCollectibles.write_index(world, MDSCollectibles.lists_from_scan(world, db))
	canvas.refresh_previews()
	_refresh()
	_set_status("Scanned %d scene(s)." % typed.size())

## On the first scan, waits until the editor is past its startup and is neither scanning
## nor importing. Room scenes loaded earlier pull in resources whose imports are missing or
## stale (a tileset's new sheet), which floods the log and can stall the editor's start.
func _editor_files_ready() -> void:
	if _files_ready:
		return
	await get_tree().process_frame
	var fs := EditorInterface.get_resource_filesystem()
	while _editor_files_busy(fs):
		await get_tree().create_timer(0.25).timeout
	_files_ready = true

## Whether the editor is scanning or importing. Godot 4.6 has no is_importing(), so there this
## is the scan alone, which lasts through the imports of the editor's start.
static func _editor_files_busy(fs: Object) -> bool:
	return fs.is_scanning() or (fs.has_method(&"is_importing") and fs.call(&"is_importing"))

## Called by the host after a change of language: what is written by code is written again.
func refresh_language() -> void:
	side_panel.refresh_language()

func on_scene_saved(p: String) -> void:
	if world and not world.find_room_by_scene(p).is_empty():
		_scan_paths([p])

# --- Map view / Room view --------------------------------------------------------------------

## Shows [param button] pressed, and the other view buttons not (a button group only does that for
## clicks).
func _press_view(button: Button) -> void:
	for b in [map_view_button, full_view_button, room_view_button]:
		b.set_pressed_no_signal(b == button)

func show_map_view() -> void:
	if room_view.visible:
		# The rooms selected in the Full view stay selected on the map.
		var picked := room_view.full_selection()
		if room_view.is_full() and not picked.is_empty():
			canvas.select_rooms(picked)
		room_view.close_room(true)
	room_view.visible = false
	canvas.visible = true
	_press_view(map_view_button)
	_show_room_sections(false)
	canvas.redraw()

## Paints the room's actual contents. A room without a scene gets one first.
## After a weather field changed: the Room view shows the new weather, and a spec with
## mistakes is reported.
func _weather_changed(spec: String) -> void:
	var problem := MDSEnvironment.check(spec)
	if not problem.is_empty():
		_set_status("Weather: %s. Presets: %s." % [problem, ", ".join(MDSEnvironment.preset_ids())])
	elif not spec.strip_edges().is_empty():
		_set_status("Weather: %s." % MDSEnvironment.summary(spec))
	if room_view and room_view.visible:
		room_view.refresh_weather()

## After a parallax field changed: the Room view shows it, and a value with mistakes is reported.
func _parallax_changed(value: String) -> void:
	var problem := MDSEnvironment.check_parallax(value)
	_set_status("Parallax background: %s." % (problem if not problem.is_empty() else (value.strip_edges() if not value.strip_edges().is_empty() else "inherited")))
	if room_view and room_view.visible:
		room_view.refresh_weather()

## After an animated background field changed: the Room view shows it, and a value with
## mistakes is reported.
func _background_changed(value: String) -> void:
	var problem := MDSEnvironment.check_background(value)
	_set_status("Animated background: %s." % (problem if not problem.is_empty() else (value.strip_edges() if not value.strip_edges().is_empty() else "inherited")))
	if room_view and room_view.visible:
		room_view.refresh_weather()

func show_room_view(id: String) -> void:
	if not world or not world.has_room(id):
		_set_status("Select a room on the map first, then open the Room view.")
		_press_view(map_view_button)
		return
	if world.get_scene_path(id).is_empty():
		world.checkpoint()
		var path := _default_scene_path(id)
		var err := MDSWorldSceneTools.create_scene_for_room(world, id, path)
		if err != OK:
			_set_status(MDSWorldSceneTools.last_error if not MDSWorldSceneTools.last_error.is_empty() else "Could not create a scene for %s (error %d)." % [id, err])
			_press_view(map_view_button)
			return
		EditorInterface.get_resource_filesystem().update_file(path)
	var error := room_view.open_room(world, id)
	if not error.is_empty():
		_set_status(error)
		_press_view(map_view_button)
		return
	canvas.visible = false
	room_view.visible = true
	_press_view(room_view_button)
	_show_room_sections(true)
	var area := world.get_room_area(id)
	if not area.is_empty():
		room_view.set_area(area, MDSWorldSceneTools.area_room_order(world, area, world.get_room_layer(id)))
	_set_status("Room view: %s. Paint terrain, or press Generate cave to start from the room's shape on the map%s." % [id, " (Caves for the area does every room of %s)" % area if not area.is_empty() else ""])

## Opens the Full view: every room of the map's layer at its actual size (the rooms selected on
## the map selected there too, [param focus] in the middle of it).
func show_full_view(focus := "") -> void:
	if not world:
		_set_status("Open or make a world first (the world picker), then the Full view shows it.")
		_press_view(map_view_button)
		return
	var picked := canvas.get_selected_rooms()
	if picked.is_empty() and world.has_room(canvas.selected_room):
		picked = [canvas.selected_room]
	if room_view.visible and not room_view.is_full():
		room_view.close_room(true)
	var error := room_view.open_full(world, canvas.layer, picked)
	if not error.is_empty():
		_set_status(error)
		_press_view(map_view_button)
		return
	canvas.visible = false
	room_view.visible = true
	_press_view(full_view_button)
	_show_room_sections(true, true)
	if world.has_room(focus):
		_center_full_on.call_deferred(focus)
	var n := 0
	for id in world.get_room_ids():
		if world.get_room_layer(id) == canvas.layer:
			n += 1
	if n == 0:
		_set_status("Full view: no rooms yet. Draw them at their real size (Rectangle, Ellipse, Polygon, Curvy), then Generate map; or drop scenes from the Scenes tab.")
	else:
		_set_status("Full view: %d room(s) at their actual size. Click a room to paint it; the Full view's tools draw new rooms (then Generate map), move them, and Room view edits the ones selected." % n)

func _center_full_on(id: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var c := room_view.canvas
	if world.has_room(id):
		var b := world.get_room_bounds(id)
		c.pan = c.size / 2.0 - c.world_to_local(b.get_center()) * c.zoom
		c._apply_view()

## Edits rooms [param ids] in the Room view (one alone, or several together where they are).
func _edit_rooms(ids: Array[String]) -> void:
	if ids.size() >= 2:
		show_rooms_view(ids, ids[0], "%d rooms" % ids.size())
	elif not ids.is_empty():
		show_room_view(ids[0])

## The Room view button: the rooms selected in the Full view, or together on the map, or the
## selected room, or the selected area's rooms (shown together).
func _open_room_view() -> void:
	if room_view.visible and room_view.is_full():
		var chosen := room_view.full_selection()
		if chosen.is_empty() and room_view.painter:
			chosen = [room_view.room_id]
		if chosen.is_empty():
			_set_status("Select rooms in the Full view first (its Rooms tool: click, Ctrl+click, a box), or click one to paint it there.")
			_press_view(full_view_button)
			return
		_edit_rooms(chosen)
		return
	var picked := canvas.get_selected_rooms()
	if picked.size() >= 2:
		show_rooms_view(picked, canvas.selected_room, "%d rooms" % picked.size())
		return
	var id := canvas.selected_room
	if not world.has_room(id) and not canvas.selected_area.is_empty():
		var group := canvas.selected_area
		var order: Array[String] = MDSWorldSceneTools.area_room_order(world, group, canvas.layer) if not group.begins_with("#") else MDSAreaTools.group_rooms(world, group, canvas.layer)
		if order.size() >= 2:
			show_rooms_view(order, order[0], "Area " + group)
			return
		if not order.is_empty():
			id = order[0]
	show_room_view(id)

## Asks before generating caves in all the [param rooms] of [param area].
func ask_area_caves(area: String, rooms: Array[String] = []) -> void:
	if not world or not world.has_area(area):
		return
	if rooms.is_empty():
		rooms = MDSWorldSceneTools.area_room_order(world, area, canvas.layer)
	if rooms.is_empty():
		_set_status("%s has no rooms on this layer." % area)
		return
	_caves_area = area
	_caves_rooms = rooms
	var missing := rooms.filter(func(id: String) -> bool: return world.get_scene_path(id).is_empty()).size()
	_caves_text.text = "Generate a cave in each of the %d rooms of %s?\n\nEvery room's gates are joined by paths a player can walk, jump and climb both ways, so the whole area can be crossed and backtracked. The Room view's fills and Generate options are used (terrain, background, decor, foreground, stamps).%s\n\nThe tiles of the rooms are replaced and saved; this can't be undone with Ctrl+Z." % [rooms.size(), area, "\n%d room(s) have no scene yet: one is made for each in %s." % [missing, world.get_setting("scene_folder", "res://rooms")] if missing > 0 else ""]
	MDSUi.popup_fitted(caves_dialog, 460)

## Generates the caves [method ask_area_caves] asked about.
func generate_area_caves_now() -> void:
	if not world or _caves_rooms.is_empty():
		return
	var shown := room_view.room_id if room_view.visible else ""
	var was_full := room_view.visible and room_view.is_full()
	var shown_together: Array[String] = []
	if room_view.visible and not was_full:
		shown_together = room_view.session_rooms()
	if room_view.has_unsaved():
		room_view.save()
	# The Room view's fills and Generate options (its defaults when no room was opened there).
	var fills: Dictionary = room_view.generation_fills()
	var tiles_path := str(world.get_setting("room_tileset", ""))
	var tiles := MDSTilesetFactory.get_or_create(tiles_path if not tiles_path.is_empty() else MDSRoomView.DEFAULT_TILESET)
	if room_view.painter:
		room_view.close_room(false)
	world.checkpoint()
	var r := MDSWorldSceneTools.generate_area_caves(world, _caves_rooms, _default_scene_path, fills, tiles, _caves_skip.button_pressed, hash(_caves_area))
	var changed: Array = []
	for id in _caves_rooms:
		if not world.get_scene_path(id).is_empty():
			changed.append(world.get_scene_path(id))
	for path in changed:
		EditorInterface.get_resource_filesystem().update_file(path)
	var reopen := shown if world.has_room(shown) else _caves_rooms[0]
	if was_full:
		show_full_view()
	elif shown_together.size() >= 2:
		show_rooms_view(shown_together, reopen)
	elif room_view.visible or not shown.is_empty():
		show_room_view(reopen)
	await _scan_paths(changed)
	var text := "%s: caves generated in %d room(s)" % [_caves_area, r.generated.size()]
	if not r.made.is_empty():
		text += ", %d new scene(s)" % r.made.size()
	if not r.skipped.is_empty():
		text += ", %d already painted left alone" % r.skipped.size()
	if not r.failed.is_empty():
		var why: PackedStringArray = []
		for id in r.failed:
			why.append("%s: %s" % [id, r.failed[id]])
		text += ". Not done: " + "; ".join(why)
	_set_status(text + ".")

## The tool panel shows the map tools with the Map view and the room brushes with the
## Room view.
func _show_room_sections(room: bool, full := false) -> void:
	for section in [SECTION_TOOLS, SECTION_DISPLAY, SECTION_MARKERS]:
		side_panel.set_section_visible(section, not room)
	side_panel.set_section_visible(SECTION_FULL, room and full)
	side_panel.set_section_visible(SECTION_ROOM, room)
	var tiles := sidebar.get_tab_idx_from_control(room_view.palette)
	sidebar.set_tab_hidden(tiles, not room)
	if room:
		sidebar.current_tab = tiles
	elif sidebar.current_tab == tiles:
		sidebar.current_tab = 0

# --- MCP (see MDSMcpEditorHost) ----------------------------------------------------------------

## Saves the world now, through a temporary file.
func mcp_save_world() -> Error:
	_save_timer.stop()
	var err := MDSMcpHost.write_world_file(world)
	_last_modified = FileAccess.get_modified_time(world_path)
	return err

## The world's file was put back: takes it in as one undo step.
func mcp_reload_world() -> void:
	_save_timer.stop()
	world.checkpoint()
	world.data = MDSWorld.load_world(world_path).data
	_last_modified = FileAccess.get_modified_time(world_path)
	world.changed.emit()
	_save_timer.stop()

## Rooms' scenes are about to be written: the Room view lets go of them (it has nothing unsaved
## by now; see [method MDSMcpEditorHost.room_write_problem]).
func mcp_release_rooms() -> void:
	_mcp_shown = {
		"room": room_view.room_id if room_view.visible else "",
		"full": room_view.visible and room_view.is_full(),
		"together": room_view.session_rooms() if room_view.visible and not room_view.is_full() else [],
	}
	if room_view.painter:
		room_view.close_room(false)

func mcp_room_written(path: String) -> void:
	_on_room_saved(path)

## Shows again what [method mcp_release_rooms] let go of.
func mcp_restore_rooms() -> void:
	var was: Dictionary = _mcp_shown
	_mcp_shown = {}
	if was.is_empty() or not world:
		return
	var room: String = was.room
	if was.full:
		show_full_view()
	elif was.together.size() >= 2:
		var together: Array[String] = []
		together.assign(was.together)
		show_rooms_view(together, room)
	elif world.has_room(room):
		show_room_view(room)

func _on_room_saved(path: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(path)
	if path in EditorInterface.get_open_scenes():
		EditorInterface.reload_scene_from_path(path)
	_scan_paths([path])

# --- Refresh -------------------------------------------------------------------------------

func _refresh() -> void:
	if not world:
		return
	var geometry_on := geometry_checks_enabled()
	for p in scene_database:
		scene_database[p].geometry = geometry_checker.issues_of(p) if geometry_on else []
	graph = MDSGraph.from_world(world, scene_database)
	analysis = MDSAnalysis.new(graph, world, scene_database).run()
	issues = MDSWorldValidator.run(world, analysis, scene_database)
	canvas.issue_rooms.clear()
	for issue in issues:
		if not issue.room_id.is_empty():
			canvas.issue_rooms[issue.room_id] = maxi(canvas.issue_rooms.get(issue.room_id, 0), issue.severity)
	canvas.set_data(world, analysis, scene_database)
	# Style may change through undo/redo or the file on disk.
	var shown_style = style_picker.get_item_metadata(style_picker.selected) if style_picker.selected >= 0 else null
	if shown_style != world.get_setting("map_style", "handdrawn"):
		_rebuild_style_picker()
	undo_button.disabled = not world.can_undo()
	redo_button.disabled = not world.can_redo()
	_refresh_room_list()
	_refresh_area_list()
	views.refresh(analysis, issues, not scene_database.is_empty())
	var sig := _inspector_sig(canvas.selected_room)
	if _inspector_room != canvas.selected_room or sig != _inspector_signature:
		_rebuild_inspector()
	else:
		_update_inspector_info()
	# Rooms whose scene, shape, gates or player settings changed are checked again.
	if geometry_on and _files_ready:
		geometry_checker.check(geometry_jobs())

func geometry_checks_enabled() -> bool:
	return world != null and bool(world.get_setting("geometry_checks", true))

## One room check per room with a scene (see MDSGeometryChecker).
func geometry_jobs() -> Array:
	var jobs: Array = []
	for id in world.get_room_ids():
		var p := world.get_scene_path(id)
		if p.is_empty() or not scene_database.has(p):
			continue
		jobs.append(geometry_job(id))
	return jobs

## The room check of room [param id]'s scene for the Issues tab (see MDSGeometryChecker).
func geometry_job(id: String) -> Dictionary:
	return {"path": world.get_scene_path(id), "name": id, "rects": world.get_local_rects(id), "passages": MDSRoomCheck.passages_from_world(world, id), "player": world.get_setting("player", {})}

func _refresh_room_list() -> void:
	room_tree.clear()
	if not world or not analysis:
		return
	var root := room_tree.create_item()
	var search := room_search.text.strip_edges().to_lower()
	var ids := world.get_room_ids()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var la := world.get_room_layer(a)
		var lb := world.get_room_layer(b)
		if la != lb:
			return la < lb
		if world.get_room_area(a) != world.get_room_area(b):
			return world.get_room_area(a) < world.get_room_area(b)
		return a.naturalnocasecmp_to(b) < 0)
	for id in ids:
		var info := analysis.get_info(id)
		if not search.is_empty():
			var hay := " ".join([id, info.name, info.area, info.type, world.get_scene_path(id), ", ".join(info.boss_names), ", ".join(info.grants)]).to_lower()
			if not hay.contains(search):
				continue
		var item := room_tree.create_item(root)
		var text: String = info.name
		if world.get_room_layer(id) != canvas.layer:
			text += "  [L%d]" % world.get_room_layer(id)
		if not world.has_scene_reference(id):
			text += "  (no scene)"
		item.set_text(0, text)
		item.set_icon(0, MDSUi.type_icon(info.type))
		item.set_tooltip_text(0, "%s\n%s" % [id, world.get_scene_path(id)])
		item.set_text(1, info.area)
		if not str(info.area).is_empty():
			item.set_custom_color(1, world.get_area_color(info.area).lightened(0.3))
		var sphere: int = analysis.sphere_of.get(id, -1)
		item.set_text(2, str(sphere) if sphere >= 0 else ("locked" if id in analysis.locked else "-"))
		item.set_metadata(0, id)
		if id == canvas.selected_room:
			_filling_list = true
			item.select(0)
			_filling_list = false

func _refresh_area_list() -> void:
	area_tree.clear()
	var root := area_tree.create_item()
	for a in world.get_areas():
		var item := area_tree.create_item(root)
		var n := world.get_area_rooms(a).size()
		item.set_text(0, "%s  (%d room%s)%s" % [a, n, "" if n == 1 else "s", "  - new rooms" if a == canvas.new_room_area else ""])
		item.set_icon(0, MDSUi.color_icon(world.get_area_color(a), 14))
		item.set_metadata(0, a)
		if a == _selected_area:
			# Selected again after a refresh, not by a click: the map keeps its highlight.
			area_tree.set_block_signals(true)
			item.select(0)
			area_tree.set_block_signals(false)
	if not world.has_area(_selected_area):
		_selected_area = ""
	_rebuild_area_editor()

func _rebuild_area_editor() -> void:
	for c in area_box.get_children():
		c.queue_free()
	if _selected_area.is_empty() or not world.has_area(_selected_area):
		return
	var a := _selected_area
	var grid := GridContainer.new()
	grid.columns = 2
	area_box.add_child(grid)
	var name_edit := MDSUi.field_line(grid, "Name", a, "")
	MDSUi.commit_line(name_edit, func(t: String) -> void:
		world.checkpoint()
		if canvas.new_room_area == a:
			canvas.new_room_area = t.strip_edges()
		_selected_area = t.strip_edges()
		world.rename_area(a, t.strip_edges()))
	grid.add_child(MDSUi.label("Color"))
	var picker := ColorPickerButton.new()
	picker.color = world.get_area_color(a)
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(60, 24)
	picker.popup_closed.connect(func() -> void:
		world.checkpoint()
		world.set_area_value(a, "color", "#" + picker.color.to_html(false)))
	grid.add_child(picker)
	var zone := MDSUi.field_line(grid, "Map zone", str(world.get_areas()[a].get("map_zone", "")), "e.g. GREENHOUSE")
	zone.tooltip_text = "Id your game uses for this area (Hollow Knight calls these map zones)."
	MDSUi.commit_line(zone, func(t: String) -> void: world.set_area_value(a, "map_zone", t.strip_edges()))
	# Presentation: MDSAreaTitle, MDSMusic, MDSObjectiveBanner and MDSWorldGame read these.
	var data: Dictionary = world.get_areas()[a]
	# l10n: text
	var fields := [
		["Title", "title", "", a, "Shown by MDSAreaTitle when the player arrives. Empty: the area's name"],
		["Subtitle", "subtitle", "", "smaller line under the title", ""],
		["Music", "music", "path", "res://.../music.ogg", "Loops while the player is in this area. MDSMusic crossfades between areas and keeps playing when two areas share it"],
		["Music volume (dB)", "music_volume_db", "float", "0", ""],
		["Ambience", "ambience", "path", "res://.../wind.ogg", "Loops under the music while the player is in this area (wind, dripping water, far machinery). MDSMusic plays it; a room can have its own"],
		["Ambience volume (dB)", "ambience_volume_db", "float", "0", ""],
		["Ground", "surface", "", "e.g. sand", "What the area's ground is made of, for the player's steps on it: the sound bank's player_footstep_sand and player_land_sand play when it has them. Ground with a Surface of its own keeps it; a room can have its own"],
		["Boss music", "boss_music", "path", "res://.../boss.ogg", "MDSMusic.play_boss() starts it from silence; end_boss() returns to the area's music"],
		["Backdrop", "backdrop", "path", "world default", "MDSBackdrop (.tres) drawn in the distance behind the area's rooms. A room can have its own"],
		["Parallax", "parallax", "parallax", "world default", "Parallax background behind every room of the area (MDSWorldGame adds it as each room loads; the Room view shows it): a preset like dusk_mountains or misty_forest, or a .tscn with an MDSParallaxBackground. A room can have its own, or none"],
		["Animated bg", "background", "background", "world default", "Animated background behind every room of the area, soft and out of focus (MDSWorldGame adds it as each room loads; the Room view shows it): a style like bokeh, aurora, nebula or deep_water, or a .tscn with an MDSAnimatedBackground. It is drawn behind the parallax background: use one without a sky to see both. A room can have its own, or none"],
		["Boss room bg", "boss_background", "background", "world's boss rooms", "Animated background of the area's boss rooms (type boss or mini_boss, or a boss named in the Inspect tab), instead of the area's: blood_moon, void_pulse, arcane_vortex, infection..., or creatures (bees, spiders, songbirds, bats, owls...), or both (blood_moon, bats). Empty: the world's boss rooms background, else the area's"],
		["Weather", "weather", "weather", "world default", "Weather and effects in every room of the area (MDSWorldGame adds them as each room loads; the Room view shows them): presets like storm or sandstorm, effects like rain or fog(ground=1), comma-separated, or a .tscn of effect nodes. A room can have its own, or none"],
		["Look", "look", "look", "world default", "Render pipeline Look of the area's rooms (MDS-SRP: glow, light shafts, heat haze, color grade; MDSWorldGame swaps it as the player arrives): a ready-made one like spirit_forest or ember_depths, or an MDSPipelineAsset .tres. A room can have its own, or none"],
		["Look override", "look_override", "", "none", "A Look override blended over the area's Look (MDS-SRP): withered, restored, nightfall, golden_hour, or an MDSLookOverride .tres. A room can have its own"],
		["Darkness", "darkness", "float", "auto", "0 lit, 0.05 to 0.8 dimmed (lights carve pools around the player and enemies). Empty: automatic, from the world's Dark room share. A room can have its own"],
		["Objective", "objective", "", "e.g. Find the crypt key", "Shown by MDSObjectiveBanner on arrival and on the map until done"],
		["Done when", "objective_done_when", "", "ability:x, object:id or boss:name", "The objective completes when the player has this ability (ability:dash or just dash), this stored object (object:Room/Node) or has defeated this boss (boss:Warden)"],
	]
	for f in fields:
		var key: String = f[1]
		var kind: String = f[2]
		if kind == "weather":
			var weather_edit := MDSUi.weather_field(grid, f[0], str(data.get(key, "")), f[3], func(t: String) -> void:
				world.checkpoint()
				world.set_area_value(a, key, t.strip_edges())
				_weather_changed(t))
			weather_edit.tooltip_text = f[4]
			continue
		if kind == "look":
			var look_edit := MDSUi.look_field(grid, f[0], str(data.get(key, "")), f[3], func(t: String) -> void:
				world.checkpoint()
				world.set_area_value(a, key, t.strip_edges()))
			look_edit.tooltip_text = f[4]
			continue
		if kind == "parallax":
			var parallax_edit := MDSUi.parallax_field(grid, f[0], str(data.get(key, "")), f[3], func(t: String) -> void:
				world.checkpoint()
				world.set_area_value(a, key, t.strip_edges())
				_parallax_changed(t))
			parallax_edit.tooltip_text = f[4]
			continue
		if kind == "background":
			var background_edit := MDSUi.background_field(grid, f[0], str(data.get(key, "")), f[3], func(t: String) -> void:
				world.checkpoint()
				world.set_area_value(a, key, t.strip_edges())
				_background_changed(t))
			background_edit.tooltip_text = f[4]
			continue
		var edit := MDSUi.field_line(grid, f[0], str(data.get(key, "")), f[3])
		edit.tooltip_text = f[4]
		MDSUi.commit_line(edit, func(t: String) -> void:
			world.checkpoint()
			var value: Variant = t.strip_edges()
			if kind == "float" and not str(value).is_empty():
				value = str(value).to_float()
			world.set_area_value(a, key, value))
		if kind == "path":
			MDSUi.path_drop(edit)
	var row := HFlowContainer.new()
	area_box.add_child(row)
	var for_new := MDSUi.button("Use for new rooms", "Rooms drawn with the Room tool join this area")
	for_new.pressed.connect(func() -> void:
		canvas.new_room_area = a
		_refresh_area_list())
	row.add_child(for_new)
	var assign := MDSUi.button("Assign selected room", "Move the selected room into this area")
	assign.disabled = not world.has_room(canvas.selected_room)
	assign.pressed.connect(func() -> void:
		world.checkpoint()
		world.set_room_value(canvas.selected_room, "area", a))
	row.add_child(assign)
	var area_caves := MDSUi.button("Generate caves...", "Generate a cave in every room of the area (with the Room view's fills), every room's gates joined both ways so the area can be crossed and backtracked. Rooms without a scene get one")
	area_caves.pressed.connect(func() -> void: ask_area_caves(a))
	row.add_child(area_caves)
	var select_on_map := MDSUi.button("Select on map", "Select the area with the Area tool, to drag it as one piece (it connects to the areas it touches)")
	select_on_map.pressed.connect(func() -> void:
		canvas.set_tool(MDSWorldCanvas.Tool.AREA)
		canvas.select_area(a)
		canvas.grab_focus())
	row.add_child(select_on_map)
	var reset_label := MDSUi.button("Reset label position", "Place the area name automatically again")
	reset_label.pressed.connect(func() -> void:
		world.checkpoint()
		world.data.areas[a].erase("label_pos")
		world._touch())
	row.add_child(reset_label)
	var remove := MDSUi.button("Delete area", "Rooms keep existing but leave the area")
	remove.pressed.connect(func() -> void:
		world.checkpoint()
		world.remove_area(a))
	row.add_child(remove)

# --- Selection & canvas callbacks -----------------------------------------------------------

func select_room(id: String, center := false) -> void:
	if not world or not world.has_room(id):
		return
	if world.get_room_layer(id) != canvas.layer:
		_set_layer(world.get_room_layer(id))
	canvas.selected_room = id
	canvas.selected_gate = ""
	if center:
		canvas.center_on_room(id)
	canvas.redraw()
	_rebuild_inspector()
	_set_status("%s  %s" % [id, world.get_scene_path(id)])

func _on_canvas_room_selected(id: String) -> void:
	if not _link_source.is_empty():
		if not id.is_empty() and id != _link_source:
			world.checkpoint()
			world.add_link(_link_source, id, "")
			_set_status("Linked %s <-> %s" % [_link_source, id])
		var src := _link_source
		_link_source = ""
		canvas.selected_room = src
		_rebuild_inspector()
		return
	if id.is_empty():
		_clear_route_and_highlight()
		_rebuild_inspector()
		return
	_rebuild_inspector()
	sidebar.current_tab = inspector_scroll.get_index()
	if room_tree.get_root():
		_filling_list = true
		for item in room_tree.get_root().get_children():
			if item.get_metadata(0) == id:
				item.select(0)
		_filling_list = false

func _on_room_activated(id: String) -> void:
	var p := world.get_scene_path(id)
	if not p.is_empty():
		EditorInterface.open_scene_from_path(p)
		_set_status("Opened %s" % p)
	else:
		_dialog_room = id
		_open_file_dialog("create_scene", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.tscn ; Scene"], _default_scene_path(id))

func _on_canvas_hover(id: String, world_pos: Vector2) -> void:
	if not _link_source.is_empty():
		return
	var text := "x %d, y %d" % [world_pos.x, world_pos.y]
	if not id.is_empty():
		text += "  |  %s" % id
		var area := world.get_room_area(id)
		if not area.is_empty():
			text += "  (%s)" % area
		var local := world_pos - world.get_origin(id)
		text += "  |  scene-local %d, %d" % [local.x, local.y]
	_set_status(text)

func _show_route(from_id: String, to_id: String) -> void:
	var path := analysis.find_path(from_id, to_id)
	if path.is_empty():
		_set_status("No route between %s and %s." % [from_id, to_id])
		return
	canvas.route = path
	route_button.visible = true
	canvas.redraw()
	_set_status("Route %s -> %s: %d transitions" % [from_id, to_id, path.size() - 1])

func _clear_route_and_highlight() -> void:
	canvas.route.clear()
	canvas.highlight_rooms.clear()
	route_button.visible = false
	canvas.redraw()

func _request_pin(world_pos: Vector2) -> void:
	_pending_pin_pos = world_pos
	pin_text.text = ""
	MDSUi.popup_fitted(pin_dialog, 360)
	pin_text.grab_focus()

func _confirm_pin() -> void:
	var text := pin_text.text.strip_edges()
	if text.is_empty() or not world:
		return
	world.checkpoint()
	world.add_pin(canvas.layer, _pending_pin_pos, text, MDSAnnotations.PIN_KINDS[pin_kind.selected])
	pin_text.text = ""

func _nearest_pin(world_pos: Vector2) -> int:
	var best := -1
	var best_d := 24.0 / canvas.zoom
	var pins := world.get_pins()
	for i in pins.size():
		if int(pins[i].layer) != canvas.layer:
			continue
		var d := Vector2(float(pins[i].x), float(pins[i].y)).distance_to(world_pos)
		if d < best_d:
			best_d = d
			best = i
	return best

## Drop: onto a room without a scene assigns it; elsewhere each scene becomes a new room.
## Scenes [param files] dropped at [param world_pos] become rooms there; with [param exact] (the
## Full view, which showed where) to the pixel, else on the paint cells.
func _on_scenes_dropped(files: PackedStringArray, world_pos: Vector2, exact := false) -> void:
	if not world:
		_set_status("Create or open a world first.")
		return
	world.checkpoint()
	var target := world.room_at(world_pos, canvas.layer, true)
	if files.size() == 1 and not target.is_empty() and not world.has_scene_reference(target):
		# Fill a painted room: the scene's (0, 0) goes to the room's top-left corner, the room
		# takes the scene's name if it still has a generated one, and the scene's own gate
		# nodes are added when the room has no gates yet.
		world.rebase_origin(target, world.get_room_bounds(target).position)
		world.set_room_scene(target, files[0])
		if RegEx.create_from_string("^Room(_[0-9]+)?$").search(target):
			target = world.rename_room(target, files[0].get_file().get_basename())
		var meta := MDSSceneScanner.new(world.get_default_room_size()).analyze_scene_any(files[0])
		if world.get_gates(target).is_empty():
			MDSWorldSceneTools.import_gates(world, target, meta)
		canvas.selected_room = target
		_scan_paths([files[0]])
		_refresh_palette()
		_set_status("Filled painted room %s with %s." % [target, files[0].get_file()])
		return
	var scanner := MDSSceneScanner.new(world.get_default_room_size())
	var pos := world_pos
	var created: Array[String] = []
	var joined := 0
	var apart: PackedStringArray = []
	for f in files:
		var meta := scanner.analyze_scene_any(f)
		scene_database[f] = meta
		# Where it was dropped (the Full view shows where), else the nearest place free.
		var id := MDSWorldSceneTools.place_scene(world, f, meta, pos, canvas.layer, canvas.new_room_area, true, exact)
		created.append(id)
		var j := MDSWorldSceneTools.join_placed(world, id)
		joined += j.connected.size()
		for other in j.apart:
			apart.append("%s-%s" % [id, other])
		pos = Vector2(world.get_room_bounds(id).end.x + world.get_paint_cell().x, pos.y)
	scene_database = scene_database.duplicate()
	if not created.is_empty():
		canvas.selected_room = created[-1]
	_refresh()
	_refresh_palette()
	var text := "Placed %d scene(s): %s, each the shape its terrain covers. Gates found in the scenes were added%s." % [created.size(), ", ".join(created), " (%d joined to the rooms they touch)" % joined if joined > 0 else ""]
	if not apart.is_empty():
		text += " Touching with no door between: %s (add a gate on both with the Gate tool, or Generate cave)." % ", ".join(apart)
	_set_status(text)

# --- Inspector --------------------------------------------------------------------------------

func _inspector_sig(id: String) -> String:
	if not world or not world.has_room(id):
		return ""
	var room: Dictionary = world.data.rooms[id]
	return JSON.stringify([room.get("gates", {}), room.get("rects", []), room.get("scene", ""), room.get(ROOM_SCENE_3D, ""), room.get("area", ""), world.get_links().size(), world.get_areas().keys(), id == analysis.start_room_id if analysis else false])

## Whether a room's fields show Scene 3D: with the MDS 2.5D add-on on, or when the room already
## names a scene ([param value]), so it can be cleared with the add-on off.
static func shows_scene_3d(value: String, two_and_half_d: Variant = null) -> bool:
	if not value.strip_edges().is_empty():
		return true
	if two_and_half_d != null:
		return bool(two_and_half_d)
	return Engine.is_editor_hint() and EditorInterface.is_plugin_enabled("MDS25D")

## Sets [param key] ("play", "speed") of room [param id]'s 3D animation settings
## ([constant ROOM_ANIMATIONS_3D]), keeping the rest (the clips' own); null takes it out, and
## settings left empty go.
static func set_scene_3d_animation_value(world: MDSWorld, id: String, key: String, value: Variant) -> void:
	var v: Variant = world.get_room_value(id, ROOM_ANIMATIONS_3D, {})
	var d: Dictionary = (v as Dictionary).duplicate(true) if v is Dictionary else {}
	if value == null:
		d.erase(key)
	else:
		d[key] = value
	world.set_room_value(id, ROOM_ANIMATIONS_3D, d if not d.is_empty() else null)

func _rebuild_inspector() -> void:
	for child in inspector.get_children():
		inspector.remove_child(child)
		child.queue_free()
	_inspector_info = null
	_inspector_room = canvas.selected_room
	_inspector_signature = _inspector_sig(_inspector_room)
	if not world:
		inspector.add_child(MDSUi.hint("Non-linear mode: draw rooms freely and connect them with gates, like a Hollow Knight map.\n\nOpen the world picker in the tool panel on the left:\n- New world... starts an empty map.\n- Import from MetSys map... converts a MetSys MapData.txt."))
		return
	if not world.has_room(_inspector_room):
		inspector.add_child(MDSUi.hint("Select a room to edit it.\n\nR: draw a room, E: extend the selected room, G: add gates, P: pins.\nDrag .tscn files from the FileSystem dock onto the map to place scenes.\nDrag from a gate to another gate to connect rooms.\nDouble-click a room to open (or create) its scene. Right-click for more."))
		return
	var id := _inspector_room
	if not analysis or not analysis.room_info.has(id):
		# Room created or renamed since the last (debounced) refresh: refresh now, which
		# rebuilds the inspector with up-to-date analysis.
		_refresh()
		return
	var info := analysis.get_info(id)
	var meta: Dictionary = scene_database.get(world.get_scene_path(id), {})

	inspector.add_child(MDSUi.title(id, 18))
	var scene_path := world.get_scene_path(id)
	var path_label := MDSUi.label(scene_path if not scene_path.is_empty() else ("Missing scene: " + str(world.data.rooms[id].get("scene", "")) if world.has_scene_reference(id) else "No scene assigned"))
	path_label.modulate.a = 0.65
	path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	inspector.add_child(path_label)

	var actions := HFlowContainer.new()
	inspector.add_child(actions)
	if scene_path.is_empty():
		var create := MDSUi.button("Create scene...", "Create a new scene for this room with bounds guides and one MDSGate per gate")
		create.pressed.connect(func() -> void:
			_dialog_room = id
			_open_file_dialog("create_scene", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.tscn ; Scene"], _default_scene_path(id)))
		actions.add_child(create)
		var pick := MDSUi.button("Assign scene...", "Use an existing scene for this room")
		pick.pressed.connect(func() -> void:
			_dialog_room = id
			_open_file_dialog("assign_scene", EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.tscn, *.scn ; Scenes"]))
		actions.add_child(pick)
	else:
		var open := MDSUi.button("Open scene", "Open the room scene in the editor")
		open.pressed.connect(func() -> void: EditorInterface.open_scene_from_path(scene_path))
		actions.add_child(open)
		var play := MDSUi.button("Play from here", "Run the game starting in this room, at its save point if it has one. Right-click the map to start at an exact spot.")
		play.pressed.connect(func() -> void: _play_from(id, world.get_room_label_pos(id), true))
		actions.add_child(play)
	var start := MDSUi.button("Start room" if id == analysis.start_room_id else "Set as start", "Progression is computed from the start room")
	start.disabled = id == analysis.start_room_id
	start.pressed.connect(func() -> void:
		world.checkpoint()
		world.set_start_room(id))
	actions.add_child(start)
	var paint_room := MDSUi.button("Paint room", "Open the Room view to paint this room's terrain, background and decorations")
	paint_room.pressed.connect(func() -> void: show_room_view(id))
	actions.add_child(paint_room)
	var center := MDSUi.button("Center", "Center the map on this room")
	center.pressed.connect(func() -> void: canvas.center_on_room(id))
	actions.add_child(center)
	var dup := MDSUi.button("Duplicate", "Copy this room's shape and gates (Ctrl+D)")
	dup.pressed.connect(func() -> void:
		world.checkpoint()
		canvas.selected_room = world.duplicate_room(id))
	actions.add_child(dup)
	var del := MDSUi.button("Delete", "Delete this room (Ctrl+Z to undo)")
	del.pressed.connect(func() -> void:
		canvas.selected_gate = ""
		canvas.delete_selection())
	actions.add_child(del)

	inspector.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 2
	inspector.add_child(grid)
	var id_edit := MDSUi.field_line(grid, "Room ID", id, "")
	id_edit.tooltip_text = "Unique id used by gates and at runtime (Hollow Knight uses scene names like Crossroads_01)."
	MDSUi.commit_line(id_edit, func(t: String) -> void:
		world.checkpoint()
		canvas.selected_room = world.rename_room(id, t))
	var name_edit := MDSUi.field_line(grid, "Name", world.get_room_value(id, "name", ""), id)
	MDSUi.commit_line(name_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "name", t.strip_edges()))
	grid.add_child(MDSUi.label("Area"))
	var area_opt := OptionButton.new()
	area_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area_opt.add_item("(none)")
	area_opt.set_item_metadata(0, "")
	for a in world.get_areas():
		area_opt.add_icon_item(MDSUi.color_icon(world.get_area_color(a)), a)
		area_opt.set_item_metadata(area_opt.item_count - 1, a)
		if a == world.get_room_area(id):
			area_opt.select(area_opt.item_count - 1)
	area_opt.item_selected.connect(func(idx: int) -> void:
		world.checkpoint()
		world.set_room_value(id, "area", area_opt.get_item_metadata(idx)))
	grid.add_child(area_opt)
	var type_opt := MDSUi.field_option(grid, "Type", MDSAnnotations.ROOM_TYPES, world.get_room_value(id, "type", ""), "(auto: %s)" % (str(info.type).capitalize() if not str(info.type).is_empty() else "normal"))
	type_opt.item_selected.connect(func(idx: int) -> void:
		world.checkpoint()
		world.set_room_value(id, "type", MDSAnnotations.ROOM_TYPES[idx]))
	var status_opt := MDSUi.field_option(grid, "Status", MDSAnnotations.STATUSES, world.get_room_value(id, "status", ""), "(none)")
	status_opt.item_selected.connect(func(idx: int) -> void:
		world.checkpoint()
		world.set_room_value(id, "status", MDSAnnotations.STATUSES[idx]))
	var scanned_boss: PackedStringArray = []
	for b in meta.get("bosses", []):
		scanned_boss.append(b.name)
	var boss_edit := MDSUi.field_line(grid, "Boss", world.get_room_value(id, "boss", ""), ", ".join(scanned_boss) if not scanned_boss.is_empty() else "boss name (marks a boss room)")
	MDSUi.commit_line(boss_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "boss", t.strip_edges())
		if not t.strip_edges().is_empty() and str(world.get_room_value(id, "type", "")).is_empty():
			world.set_room_value(id, "type", "boss"))
	var scanned_grants: PackedStringArray = meta.get("grants", PackedStringArray())
	var grants_edit := MDSUi.field_line(grid, "Grants", ", ".join(world.get_room_grants(id)), ("scanned: " + ", ".join(scanned_grants)) if not scanned_grants.is_empty() else "abilities/keys found here, e.g. dash")
	MDSUi.commit_line(grants_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "grants", Array(MDSAnnotations.parse_list(t))))
	grid.add_child(MDSUi.label("Layer"))
	var layer_spin := SpinBox.new()
	layer_spin.min_value = 0
	layer_spin.max_value = 64
	layer_spin.value = world.get_room_layer(id)
	layer_spin.value_changed.connect(func(v: float) -> void:
		world.checkpoint()
		world.data.rooms[id].layer = int(v)
		world._touch()
		_rebuild_layer_picker())
	grid.add_child(layer_spin)
	var area_data: Dictionary = world.get_areas().get(world.get_room_area(id), {})
	var inherited := str(area_data.get("backdrop", world.get_setting("backdrop", "")))
	var backdrop_edit := MDSUi.field_line(grid, "Backdrop", str(world.get_room_value(id, "backdrop", "")), inherited.get_file() if not inherited.is_empty() else "none")
	backdrop_edit.tooltip_text = "MDSBackdrop (.tres) drawn in the distance behind this room. Empty: the area's, else the world's"
	MDSUi.path_drop(backdrop_edit)
	MDSUi.commit_line(backdrop_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "backdrop", t.strip_edges()))
	var inherited_look := str(area_data.get("look", world.get_setting("look", ""))).strip_edges()
	var look_edit := MDSUi.look_field(grid, "Look", str(world.get_room_value(id, "look", "")), "area: %s" % inherited_look.get_file() if not inherited_look.is_empty() else "none", func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "look", t.strip_edges()))
	look_edit.tooltip_text = "Render pipeline Look of this room (MDS-SRP). Empty: the area's, else the world's; none: no pipeline here"
	var override_edit := MDSUi.field_line(grid, "Look override", str(world.get_room_value(id, "look_override", "")), "area: %s" % area_data.look_override if area_data.has("look_override") else "none")
	override_edit.tooltip_text = "A Look override blended over this room's Look (MDS-SRP): withered, restored, nightfall, golden_hour, or an MDSLookOverride .tres. Empty: the area's; none: no override here"
	MDSUi.commit_line(override_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "look_override", t.strip_edges()))
	var inherited_weather := str(area_data.get("weather", world.get_setting("weather", ""))).strip_edges()
	var weather_edit := MDSUi.weather_field(grid, "Weather", str(world.get_room_value(id, "weather", "")), "area: %s" % MDSEnvironment.summary(inherited_weather) if not inherited_weather.is_empty() else "none", func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "weather", t.strip_edges())
		_weather_changed(t))
	weather_edit.tooltip_text = "Weather and effects in this room (MDSWorldGame adds them as it loads). Empty: the area's, else the world's; none: no weather here (a room under cover in a stormy area)"
	var inherited_parallax := str(area_data.get("parallax", world.get_setting("parallax", ""))).strip_edges()
	var parallax_edit := MDSUi.parallax_field(grid, "Parallax", str(world.get_room_value(id, "parallax", "")), "area: %s" % inherited_parallax if not inherited_parallax.is_empty() else "none", func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "parallax", t.strip_edges())
		_parallax_changed(t))
	parallax_edit.tooltip_text = "Parallax background behind this room. Empty: the area's, else the world's; none: none here"
	var inherited_background := MDSEnvironment.background_for_room(world, id) if str(world.get_room_value(id, "background", "")).strip_edges().is_empty() else ""
	var background_edit := MDSUi.background_field(grid, "Animated bg", str(world.get_room_value(id, "background", "")), "inherited: %s" % inherited_background if not inherited_background.is_empty() else "none", func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "background", t.strip_edges())
		_background_changed(t))
	background_edit.tooltip_text = "Animated background behind this room, soft and out of focus. Empty: for a boss room the boss rooms background, else the area's, else the world's; none: none here"
	if shows_scene_3d(str(world.get_room_value(id, ROOM_SCENE_3D, ""))):
		var scene_3d_edit := MDSUi.file_field(grid, "Scene 3D", str(world.get_room_value(id, ROOM_SCENE_3D, "")), "built from collision", SCENE_3D_FILTERS, "Pick this room's 3D scene", func(t: String) -> void:
			world.checkpoint()
			world.set_room_value(id, ROOM_SCENE_3D, t.strip_edges()))
		scene_3d_edit.tooltip_text = "MDS 2.5D: a 3D scene (.tscn, .glb, .gltf, .blend, .fbx) shown as this room in place of the one built from its collision. Its origin is the room's origin; 1 m is the view's pixels per metre. Empty: built from collision"
		if not str(world.get_room_value(id, ROOM_SCENE_3D, "")).strip_edges().is_empty():
			var anims: Variant = world.get_room_value(id, ROOM_ANIMATIONS_3D, {})
			var anim_d: Dictionary = anims if anims is Dictionary else {}
			grid.add_child(MDSUi.label("3D animations"))
			var play_check := CheckBox.new()
			play_check.text = "Play"
			play_check.button_pressed = bool(anim_d.get("play", true))
			play_check.tooltip_text = "MDS 2.5D: plays the animations made in the 3D scene (a .glb's clips from Blender: a turning wheel, swaying plants) as the room loads, all at once, looping. Off: they stand still until game code plays them. One clip at a time (play, loop, speed, a flag that plays it): the 2.5D dock's Animations button"
			play_check.toggled.connect(func(on: bool) -> void:
				world.checkpoint()
				set_scene_3d_animation_value(world, id, "play", null if on else false))
			grid.add_child(play_check)
			var speed_edit := MDSUi.field_line(grid, "3D anim speed", str(anim_d.get("speed", "")) if anim_d.has("speed") else "", "1")
			speed_edit.tooltip_text = "MDS 2.5D: how fast the 3D scene's animations play (1 as made, 0.5 half speed, 0 still). Empty: 1"
			MDSUi.commit_line(speed_edit, func(t: String) -> void:
				world.checkpoint()
				set_scene_3d_animation_value(world, id, "speed", null if t.strip_edges().is_empty() else maxf(t.to_float(), 0.0)))
	var cam_zoom_edit := MDSUi.field_line(grid, "Camera zoom", str(world.get_room_value(id, MDSRoomCamera.ROOM_ZOOM_KEY, "")), "auto")
	cam_zoom_edit.tooltip_text = "The camera's zoom in this room (1: as set, 2: twice as close, 0.5: twice as far) when World settings > Camera > Auto zoom is Per room or Fit. The camera glides to it as the player comes in. Empty: the world's zoom, or the fitted one"
	MDSUi.commit_line(cam_zoom_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, MDSRoomCamera.ROOM_ZOOM_KEY, t.to_float() if t.strip_edges().to_float() > 0.0 else ""))
	var dark: Variant = world.get_room_value(id, "darkness", null)
	var dark_edit := MDSUi.field_line(grid, "Darkness", str(dark) if dark != null else "", "area: %s" % area_data.darkness if area_data.has("darkness") else "auto")
	dark_edit.tooltip_text = "0 lit, 0.05 to 0.8 dimmed: a subtractive light darkens the room and the player, enemies and lanterns carry soft lights. Empty: the area's, else automatic (the world's Dark room share)"
	MDSUi.commit_line(dark_edit, func(t: String) -> void:
		world.checkpoint()
		world.set_room_value(id, "darkness", null if t.strip_edges().is_empty() else clampf(t.to_float(), 0.0, 0.95)))

	inspector.add_child(MDSUi.label("Notes (TODO lines show up in Issues)"))
	var notes := TextEdit.new()
	notes.custom_minimum_size.y = 60
	notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	notes.text = world.get_room_value(id, "notes", "")
	notes.focus_exited.connect(func() -> void:
		if notes.text != world.get_room_value(id, "notes", ""):
			world.checkpoint()
			world.set_room_value(id, "notes", notes.text))
	inspector.add_child(notes)

	# Shape.
	inspector.add_child(HSeparator.new())
	var rects := world.get_local_rects(id)
	var bounds := world.get_room_bounds(id)
	inspector.add_child(MDSUi.title("Shape: %d x %d px, %d rectangle(s)" % [bounds.size.x, bounds.size.y, rects.size()]))
	var shape_row := HFlowContainer.new()
	inspector.add_child(shape_row)
	var fit := MDSUi.button("Fit to scene", "Resize the room to the scene's terrain")
	fit.disabled = not meta.get("content_rect", Rect2()).has_area()
	fit.pressed.connect(func() -> void:
		world.checkpoint()
		MDSWorldSceneTools.fit_room_to_scene(world, id, meta))
	shape_row.add_child(fit)
	var extend := MDSUi.button("Extend (E)", "Drag on the map to add a rectangle to this room")
	extend.pressed.connect(func() -> void:
		canvas.set_tool(MDSWorldCanvas.Tool.RECT)
		canvas.grab_focus())
	shape_row.add_child(extend)
	for i in rects.size():
		var row := HBoxContainer.new()
		inspector.add_child(row)
		var r := rects[i]
		var l := MDSUi.label("  #%d  %d,%d  %dx%d" % [i + 1, r.position.x, r.position.y, r.size.x, r.size.y])
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if rects.size() > 1:
			var rm := MDSUi.button("x", "Remove this rectangle")
			rm.pressed.connect(func() -> void:
				world.checkpoint()
				world.remove_rect(id, i))
			row.add_child(rm)

	_build_gate_section(id, meta)
	_build_link_section(id)

	inspector.add_child(HSeparator.new())
	_inspector_info = RichTextLabel.new()
	_inspector_info.bbcode_enabled = true
	_inspector_info.fit_content = true
	_inspector_info.selection_enabled = true
	_inspector_info.meta_clicked.connect(func(m: Variant) -> void:
		if str(m).begins_with("room:"):
			select_room(str(m).trim_prefix("room:"), true))
	inspector.add_child(_inspector_info)
	_update_inspector_info()

func _build_gate_section(id: String, meta: Dictionary) -> void:
	inspector.add_child(HSeparator.new())
	var gates := world.get_gates(id)
	inspector.add_child(MDSUi.title("Gates (%d)" % gates.size()))
	var row := HFlowContainer.new()
	inspector.add_child(row)
	var add := MDSUi.menu_button("Add gate", "Add a transition on a side of the room")
	for s in MDSWorld.SIDES:
		add.get_popup().add_item(s.capitalize())
	add.get_popup().index_pressed.connect(func(idx: int) -> void:
		var side: String = MDSWorld.SIDES[idx]
		var b := world.get_room_bounds(id)
		var p: Vector2 = {"left": Vector2(b.position.x, b.get_center().y), "right": Vector2(b.end.x, b.get_center().y), "top": Vector2(b.get_center().x, b.position.y), "bot": Vector2(b.get_center().x, b.end.y), "door": b.get_center()}[side]
		world.checkpoint()
		canvas.selected_gate = world.add_gate(id, p, side if side == "door" else "", "", side != "door"))
	row.add_child(add)
	var has_transitions: bool = not meta.get("transitions", []).is_empty()
	var imp := MDSUi.button("Import from scene", "Add/move map gates to match the scene's gate nodes (left1, right1, MDSGate...)")
	imp.disabled = not has_transitions
	imp.pressed.connect(func() -> void:
		world.checkpoint()
		var n := MDSWorldSceneTools.import_gates(world, id, meta)
		_set_status("Imported %d gate(s) from the scene." % n))
	row.add_child(imp)
	var write := MDSUi.button("Write to scene", "Add an MDSGate node to the scene for every map gate it's missing (never deletes)")
	write.disabled = world.get_scene_path(id).is_empty() or gates.is_empty()
	write.pressed.connect(func() -> void: _write_gates_to_scene(id))
	row.add_child(write)
	for gate_name in gates:
		_add_gate_row(id, gate_name)

func _add_gate_row(id: String, gate_name: String) -> void:
	var gate := world.get_gate(id, gate_name)
	var box := VBoxContainer.new()
	inspector.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var name_edit := LineEdit.new()
	name_edit.text = gate_name
	name_edit.custom_minimum_size.x = 70
	name_edit.tooltip_text = "Gate name (Hollow Knight style: left1, right1, top1, bot1, door1)"
	MDSUi.commit_line(name_edit, func(t: String) -> void:
		world.checkpoint()
		world.rename_gate(id, gate_name, t))
	head.add_child(name_edit)
	var to: String = gate.get("to", "")
	var target := LinkButton.new()
	target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if world.has_gate(to, gate.get("to_gate", "")):
		target.text = "-> %s.%s" % [to, gate.to_gate]
		target.pressed.connect(func() -> void:
			select_room(to, true)
			canvas.selected_gate = gate.to_gate)
	else:
		target.text = "not connected" if to.is_empty() else "-> missing %s.%s" % [to, gate.get("to_gate", "")]
		target.modulate = Color(1, 0.55, 0.55)
		target.tooltip_text = "Drag from this gate on the map to another gate to connect."
	head.add_child(target)
	if not to.is_empty():
		var disc := MDSUi.button("Unlink", "Disconnect this gate")
		disc.pressed.connect(func() -> void:
			world.checkpoint()
			world.disconnect_gate(id, gate_name))
		head.add_child(disc)
	var rm := MDSUi.button("x", "Delete this gate")
	rm.pressed.connect(func() -> void:
		world.checkpoint()
		world.remove_gate(id, gate_name))
	head.add_child(rm)
	var fields := HBoxContainer.new()
	box.add_child(fields)
	var req := LineEdit.new()
	req.placeholder_text = "requires (e.g. dash)"
	req.text = ", ".join(gate.get("requires", []))
	req.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MDSUi.commit_line(req, func(t: String) -> void:
		world.checkpoint()
		world.set_gate_value(id, gate_name, "requires", Array(MDSAnnotations.parse_list(t))))
	fields.add_child(req)
	var one_way := CheckBox.new()
	one_way.text = "One-way"
	one_way.tooltip_text = "Players can leave through this gate but not come back (drops, collapsing floors)"
	one_way.button_pressed = gate.get("one_way", false)
	one_way.toggled.connect(func(on: bool) -> void:
		world.checkpoint()
		world.set_gate_value(id, gate_name, "one_way", on))
	fields.add_child(one_way)

func _build_link_section(id: String) -> void:
	inspector.add_child(HSeparator.new())
	inspector.add_child(MDSUi.title("Links (elevators, stag stations, cross-layer)"))
	var links := world.get_links()
	for i in links.size():
		if links[i].a != id and links[i].b != id:
			continue
		var other: String = links[i].b if links[i].a == id else links[i].a
		var row := HBoxContainer.new()
		inspector.add_child(row)
		var lb := LinkButton.new()
		lb.text = "<-> %s" % other
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func() -> void: select_room(other, true))
		row.add_child(lb)
		var note := LineEdit.new()
		note.placeholder_text = "note"
		note.text = links[i].get("note", "")
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var index := i
		MDSUi.commit_line(note, func(t: String) -> void: world.set_link_value(index, "note", t.strip_edges()))
		row.add_child(note)
		var req := LineEdit.new()
		req.placeholder_text = "requires"
		req.text = ", ".join(links[i].get("requires", []))
		req.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MDSUi.commit_line(req, func(t: String) -> void: world.set_link_value(index, "requires", Array(MDSAnnotations.parse_list(t))))
		row.add_child(req)
		var rm := MDSUi.button("x", "Remove link")
		rm.pressed.connect(func() -> void:
			world.checkpoint()
			world.remove_link(index))
		row.add_child(rm)
		# The gates that make it a fast-travel pair at runtime: using one (an interact door
		# with "link" on) takes the player to the other.
		var gates_row := HBoxContainer.new()
		inspector.add_child(gates_row)
		var here_key := "a_gate" if links[i].a == id else "b_gate"
		var there_key := "b_gate" if links[i].a == id else "a_gate"
		for side in [[id, here_key, "here"], [other, there_key, "there"]]:
			var opt := OptionButton.new()
			opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			opt.add_item("%s gate: none" % side[2])
			opt.set_item_metadata(0, "")
			for g in world.get_gates(side[0]):
				opt.add_item("%s gate: %s" % [side[2], g])
				opt.set_item_metadata(opt.item_count - 1, g)
				if g == str(links[i].get(side[1], "")):
					opt.select(opt.item_count - 1)
			opt.tooltip_text = "Gate of %s that the link starts or ends at. With both set, MDSWorldGame makes the link a fast-travel pair: an MDSGate with link on travels to the other end (if the link's requires are met)" % side[0]
			var key: String = side[1]
			opt.item_selected.connect(func(idx: int) -> void:
				world.checkpoint()
				world.set_link_value(index, key, opt.get_item_metadata(idx)))
			gates_row.add_child(opt)
	var add := MDSUi.button("Add link... (then click the target room)", "Connect rooms that have no gate between them on the map")
	add.pressed.connect(func() -> void:
		_link_source = id
		canvas.grab_focus()
		_set_status("Click the room to link with %s (switch layers if needed). Esc cancels." % id))
	inspector.add_child(add)

func _update_inspector_info() -> void:
	if not _inspector_info or not world.has_room(_inspector_room):
		return
	var id := _inspector_room
	var info := analysis.get_info(id)
	var meta: Dictionary = scene_database.get(world.get_scene_path(id), {})
	var t := ""
	var o := world.get_origin(id)
	t += "[b]World position:[/b] %d, %d (scene origin)\n" % [o.x, o.y]
	var sphere: int = analysis.sphere_of.get(id, -1)
	if sphere >= 0:
		t += "[b]Progression:[/b] sphere %d%s\n" % [sphere, " (start)" if id == analysis.start_room_id else ""]
	elif id in analysis.locked:
		t += "[b]Progression:[/b] [color=#ff7070]locked[/color]\n"
	else:
		t += "[b]Progression:[/b] [color=#ff7070]not connected to the start[/color]\n"
	var sd: int = analysis.save_distance.get(id, -1)
	t += "[b]Nearest save:[/b] %s\n" % ("this room" if sd == 0 else ("%d room(s) away" % sd if sd > 0 else "none reachable"))
	var roles: PackedStringArray = []
	if id in analysis.dead_ends:
		roles.append("dead end")
	if id in analysis.chokepoints:
		roles.append("chokepoint")
	if id in analysis.hubs:
		roles.append("hub")
	if not roles.is_empty():
		t += "[b]Topology:[/b] %s\n" % ", ".join(roles)
	var touching := world.get_touching_rooms(id)
	if not touching.is_empty():
		t += "[b]Touching on the map:[/b] %s\n" % ", ".join(touching.map(func(r: String) -> String: return "[url=room:%s]%s[/url]" % [r, r]))
	if meta.is_empty():
		t += "[i]Scene not scanned yet.[/i]\n"
	else:
		t += "[b]Contents:[/b] %d collectibles, %d enemies, %d save points, %d gate node(s)\n" % [meta.collectibles.size(), meta.enemies.size(), meta.save_points.size(), meta.get("transitions", []).size()]
		var c: Rect2 = meta.get("content_rect", Rect2())
		if c.has_area():
			t += "[b]Scene terrain:[/b] %d x %d px at %d, %d\n" % [c.size.x, c.size.y, c.position.x, c.position.y]
	_inspector_info.text = t

func _default_scene_path(id: String) -> String:
	var folder: String = world.get_setting("scene_folder", "res://rooms")
	return folder.path_join(id.to_snake_case() + ".tscn")

func create_scene_for_room(id: String, scene_path: String) -> void:
	if not scene_path.ends_with(".tscn") and not scene_path.ends_with(".scn"):
		scene_path += ".tscn"
	world.checkpoint()
	var err := MDSWorldSceneTools.create_scene_for_room(world, id, scene_path)
	if err != OK:
		_set_status(MDSWorldSceneTools.last_error if not MDSWorldSceneTools.last_error.is_empty() else "Could not create %s (error %d)" % [scene_path, err])
		return
	EditorInterface.get_resource_filesystem().update_file(scene_path)
	_scan_paths([scene_path])
	EditorInterface.open_scene_from_path(scene_path)
	_set_status("Created %s with %d gate(s); MapBounds shows the room's shape." % [scene_path, world.get_gates(id).size()])

## Generates a runnable MDSWorldGame scene for this world and makes it the Play-from-here host.
func create_game_scene(scene_path: String, include_gameplay_kit := true) -> void:
	if not scene_path.ends_with(".tscn"):
		scene_path += ".tscn"
	var err := MDSWorldSceneTools.create_game_scene(world, scene_path, include_gameplay_kit)
	if err != OK:
		_set_status("Could not create %s (error %d)" % [scene_path, err])
		return
	world.set_setting("play_scene", scene_path)
	EditorInterface.get_resource_filesystem().update_file(scene_path)
	EditorInterface.open_scene_from_path(scene_path)
	_set_status("Created %s: press F6 or use Play from here." % scene_path)

func _write_gates_to_scene(id: String) -> void:
	var p := world.get_scene_path(id)
	if p in EditorInterface.get_open_scenes():
		_set_status("Close %s first (or add the gates there by hand): writing to an open scene would be overwritten when you save it." % p.get_file())
		return
	var n := MDSWorldSceneTools.write_gates(world, id)
	if n < 0:
		_set_status(MDSWorldSceneTools.last_error if not MDSWorldSceneTools.last_error.is_empty() else "Could not write gates to %s" % p)
		return
	EditorInterface.get_resource_filesystem().update_file(p)
	_scan_paths([p])
	_set_status("%s: %d MDSGate node(s), at their map positions." % [p.get_file(), n])

# --- Context menu, play ------------------------------------------------------------------------

func _on_canvas_context(room_id: String, world_pos: Vector2, local_pos: Vector2) -> void:
	_context_room = room_id
	_context_pos = world_pos
	context_menu.clear()
	if not world:
		return
	if not room_id.is_empty():
		var has_scene := not world.get_scene_path(room_id).is_empty()
		if has_scene:
			context_menu.add_item("Open scene", ContextItem.OPEN)
			context_menu.add_item("Play from here", ContextItem.PLAY_HERE)
			context_menu.add_item("Run this room scene only", ContextItem.RUN_SCENE)
			context_menu.add_item("Fit room to scene", ContextItem.FIT)
		else:
			context_menu.add_item("Create scene...", ContextItem.CREATE_SCENE)
		context_menu.add_item("Paint room (actual view)", ContextItem.PAINT_ROOM)
		context_menu.add_item("Show in the Full view", ContextItem.FULL_VIEW)
		context_menu.add_item("Assign scene...", ContextItem.ASSIGN_SCENE)
		context_menu.add_separator()
		context_menu.add_item("Add gate here", ContextItem.ADD_GATE)
		context_menu.add_item("Set as start room", ContextItem.SET_START)
		if world.has_room(canvas.selected_room) and canvas.selected_room != room_id:
			context_menu.add_item("Route from selected room to here", ContextItem.ROUTE)
			context_menu.add_item("Link selected room to this room", ContextItem.LINK)
		var picked := canvas.get_selected_rooms()
		if picked.size() >= 2 and picked.has(room_id):
			context_menu.add_separator()
			context_menu.add_item("Edit the %d rooms in the Room view" % picked.size(), ContextItem.EDIT_ROOMS)
			context_menu.add_item("Merge the %d rooms into one... (Ctrl+M)" % picked.size(), ContextItem.MERGE_ROOMS)
		elif not MDSAreaTools.touching(world, room_id, world.get_room_layer(room_id)).is_empty():
			context_menu.add_item("Merge with the rooms it touches... (Ctrl+M)", ContextItem.MERGE_NEIGHBOURS)
		if not world.get_room_area(room_id).is_empty():
			context_menu.add_item("Select area %s" % world.get_room_area(room_id), ContextItem.SELECT_AREA)
			context_menu.add_item("Edit area %s in the Room view" % world.get_room_area(room_id), ContextItem.EDIT_AREA)
			context_menu.add_item("Merge area %s's rooms into one..." % world.get_room_area(room_id), ContextItem.MERGE_AREA)
			context_menu.add_item("Generate caves for area %s..." % world.get_room_area(room_id), ContextItem.AREA_CAVES)
		context_menu.add_item("Duplicate room", ContextItem.DUPLICATE)
		context_menu.add_item("Delete the %d rooms" % picked.size() if picked.size() >= 2 and picked.has(room_id) else "Delete room", ContextItem.DELETE)
		context_menu.add_separator()
		context_menu.add_item("Copy room id", ContextItem.COPY_ID)
	else:
		context_menu.add_item("New room here", ContextItem.ADD_ROOM)
		context_menu.add_item("Generate area here...", ContextItem.GENERATE_AREA)
		context_menu.add_item("Import map image here...", ContextItem.IMPORT_IMAGE)
	context_menu.add_item("Add pin here...", ContextItem.ADD_PIN)
	if _nearest_pin(world_pos) >= 0:
		context_menu.add_item("Remove nearest pin", ContextItem.REMOVE_PIN)
	context_menu.reset_size()
	context_menu.position = Vector2i(canvas.get_screen_position() + local_pos)
	context_menu.popup()

func _on_context_menu(item: int) -> void:
	var id := _context_room
	match item:
		ContextItem.OPEN:
			EditorInterface.open_scene_from_path(world.get_scene_path(id))
		ContextItem.PLAY_HERE:
			_play_from(id, _context_pos)
		ContextItem.RUN_SCENE:
			EditorInterface.play_custom_scene(world.get_scene_path(id))
		ContextItem.CREATE_SCENE:
			_dialog_room = id
			_open_file_dialog("create_scene", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.tscn ; Scene"], _default_scene_path(id))
		ContextItem.ASSIGN_SCENE:
			_dialog_room = id
			_open_file_dialog("assign_scene", EditorFileDialog.FILE_MODE_OPEN_FILE, ["*.tscn, *.scn ; Scenes"])
		ContextItem.PAINT_ROOM:
			show_room_view(id)
		ContextItem.FULL_VIEW:
			show_full_view(id)
		ContextItem.FIT:
			world.checkpoint()
			if not MDSWorldSceneTools.fit_room_to_scene(world, id, scene_database.get(world.get_scene_path(id), {})):
				_set_status("The scene has no terrain to fit to (TileMapLayer or StaticBody2D shapes).")
		ContextItem.ADD_GATE:
			world.checkpoint()
			canvas.selected_room = id
			canvas.selected_gate = world.add_gate(id, _context_pos)
		ContextItem.SET_START:
			world.checkpoint()
			world.set_start_room(id)
		ContextItem.ROUTE:
			_show_route(canvas.selected_room, id)
		ContextItem.LINK:
			world.checkpoint()
			world.add_link(canvas.selected_room, id, "")
		ContextItem.DUPLICATE:
			world.checkpoint()
			canvas.selected_room = world.duplicate_room(id)
		ContextItem.DELETE:
			var picked := canvas.get_selected_rooms()
			if picked.size() >= 2 and picked.has(id):
				world.checkpoint()
				for r in picked:
					world.remove_room(r)
				canvas.select_rooms([])
				_set_status("Deleted %d rooms. Ctrl+Z to undo." % picked.size())
			else:
				canvas.clear_room_selection()
				canvas.selected_room = id
				canvas.selected_gate = ""
				canvas.delete_selection()
		ContextItem.COPY_ID:
			DisplayServer.clipboard_set(id)
		ContextItem.ADD_ROOM:
			world.checkpoint()
			var s := world.get_default_room_size()
			var new_id := world.add_room("Room_01", Rect2(world.snap(_context_pos - s / 2.0), s), canvas.layer, canvas.new_room_area)
			canvas.selected_room = new_id
			_rebuild_inspector()
		ContextItem.GENERATE_AREA:
			var size := Vector2i(16, 10)
			open_generate_dialog(Rect2i(world.world_to_cell(_context_pos) - size / 2, size))
		ContextItem.AREA_CAVES:
			ask_area_caves(world.get_room_area(id))
		ContextItem.EDIT_ROOMS:
			var picked := canvas.get_selected_rooms()
			show_rooms_view(picked, id, "%d rooms" % picked.size())
		ContextItem.MERGE_ROOMS:
			var picked := canvas.get_selected_rooms()
			ask_merge_rooms(picked, id, "%d rooms" % picked.size(), true)
		ContextItem.MERGE_NEIGHBOURS:
			canvas.select_rooms([id], id)
			canvas.merge_selection()
		ContextItem.EDIT_AREA:
			var area := world.get_room_area(id)
			show_rooms_view(MDSWorldSceneTools.area_room_order(world, area, world.get_room_layer(id)), id, "Area " + area)
		ContextItem.MERGE_AREA:
			var area := world.get_room_area(id)
			ask_merge_rooms(MDSAreaTools.group_rooms(world, area, world.get_room_layer(id)), id, "area " + area)
		ContextItem.IMPORT_IMAGE:
			open_import_dialog("", _context_pos)
		ContextItem.SELECT_AREA:
			canvas.set_tool(MDSWorldCanvas.Tool.AREA)
			canvas.select_area(world.get_room_area(id))
		ContextItem.ADD_PIN:
			_request_pin(_context_pos)
		ContextItem.REMOVE_PIN:
			world.checkpoint()
			world.remove_pin(_nearest_pin(_context_pos))

## Runs the game starting in this room (see MDSPlayHere). With [param prefer_save_point]
## the player starts at the room's save point when it has one.
func _play_from(id: String, world_pos: Vector2, prefer_save_point := false) -> void:
	var p := world.get_scene_path(id)
	if p.is_empty():
		return
	var uid: String = world.data.rooms[id].get("scene", "")
	var local := world_pos - world.get_origin(id)
	var saves: Array = scene_database.get(p, {}).get("save_points", [])
	if prefer_save_point and not saves.is_empty():
		local = saves[0].position
	_set_status(MDSPlayHere.play(p, uid, world.get_room_layer(id), local, world.get_setting("play_scene", ""), world.path))

func _on_scenes_menu(item: int) -> void:
	if item == ScenesItem.SOUND_BANK:
		_open_sound_bank()
		return
	if not world:
		_set_status("Create or open a world first.")
		return
	match item:
		ScenesItem.RESCAN:
			_rescan_world_scenes(true)
		ScenesItem.ADD_SCENES:
			_open_file_dialog("add_scenes", EditorFileDialog.FILE_MODE_OPEN_FILES, ["*.tscn, *.scn ; Scenes"])
		ScenesItem.AUTO_DOORS:
			world.checkpoint()
			var n := world.auto_gates_between_touching()
			_set_status("Added %d door(s): a connected gate pair on the longest shared edge of every touching room pair." % n)
		ScenesItem.AUTO_CONNECT:
			world.checkpoint()
			var n := world.auto_connect_gates()
			_set_status("Connected %d facing gate pair(s) within %d px." % [n, world.get_grid() * 3])
		ScenesItem.SETTINGS:
			_show_settings()
		ScenesItem.MENU_THEMES:
			open_menu_themes()
		ScenesItem.GAME_SCENE:
			var default_p := world_path.get_base_dir().path_join("game.tscn") if not world_path.is_empty() else "res://game.tscn"
			if game_scene_path_edit:
				game_scene_path_edit.text = default_p
			if game_scene_dialog:
				MDSUi.popup_fitted(game_scene_dialog, 450)
			else:
				_open_file_dialog("game_scene", EditorFileDialog.FILE_MODE_SAVE_FILE, ["*.tscn ; Scene"], default_p)

## Opens the menu themes on this world ([MDSMenuThemeDialog]).
func open_menu_themes() -> MDSMenuThemeDialog:
	if not menu_theme_dialog:
		menu_theme_dialog = MDSMenuThemeDialog.new()
		add_child(menu_theme_dialog)
		menu_theme_dialog.theme_used.connect(func(p: String) -> void:
			var t := MDSMenuTheme.load_from(p)
			_set_status("The game's map and inventory now have the theme %s. Players see only this one." % t.title if t else "The game's map and inventory have no theme: they are as the kit makes them."))
	menu_theme_dialog.edit(world)
	return menu_theme_dialog

## Makes the project's sound bank (or adds the default events it lacks) and opens it in the
## Inspector.
func _open_sound_bank() -> void:
	var r := MDSSoundTools.ensure_bank()
	if not r.ok:
		_set_status(str(r.error))
		return
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.edit_resource(load(str(r.path)))
	if r.created:
		_set_status("Made the sound bank %s with %d silent events, and set it in Project Settings. Give each event a sound in the Inspector." % [r.path, r.added])
	elif int(r.added) > 0:
		_set_status("Added %d new event(s) to the sound bank %s." % [r.added, r.path])
	else:
		_set_status("Opened the sound bank %s." % r.path)

func _show_settings() -> void:
	for c in settings_dialog.get_children():
		if c is ScrollContainer:
			settings_dialog.remove_child(c)
			c.queue_free()
	var grid := GridContainer.new()
	grid.columns = 2
	MDSUi.scroll_content(settings_dialog, grid)
	var name_edit := MDSUi.field_line(grid, "World name", world.get_world_name(), "")
	MDSUi.commit_line(name_edit, func(t: String) -> void:
		world.data.name = t
		world._touch())
	var grid_edit := MDSUi.field_line(grid, "Grid (px)", str(int(world.get_grid())), "32")
	grid_edit.tooltip_text = "Rooms, rects and gates snap to this. Use your tile size or a multiple of it."
	MDSUi.commit_line(grid_edit, func(t: String) -> void: world.set_setting("grid", maxi(1, t.to_int())))
	var s := world.get_default_room_size()
	var size_edit := MDSUi.field_line(grid, "Default room size", "%dx%d" % [s.x, s.y], "1152x648")
	MDSUi.commit_line(size_edit, func(t: String) -> void:
		var parts := t.split("x")
		if parts.size() == 2:
			world.set_setting("default_room_size", [parts[0].to_float(), parts[1].to_float()]))
	var cell := world.get_paint_cell()
	var cell_edit := MDSUi.field_line(grid, "Paint cell", "%dx%d" % [cell.x, cell.y], "e.g. 288x162")
	cell_edit.tooltip_text = "Size of one brush cell in world pixels. Default: a quarter of the default room size."
	MDSUi.commit_line(cell_edit, func(t: String) -> void:
		var parts := t.split("x")
		if parts.size() == 2 and parts[0].to_float() > 0 and parts[1].to_float() > 0:
			world.set_setting("paint_cell", [parts[0].to_float(), parts[1].to_float()])
			canvas.redraw())
	var folder_edit := MDSUi.field_line(grid, "New scene folder", world.get_setting("scene_folder", "res://rooms"), "res://rooms")
	MDSUi.commit_line(folder_edit, func(t: String) -> void: world.set_setting("scene_folder", t.strip_edges()))
	var template_edit := MDSUi.field_line(grid, "Scene template", world.get_setting("scene_template", ""), "optional .tscn used by Create scene")
	MDSUi.commit_line(template_edit, func(t: String) -> void: world.set_setting("scene_template", t.strip_edges()))
	var play_edit := MDSUi.field_line(grid, "Play scene", world.get_setting("play_scene", ""), "auto: game scene hosting the room")
	play_edit.tooltip_text = "Scene that Play from here boots with the room as its start. Empty: detected automatically."
	MDSUi.commit_line(play_edit, func(t: String) -> void: world.set_setting("play_scene", t.strip_edges()))
	grid.add_child(MDSUi.label("Auto-add gate nodes"))
	var auto_gates := CheckBox.new()
	auto_gates.text = "When gates are added or connected"
	auto_gates.button_pressed = auto_gate_nodes_enabled()
	auto_gates.tooltip_text = "Adding or connecting gates on the map adds the matching MDSGate nodes to the rooms' scenes (and turns plain gate nodes into MDSGates). Open scenes get them as an undoable edit."
	auto_gates.toggled.connect(func(on: bool) -> void: world.set_setting("auto_gate_nodes", on))
	grid.add_child(auto_gates)
	grid.add_child(MDSUi.label("Geometry checks"))
	var geo := CheckBox.new()
	geo.text = "Check rooms with physics"
	geo.button_pressed = geometry_checks_enabled()
	geo.tooltip_text = "Load every room's terrain into an off-screen physics space and check that gates are open, platforms have headroom, objects stand on ground and exits up can be climbed (Issues > Geometry). Uses the Player settings below"
	geo.toggled.connect(func(on: bool) -> void: world.set_setting("geometry_checks", on))
	grid.add_child(geo)
	var tiles_edit := MDSUi.field_line(grid, "Room tileset", world.get_setting("room_tileset", ""), "starter mossy cave tileset")
	tiles_edit.tooltip_text = "TileSet (.tres) the Room view paints new rooms with, e.g. an asset pack's tileset. Rooms that already have tiles keep theirs."
	MDSUi.commit_line(tiles_edit, func(t: String) -> void: world.set_setting("room_tileset", t.strip_edges()))
	var fill_edit := MDSUi.field_line(grid, "Notch fill style", world.get_setting("notch_fill_style", ""), "optional .freeform.tres")
	fill_edit.tooltip_text = "Create scene fills the cells of an irregular room's box outside its shape with non-solid shapes of this style (Room view > Fill outside shape does it for existing rooms)"
	MDSUi.commit_line(fill_edit, func(t: String) -> void: world.set_setting("notch_fill_style", t.strip_edges()))
	var warn_edit := MDSUi.field_line(grid, "Save distance warning", str(world.get_setting("save_distance_warn", 4)), "4")
	MDSUi.commit_line(warn_edit, func(t: String) -> void: world.set_setting("save_distance_warn", maxi(1, t.to_int())))
	var layers_edit := MDSUi.field_line(grid, "Layer names", ", ".join(world.get_layer_names()), "Main, Dream")
	MDSUi.commit_line(layers_edit, func(t: String) -> void:
		var names: Array = []
		for n in t.split(","):
			names.append(n.strip_edges())
		world.data.layers = names
		world._touch()
		_rebuild_layer_picker())
	# Presentation (MDSWorldGame applies these to every room).
	var pres_title := MDSUi.label("Presentation")
	pres_title.add_theme_color_override("font_color", get_theme_color(&"accent_color", &"Editor"))
	grid.add_child(pres_title)
	grid.add_child(MDSUi.hint("Used by MDSWorldGame in the game scene"))
	grid.add_child(MDSUi.label("2.5D"))
	var depth := CheckBox.new()
	depth.text = "Extrude every room (MDSDepth25D)"
	depth.button_pressed = bool(world.get_setting("depth_25d", false))
	depth.tooltip_text = "Walls, floors and platforms get the side faces of solid blocks running back to the middle of the view, floors become paved planes, faces are lit around the player and bodies cast soft shadows. Drawing only: nothing collides differently"
	depth.toggled.connect(func(on: bool) -> void: world.set_setting("depth_25d", on))
	grid.add_child(depth)
	var depth_style_edit := MDSUi.field_line(grid, "2.5D style", world.get_setting("depth_style", ""), "optional MDSDepthStyle .tres")
	depth_style_edit.tooltip_text = "Empty: moody (the view darkens away from the player, for caves). The addon's bright one, for outdoor rooms: %s" % MDSDepthStyle.DAYLIGHT
	MDSUi.commit_line(depth_style_edit, func(t: String) -> void: world.set_setting("depth_style", t.strip_edges()))
	MDSUi.path_drop(depth_style_edit)
	grid.add_child(MDSUi.label(""))
	var daylight := Button.new()
	daylight.text = "Bright daylight"
	daylight.tooltip_text = "Sets the bright 2.5D style (%s) and the daylight tileset as the Room tileset (%s), for open worlds under the sky. Rooms already painted keep their tileset" % [MDSDepthStyle.DAYLIGHT, MDSTilesetFactory.DAYLIGHT_PATH]
	daylight.pressed.connect(func() -> void:
		world.set_setting("depth_style", MDSDepthStyle.DAYLIGHT)
		depth_style_edit.text = MDSDepthStyle.DAYLIGHT
		MDSTilesetFactory.get_or_create(MDSTilesetFactory.DAYLIGHT_PATH)
		world.set_setting("room_tileset", MDSTilesetFactory.DAYLIGHT_PATH)
		_set_status("Daylight: the bright 2.5D style, and new rooms paint with the daylight tileset."))
	grid.add_child(daylight)
	var bright_edit := MDSUi.field_line(grid, "Brightness", str(world.get_setting("brightness", 1.0)), "1")
	bright_edit.tooltip_text = "How bright MDSWorldGame draws the rooms: 1 as they are, 1.3 brighter, 0.8 dimmer (the HUD and the backdrop aren't touched). The game's brightness export overrides it"
	MDSUi.commit_line(bright_edit, func(t: String) -> void: world.set_setting("brightness", clampf(t.to_float(), 0.1, 3.0) if t.to_float() > 0.0 else 1.0))
	var backdrop_edit := MDSUi.field_line(grid, "Backdrop", world.get_setting("backdrop", ""), "optional MDSBackdrop .tres")
	backdrop_edit.tooltip_text = "Distance drawn behind every room whose area and room set none (Areas tab, Inspect tab)"
	MDSUi.path_drop(backdrop_edit)
	MDSUi.commit_line(backdrop_edit, func(t: String) -> void: world.set_setting("backdrop", t.strip_edges()))
	var look_edit := MDSUi.look_field(grid, "Look", str(world.get_setting("look", "")), "none", func(t: String) -> void:
		world.set_setting("look", t.strip_edges()))
	look_edit.tooltip_text = "Render pipeline Look (MDS-SRP: glow, light shafts, heat haze, color grade) of every room whose area and room set none. MDSWorldGame adds an MDSPipeline when a room has a Look. Needs the Forward+ or Mobile renderer"
	var qualities := PackedStringArray(["", "low", "medium", "high", "ultra", "auto"])
	var quality_pick := MDSUi.field_option(grid, "Render quality", qualities, str(world.get_setting("render_quality", "")), "The Look's")
	quality_pick.tooltip_text = "MDS-SRP quality in the game. Low: one bloom blur, short light shafts, no distortion; high: everything as each Look sets it; ultra: high plus soft shadows and steadier bloom; auto: picked from the graphics card, stepping down when frames run slow"
	quality_pick.item_selected.connect(func(i: int) -> void:
		world.set_setting("render_quality", qualities[i]))
	var weather_edit := MDSUi.weather_field(grid, "Weather", str(world.get_setting("weather", "")), "none", func(t: String) -> void:
		world.set_setting("weather", t.strip_edges())
		_weather_changed(t))
	weather_edit.tooltip_text = "Weather and effects in every room whose area and room set none (Areas tab, Inspect tab)"
	var world_parallax := MDSUi.parallax_field(grid, "Parallax", str(world.get_setting("parallax", "")), "none", func(t: String) -> void:
		world.set_setting("parallax", t.strip_edges())
		_parallax_changed(t))
	world_parallax.tooltip_text = "Parallax background behind every room whose area and room set none"
	var world_background := MDSUi.background_field(grid, "Animated bg", str(world.get_setting("background", "")), "none", func(t: String) -> void:
		world.set_setting("background", t.strip_edges())
		_background_changed(t))
	world_background.tooltip_text = "Animated background behind every room whose area and room set none"
	var boss_background := MDSUi.background_field(grid, "Boss rooms bg", str(world.get_setting("boss_background", "")), "none", func(t: String) -> void:
		world.set_setting("boss_background", t.strip_edges())
		_background_changed(t))
	boss_background.tooltip_text = "Animated background of every boss room (type boss or mini_boss, or a boss named in the Inspect tab) whose area and room set none: blood_moon, void_pulse, arcane_vortex, infection, holy_light..., or creatures (bees, spiders, songbirds, bats, owls...), or both (blood_moon, bats)"
	var share_edit := MDSUi.field_line(grid, "Dark room share", str(world.get_setting("dark_room_share", 0.0)), "0")
	share_edit.tooltip_text = "0 to 1: this share of the rooms with automatic darkness (no darkness on the room or its area) is dimmed by 0.35 to 0.55. Picked from the room id, so a room is always the same"
	MDSUi.commit_line(share_edit, func(t: String) -> void: world.set_setting("dark_room_share", clampf(t.to_float(), 0.0, 1.0)))
	var groups: Variant = world.get_setting("light_groups", null)
	var groups_edit := MDSUi.field_line(grid, "Light groups", ", ".join(PackedStringArray(groups)) if groups is Array else "", "player, enemy, lantern")
	groups_edit.tooltip_text = "Nodes in these groups carry a soft light in dark rooms. Empty: MDSWorldGame's light_groups"
	MDSUi.commit_line(groups_edit, func(t: String) -> void:
		if t.strip_edges().is_empty():
			world.data.get("settings", {}).erase("light_groups")
			world._touch()
		else:
			# Group names are kept as typed (groups are case-sensitive).
			var names: Array = []
			for n in t.split(",", false):
				if not n.strip_edges().is_empty():
					names.append(n.strip_edges())
			world.set_setting("light_groups", names))
	# Player (the room checks: openings, headroom, the climb test, reachability).
	var player_title := MDSUi.label("Player")
	player_title.add_theme_color_override("font_color", get_theme_color(&"accent_color", &"Editor"))
	grid.add_child(player_title)
	grid.add_child(MDSUi.hint("Used by the Geometry checks and the Room view's Check room"))
	MDSUi.player_fields(grid, world.get_setting("player", {}), func(d: Dictionary) -> void: world.set_setting("player", d))
	# Camera (MDSRoomCamera reads these when its use_world_settings is on).
	var cam: Dictionary = world.get_setting("camera", {})
	var set_cam := func(key: String, value: Variant) -> void:
		var c: Dictionary = world.get_setting("camera", {}).duplicate()
		c[key] = value
		world.set_setting("camera", c)
	var cam_title := MDSUi.label("Camera")
	cam_title.add_theme_color_override("font_color", get_theme_color(&"accent_color", &"Editor"))
	grid.add_child(cam_title)
	grid.add_child(MDSUi.hint("Used by MDSRoomCamera in the game scene"))
	# l10n: text
	var options := [
		["Camera backend", "backend", MDSRoomCamera.BACKEND_NAMES, "Auto uses PhantomCamera2D when the Phantom Camera addon is enabled, else Camera2D."],
		["Irregular rooms", "confine", MDSRoomCamera.CONFINE_NAMES, "Room shape: the camera is limited to the zone (largest rectangle of the room's shape) the player is in and glides between zones, so notches of L- or U-shaped rooms stay hidden."],
		["Room transition", "room_transition", MDSRoomCamera.TRANSITION_NAMES, "Fade to black, cut, slide the view to the new room (player waits), or blend (the camera glides over while the player keeps moving)."],
		["Camera motion", "transition_style", MDSRoomCamera.MOTION_NAMES, "Glide, or cut and never glide: zone changes, room slides and blends, follow smoothing and the camera director's moves all cut (a camera that eases late makes the parallax late too)."],
		["Auto zoom", "auto_zoom", MDSRoomCamera.AUTO_ZOOM_NAMES, "Zoom between rooms, like a PhantomCamera2D per room. Per room: each room's own zoom (Inspect tab > Camera zoom). Fit: zoomed so the camera zone the player is in fills the screen (out in big rooms, in in small ones), times Zoom factor, between Min and Max zoom; a room's own zoom still wins."],
		["Zoom changes", "zoom_tween", PackedStringArray(["Snap", "Glide"]), "Glide: the zoom glides with the room transition and zone changes (and over Zoom glide time after a cut or a fade). Snap: it changes at once.", 1],
	]
	for o in options:
		grid.add_child(MDSUi.label(o[0]))
		var opt := OptionButton.new()
		for n in o[2]:
			opt.add_item(n)
		opt.select(int(cam.get(o[1], o[4] if o.size() > 4 else 0)))
		opt.tooltip_text = o[3]
		var key: String = o[1]
		opt.item_selected.connect(func(idx: int) -> void: set_cam.call(key, idx))
		grid.add_child(opt)
	# l10n: text
	var numbers := [
		["Transition time (s)", "transition_time", 0.35],
		["Zone glide time (s)", "zone_blend_time", 0.5],
		["Zone switch margin (px)", "zone_hysteresis", 32.0],
		["Follow smoothing (0 = off)", "follow_smoothing", 0.0],
		["Zoom", "zoom", 1.0],
		["Zoom factor (Fit)", "zoom_factor", 1.0],
		["Min zoom (Fit)", "min_zoom", 0.5],
		["Max zoom (Fit)", "max_zoom", 2.0],
		["Zoom glide time (s)", "zoom_time", 0.6],
		["Snap zoom changes under", "zoom_tween_threshold", 0.03],
	]
	for n in numbers:
		var value: Variant = cam.get(n[1], n[2])
		var edit := MDSUi.field_line(grid, n[0], str(value[0] if value is Array else value), str(n[2]))
		var key: String = n[1]
		MDSUi.commit_line(edit, func(t: String) -> void: set_cam.call(key, t.to_float()))
	MDSUi.popup_fitted(settings_dialog, 520)

# --- Export ----------------------------------------------------------------------------------

func _on_export_menu(item: int) -> void:
	if item == ExportItem.GAME_TEXT:
		var r := MDSGameTextTools.export_pot()
		if r.has("error"):
			_set_status("Export failed: %s" % r.error)
		else:
			_set_status("Exported %d texts to translate (%d of the game's) to %s" % [r.messages, r.game, r.path])
			if Engine.is_editor_hint():
				EditorInterface.get_resource_filesystem().scan()
		return
	if not world:
		return
	var base := "%s/%s_%s" % [EXPORT_DIR, MDSWorld.base_name(world_path), Time.get_datetime_string_from_system().replace(":", "-")]
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	match item:
		ExportItem.JSON:
			var out := {
				"world": world.data,
				"progression": MDSExporters.progression_to_dict(analysis),
				"issues": issues.map(func(i: Dictionary) -> Dictionary: return {"severity": i.severity, "category": i.category, "message": i.message, "room": i.room_id}),
				"scene_database": MDSExporters.sanitize_scene_db(scene_database),
			}
			_write_export(base + ".json", JSON.stringify(out, "\t"))
		ExportItem.DOT:
			var colors := {}
			for a in world.get_areas():
				colors[a] = world.get_area_color(a)
			_write_export(base + ".dot", MDSExporters.to_dot(analysis, colors))
		ExportItem.MARKDOWN:
			var connected := 0
			var total := 0
			for id in world.get_room_ids():
				for g in world.get_gates(id).values():
					total += 1
					if not str(g.get("to", "")).is_empty():
						connected += 1
			var summary := {"Rooms": world.get_room_ids().size(), "Areas": world.get_areas().size(), "Gates": "%d/%d connected" % [connected, total], "Layers": world.get_layers().size(), "Start room": analysis.start_room_id}
			var size_of := func(id: String) -> String:
				var b := world.get_room_bounds(id)
				return "%dx%d px" % [b.size.x, b.size.y]
			_write_export(base + ".md", MDSExporters.to_markdown(world.get_world_name(), summary, world, analysis, issues, size_of))
		ExportItem.PNG:
			_export_png(base + ".png")

func _write_export(p: String, content: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if not f:
		_set_status("Export failed: %s" % p)
		return
	f.store_string(content)
	f.close()
	_finish_export(p)

func _finish_export(p: String) -> void:
	_set_status("Exported %s" % p)
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.get_file_system_dock().navigate_to_path(p)

func _export_png(p: String) -> void:
	if _export_viewport:
		return
	var b := world.get_layer_bounds(canvas.layer)
	if not b.has_area():
		_set_status("Export failed: empty layer")
		return
	var clone := MDSWorldCanvas.new()
	clone.color_mode = canvas.color_mode
	clone.show = canvas.show.duplicate()
	clone.show.previews = false
	clone.marker_filters = canvas.marker_filters
	clone.issue_rooms = canvas.issue_rooms
	clone.explored = canvas.explored
	clone.exploration_dir = canvas.exploration_dir
	clone.route = canvas.route.duplicate()
	clone.layer = canvas.layer
	var margin := Vector2(260, 60)
	clone.zoom = clampf(7000.0 / maxf(b.size.x, b.size.y), 0.02, 0.5)
	var img_size := b.size * clone.zoom + margin * 2.0
	img_size.y += 20.0 + (17.0 * canvas.get_legend().size() + 12.0 if canvas.show.legend else 0.0)
	clone.pan = margin + Vector2(0, 20) - b.position * clone.zoom
	_export_viewport = SubViewport.new()
	_export_viewport.size = Vector2i(img_size)
	_export_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	clone.size = img_size
	_export_viewport.add_child(clone)
	add_child(_export_viewport)
	clone.set_data(world, analysis, scene_database)
	_set_status("Rendering map image...")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _export_viewport.get_texture().get_image()
	var err := img.save_png(p) if img else ERR_CANT_CREATE
	if err == OK:
		# Where its grid is, so Import map image puts its rooms back exactly.
		var cell := world.get_paint_cell()
		MDSMapImageImporter.write_sidecar(p, cell * clone.zoom, clone.pan, cell, canvas.layer)
	_export_viewport.queue_free()
	_export_viewport = null
	if err == OK:
		_finish_export(p)
	else:
		_set_status("PNG export failed (error %d)" % err)

# --- MDSAnalysisViews host callbacks ---------------------------------------------------------

func ui_select_room(id: String) -> void:
	canvas.highlight_rooms.clear()
	select_room(id, true)

func ui_focus_rooms(ids: Array, route: Array) -> void:
	canvas.highlight_rooms.clear()
	for id in ids:
		canvas.highlight_rooms[id] = true
	if route.size() == 2:
		canvas.route.assign(analysis.find_path(route[0], route[1]))
	route_button.visible = true
	var counts: Dictionary = {}
	for id in ids:
		if world.has_room(id):
			counts[world.get_room_layer(id)] = counts.get(world.get_room_layer(id), 0) + 1
	if not counts.is_empty() and not counts.has(canvas.layer):
		_set_layer(counts.keys()[0])
	canvas.redraw()

func ui_jump_to_issue(issue: Dictionary) -> void:
	if issue.get("pos", Vector2.INF) != Vector2.INF:
		_set_layer(int(issue.get("layer", canvas.layer)))
		if not issue.room_id.is_empty():
			canvas.selected_room = issue.room_id
			_rebuild_inspector()
		canvas.center_on(issue.pos)
	elif not issue.get("room_id", "").is_empty():
		select_room(issue.room_id, true)

func ui_set_start_from_selection() -> void:
	if world and world.has_room(canvas.selected_room):
		world.checkpoint()
		world.set_start_room(canvas.selected_room)

func ui_area_color(area: String) -> Color:
	return world.get_area_color(area) if world else MDSMapCanvas.area_color(area)

func ui_stats_header() -> String:
	var connected := 0
	var total := 0
	var no_scene := 0
	for id in world.get_room_ids():
		if not world.has_scene_reference(id):
			no_scene += 1
		for g in world.get_gates(id).values():
			total += 1
			if not str(g.get("to", "")).is_empty():
				connected += 1
	var t := "[b]%s[/b]  (%s)\n" % [world.get_world_name(), world_path]
	t += "%d rooms (%d without scene), %d areas, %d/%d gates connected, %d layer(s)\n" % [world.get_room_ids().size(), no_scene, world.get_areas().size(), connected, total, world.get_layers().size()]
	return t

func _set_status(text: String) -> void:
	if status_label:
		status_label.text = text
