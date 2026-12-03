@tool
class_name MDSCharacterAnimationDialog
extends AcceptDialog
## "Set up animations...": imports spritesheets for a player, an enemy or a boss and gives each of its
## states, moves and attacks an animation. Every change is made at once, with undo, by
## [MDSCharacterAnimationDocument].

const IMAGES := "*.png, *.webp, *.jpg, *.jpeg, *.svg, *.tga, *.bmp ; Images"

var doc := MDSCharacterAnimationDocument.new()
var rows_tree: Tree
var sheet_picker: OptionButton
var sheet_view: MDSSpriteSheetView
var cell_x: SpinBox
var cell_y: SpinBox
var fps_box: SpinBox
var loop_box: CheckBox
var fit_box: CheckBox
var preview: AnimatedSprite2D

var _sheet_boxes: Dictionary = {} ## property -> [x, y] spin boxes
var _columns: SpinBox
var _rows: SpinBox
var _clip_box: Control
var _clip_title: Label
var _frames_picker: OptionButton
var _move_picker: OptionButton
var _move_box: Control
var _preview_box: Control
var _look: Dictionary = {} ## name -> control
var _path_label: Label
var _message: Label
var _key: StringName = &""
var _sheet_index := 0
var _syncing := false
var _file_dialog: EditorFileDialog
var _computer_dialog: EditorFileDialog
var _folder_dialog: EditorFileDialog
var _save_dialog: EditorFileDialog
var _load_dialog: EditorFileDialog
var _copy_from := PackedStringArray()

func _init() -> void:
	title = "Character animations"
	ok_button_text = "Close"
	# The editor stays usable: undo, saving, the 2D view.
	exclusive = false
	MDSL10n.apply(self)
	var split := HSplitContainer.new()
	split.custom_minimum_size = Vector2(980, 480) * MDSUi.editor_scale()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	MDSUi.scroll_content(self, split)
	_build_rows(split)
	var right := HSplitContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_build_sheets(right)
	_build_settings(right)
	doc.changed.connect(refresh)

## Opens it for [param node], an [MDSPlayer] or an [MDSEnemy].
func open(node: Node, undo: Object = null) -> void:
	if undo:
		doc.undo = undo
	_key = &"idle"
	_sheet_index = 0
	_say("")
	doc.open(node)
	MDSUi.popup_fitted(self, 1180)

# --- Building -------------------------------------------------------------------------------------

func _build_rows(into: Container) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 260.0 * MDSUi.editor_scale()
	into.add_child(box)
	rows_tree = Tree.new()
	MDSL10n.raw(rows_tree) # states and moves
	rows_tree.columns = 2
	rows_tree.hide_root = true
	rows_tree.column_titles_visible = true
	rows_tree.set_column_title(0, MDSL10n.t("State or move"))
	rows_tree.set_column_title(1, MDSL10n.t("Shows"))
	rows_tree.select_mode = Tree.SELECT_MULTI
	rows_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows_tree.tooltip_text = "Pick a state or move, then drag over its frames in the spritesheet. → says what plays instead of a missing animation"
	rows_tree.multi_selected.connect(func(item: TreeItem, _column: int, on: bool) -> void:
		if on and not _syncing and item.get_metadata(0) != null:
			_key = item.get_metadata(0)
			_refresh_clip.call_deferred())
	box.add_child(rows_tree)
	var fill := MDSUi.button("Fill from rows", "Give the selected states and moves the sheet's rows, in order: the first gets the row of the first selected frame")
	fill.pressed.connect(_fill)
	var match_button := MDSUi.button("Match names", "Sheets named like a state or move (player_run.png) become its animation")
	match_button.pressed.connect(func() -> void:
		_say(MDSL10n.tf("%d animations matched.", [doc.match_names()])))
	var row := HBoxContainer.new()
	row.add_child(fill)
	row.add_child(match_button)
	box.add_child(row)

