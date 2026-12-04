@tool
class_name MDSFightPanel
extends Control
## The Fight editor, a mode of the MetDevSys panel: a fight's moves as a graph. Select an
## [MDSMoveBoss] or [MDSMoveEnemy] in the scene (or open a .tres of a phase or move) and it shows up,
## a tab for each phase. Drag a line from a move's port to another to put it there, or to empty space
## to pick a new move for it from a list (from "then", one right after it). Drag a move up or
## down among its siblings to reorder it, and edit the selected one on the right. Everything is one
## undo step and goes straight into the resources, so nothing in the game depends on this panel.
##
## Each move has an on/off box: a move switched off is skipped, with everything in it, to try the
## fight without it. Removing a move that holds others asks whether they go too, or take its place.
##
## While the game runs, what each fighter is doing lights up, reported through the debugger.

const NODE_GAP := Vector2(70, 14)
const COLOR_PATTERN := Color(0.62, 0.78, 1.0)
const COLOR_ACTION := Color(1, 1, 1)
const COLOR_ROOT := Color(0.8, 1.0, 0.8)
const COLOR_LIVE := Color(1.0, 0.82, 0.3)
const COLOR_ERROR := Color(1.0, 0.45, 0.4)
const COLOR_WARNING := Color(1.0, 0.8, 0.45)
## Seconds without news before a running fighter is forgotten.
const LIVE_TIMEOUT := 2.0

var doc := MDSFightDocument.new()
var side_panel: MDSSidePanel
## Where the host puts the mode switch.
var toolbar: Container
var graph: GraphEdit
var phase_tabs: TabBar
var banner: HBoxContainer
var banner_text: Label
var issues: ItemList
var fields: VBoxContainer
var status: Label
var fighter_picker: OptionButton
var recipe_picker: OptionButton
var style_picker: OptionButton
var library_category: OptionButton
var library_filter: LineEdit
## The library's moves, by id in each item's metadata. Select several to add them as one random pick.
var library_list: ItemList
var add_where: OptionButton
var add_box: Container
var live_picker: OptionButton
var live_text: RichTextLabel
## The moves to pick from when a line is dropped on empty space.
var next_menu: PopupMenu
## Asks whether a move that holds others goes with them, or alone.
var remove_dialog: ConfirmationDialog
## Its "Remove only it" button.
var remove_keep: Button
## The paths [member remove_dialog] asks about.
var _removing: Array[String] = []

## The path of the selected move ("": the root).
var selected_path := ""
## Name of each GraphNode -> its path.
var node_paths: Dictionary = {}
## Each path -> its GraphNode.
var nodes_by_path: Dictionary = {}
## Running fighters: id -> their last snapshot, with the time it came.
var live: Dictionary = {}
var live_id := 0
var live_follow := true

var _findings: Array[Dictionary] = []
var _fighters: Array[Node] = []
var _scene_seen := 0
var _dialog: FileDialog
## Where a move picked from [member next_menu] goes: [parent path, slot, index].
var _next_where: Array = []
## The look "Copy look" took, given out as a copy by "Paste look".
var look_clipboard: MDSMoveLook

func _notification(what: int) -> void:
	# The document may be held on to (by its undo history): let go of an enemy style's stand-in now.
	if what == NOTIFICATION_PREDELETE and doc:
		doc.open(null)

func _ready() -> void:
	if is_part_of_edited_scene():
		return
	_build()
	doc.changed.connect(_refresh)
	doc.values_changed.connect(_refresh_graph_only)
	if Engine.is_editor_hint():
		EditorInterface.get_selection().selection_changed.connect(_on_editor_selection)
		visibility_changed.connect(_on_shown)
		_on_shown()
	_refresh()

func _process(_delta: float) -> void:
	_forget_stale_fighters()
	# Watched rather than told: the editor sends no scene_changed for a scene opened in its empty tab.
	if graph and Engine.is_editor_hint() and is_visible_in_tree():
		var root := EditorInterface.get_edited_scene_root()
		if (root.get_instance_id() if root else 0) != _scene_seen:
			on_scene_changed(root)

# --- Building it ---------------------------------------------------------------------------------

func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var main := HBoxContainer.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main)
	side_panel = MDSSidePanel.new()
	main.add_child(side_panel)
	_build_side()
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(split)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(middle)
	_build_middle(middle)
	var right := ScrollContainer.new()
	right.custom_minimum_size.x = 300.0 * MDSUi.editor_scale()
	right.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(right)
	fields = VBoxContainer.new()
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(fields)
	next_menu = PopupMenu.new()
	next_menu.name = "NextMoves"
	MDSL10n.raw(next_menu) # move classes; its header is translated in code
	next_menu.id_pressed.connect(_on_next_picked)
	add_child(next_menu)
	resized.connect(func() -> void:
		if side_panel:
			side_panel.fit_width(size.x, (MDSSidePanel.WIDTH + 620.0) * MDSUi.editor_scale()))

