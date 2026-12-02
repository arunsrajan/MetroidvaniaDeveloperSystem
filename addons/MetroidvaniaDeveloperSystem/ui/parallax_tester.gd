@tool
class_name MDSParallaxTester
extends AcceptDialog
## The Parallax tester: a parallax background ([MDSParallaxBackground], from a scene or a room)
## seen through a simulated camera that pans, circles or is dragged by hand, beside its layers.
## Select several layers (or all) and change them together: scroll, up-and-down share, horizon,
## picture scale, alpha, tint, haze, drift, additive... (see [method MDSParallaxImport.apply]),
## or spread their depth again. Each layer has a seed (the Seed column, New seeds): with picture
## variety (Vary: flip, gap, height, size, tint) its copies are varied at random by it. Edits are made on a copy: Save writes them to the scene (or to
## the room's background, undoable there), Revert starts again from it, Undo takes back one.

signal status_message(text: String)

enum Motion { STILL, PAN_X, PAN_Y, CIRCLE, FIGURE_8 }
# l10n: text
const MOTION_NAMES: PackedStringArray = ["Still", "Pan left-right", "Pan up-down", "Circle", "Figure 8"]
# l10n: text
const PROP_NAMES: PackedStringArray = ["Scroll sideways", "Scroll up-down", "Up-down share", "Horizon", "Picture scale", "Alpha", "Tint", "Haze", "Drift (px/s)", "Repeat sideways", "Centre picture", "Additive", "Fill below", "Hang", "Height", "Seed", "Vary: flip", "Vary: gap", "Vary: height (px)", "Vary: size", "Vary: tint"]
# l10n: text
const OP_NAMES: PackedStringArray = ["Set to", "Add", "Multiply by"]
const COL_SHOW := 0
const COL_NUMBER := 1
const COL_NAME := 2
const COL_SCROLL := 3
const COL_ADD := 4
const COL_REPEAT := 5
const COL_SEED := 6
# l10n: text
const MODE_NAMES: PackedStringArray = ["Selected: solid", "Selected: one-way", "Selected: off"]
const MAX_UNDO := 64
const ZOOM_MIN := 0.02
const ZOOM_MAX := 16.0
## How near (px on screen) the mouse is to a point to pick it.
const PICK := 9.0

## The background being tested (a copy: the source changes only on Save).
var preview_bg: MDSParallaxBackground
## Where the camera is now and where its motion is centred (in the background's coordinates).
var camera_pos := Vector2.ZERO
var camera_center := Vector2.ZERO
var motion: Motion = Motion.PAN_X
var speed := 240.0 ## px/s along its path
var motion_range := 600.0 ## px
var zoom := 1.0
## The room the background is tried in (px): the screen's size, or the room's when the tester was
## opened on a room's background. Its middle is where Centre puts the camera.
var room_size := Vector2.ZERO
var playing := true
## The scene being tested ("" when it is a room's background).
var source_path := ""
## The room's background being tested (null for a scene).
var source_node: MDSParallaxBackground
var source_painter: MDSRoomPainter

## A background not saved yet (the import dialog's Edit layers; [method open_draft]): what it
## started as, and what Create calls with the edited one (returning the error, "" when made).
var _draft: Dictionary = {}
var _create := Callable()
var _panel: MDSParallaxLayerPanel
var _last_edit: Array = [] ## [property, layers, time] of the last change in the panel
## The view's middle from the camera (px): the wheel and dragging with the right or middle button
## move the view alone, the camera (so the layers) stays.
var view_pan := Vector2.ZERO
var _fit_in := 0 ## frames until the preview is fitted (its size is known then)
var _panning := 0 ## the button the view is dragged with
var _overlay: MDSParallaxTesterOverlay
var _collide_btn: Button
var _lock: CheckBox
var _mode_label: Label
var _draw_points: PackedVector2Array = [] ## the outline being drawn (the background's coordinates)
var _shape := Vector2i(-1, -1) ## the selected outline: (layer, shape)
var _drag_point := -1 ## the point of it being dragged
var _time := 0.0
var _undo: Array[Dictionary] = []
var _hidden: Dictionary = {} ## layer index -> true: not shown in the preview
var _view: SubViewport
var _view_box: SubViewportContainer
var _holder: Node2D
var _list: Tree
var _range: LineEdit
var _prop: OptionButton
var _op: OptionButton
var _value: SpinBox
var _value_bool: OptionButton ## Off / On
var _value_color: ColorPickerButton
var _far: SpinBox
var _near: SpinBox
var _curve: SpinBox
var _motion_opt: OptionButton
var _play: Button
var _speed: SpinBox
var _range_spin: SpinBox
var _readout: Label
var _room_w: SpinBox
var _room_h: SpinBox
var _fit_height: CheckBox
var _same_y: CheckBox
var _view_3d: MDSParallaxTester3D
var _three_d: Button
var _status: Label ## the last message (Apply, Save...), shown in the window itself
var _dragging := false
var _file_dialog: EditorFileDialog
var _refreshing := false
var _in_click := false ## handling a click in the list (see refresh_list)

