@tool
class_name MDSParallaxImportDialog
extends ConfirmationDialog
## "Import parallax folder...": makes an [MDSParallaxBackground] scene from a folder of numbered
## pictures ([code]1.png[/code] ... [code]44.png[/code]; see [MDSParallaxImport]). Lists the
## pictures in their order (1 the farthest), with how much each will scroll and an Additive tick
## for the ones drawn with [member MDSParallaxLayer.blend_add] (also typed as ranges: 3-5, 40),
## and an In front tick for the ones drawn in front of the room
## ([member MDSParallaxBackground.foreground_layers]). Behind the room the scroll goes from
## Farthest to Nearest, 0 to 1; in front from its own Farthest to Nearest, 1 and above.
## Import saves the scene, adds it to the Room view's Parallax backgrounds, can make it a room's,
## an area's or the world's Parallax, and can open the Parallax tester on it.

## A scene was saved at [param path]; [param test]: open the tester on it.
signal imported(path: String, test: bool)

enum UseFor { NOTHING, ROOM, AREA, WORLD }

const COL_NUMBER := 0
const COL_FILE := 1
const COL_SCROLL := 2
const COL_ADD := 3
const COL_FRONT := 4

## Loads a picture (tests give their own; default [method ResourceLoader.load]).
var loader := Callable()
var world: MDSWorld
var room_id := ""

var _folder: LineEdit
var _list: Tree
var _additive: LineEdit
var _front: LineEdit
var _fg_far: SpinBox
var _fg_near: SpinBox
var _fg_curve: SpinBox
var _notes: Label
var _far: SpinBox
var _near: SpinBox
var _curve: SpinBox
var _vertical: SpinBox
var _same_y: CheckBox
var _settings: CheckBox
var _settings_data: Dictionary = {}
var _copy: CheckBox
var _copy_path: LineEdit
var _copy_hint: Label
var _copy_dialog: EditorFileDialog
## The background last read for Copy from: [path, modified time, MDSParallaxBackground].
var _copy_cache: Array = []
var _sky: CheckBox
var _path: LineEdit
var _overwrite: CheckBox
var _use_for: OptionButton
var _use_row: Control
var _test: CheckBox
var _error: Label
var _found: Dictionary = {}
var _dir_dialog: EditorFileDialog
var _syncing := false
var _editor: MDSParallaxTester
var _draft_key: Array = [] ## what the draft in the editor was made from