func _build_side() -> void:
	toolbar = side_panel.add_section("Fight")
	fighter_picker = OptionButton.new()
	MDSL10n.raw(fighter_picker) # the game's own nodes
	fighter_picker.clip_text = true
	fighter_picker.fit_to_longest_item = false
	fighter_picker.tooltip_text = "The bosses and enemies with moves in the open scene"
	fighter_picker.item_selected.connect(func(i: int) -> void:
		var at := fighter_picker.get_item_id(i)
		if at < _fighters.size() and is_instance_valid(_fighters[at]):
			set_target(_fighters[at]))
	toolbar.add_child(fighter_picker)
	var open := MDSUi.button("Open .tres…", "Open a phase or a move saved in a file of its own")
	open.pressed.connect(_open_dialog)
	var inspect := MDSUi.button("Inspect", "Show the selected move in the editor's inspector")
	inspect.pressed.connect(func() -> void:
		MDSFightFields.inspect(doc.entry(selected_path).get("res")))
	MDSSidePanel.row(toolbar, [open, inspect])
	var animate := MDSUi.button("Animations...", "Import spritesheets and give the fighter's states and moves animations")
	animate.name = "Animations"
	animate.pressed.connect(func() -> void: MDSCharacterAnimationInspectorPlugin.open_for(doc.target as Node))
	toolbar.add_child(animate)
	recipe_picker = OptionButton.new()
	MDSL10n.raw(recipe_picker) # recipe ids: start_from_recipe() reads the item's text
	recipe_picker.name = "RecipePicker"
	recipe_picker.clip_text = true
	recipe_picker.tooltip_text = "Replace the boss's fight with a recipe, to change. Undo brings back what it had"
	recipe_picker.add_item("Start from a recipe…")
	for r: String in MDSMoveRecipes.RECIPES:
		recipe_picker.add_item(r)
	recipe_picker.item_selected.connect(func(i: int) -> void:
		if i > 0:
			doc.start_from_recipe(recipe_picker.get_item_text(i))
		recipe_picker.select(0))
	toolbar.add_child(recipe_picker)
	style_picker = OptionButton.new()
	MDSL10n.raw(style_picker) # style ids: start_from_style() reads the item's text
	style_picker.name = "StylePicker"
	style_picker.clip_text = true
	style_picker.tooltip_text = "Replace the fight with a combat style, to change: a boss gets its phases, an enemy its light version. Undo brings back what it had"
	style_picker.add_item("Start from a combat style…")
	for s: String in MDSCombatStyles.STYLE_IDS:
		style_picker.add_item(s)
		style_picker.set_item_tooltip(style_picker.item_count - 1, MDSCombatStyles.info_of(s))
	style_picker.item_selected.connect(func(i: int) -> void:
		if i > 0:
			doc.start_from_style(style_picker.get_item_text(i))
		style_picker.select(0))
	toolbar.add_child(style_picker)
	var phase_box := side_panel.add_section("Phases")
	var add_phase := MDSUi.button("Add", "Add a phase, starting at half the health of the last")
	add_phase.pressed.connect(func() -> void: doc.add_phase())
	var cut_phase := MDSUi.button("Remove", "Remove this phase")
	cut_phase.pressed.connect(func() -> void: doc.remove_phase(doc.phase_index))
	MDSSidePanel.row(phase_box, [add_phase, cut_phase])
	var edit := side_panel.add_section("Selected move")
	var up := MDSUi.button("Up", "Move it before the one above it")
	up.pressed.connect(func() -> void: _shift(-1))
	var down := MDSUi.button("Down", "Move it after the one below it")
	down.pressed.connect(func() -> void: _shift(1))
	MDSSidePanel.row(edit, [up, down])
	var copy := MDSUi.button("Duplicate", "A copy of it and everything in it, right after it")
	copy.pressed.connect(func() -> void: doc.duplicate_at(selected_path))
	var unique := MDSUi.button("Make unique", "It is used in more than one place: give this place a copy of its own")
	unique.pressed.connect(func() -> void: doc.make_unique(selected_path))
	MDSSidePanel.row(edit, [copy, unique])
	var cut_one := MDSUi.button("Remove only it", "Take it out: the moves it holds take its place")
	cut_one.name = "RemoveOnly"
	cut_one.pressed.connect(func() -> void: _remove_paths([selected_path] as Array[String], true))
	var cut := MDSUi.button("Remove all", "Take it out, and everything in it")
	cut.name = "RemoveAll"
	cut.pressed.connect(func() -> void: _remove_paths([selected_path] as Array[String], false))
	MDSSidePanel.row(edit, [cut_one, cut])
	var toggle := MDSUi.button("On / off", "Switch it off to try the fight without it (and everything in it), or back on")
	toggle.name = "Toggle"
	toggle.pressed.connect(func() -> void:
		var res: Object = doc.entry(selected_path).get("res")
		if res is MDSMove:
			doc.set_enabled([selected_path], not (res as MDSMove).enabled))
	var all_on := MDSUi.button("All on", "Switch every move of the fight back on")
	all_on.name = "AllOn"
	all_on.pressed.connect(func() -> void:
		if not doc.all_on():
			say("Every move is on."))
	MDSSidePanel.row(edit, [toggle, all_on])
	add_box = side_panel.add_section("Add a move")
	add_where = OptionButton.new()
	add_where.name = "AddWhere"
	add_where.clip_text = true
	add_where.tooltip_text = "Where a new move goes"
	add_box.add_child(add_where)
	_build_add_buttons()
	_build_library()
	var live_box := side_panel.add_section("While playing")
	live_picker = OptionButton.new()
	MDSL10n.raw(live_picker) # the game's own nodes
	live_picker.clip_text = true
	live_picker.tooltip_text = "Which running fighter the graph follows"
	live_picker.item_selected.connect(func(i: int) -> void:
		live_id = live_picker.get_item_id(i)
		live_follow = false
		_show_live())
	live_box.add_child(live_picker)
	live_text = RichTextLabel.new()
	live_text.fit_content = true
	live_text.bbcode_enabled = true
	live_text.text = "[i]Run the game to see the fight here.[/i]"
	live_box.add_child(live_text)

## A button for every kind of move, those of your own too.
func _build_add_buttons() -> void:
	for c in add_box.get_children():
		if c is Button and not c is OptionButton:
			c.queue_free()
	for c in move_classes():
		var name := String(c["class"])
		var button := MDSUi.button(name.trim_prefix("MDSMove"), "Add a %s" % name)
		button.name = "Add_%s" % name
		var script_path := String(c["path"])
		button.pressed.connect(func() -> void: add_new(script_path))
		add_box.add_child(button)