func _init() -> void:
	title = "Parallax tester"
	ok_button_text = "Save"
	dialog_hide_on_ok = false
	exclusive = false
	unresizable = false
	transient = true
	add_button("Revert", false, "revert")
	add_button("Close", true, "close")
	custom_action.connect(func(a: StringName) -> void:
		if a == &"revert":
			revert()
		elif a == &"close":
			hide())
	confirmed.connect(_on_confirmed)
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)

	# The preview and the camera.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	split.add_child(left)
	_view_box = SubViewportContainer.new()
	_view_box.stretch = true
	_view_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view_box.custom_minimum_size = Vector2(480, 270) * MDSUi.editor_scale()
	_view_box.tooltip_text = "The wheel zooms at the mouse, the right or middle button drags the view (as in the Room view). Left drag moves the camera by hand, or draws with Draw collision on"
	_view_box.gui_input.connect(_on_view_input)
	left.add_child(_view_box)
	_view_3d = MDSParallaxTester3D.new()
	_view_3d.custom_minimum_size = _view_box.custom_minimum_size
	_view_3d.visible = false
	left.add_child(_view_3d)
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.handle_input_locally = false
	_view.size = Vector2i(480, 270)
	_view_box.add_child(_view)
	_holder = Node2D.new()
	_view.add_child(_holder)
	_overlay = MDSParallaxTesterOverlay.new()
	_overlay.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_view.add_child(_overlay)
	var cam_row := HBoxContainer.new()
	left.add_child(cam_row)
	_play = MDSUi.button("Pause", "Play or pause the camera's motion")
	_play.pressed.connect(func() -> void: set_playing(not playing))
	cam_row.add_child(_play)
	_motion_opt = OptionButton.new()
	for n in MOTION_NAMES:
		_motion_opt.add_item(n)
	_motion_opt.select(motion)
	_motion_opt.tooltip_text = "How the simulated camera moves"
	_motion_opt.item_selected.connect(func(i: int) -> void:
		motion = i as Motion
		set_playing(motion != Motion.STILL))
	cam_row.add_child(_motion_opt)
	cam_row.add_child(MDSUi.label("Speed"))
	_speed = _spin(cam_row, 10, 3000, 10, speed, "How fast the camera moves (px/s)", func(v: float) -> void: speed = v)
	cam_row.add_child(MDSUi.label("Range"))
	_range_spin = _spin(cam_row, 50, 20000, 50, motion_range, "How far the camera goes from the middle (px)", func(v: float) -> void: motion_range = v)
	var centre := MDSUi.button("Centre", "Stop the camera in the middle of the room, every layer shown where it was drawn, with the middle of the layers (across and up and down) in the middle of the view, at zoom 1")
	centre.pressed.connect(centre_camera)
	cam_row.add_child(centre)
	var fit_btn := MDSUi.button("Fit", "See all of the layers' pictures, in the middle of the view")
	fit_btn.pressed.connect(fit_view)
	cam_row.add_child(fit_btn)
	var floor_btn := MDSUi.button("Floor", "Stop the camera on the room's floor (as low as it goes), in the middle across: where the player usually stands")
	floor_btn.pressed.connect(floor_camera)
	cam_row.add_child(floor_btn)
	_three_d = MDSUi.button("3D", "See the layers in 3D, each at the depth its scroll stands for (the room at 1, a sky farthest): Play swings the view, drag turns it, the wheel goes nearer or farther. From the front they line up as the 2D view")
	_three_d.toggle_mode = true
	_three_d.toggled.connect(func(on: bool) -> void: set_3d(on))
	cam_row.add_child(_three_d)
	var room_row := HBoxContainer.new()
	left.add_child(room_row)
	room_row.add_child(MDSUi.label("Room"))
	_room_w = _spin(room_row, 64, 100000, 16, 1152, "The room's width (px) to try the background in", Callable())
	room_row.add_child(MDSUi.label("x"))
	_room_h = _spin(room_row, 64, 100000, 16, 648, "The room's height (px) to try the background in", Callable())
	var w_changed := func(_v: float) -> void: set_room_size(Vector2(_room_w.value, _room_h.value))
	_room_w.value_changed.connect(w_changed)
	_room_h.value_changed.connect(w_changed)
	var screen_btn := MDSUi.button("Screen", "A room the size of the game's screen")
	screen_btn.pressed.connect(func() -> void: set_room_size(Vector2(screen_width(), MDSEnvironmentEffect.screen_height())))
	room_row.add_child(screen_btn)
	_same_y = CheckBox.new()
	_same_y.text = "Up-down = sideways"
	_same_y.tooltip_text = "Each layer scrolls as much up and down as sideways (scroll y = scroll x), as in a real 3D scene. Ticking it sets every layer so (undoable); while it is ticked, changing the sideways scroll changes the up-and-down one too, and the other way round. Unticked: they are set apart"
	_same_y.toggled.connect(func(on: bool) -> void: set_same_y(on))
	room_row.add_child(_same_y)
	_fit_height = CheckBox.new()
	_fit_height.text = "Fit room height"
	_fit_height.tooltip_text = "Each layer stands where it was drawn with the camera on the room's floor, however tall the room (horizon_from_view). Save keeps it"
	_fit_height.toggled.connect(func(on: bool) -> void:
		if is_instance_valid(preview_bg) and preview_bg.horizon_from_view != on:
			_checkpoint()
			preview_bg.horizon_from_view = on)
	room_row.add_child(_fit_height)
	var col_row := HBoxContainer.new()
	left.add_child(col_row)
	_collide_btn = MDSUi.button("Draw collision", "Draw outlines on the selected layers that become the room's terrain. Click to add points; click the first one, double-click or Enter closes; Backspace takes a point back, Esc drops it. Drag a point to move it, click inside an outline to select it, Delete removes it")
	_collide_btn.toggle_mode = true
	_collide_btn.toggled.connect(func(on: bool) -> void: set_drawing(on))
	col_row.add_child(_collide_btn)
	_lock = CheckBox.new()
	_lock.text = "Moves with the room"
	_lock.button_pressed = true
	_lock.tooltip_text = "Terrain does not scroll: a layer given collision gets scroll 1 and no drift, so its picture stays on its terrain. Unticked: the layer keeps its scroll, and is over its terrain only with the camera in the room's middle"
	col_row.add_child(_lock)
	var del_shape := MDSUi.button("Delete shape", "Delete the selected outline")
	del_shape.pressed.connect(func() -> void: delete_shape())
	col_row.add_child(del_shape)
	var clear_shapes := MDSUi.button("Clear", "Delete the collision of the selected layers")
	clear_shapes.pressed.connect(func() -> void: clear_collision())
	col_row.add_child(clear_shapes)
	var mode_row := HBoxContainer.new()
	left.add_child(mode_row)
	var solid_btn := MDSUi.button("Solid on/off", "Make the selected outline solid to the player (green), or not collide at all (grey, dashed). With none selected: every outline of the selected layers")
	solid_btn.pressed.connect(func() -> void: toggle_solid())
	mode_row.add_child(solid_btn)
	var way_btn := MDSUi.button("One-way on/off", "Make the selected outline a one-way ledge, jumped up through and stood on (orange), or solid again. With none selected: every outline of the selected layers")
	way_btn.pressed.connect(func() -> void: toggle_one_way())
	mode_row.add_child(way_btn)
	_mode_label = MDSUi.label("")
	mode_row.add_child(_mode_label)
	_readout = MDSUi.hint("")
	left.add_child(_readout)

	# The layers.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_list = Tree.new()
	_list.columns = 7
	_list.hide_root = true
	_list.column_titles_visible = true
	_list.select_mode = Tree.SELECT_MULTI
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size = Vector2(300, 200) * MDSUi.editor_scale()
	for c in [[COL_SHOW, "Show", 50], [COL_NUMBER, "#", 44], [COL_NAME, "Layer", 0], [COL_SCROLL, "Scroll", 90], [COL_ADD, "Additive", 70], [COL_REPEAT, "Repeat", 64], [COL_SEED, "Seed", 80]]:
		_list.set_column_title(c[0], MDSL10n.t(c[1]))
		if c[2] > 0:
			_list.set_column_expand(c[0], false)
			_list.set_column_custom_minimum_width(c[0], int(c[2] * MDSUi.editor_scale()))
	_list.item_edited.connect(_on_item_edited)
	_list.multi_selected.connect(func(_it: TreeItem, _c: int, _on: bool) -> void: _refresh_panel.call_deferred())
	var parts := VSplitContainer.new()
	parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(parts)
	var top := VBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts.add_child(top)
	top.add_child(_list)
	var sel_row := HBoxContainer.new()
	top.add_child(sel_row)
	for b in [["All", "Select every layer", "all"], ["None", "Select no layer", "none"], ["Invert", "Select the others", "invert"], ["Solo", "Show only the selected layers in the preview (again: show all)", "solo"]]:
		var btn := MDSUi.button(b[0], b[1])
		var what: String = b[2]
		btn.pressed.connect(func() -> void: _select_button(what))
		sel_row.add_child(btn)
	_range = LineEdit.new()
	_range.placeholder_text = "1-10, 40"
	_range.tooltip_text = "Select layers by number: ranges like 1-10, single numbers like 40 (Enter)"
	_range.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_range.text_submitted.connect(func(t: String) -> void: select_layers(t))
	sel_row.add_child(_range)
	var show_row := HBoxContainer.new()
	top.add_child(show_row)
	for b in [["Show", "Show the selected layers in the preview", "show"], ["Hide", "Hide the selected layers in the preview (the saved background is not changed)", "hide"], ["Show all", "Show every layer in the preview", "show_all"], ["Select shown", "Select the layers shown in the preview, to edit them", "select_shown"]]:
		var btn := MDSUi.button(b[0], b[1])
		var what: String = b[2]
		btn.pressed.connect(func() -> void: _show_button(what))
		show_row.add_child(btn)
	var bottom := VBoxContainer.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts.add_child(bottom)
	bottom.add_child(MDSUi.title("Properties of the selected layers", 13))
	_panel = MDSParallaxLayerPanel.new()
	_panel.edited.connect(func(prop: String, value: Variant) -> void: set_property(prop, value))
	bottom.add_child(_panel)

	right.add_child(MDSUi.title("Change the selected layers", 13))
	var bulk := HBoxContainer.new()
	right.add_child(bulk)
	_prop = OptionButton.new()
	for n in PROP_NAMES:
		_prop.add_item(n)
	_prop.tooltip_text = "What to change on every selected layer"
	_prop.item_selected.connect(func(_i: int) -> void: _show_value_editor())
	bulk.add_child(_prop)
	_op = OptionButton.new()
	for n in OP_NAMES:
		_op.add_item(n)
	_op.select(2)
	bulk.add_child(_op)
	_value = SpinBox.new()
	_value.min_value = -10000
	_value.max_value = 10000
	_value.step = 0.001
	_value.value = 1.1
	_value.custom_minimum_size.x = 90 * MDSUi.editor_scale()
	bulk.add_child(_value)
	_value_bool = OptionButton.new()
	_value_bool.add_item("Off")
	_value_bool.add_item("On")
	_value_bool.tooltip_text = "Off turns it off on every selected layer, On turns it on"
	bulk.add_child(_value_bool)
	_value_color = ColorPickerButton.new()
	_value_color.color = Color(0.8, 0.8, 0.85)
	_value_color.custom_minimum_size.x = 48 * MDSUi.editor_scale()
	bulk.add_child(_value_color)
	var apply_btn := MDSUi.button("Apply", "Change every selected layer (every layer when none is selected)")
	apply_btn.pressed.connect(_apply_pressed)
	bulk.add_child(apply_btn)
	var spread := HBoxContainer.new()
	right.add_child(spread)
	spread.add_child(MDSUi.label("Far"))
	_far = _spin(spread, 0, MDSParallaxImport.FOREGROUND_MAX, 0.005, MDSParallaxImport.DEFAULTS.far, "The scroll of the farthest selected layer", Callable())
	spread.add_child(MDSUi.label("Near"))
	_near = _spin(spread, 0, MDSParallaxImport.FOREGROUND_MAX, 0.005, MDSParallaxImport.DEFAULTS.near, "The scroll of the nearest selected layer", Callable())
	spread.add_child(MDSUi.label("Curve"))
	_curve = _spin(spread, 0.2, 5, 0.05, MDSParallaxImport.DEFAULTS.curve, "1: evenly spaced; above 1 the far layers close together", Callable())
	var spread_btn := MDSUi.button("Spread depth", "Spread the selected layers' scroll from Far to Near again, along the curve, each keeping its up-and-down share")
	spread_btn.pressed.connect(func() -> void: redistribute_selected(_far.value, _near.value, _curve.value))
	spread.add_child(spread_btn)
	var seeds_btn := MDSUi.button("New seeds", "Give the selected layers (all when none is selected) new random seeds: their picture variety and generated shapes change")
	seeds_btn.pressed.connect(func() -> void: new_seeds())
	var more := HBoxContainer.new()
	right.add_child(more)
	more.add_child(seeds_btn)
	var keep_btn := MDSUi.button("Save settings", "Keep the layers' settings in a parallax.json beside their pictures: importing that folder again uses them")
	keep_btn.pressed.connect(func() -> void: save_settings())
	more.add_child(keep_btn)
	var undo_btn := MDSUi.button("Undo", "Take back the last change (Ctrl+Z)")
	undo_btn.pressed.connect(func() -> void: undo())
	more.add_child(undo_btn)
	_status = MDSUi.hint("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status)
	# Wrapped at no width these would make the window taller than the screen.
	for l: Label in right.find_children("*", "Label", true, false) + [_readout]:
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			l.custom_minimum_size.x = 400 * MDSUi.editor_scale()
	status_message.connect(func(t: String) -> void: _status.text = MDSL10n.t(t))
	_show_value_editor()

func _spin(parent: Control, lo: float, hi: float, step: float, value: float, tip: String, on_change: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.tooltip_text = tip
	if on_change.is_valid():
		s.value_changed.connect(on_change)
	parent.add_child(s)
	return s

# --- Opening ------------------------------------------------------------------------------------

## Stops the camera in the middle of the room, at zoom 1, every layer shown: all the layers then
## lie as drawn (none is moved by the camera).
func centre_camera() -> void:
	set_playing(false)
	if _view_3d.visible:
		_view_3d.reset_view()
	_time = 0.0
	zoom = 1.0
	_fit_in = 0
	if not _hidden.is_empty():
		_hidden.clear()
		refresh_list()
	view_pan = layers_rect().get_center() - camera_center
	move_camera(camera_center)

## The rectangle the shown pictures take up with the camera in the middle (one copy of each); the
## screen there without any.
func layers_rect() -> Rect2:
	var out := Rect2()
	if is_instance_valid(preview_bg):
		var all := all_layers()
		for i in all.size():
			var l := all[i]
			if l and not _hidden.has(i) and l.kind == MDSParallaxLayer.Kind.PICTURE and l.picture:
				var r := preview_bg.layer_frame(i) * Rect2(Vector2.ZERO, l.picture.get_size())
				out = out.merge(r) if out.has_area() else r
	return out if out.has_area() else _screen_rect(camera_center)

func _screen_rect(at: Vector2) -> Rect2:
	var s := Vector2(screen_width(), MDSEnvironmentEffect.screen_height())
	return Rect2(at - s * 0.5, s)

## Shows all of the layers, their middle in the middle of the view, the camera still in the room's.
func fit_view() -> void:
	set_playing(false)
	_time = 0.0
	_fit_in = 0
	_fit()
	move_camera(camera_center)

func _fit() -> void:
	var r := layers_rect()
	var vs := Vector2(_view.size)
	var unit := maxf(vs.y / MDSEnvironmentEffect.screen_height(), 0.01)
	zoom = clampf(minf(vs.x / r.size.x, vs.y / r.size.y) * 0.95 / unit, ZOOM_MIN, ZOOM_MAX)
	view_pan = r.get_center() - camera_center

## Stops the camera on the room's floor: as low as it goes (its view's bottom on the room's
## bottom edge), in the middle across.
func floor_camera() -> void:
	set_playing(false)
	_time = 0.0
	move_camera(floor_point())

## Where the camera is on the room's floor (see [method floor_camera]).
func floor_point() -> Vector2:
	if not is_instance_valid(preview_bg):
		return camera_center
	var r := preview_bg.get_effect_rect()
	var h := MDSEnvironmentEffect.screen_height() / maxf(zoom, 0.01)
	return Vector2(r.get_center().x, maxf(r.get_center().y, r.end.y - h * 0.5))

## Tries the background in a room [param p_size] px big: the camera's middle is its middle.
func set_room_size(p_size: Vector2) -> void:
	room_size = p_size.max(Vector2(64, 64))
	if _room_w and not is_equal_approx(_room_w.value, room_size.x):
		_room_w.set_value_no_signal(room_size.x)
	if _room_h and not is_equal_approx(_room_h.value, room_size.y):
		_room_h.set_value_no_signal(room_size.y)
	if not is_instance_valid(preview_bg):
		return
	preview_bg.size = room_size
	camera_center = preview_bg.get_effect_rect().get_center()
	move_camera(camera_center)
	if _view_3d and _view_3d.visible:
		_view_3d.build(preview_bg, camera_center)

## Tests the background in scene [param path].
func open_scene(path: String) -> bool:
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	var inst := packed.instantiate() if packed else null
	var bg := MDSParallaxImport.background_in(inst)
	if not bg:
		if inst:
			inst.free()
		status_message.emit(MDSL10n.tf("%s holds no parallax background.", [path]))
		return false
	source_path = path
	source_node = null
	source_painter = null
	_start(bg.to_data(), Vector2(screen_width(), MDSEnvironmentEffect.screen_height()))
	inst.free()
	title = MDSL10n.tf("Parallax tester: %s", [path.get_file()])
	_popup()
	return true

## Tests [param bg], a background placed in a room ([param painter]'s, so Save is undoable there).
func open_node(bg: MDSParallaxBackground, painter: MDSRoomPainter = null) -> void:
	source_path = ""
	source_node = bg
	source_painter = painter
	_start(bg.to_data(), bg.room_rect().size)
	title = MDSL10n.tf("Parallax tester: %s", [bg.name])
	_popup()

## Edits [param bg], a background not saved yet, named [param label]: Save is Create, which calls
## [param create] with the edited background (freed afterwards; it returns the error, "" when it
## was made). Every control works as on a saved one.
func open_draft(bg: MDSParallaxBackground, label: String, create: Callable) -> void:
	source_path = ""
	source_node = null
	source_painter = null
	_start(bg.to_data(), Vector2(screen_width(), MDSEnvironmentEffect.screen_height()))
	_draft = preview_bg.to_data()
	_draft.name = String(bg.name)
	_create = create
	ok_button_text = MDSL10n.t("Create")
	title = MDSL10n.tf("Parallax layer editor: %s (not created yet)", [label])
	set_playing(false)
	status_message.emit(MDSL10n.t("Select layers to edit them, then Create makes the background."))
	_popup()

func is_draft() -> bool:
	return not _draft.is_empty()

## Opens the window again on the draft it holds.
func show_draft() -> void:
	_popup()

func _on_confirmed() -> void:
	if not _draw_points.is_empty():
		status_message.emit("Close the outline being drawn first (Enter), or drop it (Esc).")
		return
	var draft := is_draft()
	if save() == OK and draft:
		hide()

## Asks for a scene to test.
func pick_scene() -> void:
	if not Engine.is_editor_hint():
		return
	if not _file_dialog:
		_file_dialog = EditorFileDialog.new()
		_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.access = EditorFileDialog.ACCESS_RESOURCES
		_file_dialog.filters = ["*.tscn, *.scn ; Parallax background scenes"]
		_file_dialog.file_selected.connect(func(p: String) -> void: open_scene(p))
		add_child(_file_dialog)
	_file_dialog.popup_file_dialog()

func _popup() -> void:
	if not is_inside_tree() or visible:
		return
	var lim := MDSUi.popup_limit(get_parent().get_window() if get_parent() else null)
	popup_centered(Vector2i(mini(int(1180 * MDSUi.editor_scale()), lim.x), mini(int(780 * MDSUi.editor_scale()), lim.y)))

## Starts again from [param data] (an [method MDSEnvironmentEffect.to_data] of the source), in a
## room [param p_size] big (none: the size it has now).
func _start(data: Dictionary, p_size := Vector2.ZERO) -> void:
	if is_instance_valid(preview_bg):
		preview_bg.free()
	_undo.clear()
	_last_edit = []
	_hidden.clear()
	_draft = {}
	_create = Callable()
	ok_button_text = MDSL10n.t("Save")
	preview_bg = MDSEnvironmentEffect.from_data(data) as MDSParallaxBackground
	preview_bg.transform = Transform2D.IDENTITY
	preview_bg.fit_room = false
	preview_bg.follow_camera = true
	preview_bg.cover_view = true
	_draw_points = []
	_shape = Vector2i(-1, -1)
	if p_size.x > 0.0 and p_size.y > 0.0:
		room_size = p_size
		_fit_in = 2
		set_drawing(false)
	if room_size.x <= 0.0 or room_size.y <= 0.0:
		room_size = Vector2(screen_width(), MDSEnvironmentEffect.screen_height())
	_holder.add_child(preview_bg)
	set_room_size(room_size)
	_fit_height.set_pressed_no_signal(preview_bg.horizon_from_view)
	_same_y.set_pressed_no_signal(is_same_y())
	_time = 0.0
	refresh_list()
	if _view_3d.visible:
		_view_3d.build(preview_bg, camera_center)
	# Spread over the layers the background has, unless a layer is selected.
	var scroll := preview_bg.layers.filter(func(l: MDSParallaxLayer) -> bool: return l and l.scroll_scale.x > 0.0).map(func(l: MDSParallaxLayer) -> float: return l.scroll_scale.x)
	if not scroll.is_empty():
		_far.value = scroll.min()
		_near.value = scroll.max()

static func screen_width() -> float:
	return maxf(float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152)), 1.0)