func _init() -> void:
	title = "Import parallax folder"
	ok_button_text = "Import"
	dialog_hide_on_ok = false
	var edit_btn := add_button("Edit layers...", true, "edit")
	edit_btn.tooltip_text = "Edit every layer (all its properties, shown or hidden) with a live preview, before the background is made"
	custom_action.connect(func(a: StringName) -> void:
		if a == &"edit":
			edit_layers())
	var box := VBoxContainer.new()
	MDSUi.scroll_content(self, box)
	box.add_child(MDSUi.hint("Pick a folder of pictures named by numbers (1.png, 2.png ... 44.png, or par_01.png, par_02.png...). Each becomes a layer: 1 the farthest, each one after it moving a little more as the camera moves. Tick Additive for layers whose light adds up (glows, light shafts), and In front for layers drawn over the room and the player (leaves, rocks close to the camera)."))
	var top := GridContainer.new()
	top.columns = 2
	box.add_child(top)
	top.add_child(MDSUi.label("Folder"))
	var folder_row := HBoxContainer.new()
	folder_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder = LineEdit.new()
	_folder.placeholder_text = "res://art/parallax/forest"
	_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_folder.text_submitted.connect(func(t: String) -> void: set_folder(t))
	folder_row.add_child(_folder)
	var browse := MDSUi.button("Browse...", "Pick the folder")
	browse.pressed.connect(_browse)
	folder_row.add_child(browse)
	top.add_child(folder_row)

	_list = Tree.new()
	_list.columns = 5
	_list.hide_root = true
	_list.column_titles_visible = true
	_list.select_mode = Tree.SELECT_MULTI
	_list.custom_minimum_size.y = 240 * MDSUi.editor_scale()
	_list.set_column_title(COL_NUMBER, "#")
	_list.set_column_title(COL_FILE, MDSL10n.t("Picture"))
	_list.set_column_title(COL_SCROLL, MDSL10n.t("Scroll"))
	_list.set_column_title(COL_ADD, MDSL10n.t("Additive"))
	_list.set_column_title(COL_FRONT, MDSL10n.t("In front"))
	_list.set_column_expand(COL_FRONT, false)
	_list.set_column_custom_minimum_width(COL_FRONT, int(80 * MDSUi.editor_scale()))
	_list.set_column_expand(COL_NUMBER, false)
	_list.set_column_custom_minimum_width(COL_NUMBER, int(44 * MDSUi.editor_scale()))
	_list.set_column_expand(COL_SCROLL, false)
	_list.set_column_custom_minimum_width(COL_SCROLL, int(90 * MDSUi.editor_scale()))
	_list.set_column_expand(COL_ADD, false)
	_list.set_column_custom_minimum_width(COL_ADD, int(80 * MDSUi.editor_scale()))
	_list.item_edited.connect(_on_item_edited)
	box.add_child(_list)

	var add_row := HBoxContainer.new()
	box.add_child(add_row)
	add_row.add_child(MDSUi.label("Additive"))
	_additive = LineEdit.new()
	_additive.placeholder_text = "3-5, 40"
	_additive.tooltip_text = "The numbers of the layers drawn added to what is behind them (blend_add): ranges like 3-5, single numbers like 40"
	_additive.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_additive.text_changed.connect(func(_t: String) -> void: _checks_from_text(COL_ADD))
	add_row.add_child(_additive)
	for b in [["All", "Tick every layer additive", "all"], ["None", "Untick every layer", "none"], ["Selected", "Tick the layers selected in the list (Shift/Ctrl+click to select several)", "selected"], ["Invert", "Tick the unticked and untick the ticked", "invert"]]:
		var btn := MDSUi.button(b[0], b[1])
		var what: String = b[2]
		btn.pressed.connect(func() -> void: set_additive_all(what))
		add_row.add_child(btn)
	var front_row := HBoxContainer.new()
	box.add_child(front_row)
	front_row.add_child(MDSUi.label("In front"))
	_front = LineEdit.new()
	_front.placeholder_text = "43-44"
	_front.tooltip_text = "The numbers of the layers drawn in front of the room and the player, scrolling faster than the room (foreground layers): usually the last, nearest pictures"
	_front.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_front.text_changed.connect(func(_t: String) -> void: _checks_from_text(COL_FRONT))
	front_row.add_child(_front)
	for b in [["None", "Draw every layer behind the room", "none"], ["Selected", "Put the layers selected in the list in front", "selected"], ["Last", "Put the last (nearest) picture in front", "last"]]:
		var btn := MDSUi.button(b[0], b[1])
		var what: String = b[2]
		btn.pressed.connect(func() -> void: set_front_all(what))
		front_row.add_child(btn)
	_notes = MDSUi.hint("")
	box.add_child(_notes)

	box.add_child(MDSUi.title("Behind the room (scroll 0 to 1)", 13))
	var depth := GridContainer.new()
	depth.columns = 4
	box.add_child(depth)
	_far = _spin(depth, "Farthest scroll", "How much the farthest layer behind the room moves with the camera (0: not at all, like a sky)", 0.0, 1.0, 0.005, MDSParallaxImport.DEFAULTS.far)
	_near = _spin(depth, "Nearest scroll", "How much the nearest layer behind the room moves with the camera (1: with the room)", 0.0, 1.0, 0.005, MDSParallaxImport.DEFAULTS.near)
	_curve = _spin(depth, "Curve", "1: evenly spaced. Above 1: the far layers close together, the near ones spread out (deeper)", 0.2, 5.0, 0.05, MDSParallaxImport.DEFAULTS.curve)
	_vertical = _spin(depth, "Up-down share", "How much a layer moves up and down, as a share of how much it moves sideways", 0.0, 1.5, 0.05, MDSParallaxImport.DEFAULTS.vertical)
	_same_y = CheckBox.new()
	_same_y.text = "Same up and down"
	_same_y.tooltip_text = "Each layer moves as much up and down as sideways (scroll y = scroll x), as in a real 3D scene. Off: up and down by the Up-down share (many games move layers less up and down)"
	_same_y.toggled.connect(func(on: bool) -> void: set_same_y(on))
	box.add_child(_same_y)
	box.add_child(MDSUi.title("In front of the room (scroll 1 and above)", 13))
	var fg_depth := GridContainer.new()
	fg_depth.columns = 4
	box.add_child(fg_depth)
	_fg_far = _spin(fg_depth, "Farthest scroll", "How much the farthest layer in front moves (1: with the room; more passes faster, closer to the camera)", 1.0, MDSParallaxImport.FOREGROUND_MAX, 0.01, MDSParallaxImport.DEFAULTS.fg_far)
	_fg_near = _spin(fg_depth, "Nearest scroll", "How much the nearest layer in front moves (the fastest)", 1.0, MDSParallaxImport.FOREGROUND_MAX, 0.01, MDSParallaxImport.DEFAULTS.fg_near)
	_fg_curve = _spin(fg_depth, "Curve", "1: evenly spaced. Above 1: the far ones close together", 0.2, 5.0, 0.05, MDSParallaxImport.DEFAULTS.fg_curve)
	_sky = CheckBox.new()
	_sky.text = "Add a sky behind"
	_sky.tooltip_text = "A sky first, in the top and bottom colors of the farthest picture behind the room, so a view taller than the pictures shows no gap"
	_sky.button_pressed = true
	box.add_child(_sky)

	_settings = CheckBox.new()
	_settings.text = "Use the folder's parallax.json"
	_settings.tooltip_text = "Give each picture's layer the settings kept for its number in the folder (the Parallax tester's Save settings writes them): these come before the depth, Additive and In front set here. Layers it does not list get the settings here"
	_settings.visible = false
	box.add_child(_settings)
	box.add_child(MDSUi.title("Copy layer settings (optional)", 13))
	var copy_row := HBoxContainer.new()
	box.add_child(copy_row)
	_copy = CheckBox.new()
	_copy.text = "Copy from"
	_copy.tooltip_text = "Give the new layers the settings of another parallax background's layers, layer for layer (scroll, horizon, picture scale, alpha, tint, haze, drift, repeat, additive, seed, variety, behind or in front), keeping these pictures. Only when both have as many layers (or as many pictures)"
	_copy.toggled.connect(func(_on: bool) -> void: _update_copy_hint())
	copy_row.add_child(_copy)
	_copy_path = LineEdit.new()
	_copy_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copy_path.placeholder_text = "res://....tscn (a scene holding an MDSParallaxBackground)"
	_copy_path.text_changed.connect(func(_t: String) -> void:
		_copy.set_pressed_no_signal(not _copy_path.text.strip_edges().is_empty())
		_update_copy_hint())
	copy_row.add_child(_copy_path)
	var pick := MDSUi.button("Pick...", "Pick the background scene to copy the layer settings from")
	pick.pressed.connect(_browse_copy)
	copy_row.add_child(pick)
	var library := MenuButton.new()
	library.text = MDSL10n.t("Imported")
	library.tooltip_text = MDSL10n.t("Pick one of the imported backgrounds")
	library.flat = false
	library.about_to_popup.connect(func() -> void:
		var pop := library.get_popup()
		pop.clear()
		var list := MDSParallaxImport.library()
		for i in list.size():
			pop.add_item(MDSParallaxImport.display_name(list[i]), i)
			pop.set_item_tooltip(i, list[i])
		if list.is_empty():
			pop.add_item(MDSL10n.t("(none yet)"))
			pop.set_item_disabled(0, true))
	library.get_popup().id_pressed.connect(func(id: int) -> void:
		var list := MDSParallaxImport.library()
		if id >= 0 and id < list.size():
			set_copy_from(list[id]))
	copy_row.add_child(library)
	_copy_hint = MDSUi.hint("")
	box.add_child(_copy_hint)
	_sky.toggled.connect(func(_on: bool) -> void: _update_copy_hint())

	var out := GridContainer.new()
	out.columns = 2
	box.add_child(out)
	out.add_child(MDSUi.label("Save to"))
	var path_row := HBoxContainer.new()
	path_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path = LineEdit.new()
	_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path.tooltip_text = "The scene the background is saved in"
	path_row.add_child(_path)
	_overwrite = CheckBox.new()
	_overwrite.text = "Replace"
	_overwrite.tooltip_text = "Replace a scene already there"
	path_row.add_child(_overwrite)
	out.add_child(path_row)
	_use_row = MDSUi.label("Use as Parallax of")
	out.add_child(_use_row)
	_use_for = OptionButton.new()
	_use_for.add_item("Nothing (just save it)", UseFor.NOTHING)
	_use_for.add_item("This room", UseFor.ROOM)
	_use_for.add_item("This room's area", UseFor.AREA)
	_use_for.add_item("Every room (the world)", UseFor.WORLD)
	_use_for.tooltip_text = "Also put it in that Parallax field (Inspect tab, Areas tab or World settings), so the game shows it"
	out.add_child(_use_for)
	_test = CheckBox.new()
	_test.text = "Open the Parallax tester afterwards"
	_test.button_pressed = true
	box.add_child(_test)
	_error = MDSUi.hint("")
	_error.add_theme_color_override(&"font_color", Color(1.0, 0.45, 0.4))
	box.add_child(_error)
	confirmed.connect(func() -> void:
		if not import_now().is_empty():
			hide())