## The Move library: ready-made moves to add where "Add a move" says, one, or several as one random
## pick.
func _build_library() -> void:
	var box := side_panel.add_section("Move library")
	library_category = OptionButton.new()
	library_category.name = "LibraryCategory"
	library_category.clip_text = true
	library_category.tooltip_text = "Which kind of moves to list"
	library_category.add_item("All moves")
	library_category.set_item_metadata(0, "")
	for i in MDSMoveLibrary.CATEGORIES.size():
		library_category.add_item(MDSMoveLibrary.CATEGORY_NAMES[i])
		library_category.set_item_metadata(i + 1, MDSMoveLibrary.CATEGORIES[i])
	library_category.item_selected.connect(func(_i: int) -> void: fill_library())
	box.add_child(library_category)
	library_filter = LineEdit.new()
	library_filter.name = "LibraryFilter"
	library_filter.placeholder_text = "Filter"
	library_filter.clear_button_enabled = true
	library_filter.text_changed.connect(func(_t: String) -> void: fill_library())
	box.add_child(library_filter)
	library_list = ItemList.new()
	library_list.name = "LibraryList"
	library_list.select_mode = ItemList.SELECT_MULTI
	library_list.custom_minimum_size.y = 180.0 * MDSUi.editor_scale()
	library_list.tooltip_text = "Ready-made moves. Select several (Ctrl or Shift) to add them as one random pick"
	library_list.item_activated.connect(func(i: int) -> void: add_from_library([String(library_list.get_item_metadata(i))]))
	box.add_child(library_list)
	var add := MDSUi.button("Add", "Add the selected moves where Add a move says, one after another")
	add.name = "LibraryAdd"
	add.pressed.connect(func() -> void: add_from_library(selected_library_ids()))
	var random := MDSUi.button("Add as random", "Add one move that runs one of the selected moves, picked at random each time")
	random.name = "LibraryAddRandom"
	random.pressed.connect(func() -> void: add_random_from_library(selected_library_ids()))
	MDSSidePanel.row(box, [add, random])
	fill_library()

## Lists the library's moves of the chosen kind whose name or id has the filter in it.
func fill_library() -> void:
	if not library_list:
		return
	library_list.clear()
	var category := String(library_category.get_item_metadata(library_category.selected)) if library_category.selected >= 0 else ""
	var filter := library_filter.text.strip_edges().to_lower()
	for id in MDSMoveLibrary.ids_in(category):
		var shown := MDSL10n.t(MDSMoveLibrary.name_of(id))
		if not filter.is_empty() and not shown.to_lower().contains(filter) and not id.contains(filter):
			continue
		library_list.add_item(shown)
		var i := library_list.item_count - 1
		library_list.set_item_metadata(i, id)
		library_list.set_item_tooltip(i, MDSL10n.t(MDSMoveLibrary.info_of(id)))

## The ids of the moves selected in the Move library, in list order.
func selected_library_ids() -> Array:
	var out := []
	for i in library_list.get_selected_items():
		out.append(String(library_list.get_item_metadata(i)))
	return out

## Where "Add a move" says a new move goes: [parent path, slot, index] (empty: nowhere yet).
func _add_target() -> Array:
	if doc.read_only or not doc.is_open():
		return []
	if add_where.selected < 0:
		say("Select where it goes first: a move with room in it, or one to add after.")
		return []
	return add_where.get_item_metadata(add_where.selected)

## Adds new copies of the library's moves [param ids] where "Add a move" says, one after another.
## The last is selected then.
func add_from_library(ids: Array) -> bool:
	var where := _add_target()
	if where.is_empty() or ids.is_empty():
		if ids.is_empty():
			say("Select a move in the library first.")
		return false
	var at: int = where[2]
	var added := 0
	for id: Variant in ids:
		# A slot holding one move takes only the first.
		if added > 0 and not doc.has_room(where[0], where[1]):
			break
		if not doc.add_from_library(String(id), where[0], where[1], at):
			break
		added += 1
		_select_added(where[0], where[1], at)
		if at >= 0:
			at += 1
	return added > 0

## Adds one [code]random_one[/code] holding the library's moves [param ids] where "Add a move" says.
func add_random_from_library(ids: Array) -> bool:
	var where := _add_target()
	if where.is_empty():
		return false
	if ids.size() < 2:
		say("Select two or more moves to pick from at random.")
		return false
	if not doc.add_random_from_library(ids, where[0], where[1], where[2]):
		return false
	_select_added(where[0], where[1], where[2])
	return true

## Selects what was just added at [param index] (-1: the end) of [param slot] of [param parent].
func _select_added(parent: String, slot: StringName, index: int) -> void:
	var held: Variant = doc.entry(parent)["res"].get(slot)
	if held is Array:
		selected_path = MDSMoveTree.child_path(parent, slot, index if index >= 0 else (held as Array).size() - 1)
	else:
		selected_path = MDSMoveTree.child_path(parent, slot)
	_refresh()

## Every kind of move, those of your own too, by name: each [code]{class, path, ...}[/code] of
## [method ProjectSettings.get_global_class_list]. Any of them can go in any place for a move.
func move_classes() -> Array[Dictionary]:
	MDSMoveTree.forget_classes()
	var classes: Array[Dictionary] = []
	for c: Dictionary in ProjectSettings.get_global_class_list():
		var name := String(c["class"])
		if name != "MDSMove" and MDSMoveTree.is_move_class(name):
			classes.append(c)
	classes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["class"]) < String(b["class"]))
	return classes

func _build_middle(middle: VBoxContainer) -> void:
	banner = HBoxContainer.new()
	banner_text = Label.new()
	banner_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	banner_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.add_child(banner_text)
	var editable := MDSUi.button("Make editable", "Copy these phases onto the boss, to change. Undo takes it back")
	editable.name = "MakeEditable"
	editable.pressed.connect(func() -> void: doc.make_editable())
	banner.add_child(editable)
	middle.add_child(banner)
	phase_tabs = TabBar.new()
	phase_tabs.tab_changed.connect(func(i: int) -> void:
		if i != doc.phase_index:
			selected_path = ""
			doc.set_phase(i))
	middle.add_child(phase_tabs)
	graph = GraphEdit.new()
	graph.name = "Graph"
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.right_disconnects = true
	graph.show_arrange_button = false
	graph.connection_request.connect(_on_connect)
	graph.connection_to_empty.connect(show_next_moves)
	graph.disconnection_request.connect(_on_disconnect)
	graph.delete_nodes_request.connect(_on_delete)
	graph.duplicate_nodes_request.connect(func() -> void: doc.duplicate_at(selected_path))
	graph.node_selected.connect(_on_node_selected)
	graph.end_node_move.connect(_on_nodes_moved)
	middle.add_child(graph)
	status = Label.new()
	status.clip_text = true
	middle.add_child(status)
	issues = ItemList.new()
	issues.custom_minimum_size.y = 80.0 * MDSUi.editor_scale()
	issues.allow_reselect = true
	issues.item_selected.connect(_on_issue_selected)
	middle.add_child(issues)