# --- The camera ---------------------------------------------------------------------------------

func set_playing(on: bool) -> void:
	if on and is_drawing():
		set_drawing(false)
	playing = on
	_play.text = MDSL10n.t("Pause") if on else MDSL10n.t("Play")
	if _view_3d:
		_view_3d.swinging = on

## Shows the layers in 3D ([MDSParallaxTester3D]) instead of the 2D preview.
func set_3d(on: bool) -> void:
	_three_d.set_pressed_no_signal(on)
	_view_box.visible = not on
	_view_3d.visible = on
	if on and is_instance_valid(preview_bg):
		_view_3d.build(preview_bg, camera_center)
		_view_3d.swinging = playing
		_view_3d.set_hidden(_hidden)

func is_3d() -> bool:
	return _view_3d.visible

## Whether every layer scrolls as much up and down as sideways (y = x).
func is_same_y() -> bool:
	return is_instance_valid(preview_bg) and all_layers().all(func(l: MDSParallaxLayer) -> bool: return l == null or is_equal_approx(l.scroll_scale.y, l.scroll_scale.x))

## Makes every layer scroll as much up and down as sideways ([param on]; undoable), and keeps it so
## while ticked. Off: they are changed apart from then on.
func set_same_y(on: bool) -> void:
	_same_y.set_pressed_no_signal(on)
	if on and is_instance_valid(preview_bg) and not is_same_y():
		_checkpoint()
		_sync_y(MDSParallaxImport.select(all_layers(), "all"))
		refresh_list()
		status_message.emit("Every layer scrolls as much up and down as sideways now (Undo takes it back).")