func _build_sheets(into: Container) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	into.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	sheet_picker = OptionButton.new()
	MDSL10n.raw(sheet_picker) # file names
	sheet_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_picker.clip_text = true
	sheet_picker.item_selected.connect(func(i: int) -> void:
		_sheet_index = i
		refresh())
	row.add_child(sheet_picker)
	var add := MDSUi.button("+ Sheet", "Add spritesheets of the project")
	add.pressed.connect(_pick_files)
	row.add_child(add)
	var computer := MDSUi.button("From computer...", "Copy pictures into the project and add them")
	computer.pressed.connect(_pick_computer)
	row.add_child(computer)
	var remove := MDSUi.button("Remove", "Remove this spritesheet and the animations made from it")
	remove.pressed.connect(func() -> void: doc.remove_sheet(_sheet()))
	row.add_child(remove)
	var grid := GridContainer.new()
	grid.columns = 6
	box.add_child(grid)
	# l10n: text
	for f: Array in [["Frame size", &"cell", 1], ["Margin", &"margin", 0], ["Separation", &"separation", 0]]:
		grid.add_child(MDSUi.label(f[0]))
		var pair := []
		for axis in 2:
			var sp := _spin(f[2], 4096, 1)
			sp.prefix = "xy"[axis]
			sp.value_changed.connect(func(_v: float) -> void: _sheet_changed(f[1]))
			grid.add_child(sp)
			pair.append(sp)
		_sheet_boxes[f[1]] = pair
	cell_x = _sheet_boxes[&"cell"][0]
	cell_y = _sheet_boxes[&"cell"][1]
	grid.add_child(MDSUi.label("Columns, rows"))
	_columns = _spin(1, 512, 1)
	_rows = _spin(1, 512, 1)
	for sp: SpinBox in [_columns, _rows]:
		sp.tooltip_text = "Cut the picture in this many columns and rows"
		sp.value_changed.connect(func(_v: float) -> void: _grid_changed())
		grid.add_child(sp)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(380, 240) * MDSUi.editor_scale()
	box.add_child(scroll)
	sheet_view = MDSSpriteSheetView.new()
	sheet_view.tooltip_text = "Drag over the frames, in order. Shift adds to those picked, Ctrl+wheel zooms"
	sheet_view.picked.connect(_on_picked)
	scroll.add_child(sheet_view)
	_message = MDSUi.hint("")
	box.add_child(_message)