# --- What it shows -------------------------------------------------------------------------------

## Opens [param obj]: an [MDSMoveBoss], an [MDSMoveEnemy], or a phase or move.
func set_target(obj: Object) -> void:
	if obj == doc.target:
		return
	selected_path = ""
	doc.open(obj)
	_show_picked()

func _refresh() -> void:
	if not graph:
		return
	if not doc.is_open() and not doc.entries().is_empty():
		doc.open(null) # what it showed is gone (its scene closed)
		return
	_refresh_tabs()
	_refresh_banner()
	_rebuild_graph()
	_refresh_issues()
	_refresh_add_where()
	_rebuild_fields()
	_show_live()

## After a value changed: the graph says what the fields don't, the fields stay where they are.
func _refresh_graph_only() -> void:
	_rebuild_graph()
	_refresh_issues()
	_show_live()

func _refresh_tabs() -> void:
	phase_tabs.visible = doc.has_phases()
	phase_tabs.set_block_signals(true)
	var list := doc.phases()
	phase_tabs.tab_count = list.size()
	for i in list.size():
		phase_tabs.set_tab_title(i, "Phase %d (%d%%)" % [i + 1, roundi(list[i].health_threshold * 100.0)])
	if list.size() > 0:
		phase_tabs.current_tab = doc.phase_index
	phase_tabs.set_block_signals(false)

func _refresh_banner() -> void:
	banner.visible = doc.read_only or not doc.is_open()
	banner.get_node(^"MakeEditable").visible = doc.can_make_editable()
	if not doc.is_open():
		banner_text.text = "Select an MDSMoveBoss or an MDSMoveEnemy in the scene, or open a .tres of a phase or a move."
	else:
		banner_text.text = doc.read_only_reason
	recipe_picker.disabled = not doc.has_phases()
	style_picker.disabled = not (doc.target is MDSMoveBoss or doc.target is MDSMoveEnemy)

func _rebuild_graph() -> void:
	graph.clear_connections()
	for c in graph.get_children():
		if c is GraphNode:
			graph.remove_child(c)
			c.queue_free()
	node_paths.clear()
	nodes_by_path.clear()
	_findings = MDSFightCheck.check(doc.phases() if doc.has_phases() else [], doc.root() if not doc.has_phases() else null, doc.target)
	var entries := doc.entries()
	for i in entries.size():
		var node := _make_node(entries[i], i)
		graph.add_child(node)
		node_paths[node.name] = entries[i]["path"]
		nodes_by_path[entries[i]["path"]] = node
	for e in entries:
		if e["path"].is_empty():
			continue
		var from: GraphNode = nodes_by_path[e["parent"]]
		graph.connect_node(from.name, _port_of(doc.entry(e["parent"])["res"], e["slot"]), nodes_by_path[e["path"]].name, 0)
	_layout()
	if not nodes_by_path.has(selected_path):
		selected_path = ""
	if nodes_by_path.has(selected_path):
		graph.set_selected(nodes_by_path[selected_path])

func _port_of(res: Object, slot: StringName) -> int:
	var slots := MDSMoveTree.slots_of(res)
	for i in slots.size():
		if slots[i]["name"] == slot:
			return i
	return 0

func _make_node(e: Dictionary, index: int) -> GraphNode:
	var res: Object = e["res"]
	var node := GraphNode.new()
	node.name = "N%d" % index
	var kind := MDSFightDocument.short_name(res)
	var own_title := String(res.get(&"title")) if res is MDSMove else ""
	node.title = own_title if not own_title.is_empty() else kind
	node.resizable = false
	var slots := MDSMoveTree.slots_of(res)
	var tint := COLOR_ROOT if e["path"].is_empty() else (COLOR_PATTERN if not slots.is_empty() else COLOR_ACTION)
	node.self_modulate = tint
	if res is MDSMove:
		var move := res as MDSMove
		var on := CheckBox.new()
		on.name = "On"
		on.button_pressed = move.enabled
		on.focus_mode = Control.FOCUS_NONE
		on.tooltip_text = "On: the fight does it. Off: the fight skips it, and everything in it, to try the fight without it"
		on.disabled = doc.read_only
		var path: String = e["path"]
		on.toggled.connect(func(v: bool) -> void: doc.set_enabled.call_deferred([path], v))
		node.get_titlebar_hbox().add_child(on)
		if not move.enabled:
			node.title += " (off)"
	if doc.skipped(e["path"]):
		node.modulate = Color(1, 1, 1, 0.45)
		node.tooltip_text = "Skipped: it, or a move it is in, is off"
	node.set_meta(&"tint", tint)
	node.set_meta(&"title", node.title)
	var head := Label.new()
	head.text = kind if not own_title.is_empty() else ""
	head.custom_minimum_size.x = 120.0
	head.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	node.add_child(head)
	var left: bool = not e["path"].is_empty()
	node.set_slot(0, left, 0, Color.WHITE, false, 0, Color.WHITE)
	for text in _lines_of(res):
		var line := Label.new()
		line.text = text
		line.add_theme_font_size_override("font_size", 12)
		node.add_child(line)
	for s in slots:
		var row := Label.new()
		row.name = "Slot_%s" % s["name"]
		row.text = "%s ▸" % String(s["name"]).replace("_", " ")
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		node.add_child(row)
		node.set_slot(node.get_child_count() - 1, false, 0, Color.WHITE, true, 0, COLOR_PATTERN if s["array"] else COLOR_ROOT)
	# One of a list: a port for what comes right after it (the port after its slots).
	if _has_then(e):
		var then := Label.new()
		then.name = "Then"
		then.text = "then ▸"
		then.tooltip_text = "Drag to empty space to pick the move that comes after it"
		then.mouse_filter = Control.MOUSE_FILTER_PASS
		then.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		then.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		node.add_child(then)
		node.set_slot(node.get_child_count() - 1, false, 0, Color.WHITE, true, 0, COLOR_ACTION)
	var uses := doc.uses_of(res)
	if uses > 1:
		var shared := Label.new()
		shared.text = "shared: used %d times" % uses
		shared.add_theme_font_size_override("font_size", 12)
		shared.add_theme_color_override("font_color", COLOR_WARNING)
		node.add_child(shared)
	for f in _findings:
		if f["phase"] == (doc.phase_index if doc.has_phases() else 0) and f["path"] == e["path"] and f["level"] != MDSFightCheck.Level.INFO:
			var problem := Label.new()
			problem.name = "Problem"
			problem.text = "⚠ see below"
			problem.tooltip_text = f["text"]
			problem.mouse_filter = Control.MOUSE_FILTER_PASS
			problem.add_theme_font_size_override("font_size", 12)
			problem.add_theme_color_override("font_color", COLOR_ERROR if f["level"] == MDSFightCheck.Level.ERROR else COLOR_WARNING)
			node.add_child(problem)
			break
	return node