## Sets the up-and-down scroll of [param targets] to their sideways one ([param from_y]: the other
## way round).
func _sync_y(targets: PackedInt32Array, from_y := false) -> void:
	var all := all_layers()
	for i in targets:
		if i >= 0 and i < all.size() and all[i]:
			var s := all[i].scroll_scale
			all[i].scroll_scale = Vector2(s.y, s.y) if from_y else Vector2(s.x, s.x)

## Where the camera is [param t] seconds into its [member motion].
func camera_at(t: float) -> Vector2:
	var r := maxf(motion_range, 1.0)
	var a := t * speed / r
	match motion:
		Motion.PAN_X:
			return camera_center + Vector2(sin(a) * r, 0.0)
		Motion.PAN_Y:
			return camera_center + Vector2(0.0, sin(a) * r * 0.5)
		Motion.CIRCLE:
			return camera_center + Vector2(cos(a), sin(a)) * r
		Motion.FIGURE_8:
			return camera_center + Vector2(sin(a) * r, sin(a * 2.0) * r * 0.35)
	return camera_pos

## Moves the simulated camera on by [param delta] seconds.
func step(delta: float) -> void:
	_time += delta
	move_camera(camera_at(_time))

## Puts the simulated camera at [param p] (the background's coordinates) and updates the layers.
func move_camera(p: Vector2) -> void:
	camera_pos = p
	if not _view:
		return
	var vs := Vector2(_view.size)
	var k := view_scale()
	_view.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, vs * 0.5 - (camera_pos + view_pan) * k)
	if is_instance_valid(preview_bg) and preview_bg.is_inside_tree():
		preview_bg.camera_override = camera_pos
		preview_bg._tick(0.0)
		_update_overlay()
	if _readout:
		_readout.text = MDSL10n.tf("Camera: %d, %d (%+d, %+d from the middle), zoom %.2f", [int(p.x), int(p.y), int(p.x - camera_center.x), int(p.y - camera_center.y), zoom])

## Preview pixels per pixel of the background.
func view_scale() -> float:
	return maxf(float(_view.size.y) / MDSEnvironmentEffect.screen_height(), 0.01) * zoom

## The background's point at preview pixel [param p].
func to_world(p: Vector2) -> Vector2:
	return camera_pos + view_pan + (p - Vector2(_view.size) * 0.5) / view_scale()

## Zooms to [param value], keeping what is at preview pixel [param anchor] there. The camera stays.
func set_zoom(value: float, anchor: Vector2) -> void:
	_fit_in = 0
	var at := to_world(anchor)
	zoom = clampf(value, ZOOM_MIN, ZOOM_MAX)
	view_pan += at - to_world(anchor)
	move_camera(camera_pos)