func _spin(grid: GridContainer, text: String, tip: String, lo: float, hi: float, step: float, value: float) -> SpinBox:
	grid.add_child(MDSUi.label(text))
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.tooltip_text = tip
	s.value_changed.connect(func(_v: float) -> void: _update_scrolls())
	grid.add_child(s)
	return s

## Opens the dialog on [param folder] (or the last one), for room [param p_room] of
## [param p_world] when given (to set its Parallax).
func open(folder := "", p_world: MDSWorld = null, p_room := "") -> void:
	world = p_world
	room_id = p_room
	var has_room := world != null and not room_id.is_empty() and world.has_room(room_id)
	_use_for.set_item_disabled(_use_for.get_item_index(UseFor.ROOM), not has_room)
	_use_for.set_item_disabled(_use_for.get_item_index(UseFor.AREA), not has_room or world.get_room_area(room_id).is_empty())
	_use_for.set_item_disabled(_use_for.get_item_index(UseFor.WORLD), world == null)
	_use_for.select(0)
	_use_row.visible = world != null
	_use_for.visible = world != null
	_error.text = ""
	if not folder.is_empty():
		set_folder(folder)
	if is_inside_tree():
		MDSUi.popup_fitted(self, 620)
	if _folder.text.is_empty():
		_browse.call_deferred()