func _build_settings(into: Container) -> void:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 270.0 * MDSUi.editor_scale()
	into.add_child(box)
	_preview_box = Control.new()
	_preview_box.custom_minimum_size.y = 130.0 * MDSUi.editor_scale()
	_preview_box.clip_contents = true
	_preview_box.draw.connect(_draw_body)
	_preview_box.resized.connect(_place_preview)
	box.add_child(_preview_box)
	preview = AnimatedSprite2D.new()
	_preview_box.add_child(preview)
	_clip_title = MDSUi.title("", 14)
	MDSL10n.raw(_clip_title)
	box.add_child(_clip_title)
	_clip_box = GridContainer.new()
	(_clip_box as GridContainer).columns = 2
	box.add_child(_clip_box)
	_clip_box.add_child(MDSUi.label("Frames per second"))
	fps_box = _spin(0.1, 120, 0.1)
	fps_box.value_changed.connect(func(v: float) -> void: _set_clip(&"fps", v))
	_clip_box.add_child(fps_box)
	loop_box = CheckBox.new()
	loop_box.text = "Loop"
	loop_box.toggled.connect(func(on: bool) -> void: _set_clip(&"loop", on))
	_clip_box.add_child(loop_box)
	fit_box = CheckBox.new()
	fit_box.text = "Fit"
	fit_box.tooltip_text = "Plays once over the whole move, attack or death, however long that is. Hits still come when the move says"
	fit_box.toggled.connect(func(on: bool) -> void: _set_clip(&"timing", MDSAnimationClip.Timing.FIT if on else MDSAnimationClip.Timing.OWN_FPS))
	_clip_box.add_child(fit_box)
	_clip_box.add_child(MDSUi.label("From SpriteFrames"))
	_frames_picker = OptionButton.new()
	MDSL10n.raw(_frames_picker)
	_frames_picker.tooltip_text = "Use an animation of the resource's own SpriteFrames (its frames property)"
	_frames_picker.item_selected.connect(func(i: int) -> void:
		if not _syncing:
			doc.set_from_frames(_key, StringName(_frames_picker.get_item_text(i)) if i > 0 else &""))
	_clip_box.add_child(_frames_picker)
	var clear_clip := MDSUi.button("Clear this animation", "Show the nearest animation instead")
	clear_clip.pressed.connect(func() -> void: doc.clear_clip(_key))
	box.add_child(clear_clip)
	_move_box = VBoxContainer.new()
	box.add_child(_move_box)
	_move_box.add_child(MDSUi.label("Only for one move of the fight"))
	_move_picker = OptionButton.new()
	MDSL10n.raw(_move_picker) # the fight's own moves
	_move_picker.clip_text = true
	_move_box.add_child(_move_picker)
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "slash_2"
	name_edit.tooltip_text = "The name of the move's own animation: it gets a row in the list. Empty: the animation of its kind"
	_move_box.add_child(name_edit)
	var update_name := func(_i := 0) -> void:
		var m := _picked_move()
		name_edit.text = String(m.animation) if m else ""
	_move_picker.item_selected.connect(update_name)
	_look[&"move_name"] = name_edit
	MDSUi.commit_line(name_edit, func(t: String) -> void:
		var m := _picked_move()
		if m and doc.set_move_animation(m, StringName(t.strip_edges())) and not t.strip_edges().is_empty():
			select_key(StringName(t.strip_edges())))
	box.add_child(HSeparator.new())
	_build_look(box)

func _build_look(box: Container) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	# l10n: text
	for f: Array in [["Scale", &"scale", 0.01], ["Offset", &"offset", 1.0]]:
		grid.add_child(MDSUi.label(f[0]))
		var pair := []
		for axis in 2:
			var sp := _spin(0.01 if f[1] == &"scale" else -4096.0, 4096, f[2])
			sp.prefix = "xy"[axis]
			sp.value_changed.connect(func(_v: float) -> void:
				if not _syncing:
					doc.set_value(f[1], Vector2(pair[0].value, pair[1].value)))
			grid.add_child(sp)
			pair.append(sp)
		_look[f[1]] = pair
	# l10n: text
	for f: Array in [["Art faces right", &"art_faces_right"], ["Pixel art", &"pixel_art"]]:
		var check := CheckBox.new()
		check.text = f[0]
		check.toggled.connect(func(on: bool) -> void:
			if not _syncing:
				doc.set_value(f[1], on))
		box.add_child(check)
		_look[f[1]] = check
	var fit := MDSUi.button("Fit to body", "Scale the art to be as tall as the character's body")
	fit.pressed.connect(func() -> void: doc.fit_to_body())
	box.add_child(fit)
	_path_label = MDSUi.hint("")
	MDSL10n.raw(_path_label)
	_path_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	box.add_child(_path_label)
	var row := HBoxContainer.new()
	box.add_child(row)
	var save := MDSUi.button("Save as...", "Make the animations a file, to share between characters")
	save.pressed.connect(_pick_save)
	row.add_child(save)
	var load_button := MDSUi.button("Use...", "Use animations saved as a file")
	load_button.pressed.connect(_pick_load)
	row.add_child(load_button)
	var clear := MDSUi.button("Clear", "Back to the built-in character. Undo brings the animations back")
	clear.pressed.connect(func() -> void: doc.clear())
	row.add_child(clear)

func _spin(low: float, high: float, step: float) -> SpinBox:
	var s := SpinBox.new()
	s.step = step
	s.min_value = low
	s.max_value = high
	return s

# --- Showing --------------------------------------------------------------------------------------