func _process(delta: float) -> void:
	if not visible or not is_instance_valid(preview_bg):
		return
	if _view_3d.visible:
		_view_3d.step(delta)
		_view_3d.set_hidden(_hidden)
		return
	if _fit_in > 0:
		_fit_in -= 1
		if _fit_in == 0:
			_fit()
	if playing and motion != Motion.STILL and not _dragging:
		step(delta)
	else:
		move_camera(camera_pos)
	_apply_hidden()

func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if is_drawing():
				_draw_click(mb)
			else:
				_dragging = mb.pressed
				if mb.pressed:
					set_playing(false)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning = mb.button_index if mb.pressed else 0
			_fit_in = 0
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			set_zoom(zoom * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), mb.position)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _panning != 0:
			view_pan -= mm.relative / view_scale()
			move_camera(camera_pos)
		elif _drag_point >= 0:
			_move_point(to_world(mm.position))
		elif _dragging:
			move_camera(camera_pos - mm.relative / view_scale())
		if is_drawing():
			_overlay.mouse = to_world(mm.position)
			_update_overlay()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_Z and key.is_command_or_control_pressed():
		if not _draw_points.is_empty():
			remove_last_point()
		else:
			undo()
		set_input_as_handled()
		return
	var focus := gui_get_focus_owner()
	if not is_drawing() or focus is LineEdit or focus is TextEdit:
		return
	var used := true
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			used = not _draw_points.is_empty()
			if used:
				close_shape()
		KEY_BACKSPACE:
			remove_last_point()
		KEY_ESCAPE:
			if _draw_points.is_empty():
				set_drawing(false)
			_draw_points = []
		KEY_DELETE:
			delete_shape()
		_:
			used = false
	if used:
		_update_overlay()
		set_input_as_handled()

# --- Collision ----------------------------------------------------------------------------------

func is_drawing() -> bool:
	return _collide_btn != null and _collide_btn.button_pressed

## Draw collision on or off. On, the camera stays in the room's middle (where the layers are as
## drawn), in the 2D preview; the view still zooms and pans.
func set_drawing(on: bool) -> void:
	_collide_btn.set_pressed_no_signal(on)
	_draw_points = []
	_drag_point = -1
	_dragging = false
	if on:
		if _view_3d.visible:
			set_3d(false)
		set_playing(false)
		_time = 0.0
		move_camera(camera_center)
		status_message.emit("Select the layers, then click points around the terrain in the preview; click the first point (or Enter) to close it.")
	_update_overlay()

## The outlines on the shown layers, where the preview draws them: [code]{points, layer, index,
## copy, mode}[/code] ([code]copy[/code]: a repeat of the one drawn).
func collision_outlines() -> Array:
	var out: Array = []
	var all := all_layers()
	for i in all.size():
		if not all[i] or _hidden.has(i) or all[i].collision.is_empty():
			continue
		var frame := preview_bg.layer_frame(i)
		frame.origin += preview_bg.layer_offset(all[i], camera_pos)
		var d := MDSParallaxBackground.collision_step(all[i])
		for n in all[i].collision.size():
			var poly := MDSGeometry.transformed(frame, all[i].collision[n])
			for k in preview_bg.collision_copies(all[i], MDSGeometry.bounds(MDSGeometry.transformed(preview_bg.layer_frame(i), all[i].collision[n]))):
				out.append({"points": MDSGeometry.transformed(Transform2D(0.0, Vector2(k * d, 0.0)), poly), "layer": i, "index": n, "copy": k != 0, "mode": all[i].collision_mode(n)})
	return out

func _update_overlay() -> void:
	if not _overlay or not is_instance_valid(preview_bg):
		return
	_overlay.room = preview_bg.get_effect_rect()
	_overlay.screen = _screen_rect(camera_pos)
	_overlay.outlines = collision_outlines()
	_overlay.selected = _shape
	var l := _shape_layer()
	_mode_label.text = "" if not l else MDSL10n.t(MODE_NAMES[l.collision_mode(_shape.y)])
	_overlay.drawing = _draw_points
	_overlay.zoom = view_scale()
	_overlay.handles = is_drawing()
	_overlay.queue_redraw()

func _draw_click(mb: InputEventMouseButton) -> void:
	if not mb.pressed:
		_drag_point = -1
		return
	var p := to_world(mb.position)
	var near := PICK / view_scale()
	if not _draw_points.is_empty():
		if _draw_points.size() >= 3 and (mb.double_click or p.distance_to(_draw_points[0]) <= near):
			close_shape()
		elif p.distance_to(_draw_points[_draw_points.size() - 1]) > 0.01:
			add_point(p)
		return
	# A point to drag, else an outline to select: the nearest layer's first.
	var outlines := collision_outlines().filter(func(o: Dictionary) -> bool: return not o.copy)
	outlines.reverse()
	for o: Dictionary in outlines:
		for k in (o.points as PackedVector2Array).size():
			if p.distance_to(o.points[k]) <= near:
				_shape = Vector2i(o.layer, o.index)
				_drag_point = k
				_checkpoint()
				_update_overlay()
				return
	for o: Dictionary in outlines:
		if Geometry2D.is_point_in_polygon(p, o.points):
			_shape = Vector2i(o.layer, o.index)
			_update_overlay()
			return
	_shape = Vector2i(-1, -1)
	add_point(p)

## Adds a point (the background's coordinates) to the outline being drawn.
func add_point(p: Vector2) -> bool:
	if selected_indices().is_empty():
		status_message.emit("Select the layers to draw collision on first (in the list).")
		return false
	_draw_points.append(p)
	_update_overlay()
	return true

func remove_last_point() -> void:
	if not _draw_points.is_empty():
		_draw_points.remove_at(_draw_points.size() - 1)
	_update_overlay()

## Closes the outline being drawn and gives it to the selected layers (undoable). Returns how many
## got it: none when it crosses itself or has too few points (it can be drawn on).
func close_shape() -> int:
	var targets := selected_indices()
	var pts := MDSGeometry.dedupe(_draw_points)
	if targets.is_empty():
		status_message.emit("Select the layers to draw collision on first (in the list).")
		return 0
	if pts.size() < 3 or not MDSGeometry.is_simple(pts) or absf(MDSGeometry.signed_area(pts)) < 1.0:
		status_message.emit("The outline crosses itself or has too few points: Backspace takes the last one back.")
		return 0
	_checkpoint()
	var all := all_layers()
	var n := 0
	for i in targets:
		var l := all[i]
		if not l:
			continue
		l.add_collision(MDSGeometry.transformed(_frame_now(i).affine_inverse(), pts))
		_shape = Vector2i(i, l.collision.size() - 1)
		if _lock.button_pressed:
			l.scroll_scale = Vector2.ONE
			l.autoscroll = 0.0
		n += 1
	_draw_points = []
	refresh_list()
	_update_overlay()
	status_message.emit(MDSL10n.tf("Collision drawn on %d layer(s): terrain when the background is in a room.", [n]))
	return n

## Layer [param i]'s frame ([method MDSParallaxBackground.layer_frame]) as the preview shows it.
func _frame_now(i: int) -> Transform2D:
	var frame := preview_bg.layer_frame(i)
	frame.origin += preview_bg.layer_offset(all_layers()[i], camera_pos)
	return frame

func _shape_layer() -> MDSParallaxLayer:
	var all := all_layers()
	if _shape.x < 0 or _shape.x >= all.size() or not all[_shape.x] or _shape.y >= all[_shape.x].collision.size():
		return null
	return all[_shape.x]

func _move_point(p: Vector2) -> void:
	var l := _shape_layer()
	if not l or _drag_point >= l.collision[_shape.y].size():
		return
	var shapes: Array[PackedVector2Array] = l.collision.duplicate()
	var pts := shapes[_shape.y].duplicate()
	pts[_drag_point] = _frame_now(_shape.x).affine_inverse() * p
	shapes[_shape.y] = pts
	l.collision = shapes
	_update_overlay()