func _browse() -> void:
	if not Engine.is_editor_hint():
		return
	if not _dir_dialog:
		_dir_dialog = EditorFileDialog.new()
		_dir_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_DIR
		_dir_dialog.access = EditorFileDialog.ACCESS_RESOURCES
		_dir_dialog.title = "Folder of numbered pictures"
		_dir_dialog.dir_selected.connect(func(d: String) -> void: set_folder(d))
		add_child(_dir_dialog)
	if not _folder.text.is_empty():
		_dir_dialog.current_dir = _folder.text
	_dir_dialog.popup_file_dialog()

## Reads the numbered pictures of [param dir] and lists them.
func set_folder(dir: String) -> void:
	dir = dir.strip_edges().trim_suffix("/") if dir.strip_edges() != "res://" else "res://"
	_folder.text = dir
	_found = MDSParallaxImport.numbered_images(dir)
	_path.text = MDSParallaxImport.default_scene_path(dir)
	_overwrite.button_pressed = false
	_fill_list()
	_update_copy_hint()
	var kept := MDSParallaxImport.read_settings(dir)
	_settings_data = kept.data
	_settings.visible = not _settings_data.is_empty()
	_settings.button_pressed = _settings.visible
	var notes: PackedStringArray = []
	if not str(kept.error).is_empty():
		notes.append(kept.error)
	if (_found.files as PackedStringArray).is_empty():
		notes.append(MDSL10n.t("No pictures named by a number in this folder."))
	if not (_found.skipped as PackedStringArray).is_empty():
		notes.append(MDSL10n.tf("Left out (not a number): %s", [", ".join(_found.skipped)]))
	notes.append_array(_found.problems)
	_notes.text = "\n".join(notes)
	_notes.visible = not notes.is_empty()
	if Engine.is_editor_hint() and dir.begins_with("res://"):
		_scan_if_needed()
	if visible:
		MDSUi.fit_dialog_height.call_deferred(self)