## The lines a move shows: its values and when it runs.
func _lines_of(res: Object) -> PackedStringArray:
	var out := MDSFightDocument.summary(res)
	if res is MDSMove:
		var move := res as MDSMove
		for c: MDSMoveCondition in move.when:
			if c:
				out.append("when " + MDSFightDocument.describe(c))
		for c: MDSMoveCondition in move.cancel_when:
			if c:
				out.append("stops if " + MDSFightDocument.describe(c))
	return out

## Lays the tree out left to right. Positions are never saved: the order of the moves is the layout.
func _layout() -> void:
	var widths := {}
	for e in doc.entries():
		var node: GraphNode = nodes_by_path[e["path"]]
		widths[e["depth"]] = maxf(float(widths.get(e["depth"], 0.0)), node.get_combined_minimum_size().x)
	var cursor := [0.0]
	if not doc.entries().is_empty():
		_place("", 0.0, 0, widths, cursor)

func _place(path: String, x: float, depth: int, widths: Dictionary, cursor: Array) -> float:
	var node: GraphNode = nodes_by_path[path]
	var height := node.get_combined_minimum_size().y
	var next_x := x + float(widths.get(depth, 0.0)) + NODE_GAP.x
	var ys: Array[float] = []
	for e in doc.entries():
		if e["parent"] == path and not e["path"].is_empty():
			ys.append(_place(e["path"], next_x, depth + 1, widths, cursor))
	var y: float
	if ys.is_empty():
		y = cursor[0]
	else:
		y = (ys[0] + ys[-1]) * 0.5
	node.position_offset = Vector2(x, y - height * 0.5 if not ys.is_empty() else y)
	if ys.is_empty():
		cursor[0] = y + height + NODE_GAP.y
		return y + height * 0.5
	return y

func _refresh_issues() -> void:
	issues.clear()
	for f in _findings:
		var prefix := "Phase %d: " % (int(f["phase"]) + 1) if doc.has_phases() else ""
		var i := issues.add_item(prefix + String(f["text"]))
		issues.set_item_metadata(i, f)
		match int(f["level"]):
			MDSFightCheck.Level.ERROR:
				issues.set_item_custom_fg_color(i, COLOR_ERROR)
			MDSFightCheck.Level.WARNING:
				issues.set_item_custom_fg_color(i, COLOR_WARNING)
	issues.visible = issues.item_count > 0

func _refresh_add_where() -> void:
	add_where.clear()
	var e := doc.entry(selected_path)
	if e.is_empty():
		return
	for s in MDSMoveTree.slots_of(e["res"]):
		if doc.has_room(selected_path, s["name"]):
			add_where.add_item("In %s" % String(s["name"]).replace("_", " "))
			add_where.set_item_metadata(add_where.item_count - 1, [selected_path, s["name"], -1])
	if int(e["index"]) >= 0:
		add_where.add_item("After this move")
		add_where.set_item_metadata(add_where.item_count - 1, [e["parent"], e["slot"], int(e["index"]) + 1])

func _rebuild_fields() -> void:
	for c in fields.get_children():
		fields.remove_child(c)
		c.queue_free()
	var e := doc.entry(selected_path)
	if e.is_empty():
		return
	var res: Object = e["res"]
	fields.add_child(MDSUi.title(MDSFightDocument.short_name(res), 14))
	if res is Node:
		MDSFightFields.build(fields, doc, res, MDSFightDocument.ENEMY_FIELDS)
	else:
		MDSFightFields.build(fields, doc, res)
	if res is MDSMove:
		MDSFightFields.build_conditions(fields, doc, res)
		_build_look(res as MDSMove)
	if doc.has_phases():
		fields.add_child(HSeparator.new())
		fields.add_child(MDSUi.title(MDSFightDocument.short_name(doc.target), 14))
		MDSFightFields.build(fields, doc, doc.target, MDSFightDocument.BOSS_FIELDS)
	_set_fields_enabled(fields, not doc.read_only)