## The outlines the buttons act on: the selected one, else those of the selected layers, as
## (layer, shape).
func _picked_shapes() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if _shape_layer():
		# The same outline on the other selected layers is the same piece of terrain.
		out.append(_shape)
		var all := all_layers()
		var mine := MDSGeometry.transformed(preview_bg.layer_frame(_shape.x), _shape_layer().collision[_shape.y])
		for i in all.size():
			for n in all[i].collision.size() if all[i] and i != _shape.x else 0:
				if MDSParallaxBackground._same_outline(mine, MDSGeometry.transformed(preview_bg.layer_frame(i), all[i].collision[n])):
					out.append(Vector2i(i, n))
		return out
	var all := all_layers()
	for i in selected_indices():
		for n in all[i].collision.size() if all[i] else 0:
			out.append(Vector2i(i, n))
	return out

## Turns the picked outlines ([method _picked_shapes]) off, or solid when all are off already.
func toggle_solid() -> int:
	return _toggle_mode(MDSParallaxLayer.Collide.OFF)

## Makes the picked outlines one-way, or solid when all are one-way already.
func toggle_one_way() -> int:
	return _toggle_mode(MDSParallaxLayer.Collide.ONE_WAY)

func _toggle_mode(mode: MDSParallaxLayer.Collide) -> int:
	var picked := _picked_shapes()
	if picked.is_empty():
		status_message.emit("Click inside an outline (with Draw collision on), or select layers that have collision.")
		return 0
	var all := all_layers()
	var on := picked.all(func(p: Vector2i) -> bool: return all[p.x].collision_mode(p.y) == mode)
	set_collision_mode(picked, MDSParallaxLayer.Collide.SOLID if on else mode)
	return picked.size()

## Makes the outlines [param picked] ((layer, shape)) collide as [param mode]. Undoable.
func set_collision_mode(picked: Array[Vector2i], mode: MDSParallaxLayer.Collide) -> void:
	_checkpoint()
	var all := all_layers()
	for p in picked:
		all[p.x].set_collision_mode(p.y, mode)
	_update_overlay()

## Deletes the selected outline (undoable).
func delete_shape() -> bool:
	var l := _shape_layer()
	if not l:
		return false
	_checkpoint()
	l.remove_collision(_shape.y)
	_shape = Vector2i(-1, -1)
	_update_overlay()
	return true

## Deletes the selected layers' collision (undoable). Returns how many had any.
func clear_collision() -> int:
	var all := all_layers()
	var targets := Array(selected_indices()).filter(func(i: int) -> bool: return all[i] and not all[i].collision.is_empty())
	if targets.is_empty():
		return 0
	_checkpoint()
	var none: Array[PackedVector2Array] = []
	for i: int in targets:
		all[i].collision = none.duplicate()
		all[i].collision_modes = PackedInt32Array()
	_shape = Vector2i(-1, -1)
	_update_overlay()
	return targets.size()

# --- The layers ---------------------------------------------------------------------------------

## The layers, farthest first, then the foreground's.
func all_layers() -> Array[MDSParallaxLayer]:
	return preview_bg.all_layers() if is_instance_valid(preview_bg) else []

## A layer's name in the list: its picture number, else its kind.
static func layer_label(l: MDSParallaxLayer) -> String:
	if not l:
		return "-"
	var kind := String(MDSParallaxLayer.Kind.keys()[l.kind]).capitalize()
	if l.picture:
		return "%s (%s)" % [l.picture.resource_path.get_file() if not l.picture.resource_path.is_empty() else kind, kind]
	return kind

## Shows the layers in the list. With as many rows as layers, the rows are updated in place:
## the Tree can't be cleared or given rows while it handles a click (ticking Additive or Show
## in a row calls this from inside that click). Otherwise it is filled again, after the click
## when one is being handled.
func refresh_list() -> void:
	_refresh_panel.call_deferred()
	if _view_3d and _view_3d.visible:
		_view_3d.mark_dirty()
	var all := all_layers()
	var rows := _items()
	if rows.size() == all.size() and _list.get_root():
		_refreshing = true
		for i in all.size():
			_fill_row(rows[i], i, all[i])
		_refreshing = false
		return
	if _in_click:
		_rebuild_list.call_deferred()
		return
	_rebuild_list()

func _rebuild_list() -> void:
	_refreshing = true
	var keep := selected_indices()
	_list.clear()
	var root := _list.create_item()
	var all := all_layers()
	for i in all.size():
		var it := _list.create_item(root)
		it.set_cell_mode(COL_SHOW, TreeItem.CELL_MODE_CHECK)
		it.set_editable(COL_SHOW, true)
		it.set_cell_mode(COL_ADD, TreeItem.CELL_MODE_CHECK)
		it.set_cell_mode(COL_REPEAT, TreeItem.CELL_MODE_CHECK)
		it.set_cell_mode(COL_SEED, TreeItem.CELL_MODE_RANGE)
		it.set_range_config(COL_SEED, 0, 99999, 1)
		_fill_row(it, i, all[i])
		if i in keep:
			it.select(COL_NAME)
	_refreshing = false

## Writes layer [param l] (at [param i] in [method all_layers]) into row [param it].
func _fill_row(it: TreeItem, i: int, l: MDSParallaxLayer) -> void:
	it.set_metadata(COL_NUMBER, i)
	it.set_checked(COL_SHOW, not _hidden.has(i))
	var n := MDSParallaxImport.layer_number(l)
	it.set_text(COL_NUMBER, str(n) if n >= 0 else ("F%d" % (i - preview_bg.layers.size() + 1) if preview_bg.is_foreground_index(i) else "-"))
	it.set_text(COL_NAME, layer_label(l))
	it.set_icon(COL_NAME, l.picture if l and l.picture else null)
	it.set_icon_max_width(COL_NAME, int(40 * MDSUi.editor_scale()))
	it.set_text(COL_SCROLL, "%.3f, %.3f" % [l.scroll_scale.x, l.scroll_scale.y] if l else "")
	it.set_editable(COL_ADD, l != null)
	it.set_checked(COL_ADD, l != null and l.blend_add)
	var picture := l != null and l.kind == MDSParallaxLayer.Kind.PICTURE
	it.set_editable(COL_REPEAT, picture)
	it.set_checked(COL_REPEAT, picture and l.repeat_x)
	it.set_editable(COL_SEED, l != null)
	it.set_range(COL_SEED, l.seed_value if l else 0)
	it.set_tooltip_text(COL_SEED, MDSL10n.t("The layer's seed: with picture variety (Vary: ...) its copies are varied at random by it; a generated layer's shapes too"))
	it.set_tooltip_text(COL_REPEAT, MDSL10n.t("Repeats the picture sideways; off: drawn once" if picture else "Only picture layers repeat"))

func _items() -> Array[TreeItem]:
	var out: Array[TreeItem] = []
	var root := _list.get_root()
	if root:
		for it in root.get_children():
			out.append(it)
	return out

## The selected layers' indices (in [method all_layers]).
func selected_indices() -> PackedInt32Array:
	var out: PackedInt32Array = []
	for it in _items():
		for c in [COL_NUMBER, COL_NAME, COL_SCROLL]:
			if it.is_selected(c):
				out.append(int(it.get_metadata(COL_NUMBER)))
				break
	return out

## Selects the layers [param which] names ("all", "none", a list of numbers or "1-10, 40"; see
## [method MDSParallaxImport.select]).
func select_layers(which: Variant) -> void:
	var want: PackedInt32Array = [] if str(which) == "none" else MDSParallaxImport.select(all_layers(), which)
	_list.deselect_all()
	for it in _items():
		if int(it.get_metadata(COL_NUMBER)) in want:
			it.select(COL_NAME)
	_refresh_panel()

func _select_indices(want: PackedInt32Array) -> void:
	_list.deselect_all()
	for it in _items():
		if int(it.get_metadata(COL_NUMBER)) in want:
			it.select(COL_NAME)
	_refresh_panel()