## Pictures copied in from outside Godot are not imported yet: scan, and list them again after.
func _scan_if_needed() -> void:
	var missing := false
	for f in _found.files as PackedStringArray:
		if not ResourceLoader.exists(f):
			missing = true
			break
	if not missing or not Engine.has_singleton(&"EditorInterface"):
		return
	var fs: Object = Engine.get_singleton(&"EditorInterface").get_resource_filesystem()
	if not fs.is_connected(&"filesystem_changed", _on_fs_changed):
		fs.connect(&"filesystem_changed", _on_fs_changed, CONNECT_ONE_SHOT)
	fs.scan()
	_error.text = MDSL10n.t("Some pictures are not imported yet: importing them...")

func _on_fs_changed() -> void:
	_error.text = ""
	if not _folder.text.is_empty():
		_fill_list()

func _fill_list() -> void:
	var keep := additive_numbers()
	var keep_front := front_numbers()
	_list.clear()
	var root := _list.create_item()
	var files: PackedStringArray = _found.get("files", PackedStringArray())
	var numbers: PackedInt32Array = _found.get("numbers", PackedInt32Array())
	for i in files.size():
		var it := _list.create_item(root)
		it.set_text(COL_NUMBER, str(numbers[i]))
		it.set_metadata(COL_NUMBER, numbers[i])
		it.set_text(COL_FILE, files[i].get_file())
		it.set_tooltip_text(COL_FILE, files[i])
		it.set_cell_mode(COL_ADD, TreeItem.CELL_MODE_CHECK)
		it.set_editable(COL_ADD, true)
		it.set_checked(COL_ADD, numbers[i] in keep)
		it.set_cell_mode(COL_FRONT, TreeItem.CELL_MODE_CHECK)
		it.set_editable(COL_FRONT, true)
		it.set_checked(COL_FRONT, numbers[i] in keep_front)
		if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface") and ResourceLoader.exists(files[i]):
			var prev: Object = Engine.get_singleton(&"EditorInterface").get_resource_previewer()
			prev.queue_resource_preview(files[i], self, &"_on_preview", it)
	_update_scrolls()
	_text_from_checks()

func _on_preview(_path_done: String, _preview: Texture2D, thumb: Texture2D, it: Variant) -> void:
	if thumb and it is TreeItem and is_instance_valid(it):
		(it as TreeItem).set_icon(COL_FILE, thumb)
		(it as TreeItem).set_icon_max_width(COL_FILE, int(32 * MDSUi.editor_scale()))

func _items() -> Array[TreeItem]:
	var out: Array[TreeItem] = []
	var root := _list.get_root()
	if root:
		for it in root.get_children():
			out.append(it)
	return out

func _update_scrolls() -> void:
	var items := _items()
	var numbers: PackedInt32Array = []
	for it in items:
		numbers.append(int(it.get_metadata(COL_NUMBER)))
	var scrolls := MDSParallaxImport.scrolls_for(numbers, options())
	for i in items.size():
		items[i].set_text(COL_SCROLL, "%.3f" % scrolls[i].x)

## The numbers ticked Additive.
func additive_numbers() -> PackedInt32Array:
	return _ticked(COL_ADD)