## What [param move] looks like ([member MDSMove.look]): a preset, copy and paste, giving its moves
## its look, then the look's own fields.
func _build_look(move: MDSMove) -> void:
	fields.add_child(HSeparator.new())
	var head := HBoxContainer.new()
	head.name = "Look"
	var label := MDSUi.label("Look")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(label)
	var pick := OptionButton.new()
	pick.name = "LookPreset"
	pick.clip_text = true
	pick.tooltip_text = "What its zones, beams and shots are made of, and the effects it plays"
	MDSL10n.raw(pick) # preset ids: the item's text is the preset
	pick.add_item("(holder's)")
	for preset in MDSMoveLook.PRESETS:
		pick.add_item(preset)
	if move.look and not MDSMoveLook.PRESETS.has(move.look.preset):
		pick.add_item("(own)")
	var at := 0
	if move.look:
		at = MDSMoveLook.PRESETS.find(move.look.preset) + 1 if MDSMoveLook.PRESETS.has(move.look.preset) else pick.item_count - 1
	pick.select(at)
	pick.item_selected.connect(func(i: int) -> void:
		var text := pick.get_item_text(i)
		if i == 0:
			doc.set_look(selected_path, null)
		elif MDSMoveLook.PRESETS.has(text):
			doc.set_look_preset(selected_path, text))
	head.add_child(pick)
	var copy := MDSUi.button("Copy", "Copy its look, to paste on another move")
	copy.name = "CopyLook"
	copy.pressed.connect(func() -> void:
		var lk := move.look if move.look else doc.inherited_look(selected_path)
		if lk:
			look_clipboard = lk.duplicate() as MDSMoveLook
			say("Look copied."))
	head.add_child(copy)
	var paste := MDSUi.button("Paste", "Give it a copy of the look you copied")
	paste.name = "PasteLook"
	paste.pressed.connect(func() -> void:
		if not look_clipboard:
			say("Copy a look first.")
		else:
			doc.set_look(selected_path, look_clipboard.duplicate() as MDSMoveLook))
	head.add_child(paste)
	fields.add_child(head)
	var below := doc.looks_below(selected_path)
	if move.look and not below.is_empty():
		var share := MDSUi.button("Its %d moves with their own look wear this one" % below.size(), "Takes their own looks away, so every move it holds looks like it")
		share.name = "ShareLook"
		share.pressed.connect(func() -> void: doc.share_look(selected_path))
		fields.add_child(share)
	if not move.look:
		var from := doc.inherited_look(selected_path)
		var note := MDSUi.label("It wears the look of the move that holds it (%s)." % from.preset if from and not from.preset.is_empty() else "It wears the look of the move that holds it." if from else "It looks as its fighter's Fight FX says, or plain.")
		note.name = "LookNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
		fields.add_child(note)
		return
	var props: Array[StringName] = []
	for p: Dictionary in move.look.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p["usage"]) & PROPERTY_USAGE_EDITOR and p["name"] != &"preset":
			props.append(StringName(p["name"]))
	var box := VBoxContainer.new()
	box.name = "LookFields"
	fields.add_child(box)
	MDSFightFields.build(box, doc, move.look, props)

func _set_fields_enabled(at: Node, on: bool) -> void:
	for c in at.get_children():
		if c is BaseButton:
			(c as BaseButton).disabled = not on
		elif c is LineEdit:
			(c as LineEdit).editable = on
		elif c is SpinBox:
			(c as SpinBox).editable = on
		_set_fields_enabled(c, on)

func say(text: String) -> void:
	status.text = text

# --- What you do with it -------------------------------------------------------------------------

func _on_node_selected(node: Node) -> void:
	var path: Variant = node_paths.get(node.name)
	if path == null or path == selected_path:
		return
	selected_path = path
	_refresh_add_where()
	_rebuild_fields()

## A line dragged from a move's port to another move: the other goes there.
func _on_connect(from_node: StringName, from_port: int, to_node: StringName, _to_port: int) -> void:
	if doc.read_only or not node_paths.has(from_node) or not node_paths.has(to_node):
		return
	var parent_path: String = node_paths[from_node]
	var e := doc.entry(parent_path)
	var slots := MDSMoveTree.slots_of(e["res"])
	if from_port >= slots.size():
		# From "then": the other goes right after this one.
		if _is_then_port(parent_path, from_port) and not doc.move_to(node_paths[to_node], e["parent"], e["slot"], int(e["index"]) + 1):
			say("A move can't go inside itself.")
		return
	var slot: StringName = slots[from_port]["name"]
	if not doc.has_room(parent_path, slot):
		say("%s already holds a move. Take it out first." % String(slot).replace("_", " "))
		return
	if not doc.move_to(node_paths[to_node], parent_path, slot):
		say("A move can't go inside itself.")

## A line pulled off a move: it is taken out (asking first whether what it holds goes too). Undo
## brings it back.
func _on_disconnect(_from_node: StringName, _from_port: int, to_node: StringName, _to_port: int) -> void:
	if node_paths.has(to_node) and not doc.read_only:
		ask_remove([node_paths[to_node]] as Array[String])

func _on_delete(names: Array[StringName]) -> void:
	var paths: Array[String] = []
	for n in names:
		if node_paths.has(n) and not String(node_paths[n]).is_empty():
			paths.append(node_paths[n])
	if not doc.read_only:
		ask_remove(paths)

## Removes the moves at [param paths]. When any holds other moves, asks first whether they go too,
## or take its place.
func ask_remove(paths: Array[String]) -> void:
	var holding: Array[String] = paths.filter(func(p: String) -> bool: return not doc.held_moves(p).is_empty())
	if holding.is_empty():
		_remove_paths(paths, false)
		return
	_removing = paths
	if not remove_dialog:
		remove_dialog = ConfirmationDialog.new()
		remove_dialog.name = "RemoveDialog"
		remove_dialog.title = "Remove"
		remove_dialog.ok_button_text = "Remove all"
		remove_keep = remove_dialog.add_button("Remove only it", true, "keep")
		remove_dialog.confirmed.connect(func() -> void: _remove_paths(_removing, false))
		remove_dialog.custom_action.connect(func(action: StringName) -> void:
			if action == &"keep":
				remove_dialog.hide()
				_remove_paths(_removing, true))
		add_child(remove_dialog)
	var problems: Array[String] = []
	for p in holding:
		var problem := doc.keep_children_problem(p)
		if not problem.is_empty():
			problems.append(problem)
	var text := ""
	if holding.size() == 1 and paths.size() == 1:
		var e := doc.entry(holding[0])
		text = "%s holds %d moves.\n\nRemove only it: the moves it holds take its place, linked to %s.\nRemove all: it goes, and everything in it." % [
			MDSFightDocument.short_name(e["res"]), doc.held_moves(holding[0]).size(), MDSFightDocument.short_name(doc.entry(e["parent"]).get("res"))]
	else:
		text = "%d of these moves hold other moves.\n\nRemove only them: the moves they hold take their places.\nRemove all: they go, and everything in them." % holding.size()
	if not problems.is_empty():
		text += "\n\n" + "\n".join(problems)
	remove_dialog.dialog_text = text
	remove_keep.disabled = not problems.is_empty()
	remove_dialog.popup_centered()

