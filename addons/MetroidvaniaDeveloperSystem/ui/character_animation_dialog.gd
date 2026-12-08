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
## The frames of the selected state or move, one by one.
var frame_list: ItemList
var direction_picker: OptionButton
## On: dragging over the sheet adds frames after those there are, instead of replacing them.
var append_box: CheckBox
var duration_box: SpinBox
var frame_offset: Array[SpinBox] = []
var play_button: Button

var _frame_label: Label
var _paused := false
var _frame_buttons: Array[Button] = []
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
var _pictures_dialog: EditorFileDialog
var _sequence_dialog: EditorFileDialog
var _aseprite_dialog: EditorFileDialog
var _aseprite_folder_dialog: EditorFileDialog
var _aseprite_from := ""
## What only characters have (hidden for an animated object): Fit to body, Art faces right, Clear.
var _character_only: Array[Control] = []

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

## Opens it for [param node], an [MDSPlayer], an [MDSEnemy] or an [MDSAnimatedProp].
func open(node: Node, undo: Object = null) -> void:
	if undo:
		doc.undo = undo
	_key = &"idle"
	_sheet_index = 0
	_say("")
	doc.open(node)
	var prop := doc.is_prop()
	title = MDSL10n.t("Animated object") if prop else MDSL10n.t("Character animations")
	if prop and doc.animations() and doc.is_own_file():
		title += " - " + doc.animations().resource_path.get_file()
	rows_tree.set_column_title(0, MDSL10n.t("Animation") if prop else MDSL10n.t("State or move"))
	for c in _character_only:
		c.visible = not prop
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
	var aseprite := MDSUi.button("Aseprite...", "Import an Aseprite file (.aseprite, with Aseprite installed) or its sprite sheet export (.json): each tag becomes the animation its name says, frame lengths kept")
	aseprite.pressed.connect(_pick_aseprite)
	var again := MDSUi.button("Reimport", "Import the Aseprite exports these animations came from again, after the art changed")
	again.pressed.connect(func() -> void:
		var n := doc.reimport_aseprite()
		_say(MDSL10n.t("An Aseprite export is missing.") if n < 0 else MDSL10n.tf("%d animations imported again.", [n])))
	var sequence := MDSUi.button("Picture frames...", "Pictures of single frames (run_01.png, run_02.png...): those named alike make one animation, in number order, for the state or move their name says")
	sequence.pressed.connect(_pick_sequence)
	var row2 := HBoxContainer.new()
	row2.add_child(aseprite)
	row2.add_child(again)
	box.add_child(row2)
	box.add_child(sequence)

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
	_build_frames(box)
	_message = MDSUi.hint("")
	box.add_child(_message)

## The frames of the selected row one by one: their order, length and place.
func _build_frames(box: Container) -> void:
	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(MDSUi.label("Frames"))
	append_box = CheckBox.new()
	append_box.text = "Add to the end"
	append_box.tooltip_text = "Dragging over the sheet adds frames after those there are, instead of replacing them: frames of several sheets make one animation"
	head.add_child(append_box)
	var pictures := MDSUi.button("+ Pictures...", "Add pictures of the project as frames, one each")
	pictures.pressed.connect(_pick_pictures)
	head.add_child(pictures)
	frame_list = ItemList.new()
	MDSL10n.raw(frame_list) # file names
	frame_list.max_columns = 0
	frame_list.icon_mode = ItemList.ICON_MODE_TOP
	frame_list.same_column_width = true
	frame_list.fixed_icon_size = Vector2i(48, 48) * MDSUi.editor_scale()
	frame_list.custom_minimum_size.y = 96.0 * MDSUi.editor_scale()
	frame_list.select_mode = ItemList.SELECT_SINGLE
	frame_list.tooltip_text = "The frames as they are stored, in order. Select one to set its length and offset; Delete removes it"
	frame_list.item_selected.connect(func(_i: int) -> void: _refresh_frame())
	frame_list.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_DELETE:
			_frame_action(&"remove"))
	box.add_child(frame_list)
	var tools := HBoxContainer.new()
	box.add_child(tools)
	# l10n: text
	for b: Array in [["◀", "Earlier", &"left"], ["▶", "Later", &"right"], ["Duplicate", "Show it twice", &"duplicate"], ["Delete", "Remove the frame", &"remove"], ["Reverse", "All the frames the other way round", &"reverse"]]:
		var button := MDSUi.button(b[0], b[1])
		button.pressed.connect(_frame_action.bind(b[2]))
		tools.add_child(button)
		_frame_buttons.append(button)
	var grid := HBoxContainer.new()
	box.add_child(grid)
	grid.add_child(MDSUi.label("Length"))
	duration_box = _spin(0.05, 64, 0.05)
	duration_box.tooltip_text = "How long the selected frame shows, in frames of the animation's fps (2: twice as long)"
	duration_box.value_changed.connect(func(v: float) -> void:
		if not _syncing and _frame_index() >= 0:
			doc.set_frame_value(_key, _frame_index(), &"duration", v))
	grid.add_child(duration_box)
	var all := MDSUi.button("All", "Every frame of the animation gets this length")
	all.pressed.connect(func() -> void: doc.set_all_frames(_key, &"duration", duration_box.value))
	grid.add_child(all)
	_frame_buttons.append(all)
	grid.add_child(MDSUi.label("Offset"))
	for axis in 2:
		var sp := _spin(-4096, 4096, 1)
		sp.prefix = "xy"[axis]
		sp.tooltip_text = "Moves the selected frame alone (px, facing right)"
		sp.value_changed.connect(func(_v: float) -> void:
			if not _syncing and _frame_index() >= 0:
				doc.set_frame_value(_key, _frame_index(), &"offset", Vector2i(int(frame_offset[0].value), int(frame_offset[1].value))))
		grid.add_child(sp)
		frame_offset.append(sp)