func _sheet() -> MDSSpriteSheet:
	var a := doc.animations()
	return a.sheets[_sheet_index] if a and _sheet_index >= 0 and _sheet_index < a.sheets.size() else null

func _clip() -> MDSAnimationClip:
	var a := doc.animations()
	return a.get_clip(_key) if a else null

func refresh() -> void:
	if doc.target != null and not doc.is_open():
		hide()
		return
	_syncing = true
	_refresh_rows()
	_refresh_sheet()
	_refresh_look()
	_syncing = false
	_refresh_clip()

func _refresh_rows() -> void:
	rows_tree.clear()
	var root := rows_tree.create_item()
	for r in doc.rows():
		var item := rows_tree.create_item(root)
		item.set_text(0, r["key"])
		item.set_metadata(0, r["key"])
		item.set_tooltip_text(0, r["group"])
		item.set_text(1, doc.status(r["key"]))
		if not (doc.animations() and doc.animations().has_key(r["key"])):
			item.set_custom_color(1, Color(0.6, 0.6, 0.6))
		if r["key"] == _key:
			item.select(0)

func _refresh_sheet() -> void:
	sheet_picker.clear()
	var a := doc.animations()
	var n := a.sheets.size() if a else 0
	_sheet_index = clampi(_sheet_index, 0, maxi(0, n - 1))
	for i in n:
		var t := a.sheets[i].texture if a.sheets[i] else null
		sheet_picker.add_item(t.resource_path.get_file() if t and not t.resource_path.is_empty() else "#%d" % (i + 1))
	if n > 0:
		sheet_picker.select(_sheet_index)
	var s := _sheet()
	sheet_view.sheet = s
	for prop: StringName in _sheet_boxes:
		var v: Vector2i = s.get(prop) if s else Vector2i.ONE
		for axis in 2:
			(_sheet_boxes[prop][axis] as SpinBox).editable = s != null
			(_sheet_boxes[prop][axis] as SpinBox).set_value_no_signal(v[axis])
	var g := s.grid() if s else Vector2i.ONE
	_columns.set_value_no_signal(g.x)
	_rows.set_value_no_signal(g.y)
	_columns.editable = s != null
	_rows.editable = s != null

func _refresh_look() -> void:
	var a := doc.animations()
	for prop: StringName in [&"scale", &"offset"]:
		var v: Vector2 = a.get(prop) if a else (Vector2.ONE if prop == &"scale" else Vector2.ZERO)
		for axis in 2:
			(_look[prop][axis] as SpinBox).editable = a != null
			(_look[prop][axis] as SpinBox).set_value_no_signal(v[axis])
	for prop: StringName in [&"art_faces_right", &"pixel_art"]:
		(_look[prop] as CheckBox).disabled = a == null
		(_look[prop] as CheckBox).set_pressed_no_signal(a == null or bool(a.get(prop)))
	_path_label.text = a.resource_path if doc.is_own_file() else ""
	var moves := doc.move_rows()
	_move_box.visible = not moves.is_empty() and doc.moves_editable()
	var was := _move_picker.selected
	_move_picker.clear()
	for e in moves:
		var m: MDSMove = e["move"]
		_move_picker.add_item("%d. %s" % [int(e["phase"]) + 1, MDSFightDocument.short_name(m)])
		_move_picker.set_item_metadata(_move_picker.item_count - 1, m)
	if was >= 0 and was < _move_picker.item_count:
		_move_picker.select(was)
	var picked := _picked_move()
	var name_edit := _look[&"move_name"] as LineEdit
	if not name_edit.has_focus():
		name_edit.text = String(picked.animation) if picked else ""

func _picked_move() -> MDSMove:
	return _move_picker.get_selected_metadata() as MDSMove if _move_picker.selected >= 0 else null