## Removes the moves at [param paths], only them ([param keep_children]: what they hold takes their
## places) or with everything in them. Each is one undo step.
func _remove_paths(paths: Array[String], keep_children: bool) -> void:
	var list := paths.filter(func(p: String) -> bool: return not p.is_empty())
	# The last first, so the rest keep their places.
	list.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) > 0)
	for p: String in list:
		if keep_children and not doc.keep_children_problem(p).is_empty():
			say(doc.keep_children_problem(p))
			continue
		doc.remove(p, keep_children)

## Moves dragged: among siblings, height is their order. They then settle back into the layout.
func _on_nodes_moved() -> void:
	var seen := {}
	for e in doc.entries():
		var node: GraphNode = nodes_by_path[e["path"]]
		if node.selected and int(e["index"]) >= 0:
			seen["%s|%s" % [e["parent"], e["slot"]]] = e
	var changed_order := false
	for key: String in seen:
		var e: Dictionary = seen[key]
		var siblings := doc.entries().filter(func(o: Dictionary) -> bool:
			return o["parent"] == e["parent"] and o["slot"] == e["slot"] and int(o["index"]) >= 0)
		siblings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (nodes_by_path[a["path"]] as GraphNode).position_offset.y < (nodes_by_path[b["path"]] as GraphNode).position_offset.y)
		var order: Array = siblings.map(func(o: Dictionary) -> int: return o["index"])
		if doc.reorder(e["parent"], e["slot"], order):
			changed_order = true
	if not changed_order:
		_layout()

func _shift(by: int) -> void:
	var e := doc.entry(selected_path)
	if e.is_empty() or int(e["index"]) < 0:
		return
	var to := int(e["index"]) + by
	var size_of: int = (doc.entry(e["parent"])["res"].get(e["slot"]) as Array).size()
	if to < 0 or to >= size_of:
		return
	var parent: String = e["parent"]
	var slot: StringName = e["slot"]
	if doc.move_to(selected_path, parent, slot, to):
		selected_path = MDSMoveTree.child_path(parent, slot, to)
		_refresh()

## Adds a new move of the script at [param script_path] where "Add a move" says.
func add_new(script_path: String) -> bool:
	if doc.read_only or not doc.is_open():
		return false
	if add_where.selected < 0:
		say("Select where it goes first: a move with room in it, or one to add after.")
		return false
	return add_new_at(script_path, add_where.get_item_metadata(add_where.selected))

## Adds a new move of the script at [param script_path] at [param where]: [parent path, slot, index]
## (-1: the end). It is selected then.
func add_new_at(script_path: String, where: Array) -> bool:
	if doc.read_only or not doc.is_open() or where.size() != 3:
		return false
	var script := load(script_path) as Script
	var move := script.new() as Resource if script and script.can_instantiate() else null
	if not move:
		say("Couldn't make one: its script needs @tool.")
		return false
	var ok := doc.add_move(move, where[0], where[1], where[2])
	if ok:
		var index: int = where[2]
		var parent: String = where[0]
		var slot: StringName = where[1]
		var held: Variant = doc.entry(parent)["res"].get(slot)
		if held is Array:
			selected_path = MDSMoveTree.child_path(parent, slot, index if index >= 0 else (held as Array).size() - 1)
		else:
			selected_path = MDSMoveTree.child_path(parent, slot)
		_refresh()
	return ok

## Whether the move at [param e] is one of a list, so something can come right after it.
func _has_then(e: Dictionary) -> bool:
	return not String(e["path"]).is_empty() and int(e["index"]) >= 0

## Whether [param port] of the move at [param path] is its "then" port, the one after its slots.
func _is_then_port(path: String, port: int) -> bool:
	var e := doc.entry(path)
	return not e.is_empty() and _has_then(e) and port == MDSMoveTree.slots_of(e["res"]).size()

## A line dropped on empty space: the moves that can go there, to pick from. From a slot, a new one
## in it; from "then", one right after the move. Whether the list opened.
func show_next_moves(from_node: StringName, from_port: int, release_position: Vector2) -> bool:
	_next_where = []
	if doc.read_only or not doc.is_open() or not node_paths.has(from_node):
		return false
	var path: String = node_paths[from_node]
	var e := doc.entry(path)
	var slots := MDSMoveTree.slots_of(e["res"])
	var header: String
	if from_port < slots.size():
		var slot: StringName = slots[from_port]["name"]
		var shown := String(slot).replace("_", " ")
		if not doc.has_room(path, slot):
			say("%s already holds a move. Take it out first." % shown)
			return false
		_next_where = [path, slot, -1]
		header = MDSL10n.tf("Next in %s", [shown])
	elif _is_then_port(path, from_port):
		_next_where = [e["parent"], e["slot"], int(e["index"]) + 1]
		var own_title := String(e["res"].get(&"title")) if e["res"] is MDSMove else ""
		header = MDSL10n.tf("After %s", [own_title if not own_title.is_empty() else MDSFightDocument.short_name(e["res"])])
	else:
		return false
	next_menu.clear()
	next_menu.add_separator(header)
	for c in move_classes():
		var name := String(c["class"])
		next_menu.add_item(name.trim_prefix("MDSMove"))
		var i := next_menu.item_count - 1
		next_menu.set_item_metadata(i, String(c["path"]))
		next_menu.set_item_tooltip(i, MDSL10n.tf("Add a %s", [name]))
	next_menu.reset_size()
	next_menu.position = Vector2i(graph.get_screen_position() + release_position)
	next_menu.popup()
	return true

func _on_next_picked(id: int) -> void:
	pick_next(String(next_menu.get_item_metadata(next_menu.get_item_index(id))))

## Adds a move of the script at [param script_path] where the line was dropped. It is selected, for
## the next line to come from it.
func pick_next(script_path: String) -> bool:
	var where := _next_where
	_next_where = []
	if next_menu.visible:
		next_menu.hide()
	return add_new_at(script_path, where)