## The numbers ticked In front (drawn in front of the room).
func front_numbers() -> PackedInt32Array:
	return _ticked(COL_FRONT)

func _ticked(col: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for it in _items():
		if it.is_checked(col):
			out.append(int(it.get_metadata(COL_NUMBER)))
	return out

## Puts no layer in front ("none"), the selected ones, or the last (nearest) picture.
func set_front_all(what: String) -> void:
	var items := _items()
	for i in items.size():
		var it := items[i]
		match what:
			"none":
				it.set_checked(COL_FRONT, false)
			"selected":
				if it.is_selected(COL_NUMBER) or it.is_selected(COL_FILE):
					it.set_checked(COL_FRONT, true)
			"last":
				it.set_checked(COL_FRONT, i == items.size() - 1)
	_text_from_checks()
	_update_scrolls()

## Puts the layers [param text] names ("43-44") in front of the room and no others.
func set_front_text(text: String) -> void:
	_front.text = text
	_checks_from_text(COL_FRONT)

## Ticks every layer ("all"), none, the selected ones, or the others ("invert").
func set_additive_all(what: String) -> void:
	for it in _items():
		match what:
			"all":
				it.set_checked(COL_ADD, true)
			"none":
				it.set_checked(COL_ADD, false)
			"selected":
				if it.is_selected(COL_NUMBER) or it.is_selected(COL_FILE):
					it.set_checked(COL_ADD, true)
			"invert":
				it.set_checked(COL_ADD, not it.is_checked(COL_ADD))
	_text_from_checks()

## Ticks the layers [param text] names ("3-5, 40") and no others.
func set_additive_text(text: String) -> void:
	_additive.text = text
	_checks_from_text(COL_ADD)

func _on_item_edited() -> void:
	_text_from_checks()
	_update_scrolls()

func _text_from_checks() -> void:
	if _syncing:
		return
	_syncing = true
	_additive.text = MDSParallaxImport.format_numbers(additive_numbers())
	_front.text = MDSParallaxImport.format_numbers(front_numbers())
	_syncing = false

func _checks_from_text(col: int) -> void:
	if _syncing:
		return
	_syncing = true
	var wanted := MDSParallaxImport.parse_numbers((_additive if col == COL_ADD else _front).text)
	for it in _items():
		it.set_checked(col, int(it.get_metadata(COL_NUMBER)) in wanted)
	_syncing = false
	if col == COL_FRONT:
		_update_scrolls()

## The import's options ([method MDSParallaxImport.build]) as the dialog sets them.
func options() -> Dictionary:
	return {"far": _far.value, "near": _near.value, "curve": _curve.value, "vertical": _vertical.value,
		"sky": _sky.button_pressed, "blend_add": Array(additive_numbers()), "foreground": Array(front_numbers()),
		"fg_far": _fg_far.value, "fg_near": _fg_near.value, "fg_curve": _fg_curve.value,
		"numbers": _found.get("numbers", PackedInt32Array()), "name": _folder.text.trim_suffix("/").get_file()}

## Sets the depth options (for code and tests).
func set_depth(far: float, near: float, curve: float, vertical := 0.5) -> void:
	_far.value = far
	_near.value = near
	_curve.value = curve
	_vertical.value = vertical
	_update_scrolls()

## Makes every layer move as much up and down as sideways ([param on]), or by the Up-down share.
func set_same_y(on: bool) -> void:
	_same_y.set_pressed_no_signal(on)
	if on:
		_vertical.value = 1.0
	_vertical.editable = not on
	_update_scrolls()

## Sets the depth of the layers in front of the room (for code and tests).
func set_foreground_depth(far: float, near: float, curve := 1.0) -> void:
	_fg_far.value = far
	_fg_near.value = near
	_fg_curve.value = curve
	_update_scrolls()

## The scene path the dialog saves to.
func scene_path() -> String:
	return _path.text.strip_edges()

func set_scene_path(path: String, overwrite := false) -> void:
	_path.text = path
	_overwrite.button_pressed = overwrite

## Builds and saves the background. Returns its path, or "" (the reason shown in the dialog).
func import_now() -> String:
	if not _path_ok():
		return ""
	var bg := _build()
	if not bg:
		return ""
	var path := _save(bg, _test.button_pressed)
	bg.free()
	return path

## Opens the layer editor (the Parallax tester's window) on the background this import makes, not
## saved yet: its Create saves it here. Opened again with nothing changed here, it goes on with
## the layers as they were left. Returns whether it opened.
func edit_layers() -> bool:
	var key := [_folder.text, options(), is_using_settings(), copy_from() if is_copying() else ""]
	if _editor and _editor.is_draft() and key == _draft_key:
		_editor.show_draft()
		return true
	var bg := _build()
	if not bg:
		return false
	if not _editor:
		_editor = MDSParallaxTester.new()
		add_child(_editor)
	_editor.open_draft(bg, _folder.text.get_file(), _create_from)
	_draft_key = key
	bg.free()
	return true

## Saves the background the layer editor made. Returns the error ("" when saved).
func _create_from(bg: MDSParallaxBackground) -> String:
	if not _path_ok() or _save(bg, false).is_empty():
		return _error.text
	hide.call_deferred()
	return ""

## Whether the scene path can be saved to (else says why).
func _path_ok() -> bool:
	_error.text = ""
	var path := scene_path()
	if not path.ends_with(".tscn") and not path.ends_with(".scn"):
		_error.text = MDSL10n.t("Save to a .tscn file.")
	elif FileAccess.file_exists(path) and not _overwrite.button_pressed:
		_error.text = MDSL10n.tf("%s is there already: tick Replace, or pick another name.", [path.get_file()])
	return _error.text.is_empty()

## The background the dialog's settings make, or null (says why).
func _build() -> MDSParallaxBackground:
	_error.text = ""
	var files: PackedStringArray = _found.get("files", PackedStringArray())
	if files.is_empty():
		_error.text = MDSL10n.t("Pick a folder with pictures named by numbers first.")
		return null
	var bg := MDSParallaxImport.build(files, options(), loader)
	if bg.all_layers().is_empty():
		bg.free()
		_error.text = MDSL10n.t("None of the pictures could be loaded.")
		return null
	if is_using_settings():
		MDSParallaxImport.apply_settings(bg, _settings_data)
	if is_copying():
		var src := _copy_source()
		if not src:
			bg.free()
			_error.text = MDSL10n.tf("%s holds no parallax background to copy from.", [copy_from()])
			return null
		var done := MDSParallaxImport.copy_layer_values(src, bg)
		if not str(done.error).is_empty():
			bg.free()
			_error.text = MDSL10n.tf("Not copied: %s has %d layers and this import %d. Untick Copy from, or pick a background with as many.", [copy_from().get_file(), done.source, done.target])
			return null
	return bg

## Saves [param bg] to the scene path and puts it to use. Returns the path ("": says why).
func _save(bg: MDSParallaxBackground, test: bool) -> String:
	var path := scene_path()
	var err := MDSParallaxImport.save(bg, path, true)
	if err != OK:
		_error.text = MDSL10n.tf("Could not save %s (error %d).", [path, err])
		return ""
	MDSParallaxImport.add_to_library(path)
	_use(path)
	imported.emit(path, test)
	return path

func _use(path: String) -> void:
	if not world:
		return
	var what := _use_for.get_selected_id()
	if what == UseFor.NOTHING:
		return
	world.checkpoint()
	match what:
		UseFor.ROOM:
			world.set_room_value(room_id, "parallax", path)
		UseFor.AREA:
			world.set_area_value(world.get_room_area(room_id), "parallax", path)
		UseFor.WORLD:
			world.set_setting("parallax", path)

## Picks what [method import_now] makes the background the Parallax of (see [enum UseFor]).
func set_use_for(what: UseFor) -> void:
	_use_for.select(_use_for.get_item_index(what))

func set_open_tester(on: bool) -> void:
	_test.button_pressed = on

func get_error() -> String:
	return _error.text

## Whether the import takes the layer settings in the folder's parallax.json.
func is_using_settings() -> bool:
	return _settings.button_pressed and not _settings_data.is_empty()

func set_use_settings(on: bool) -> void:
	_settings.button_pressed = on

## Whether the import copies the layer settings of another background ([method copy_from]).
func is_copying() -> bool:
	return _copy.button_pressed and not copy_from().is_empty()

## The background scene the layer settings are copied from ("" none).
func copy_from() -> String:
	return _copy_path.text.strip_edges()

## Copies the layer settings of the background in scene [param path] ("" or [param on] false:
## none).
func set_copy_from(path: String, on := true) -> void:
	_copy_path.text = path
	_copy.set_pressed_no_signal(on and not path.strip_edges().is_empty())
	_update_copy_hint()

func _browse_copy() -> void:
	if not Engine.is_editor_hint():
		return
	if not _copy_dialog:
		_copy_dialog = EditorFileDialog.new()
		_copy_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		_copy_dialog.access = EditorFileDialog.ACCESS_RESOURCES
		_copy_dialog.add_filter("*.tscn, *.scn", "Scenes")
		_copy_dialog.title = "Background to copy the layer settings from"
		_copy_dialog.file_selected.connect(func(p: String) -> void: set_copy_from(p))
		add_child(_copy_dialog)
	_copy_dialog.popup_file_dialog()

## The background read from [method copy_from] (kept until the file changes), or null.
func _copy_source() -> MDSParallaxBackground:
	var path := copy_from()
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var stamp := FileAccess.get_modified_time(path)
	if _copy_cache.size() == 3 and _copy_cache[0] == path and _copy_cache[1] == stamp and is_instance_valid(_copy_cache[2]):
		return _copy_cache[2]
	_free_copy_cache()
	var bg := MDSParallaxImport.copy_of_scene(path)
	if bg:
		_copy_cache = [path, stamp, bg]
	return bg

func _free_copy_cache() -> void:
	if _copy_cache.size() == 3 and is_instance_valid(_copy_cache[2]):
		(_copy_cache[2] as Node).free()
	_copy_cache = []

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_free_copy_cache()

## How many layers this import makes: a picture each, and a sky when ticked.
func layer_count() -> int:
	var n := (_found.get("files", PackedStringArray()) as PackedStringArray).size()
	return n + (1 if n > 0 and _sky.button_pressed and front_numbers().size() < n else 0)

## Says whether Copy from fits: the source's and this import's layer counts.
func _update_copy_hint() -> void:
	if not _copy_hint:
		return
	_copy_hint.remove_theme_color_override(&"font_color")
	if not is_copying():
		_copy_hint.text = MDSL10n.t("Off: the layers get the settings above.") if not _copy.button_pressed else MDSL10n.t("Pick the background to copy from.")
		return
	var src := _copy_source()
	if not src:
		_copy_hint.text = MDSL10n.tf("%s holds no parallax background.", [copy_from().get_file()])
		_copy_hint.add_theme_color_override(&"font_color", Color(1.0, 0.45, 0.4))
		return
	var n_src := src.all_layers().size()
	var pics_src := 0
	for l in src.all_layers():
		if l and l.kind == MDSParallaxLayer.Kind.PICTURE:
			pics_src += 1
	var n := layer_count()
	var pics := (_found.get("files", PackedStringArray()) as PackedStringArray).size()
	if n == n_src:
		_copy_hint.text = MDSL10n.tf("%s has %d layers, as this import: each layer takes its settings.", [copy_from().get_file(), n_src])
	elif pics == pics_src and pics > 0:
		_copy_hint.text = MDSL10n.tf("%s has %d pictures, as this import: each picture layer takes its settings (the sky keeps its own).", [copy_from().get_file(), pics_src])
	else:
		_copy_hint.text = MDSL10n.tf("%s has %d layers (%d pictures) and this import %d (%d pictures): they must match to copy.", [copy_from().get_file(), n_src, pics_src, n, pics])
		_copy_hint.add_theme_color_override(&"font_color", Color(1.0, 0.45, 0.4))