## Shows the selected layers' values in the properties.
func _refresh_panel() -> void:
	if not _panel or not is_instance_valid(preview_bg):
		return
	var all := all_layers()
	var layers: Array = []
	var front: Array = []
	for i in selected_indices():
		if i < all.size() and all[i]:
			layers.append(all[i])
			front.append(preview_bg.is_foreground_index(i))
	_panel.show_layers(layers, front)

func _show_button(what: String) -> void:
	match what:
		"show":
			set_shown(selected_indices(), true)
		"hide":
			set_shown(selected_indices(), false)
		"show_all":
			_hidden.clear()
			refresh_list()
		"select_shown":
			var shown: PackedInt32Array = []
			for i in all_layers().size():
				if is_shown(i):
					shown.append(i)
			_select_indices(shown)

## Shows or hides the layers [param indices] in the preview (what is saved does not change).
func set_shown(indices: PackedInt32Array, on: bool) -> void:
	for i in indices:
		if on:
			_hidden.erase(i)
		else:
			_hidden[i] = true
	refresh_list()

## Sets property [param prop] of [MDSParallaxLayer] ([code]scroll_scale:x[/code]: one part of it;
## [code]in_front[/code]: in front of the room) to [param value] on the selected layers (or
## [param indices]). Undoable: quick changes of one property are taken back together. Returns how
## many it set.
func set_property(prop: String, value: Variant, indices := PackedInt32Array([-1])) -> int:
	var targets := selected_indices() if indices.size() == 1 and indices[0] == -1 else indices
	if targets.is_empty() or not is_instance_valid(preview_bg):
		return 0
	if prop == MDSParallaxLayerPanel.IN_FRONT:
		return set_in_front(targets, value)
	var now := Time.get_ticks_msec()
	if _last_edit.size() != 3 or _last_edit[0] != prop or _last_edit[1] != targets or now - int(_last_edit[2]) > 800:
		_checkpoint()
	_last_edit = [prop, targets, now]
	var all := all_layers()
	var n := 0
	for i in targets:
		if i >= 0 and i < all.size() and all[i]:
			all[i].set_indexed(prop, value)
			n += 1
	if _same_y.button_pressed and prop.begins_with("scroll_scale"):
		_sync_y(targets, prop.ends_with(":y"))
	refresh_list()
	return n

## Puts the layers [param indices] in front of the room ([param on]) or behind it, keeping their
## order and what is hidden and selected. Undoable. Returns how many moved.
func set_in_front(indices: PackedInt32Array, on: bool) -> int:
	if not is_instance_valid(preview_bg):
		return 0
	var all := all_layers()
	var back: Array[MDSParallaxLayer] = []
	var front: Array[MDSParallaxLayer] = []
	var old_back: Array[int] = []
	var old_front: Array[int] = []
	var moved := 0
	for i in all.size():
		var was := preview_bg.is_foreground_index(i)
		var is_front := on if i in indices else was
		moved += 1 if is_front != was else 0
		(front if is_front else back).append(all[i])
		(old_front if is_front else old_back).append(i)
	if moved == 0:
		return 0
	_checkpoint()
	var order := old_back + old_front
	var keep := selected_indices()
	var hidden := {}
	var selected: PackedInt32Array = []
	for i in order.size():
		if _hidden.has(order[i]):
			hidden[i] = true
		if order[i] in keep:
			selected.append(i)
	preview_bg.preset = MDSParallaxBackground.Preset.CUSTOM
	preview_bg.foreground = MDSParallaxBackground.Foreground.CUSTOM
	preview_bg.layers = back
	preview_bg.foreground_layers = front
	_hidden = hidden
	refresh_list()
	_select_indices(selected)
	_rebuild_3d()
	return moved

func _rebuild_3d() -> void:
	if _view_3d.visible:
		_view_3d.build(preview_bg, camera_center)

func _select_button(what: String) -> void:
	match what:
		"all", "none":
			select_layers(what)
		"invert":
			var now := selected_indices()
			var others: PackedInt32Array = []
			for i in all_layers().size():
				if not i in now:
					others.append(i)
			_list.deselect_all()
			for it in _items():
				if int(it.get_metadata(COL_NUMBER)) in others:
					it.select(COL_NAME)
		"solo":
			set_solo(selected_indices())

## Shows only the layers [param indices] in the preview (an empty list, or the same again: all).
func set_solo(indices: PackedInt32Array) -> void:
	var all := all_layers().size()
	var already := _hidden.size() == all - indices.size() and indices.size() > 0
	for i in indices:
		already = already and not _hidden.has(i)
	_hidden.clear()
	if not already and not indices.is_empty():
		for i in all:
			if not i in indices:
				_hidden[i] = true
	refresh_list()

## Whether layer [param i] is shown in the preview.
func is_shown(i: int) -> bool:
	return not _hidden.has(i)

func _apply_hidden() -> void:
	for i in preview_bg._layer_quads.size():
		var q: Polygon2D = preview_bg._layer_quads[i]
		if is_instance_valid(q):
			# Not by modulate: the layer shader writes its own COLOR over it.
			q.visible = not _hidden.has(i) and preview_bg.get_strength() > 0.0005

func _on_item_edited() -> void:
	if _refreshing:
		return
	_in_click = true
	_item_edited()
	_in_click = false

func _item_edited() -> void:
	var it := _list.get_edited()
	var col := _list.get_edited_column()
	var i := int(it.get_metadata(COL_NUMBER))
	if col == COL_SHOW:
		if it.is_checked(COL_SHOW):
			_hidden.erase(i)
		else:
			_hidden[i] = true
	elif col == COL_SEED:
		apply_bulk("seed", "set", int(it.get_range(COL_SEED)), PackedInt32Array([i]))
	elif col == COL_ADD or col == COL_REPEAT:
		var on := it.is_checked(col)
		# Ticking one of several selected layers ticks them all.
		var targets := selected_indices()
		if not i in targets:
			targets = PackedInt32Array([i])
		apply_bulk("blend_add" if col == COL_ADD else "repeat_x", "set", on, targets)

func _show_value_editor() -> void:
	var prop := MDSParallaxImport.BULK_PROPS[_prop.selected]
	var is_bool := prop in ["repeat_x", "center_picture", "blend_add", "fill_below", "hang", "vary_flip"]
	var is_color := prop == "color"
	_value.visible = not is_bool and not is_color
	_value_bool.visible = is_bool
	_value_color.visible = is_color
	_op.visible = not is_bool and prop != "vertical"
	_op.set_item_disabled(1, is_color)

func _apply_pressed() -> void:
	var prop := MDSParallaxImport.BULK_PROPS[_prop.selected]
	var value: Variant = _value.value
	if _value_bool.visible:
		value = _value_bool.selected == 1
	elif _value_color.visible:
		value = _value_color.color
	var op: String = MDSParallaxImport.OPS[_op.selected] if _op.visible else "set"
	var indices := selected_indices()
	var all := indices.is_empty()
	if all:
		# Nothing selected: every layer (and they are shown selected, so the next Apply does the same).
		select_layers("all")
		indices = selected_indices()
	var n := apply_bulk(prop, op, value, indices)
	if all:
		status_message.emit(MDSL10n.tf("No layer was selected: all %d layers changed. Save keeps it.", [n]))
	else:
		status_message.emit(MDSL10n.tf("%d layer(s) changed. Save keeps it.", [n]))

## Changes [param prop] of the selected layers (or of [param indices]): see
## [method MDSParallaxImport.apply]. Undoable. Returns how many changed.
func apply_bulk(prop: String, op: String, value: Variant, indices := PackedInt32Array([-1])) -> int:
	var targets := selected_indices() if indices.size() == 1 and indices[0] == -1 else indices
	if targets.is_empty() or not is_instance_valid(preview_bg):
		return 0
	_checkpoint()
	var n := MDSParallaxImport.apply(all_layers(), targets, prop, op, value)
	if _same_y.button_pressed and prop in ["scroll_x", "scroll_y", "vertical"]:
		# Kept the same up and down: the other one follows (an up-down share means nothing then).
		_sync_y(targets, prop == "scroll_y")
	refresh_list()
	return n