func _refresh_clip() -> void:
	_syncing = true
	var a := doc.animations()
	var c := _clip()
	_clip_title.text = String(_key)
	fps_box.editable = c != null
	loop_box.disabled = c == null
	fit_box.disabled = c == null
	if c:
		fps_box.set_value_no_signal(c.fps)
	loop_box.set_pressed_no_signal(c != null and c.loop)
	fit_box.set_pressed_no_signal(c != null and c.timing == MDSAnimationClip.Timing.FIT)
	_frames_picker.clear()
	_frames_picker.add_item("-")
	if a and a.frames:
		for n in a.frames.get_animation_names():
			_frames_picker.add_item(n)
			if c and c.animation == StringName(n):
				_frames_picker.select(_frames_picker.item_count - 1)
	_frames_picker.disabled = _frames_picker.item_count < 2
	sheet_view.selected = c.frames if c and c.sheet == _sheet() else PackedInt32Array()
	_syncing = false
	_refresh_preview()

func _refresh_preview() -> void:
	var a := doc.animations()
	preview.visible = a != null and a.is_usable()
	if preview.visible:
		preview.sprite_frames = a.get_frames()
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if a.pixel_art else CanvasItem.TEXTURE_FILTER_LINEAR
		preview.flip_h = not a.art_faces_right
		var shown := a.resolve(_key)
		preview.play(shown)
	_place_preview()

func _preview_zoom() -> float:
	var body := doc.body_size()
	return minf(_preview_box.size.y / maxf(1.0, body.y * 2.0), _preview_box.size.x / maxf(1.0, body.x * 2.0))

func _place_preview() -> void:
	if not doc.is_open():
		return
	var a := doc.animations()
	var z := _preview_zoom()
	preview.position = _preview_box.size * 0.5 + (a.offset * z if a else Vector2.ZERO)
	preview.scale = (a.scale if a else Vector2.ONE) * z
	_preview_box.queue_redraw()

## The character's body, to line the art up with.
func _draw_body() -> void:
	_preview_box.draw_rect(Rect2(Vector2.ZERO, _preview_box.size), Color(0.11, 0.12, 0.14))
	if doc.is_open():
		var s := doc.body_size() * _preview_zoom()
		_preview_box.draw_rect(Rect2(_preview_box.size * 0.5 - s * 0.5, s), Color(0.3, 0.8, 1.0, 0.5), false)

func _say(text: String) -> void:
	_message.text = text

# --- Changing -------------------------------------------------------------------------------------

func select_key(key: StringName) -> void:
	_key = key
	refresh()

func _on_picked(frames: PackedInt32Array) -> void:
	if _key != &"" and _sheet():
		doc.set_frames(_key, _sheet(), frames)

func _set_clip(prop: StringName, value: Variant) -> void:
	if not _syncing:
		doc.set_clip_value(_key, prop, value)

func _sheet_changed(prop: StringName) -> void:
	if not _syncing and _sheet():
		doc.set_sheet_value(_sheet(), prop, Vector2i(int(_sheet_boxes[prop][0].value), int(_sheet_boxes[prop][1].value)))

func _grid_changed() -> void:
	var s := _sheet()
	if _syncing or not s:
		return
	var cut := s.duplicate() as MDSSpriteSheet
	cut.set_grid(int(_columns.value), int(_rows.value))
	doc.set_sheet_value(s, &"cell", cut.cell)

func _fill() -> void:
	var s := _sheet()
	var keys: Array[StringName] = []
	var item := rows_tree.get_next_selected(null)
	while item:
		if not item.get_metadata(0) in keys:
			keys.append(item.get_metadata(0))
		item = rows_tree.get_next_selected(item)
	if not s or keys.is_empty():
		_say(MDSL10n.t("Add a spritesheet and select states or moves in the list first."))
		return
	var first := 0
	if not sheet_view.selected.is_empty() and s.grid().x > 0:
		first = int(float(sheet_view.selected[0]) / s.grid().x)
	doc.fill_rows(s, first, keys)