func _frame_index() -> int:
	var s := frame_list.get_selected_items()
	return s[0] if not s.is_empty() else -1

func _frame_action(what: StringName) -> void:
	var i := _frame_index()
	var keep := i
	match what:
		&"left":
			if doc.move_frame(_key, i, -1):
				keep = i - 1
		&"right":
			if doc.move_frame(_key, i, 1):
				keep = i + 1
		&"duplicate":
			if doc.duplicate_frame(_key, i):
				keep = i + 1
		&"remove":
			doc.remove_frame(_key, i)
		&"reverse":
			doc.reverse_frames(_key)
	if keep >= 0 and keep < frame_list.item_count:
		frame_list.select(keep)
		_refresh_frame()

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
	preview.frame_changed.connect(_show_frame_number)
	var controls := HBoxContainer.new()
	box.add_child(controls)
	var back := MDSUi.button("|◀", "The frame before (pauses)")
	back.pressed.connect(step_preview.bind(-1))
	controls.add_child(back)
	play_button = MDSUi.button("Pause", "Pause or play the preview")
	play_button.pressed.connect(func() -> void: set_preview_playing(not preview.is_playing()))
	controls.add_child(play_button)
	var on := MDSUi.button("▶|", "The next frame (pauses)")
	on.pressed.connect(step_preview.bind(1))
	controls.add_child(on)
	_frame_label = MDSUi.hint("")
	_frame_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	MDSL10n.raw(_frame_label)
	controls.add_child(_frame_label)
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
	_clip_box.add_child(MDSUi.label("Plays"))
	direction_picker = OptionButton.new()
	direction_picker.tooltip_text = "The order the frames play in. Ping-pong goes to the end and back"
	# l10n: text
	for t in ["Forward", "Reverse", "Ping-pong"]:
		direction_picker.add_item(t)
	direction_picker.item_selected.connect(func(i: int) -> void: _set_clip(&"direction", i))
	_clip_box.add_child(direction_picker)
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
		if f[1] == &"art_faces_right":
			_character_only.append(check)
	var fit := MDSUi.button("Fit to body", "Scale the art to be as tall as the character's body")
	fit.pressed.connect(func() -> void: doc.fit_to_body())
	box.add_child(fit)
	_character_only.append(fit)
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
	_character_only.append(clear)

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
	direction_picker.disabled = c == null
	direction_picker.select(c.direction if c else 0)
	sheet_view.selected = _cells_shown(c)
	_refresh_frames(c)
	_syncing = false
	_refresh_preview()

## The cells of the sheet shown that [param c] plays, in order.
func _cells_shown(c: MDSAnimationClip) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not c or not _sheet():
		return out
	if not c.is_custom():
		return c.frames if c.sheet == _sheet() else out
	for f in c.custom_frames:
		if f and f.sheet == _sheet():
			out.append(f.index)
	return out