## Gives the layers [param indices] (default: the selected ones, all when none is) a new random seed
## each. Returns how many changed.
func new_seeds(indices := PackedInt32Array([-1])) -> int:
	var targets := selected_indices() if indices.size() == 1 and indices[0] == -1 else indices
	if targets.is_empty():
		targets = MDSParallaxImport.select(all_layers(), "all")
	if targets.is_empty() or not is_instance_valid(preview_bg):
		return 0
	_checkpoint()
	var all := all_layers()
	for i in targets:
		if i >= 0 and i < all.size() and all[i]:
			all[i].seed_value = randi() % 100000
	refresh_list()
	status_message.emit(MDSL10n.tf("New seeds for %d layer(s). Save keeps them.", [targets.size()]))
	return targets.size()

## Writes the layers' settings to a parallax.json in [param dir] (default: the pictures' folder),
## which importing that folder uses. Never replaces another kind of parallax.json.
func save_settings(dir := "") -> Error:
	if not is_instance_valid(preview_bg):
		return ERR_UNCONFIGURED
	if dir.is_empty():
		for l in all_layers():
			if l and l.picture and l.picture.resource_path.begins_with("res://") and not l.picture.resource_path.contains("::"):
				dir = l.picture.resource_path.get_base_dir()
				break
	if dir.is_empty():
		status_message.emit(MDSL10n.t("Settings not saved: the layers have no pictures from a folder."))
		return ERR_FILE_BAD_PATH
	var path := dir.path_join(MDSParallaxImport.SETTINGS_FILE)
	var err := MDSParallaxImport.write_settings(preview_bg, path)
	if err == ERR_ALREADY_EXISTS:
		status_message.emit(MDSL10n.tf("Settings not saved: %s is there already and is not an MDS settings file.", [path]))
	elif err != OK:
		status_message.emit(MDSL10n.tf("Could not save %s (error %d).", [path, err]))
	else:
		status_message.emit(MDSL10n.tf("Layer settings saved in %s: importing that folder uses them.", [path]))
	return err

## Spreads the selected layers' scroll from [param far] to [param near] along [param curve].
func redistribute_selected(far: float, near: float, curve: float) -> void:
	var targets := selected_indices()
	if targets.is_empty():
		targets = MDSParallaxImport.select(preview_bg.layers, "all")
		# The sky stays still.
		targets = PackedInt32Array(Array(targets).filter(func(i: int) -> bool: return preview_bg.layers[i] and preview_bg.layers[i].kind != MDSParallaxLayer.Kind.SKY))
	_checkpoint()
	MDSParallaxImport.redistribute(all_layers(), targets, far, near, curve)
	if _same_y.button_pressed:
		_sync_y(targets)
	refresh_list()

func _checkpoint() -> void:
	_last_edit = []
	_undo.append({"data": preview_bg.to_data(), "hidden": _hidden.duplicate()})
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()

## Takes back the last change. Returns false when there is none.
func undo() -> bool:
	if _undo.is_empty() or not is_instance_valid(preview_bg):
		return false
	_last_edit = []
	var fronts := preview_bg.layers.size()
	var last: Dictionary = _undo.pop_back()
	MDSEnvironmentEffect.apply_data(preview_bg, last.data)
	if preview_bg.layers.size() != fronts:
		# A layer goes back behind or in front: what was hidden goes with it.
		_hidden = last.hidden
		_rebuild_3d()
	preview_bg.transform = Transform2D.IDENTITY
	preview_bg.size = room_size
	_shape = Vector2i(-1, -1)
	_drag_point = -1
	_fit_height.set_pressed_no_signal(preview_bg.horizon_from_view)
	_same_y.set_pressed_no_signal(is_same_y())
	refresh_list()
	return true

func can_undo() -> bool:
	return not _undo.is_empty()

# --- Saving -------------------------------------------------------------------------------------

## Writes the layers to the scene (or the room's background). Returns the error.
func save() -> Error:
	if not is_instance_valid(preview_bg):
		return ERR_UNCONFIGURED
	var back := _copies(preview_bg.layers)
	var front := _copies(preview_bg.foreground_layers)
	if is_draft():
		var made := MDSEnvironmentEffect.from_data(_draft) as MDSParallaxBackground
		# As a new background is (the preview's own settings are not kept).
		var plain := MDSParallaxBackground.new()
		made.size = plain.size
		made.fit_room = plain.fit_room
		made.follow_camera = plain.follow_camera
		plain.free()
		made.preset = MDSParallaxBackground.Preset.CUSTOM
		made.horizon_from_view = preview_bg.horizon_from_view
		made.layers = back
		if not front.is_empty():
			made.foreground = MDSParallaxBackground.Foreground.CUSTOM
		else:
			made.foreground = MDSParallaxBackground.Foreground.NONE
		made.foreground_layers = front
		var problem := str(_create.call(made))
		made.free()
		if not problem.is_empty():
			status_message.emit(problem)
			return ERR_CANT_CREATE
		_draft = {}
		_create = Callable()
		return OK
	if is_instance_valid(source_node):
		if source_painter:
			source_painter.checkpoint()
		source_node.preset = MDSParallaxBackground.Preset.CUSTOM
		source_node.foreground = MDSParallaxBackground.Foreground.CUSTOM
		source_node.horizon_from_view = preview_bg.horizon_from_view
		var had := source_node.collision_pieces()
		source_node.layers = back
		source_node.foreground_layers = front
		if source_painter and source_node.collision_pieces() != had:
			source_painter.make_parallax_terrain(source_node)
		if source_painter:
			source_painter.dirty = true
		status_message.emit(MDSL10n.tf("%s's layers changed (save the room to keep them; Ctrl+Z in the Room view undoes it).", [source_node.name]))
		return OK
	if source_path.is_empty():
		return ERR_UNCONFIGURED
	var packed := load(source_path) as PackedScene
	var inst := packed.instantiate() if packed else null
	var bg := MDSParallaxImport.background_in(inst)
	if not bg:
		if inst:
			inst.free()
		return ERR_INVALID_DATA
	bg.preset = MDSParallaxBackground.Preset.CUSTOM
	bg.foreground = MDSParallaxBackground.Foreground.CUSTOM
	bg.horizon_from_view = preview_bg.horizon_from_view
	bg.layers = back
	bg.foreground_layers = front
	var scene := PackedScene.new()
	var err := scene.pack(inst)
	if err == OK:
		err = ResourceSaver.save(scene, source_path)
	inst.free()
	if err == OK:
		if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface"):
			Engine.get_singleton(&"EditorInterface").get_resource_filesystem().update_file(source_path)
		status_message.emit(MDSL10n.tf("Saved %s. Rooms that use it by its path show the change; a copy placed in a room keeps its own layers.", [source_path]))
	else:
		status_message.emit(MDSL10n.tf("Could not save %s (error %d).", [source_path, err]))
	return err

static func _copies(layers: Array[MDSParallaxLayer]) -> Array[MDSParallaxLayer]:
	var out: Array[MDSParallaxLayer] = []
	for l in layers:
		out.append(l.duplicate() as MDSParallaxLayer if l else null)
	return out

## Starts again from the scene (or the room's background), dropping the changes.
func revert() -> void:
	if is_draft():
		var draft := _draft
		var create := _create
		_start(draft)
		_draft = draft
		_create = create
		ok_button_text = MDSL10n.t("Create")
	elif is_instance_valid(source_node):
		_start(source_node.to_data())
	elif not source_path.is_empty():
		var packed := load(source_path) as PackedScene if ResourceLoader.exists(source_path) else null
		var inst := packed.instantiate() if packed else null
		var bg := MDSParallaxImport.background_in(inst)
		if bg:
			_start(bg.to_data())
		if inst:
			inst.free()