## Adds [param texture] as a sheet, its frames guessed when [param cell] isn't given.
func add_texture(texture: Texture2D, cell := Vector2i.ZERO) -> void:
	var c := cell
	if c == Vector2i.ZERO:
		# A strip of square frames, most of the time.
		var side := mini(texture.get_width(), texture.get_height())
		c = Vector2i(side, side)
	if doc.add_sheet(texture, c):
		_sheet_index = doc.animations().sheets.size() - 1
		refresh()

func add_file(path: String) -> bool:
	var t := load(path) as Texture2D if ResourceLoader.exists(path) else null
	if not t:
		_say(MDSL10n.tf("%s is not a picture.", [path.get_file()]))
		return false
	add_texture(t)
	return true

# --- Files ----------------------------------------------------------------------------------------

func _make_file_dialog(mode: EditorFileDialog.FileMode, filter: String, heading: String) -> EditorFileDialog:
	var d := EditorFileDialog.new()
	d.file_mode = mode
	d.access = EditorFileDialog.ACCESS_RESOURCES
	d.title = heading
	if not filter.is_empty():
		d.filters = PackedStringArray([filter])
	add_child(d)
	return d

func _pick_files() -> void:
	if not _file_dialog:
		_file_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILES, IMAGES, MDSL10n.t("Add spritesheets"))
		_file_dialog.files_selected.connect(func(paths: PackedStringArray) -> void:
			for p in paths:
				add_file(p))
	_file_dialog.popup_file_dialog()

func _pick_computer() -> void:
	if not _computer_dialog:
		_computer_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILES, IMAGES, MDSL10n.t("Pictures to copy into the project"))
		_computer_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
		_computer_dialog.files_selected.connect(_pick_folder)
		_folder_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_DIR, "", MDSL10n.t("Folder of the project to copy them to"))
		_folder_dialog.dir_selected.connect(func(dir: String) -> void: import_files(_copy_from, dir))
	_computer_dialog.popup_file_dialog()

func _pick_folder(paths: PackedStringArray) -> void:
	_copy_from = paths
	_folder_dialog.popup_file_dialog()

## Copies pictures into [param dir] of the project (never over a file), waits for Godot to import
## them, and adds them.
func import_files(paths: PackedStringArray, dir: String) -> void:
	var copied := copy_files(paths, dir)
	if copied.is_empty():
		_say(MDSL10n.t("The pictures could not be copied."))
		return
	_say(MDSL10n.t("Importing..."))
	var target := doc.target
	var files := EditorInterface.get_resource_filesystem()
	files.scan()
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until and not Array(copied).all(func(p: String) -> bool: return ResourceLoader.exists(p)):
		await get_tree().create_timer(0.2).timeout
	if not doc.is_open() or doc.target != target:
		return
	_say("")
	for p in copied:
		add_file(p)

static func copy_files(paths: PackedStringArray, dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for p in paths:
		var to := dir.path_join(p.get_file())
		var n := 2
		while FileAccess.file_exists(to):
			to = dir.path_join("%s_%d.%s" % [p.get_file().get_basename(), n, p.get_extension()])
			n += 1
		if DirAccess.copy_absolute(p, to) == OK:
			out.append(to)
	return out

func _pick_save() -> void:
	if not doc.animations():
		return
	if not _save_dialog:
		_save_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_SAVE_FILE, "*.tres", MDSL10n.t("Save the animations"))
		_save_dialog.file_selected.connect(func(p: String) -> void:
			if not doc.save_as(p):
				_say(MDSL10n.tf("Could not save %s.", [p.get_file()])))
	_save_dialog.popup_file_dialog()

func _pick_load() -> void:
	if not _load_dialog:
		_load_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILE, "*.tres, *.res", MDSL10n.t("Use animations"))
		_load_dialog.file_selected.connect(func(p: String) -> void:
			if not doc.use(load(p) as MDSCharacterAnimations):
				_say(MDSL10n.tf("%s holds no character animations.", [p.get_file()])))
	_load_dialog.popup_file_dialog()