func _on_issue_selected(index: int) -> void:
	var f: Dictionary = issues.get_item_metadata(index)
	if doc.has_phases() and f["phase"] != doc.phase_index:
		doc.set_phase(f["phase"])
	if nodes_by_path.has(f["path"]):
		selected_path = f["path"]
		_refresh()

func _open_dialog() -> void:
	if not Engine.is_editor_hint():
		return
	if not _dialog:
		_dialog = EditorFileDialog.new()
		_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialog.add_filter("*.tres,*.res", "Phases and moves")
		_dialog.file_selected.connect(open_file)
		add_child(_dialog)
	_dialog.popup_file_dialog()

## Opens the phase or move saved at [param path].
func open_file(path: String) -> void:
	var res := ResourceLoader.load(path)
	if res is MDSMove or res is MDSMovePhase:
		set_target(res)
	else:
		say("%s isn't a phase or a move." % path.get_file())

# --- The editor around it ------------------------------------------------------------------------

func _on_shown() -> void:
	if not is_visible_in_tree():
		return
	on_scene_changed(EditorInterface.get_edited_scene_root())
	_build_add_buttons()
	_on_editor_selection()

func _on_editor_selection() -> void:
	for n in EditorInterface.get_selection().get_selected_nodes():
		if n is MDSMoveBoss or n is MDSMoveEnemy:
			set_target(n)
			return

## Another scene is showing: a fighter of the last one can no longer be edited from here. A file
## opened in the panel stays, since it belongs to no scene.
func on_scene_changed(root: Node) -> void:
	_scene_seen = root.get_instance_id() if root else 0
	refresh_fighters(root)
	var shown: Node = doc.target as Node if doc.is_open() else null
	var elsewhere := shown != null and (root == null or not (root == shown or root.is_ancestor_of(shown)))
	if elsewhere or not doc.is_open():
		selected_path = ""
		doc.open(_fighters[0] if not _fighters.is_empty() else null)
	_show_picked()

## Lists the fighters in [param root], or by default in the open scene.
func refresh_fighters(root: Node = null) -> void:
	_fighters.clear()
	fighter_picker.clear()
	if not root and Engine.is_editor_hint():
		root = EditorInterface.get_edited_scene_root()
	if root:
		_collect(root)
	for i in _fighters.size():
		fighter_picker.add_item(String(_fighters[i].name), i)
	if _fighters.is_empty():
		fighter_picker.add_item("No fighters in this scene")
		fighter_picker.set_item_disabled(0, true)
	_show_picked()

# The picker shows what is open, or nothing, so that choosing the only fighter still opens it.
func _show_picked() -> void:
	fighter_picker.select(-1)
	if doc.is_open() and doc.target is Node:
		var at := _fighters.find(doc.target)
		if at >= 0:
			fighter_picker.select(at)

func _collect(at: Node) -> void:
	if at is MDSMoveBoss or at is MDSMoveEnemy:
		_fighters.append(at)
	for c in at.get_children():
		_collect(c)

## Called by the host after a change of language: what is written by code is written again.
func refresh_language() -> void:
	side_panel.refresh_language()

## Forwarded by the host when a scene is saved.
func on_scene_saved(_path: String) -> void:
	if is_visible_in_tree():
		refresh_fighters()

# --- While the game runs -------------------------------------------------------------------------

## News of a running fighter ([method MDSMoveTree.snapshot]).
func apply_live(snapshot: Dictionary) -> void:
	var known: bool = live.has(snapshot["id"])
	snapshot["at"] = Time.get_ticks_msec()
	live[snapshot["id"]] = snapshot
	if not known:
		_list_live()
	_show_live()

## The game stopped.
func clear_live() -> void:
	live.clear()
	live_id = 0
	live_follow = true
	_list_live()
	_show_live()

func _forget_stale_fighters() -> void:
	var now := Time.get_ticks_msec()
	var gone := false
	for id: int in live.keys():
		if now - int(live[id]["at"]) > LIVE_TIMEOUT * 1000.0:
			live.erase(id)
			gone = true
	if gone:
		if not live.has(live_id):
			live_id = 0
			live_follow = true
		_list_live()
		_show_live()

func _list_live() -> void:
	live_picker.clear()
	for id: int in live:
		live_picker.add_item(String(live[id]["name"]), id)
	if live_id != 0 and live.has(live_id):
		live_picker.select(live_picker.get_item_index(live_id))

## Which running fighter the graph follows: the one picked, one named like the open one, or any.
func _chosen_live() -> Dictionary:
	if not live_follow and live.has(live_id):
		return live[live_id]
	var name := String((doc.target as Node).name) if is_instance_valid(doc.target) and doc.target is Node else ""
	for id: int in live:
		if live[id]["name"] == name:
			live_id = id
			return live[id]
	return {}

func _show_live() -> void:
	if not live_text:
		return
	var s := _chosen_live()
	if s.is_empty():
		live_text.text = "[i]Run the game to see the fight here.[/i]" if live.is_empty() else "[i]Pick a running fighter above.[/i]"
		_light_nodes(PackedStringArray(), {})
		return
	if s["kind"] == "boss" and doc.has_phases() and live_follow:
		var tab := doc.tab_of_live_phase(s["phase"], s["threshold"])
		if tab != doc.phase_index:
			doc.set_phase(tab)
			return # refreshing shows it again
	var flags := PackedStringArray()
	for f: Variant in s["flags"]:
		if s["flags"][f]:
			flags.append(String(f))
	live_text.text = "%s\n%s, health %d/%d%s" % [s["name"], s["state"], s["health"], s["max_health"], "\nflags: " + ", ".join(flags) if not flags.is_empty() else ""]
	_light_nodes(s["active"], s["cooling"])

func _light_nodes(active: PackedStringArray, cooling: Dictionary) -> void:
	for path: String in nodes_by_path:
		var node: GraphNode = nodes_by_path[path]
		var on := path in active
		node.self_modulate = COLOR_LIVE if on else node.get_meta(&"tint")
		node.set_meta(&"live", on)
		var title: String = node.get_meta(&"title")
		node.title = "▶ " + title if on else ("%s (%.1fs)" % [title, cooling[path]] if cooling.has(path) else title)