func _refresh_frames(c: MDSAnimationClip) -> void:
	var was := _frame_index()
	frame_list.clear()
	var list := c.frame_list() if c else ([] as Array[MDSAnimationFrame])
	for i in list.size():
		var f := list[i]
		var length := "" if is_equal_approx(f.duration, 1.0) else " ×%s" % String.num(f.duration, 2)
		frame_list.add_item("%d%s" % [i + 1, length], f.make_texture())
		frame_list.set_item_tooltip(frame_list.item_count - 1, f.describe())
	if was >= 0 and was < frame_list.item_count:
		frame_list.select(was)
	for b in _frame_buttons:
		b.disabled = list.is_empty()
	_refresh_frame()

## The length and offset of the selected frame.
func _refresh_frame() -> void:
	var c := _clip()
	var i := _frame_index()
	var f: MDSAnimationFrame = c.frame_list()[i] if c and i >= 0 and i < c.frame_list().size() else null
	var was := _syncing
	_syncing = true
	duration_box.editable = f != null
	duration_box.set_value_no_signal(f.duration if f else 1.0)
	for axis in 2:
		frame_offset[axis].editable = f != null
		frame_offset[axis].set_value_no_signal(f.offset[axis] if f else 0)
	_syncing = was

func _refresh_preview() -> void:
	var a := doc.animations()
	preview.visible = a != null and a.is_usable()
	if preview.visible:
		preview.sprite_frames = a.get_frames()
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if a.pixel_art else CanvasItem.TEXTURE_FILTER_LINEAR
		preview.flip_h = not a.art_faces_right
		var shown := a.resolve(_key)
		if not (_paused and preview.animation == shown):
			preview.play(shown)
			_paused = false
			play_button.text = "Pause"
	_show_frame_number()
	_place_preview()

func set_preview_playing(on: bool) -> void:
	_paused = not on
	if on:
		preview.play()
	else:
		preview.pause()
	play_button.text = "Pause" if on else "Play"

## Shows the frame [param by] after the one shown, paused.
func step_preview(by: int) -> void:
	if not preview.sprite_frames or not preview.sprite_frames.has_animation(preview.animation):
		return
	set_preview_playing(false)
	var n := preview.sprite_frames.get_frame_count(preview.animation)
	preview.frame = posmod(preview.frame + by, maxi(1, n))
	_show_frame_number()

func _show_frame_number() -> void:
	var f := preview.sprite_frames
	if preview.visible and f and f.has_animation(preview.animation):
		_frame_label.text = "%d / %d" % [preview.frame + 1, f.get_frame_count(preview.animation)]
	else:
		_frame_label.text = ""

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
	if doc.is_open() and not doc.is_prop():
		var s := doc.body_size() * _preview_zoom()
		_preview_box.draw_rect(Rect2(_preview_box.size * 0.5 - s * 0.5, s), Color(0.3, 0.8, 1.0, 0.5), false)

func _say(text: String) -> void:
	_message.text = text

# --- Changing -------------------------------------------------------------------------------------

func select_key(key: StringName) -> void:
	_key = key
	refresh()

func _on_picked(frames: PackedInt32Array) -> void:
	if _key == &"" or not _sheet():
		return
	if append_box.button_pressed:
		doc.add_sheet_frames(_key, _sheet(), frames)
	elif _clip() and _clip().is_custom() and _has_own_frames(_clip()):
		# Frames of other sheets or pictures, or with lengths of their own, are kept: only this
		# sheet's are replaced, where the first of them was.
		var list := _clip().frame_list()
		var at := -1
		for i in range(list.size() - 1, -1, -1):
			if list[i].sheet == _sheet():
				list.remove_at(i)
				at = i
		for j in frames.size():
			if _sheet().has_frame(frames[j]):
				list.insert((at if at >= 0 else list.size()) + (j if at >= 0 else 0), MDSAnimationFrame.of_sheet(_sheet(), frames[j]))
		doc.set_custom_frames(_key, list)
	else:
		doc.set_frames(_key, _sheet(), frames)

## Whether [param c] has frames that aren't plain cells of the sheet shown.
func _has_own_frames(c: MDSAnimationClip) -> bool:
	for f in c.custom_frames:
		if f and (f.sheet != _sheet() or not is_equal_approx(f.duration, 1.0) or f.offset != Vector2i.ZERO):
			return true
	return false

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
	if not await _wait_imported(copied):
		return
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

# --- Frames one by one, and Aseprite --------------------------------------------------------------

func _pick_pictures() -> void:
	if _key == &"":
		return
	if not _pictures_dialog:
		_pictures_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILES, IMAGES, MDSL10n.t("Pictures to add as frames"))
		_pictures_dialog.files_selected.connect(add_pictures)
	_pictures_dialog.popup_file_dialog()

## Adds the pictures at [param paths], each a frame, to the selected state or move.
func add_pictures(paths: PackedStringArray) -> void:
	var textures: Array[Texture2D] = []
	var sorted := Array(paths)
	sorted.sort_custom(func(x: String, y: String) -> bool: return x.naturalnocasecmp_to(y) < 0)
	for p: String in sorted:
		var t := MDSAsepriteImport.load_texture(p)
		if t:
			textures.append(t)
	if not doc.add_image_frames(_key, textures):
		_say(MDSL10n.t("No picture could be read."))

func _pick_sequence() -> void:
	if not _sequence_dialog:
		_sequence_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILES, IMAGES, MDSL10n.t("Pictures of single frames"))
		_sequence_dialog.files_selected.connect(func(paths: PackedStringArray) -> void:
			_say(MDSL10n.tf("%d animations made from pictures.", [doc.import_sequence(paths, _key)])))
	_sequence_dialog.popup_file_dialog()

func _pick_aseprite() -> void:
	if not _aseprite_dialog:
		_aseprite_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_FILE, MDSAsepriteImport.ASEPRITE_FILES, MDSL10n.t("Aseprite file or export"))
		_aseprite_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
		_aseprite_dialog.file_selected.connect(_aseprite_chosen)
		_aseprite_folder_dialog = _make_file_dialog(EditorFileDialog.FILE_MODE_OPEN_DIR, "", MDSL10n.t("Folder of the project for the frames"))
		_aseprite_folder_dialog.dir_selected.connect(func(dir: String) -> void: import_aseprite_file(_aseprite_from, dir))
	_aseprite_dialog.popup_file_dialog()

func _aseprite_chosen(path: String) -> void:
	var local := ProjectSettings.localize_path(path)
	if local.begins_with("res://") and path.get_extension().to_lower() == "json":
		import_aseprite_file(local, "")
		return
	if local.begins_with("res://"):
		# A .aseprite of the project: exported beside it.
		import_aseprite_file(path, local.get_base_dir())
		return
	_aseprite_from = path
	_aseprite_folder_dialog.popup_file_dialog()

## Imports [param path]: a .json export of the project ([param dir] empty), or a .json export or an
## .aseprite file of the computer, brought into folder [param dir] of the project first.
func import_aseprite_file(path: String, dir: String) -> void:
	var json := path
	if not dir.is_empty():
		var made := MDSAsepriteImport.copy_export(path, dir) if path.get_extension().to_lower() == "json" else MDSAsepriteImport.export_file(path, dir)
		if made.has("error"):
			_say(made["error"])
			return
		json = made["json"]
		_say(MDSL10n.t("Importing..."))
		if not await _wait_imported(PackedStringArray([made["image"]])):
			return
	var target := doc.target
	if not doc.is_open() or doc.target != target:
		return
	var r := doc.import_aseprite(json, _key if _key != &"" else &"idle")
	if r.has("error"):
		_say(r["error"])
		return
	_say(MDSL10n.tf("%d animations imported: %s", [r["clips"], ", ".join(PackedStringArray(r["keys"]))]))
	if not (r["keys"] as Array).is_empty():
		select_key(r["keys"][0])

## Has Godot import [param paths], new files of the project, and waits for it (at most 30 s).
## False when the dialog was closed or moved on meanwhile.
func _wait_imported(paths: PackedStringArray) -> bool:
	if not Engine.is_editor_hint():
		return true
	var target := doc.target
	EditorInterface.get_resource_filesystem().scan()
	var until := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < until and not Array(paths).all(func(p: String) -> bool: return ResourceLoader.exists(p)):
		await get_tree().create_timer(0.2).timeout
	if not doc.is_open() or doc.target != target:
		return false
	_say("")
	return true
