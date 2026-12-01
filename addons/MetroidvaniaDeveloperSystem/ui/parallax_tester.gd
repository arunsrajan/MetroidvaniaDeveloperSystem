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
const MAX_UNDO := 64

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
	confirmed.connect(func() -> void: save())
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
	_view_box.tooltip_text = "Drag to move the camera by hand; the wheel zooms"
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
	var centre := MDSUi.button("Centre", "Stop the camera in the middle of the room (across and up and down), at zoom 1, with every layer shown: each layer is then where it was drawn")
	centre.pressed.connect(centre_camera)
	cam_row.add_child(centre)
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
	right.add_child(_list)
	var sel_row := HBoxContainer.new()
	right.add_child(sel_row)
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
	spread.add_child(seeds_btn)
	var undo_btn := MDSUi.button("Undo", "Take back the last change (Ctrl+Z)")
	undo_btn.pressed.connect(func() -> void: undo())
	spread.add_child(undo_btn)
	_status = MDSUi.hint("")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status)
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
	if not _hidden.is_empty():
		_hidden.clear()
		refresh_list()
	move_camera(camera_center)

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
	popup_centered(Vector2i(mini(int(1100 * MDSUi.editor_scale()), lim.x), mini(int(640 * MDSUi.editor_scale()), lim.y)))

## Starts again from [param data] (an [method MDSEnvironmentEffect.to_data] of the source), in a
## room [param p_size] big (none: the size it has now).
func _start(data: Dictionary, p_size := Vector2.ZERO) -> void:
	if is_instance_valid(preview_bg):
		preview_bg.free()
	_undo.clear()
	_hidden.clear()
	preview_bg = MDSEnvironmentEffect.from_data(data) as MDSParallaxBackground
	preview_bg.transform = Transform2D.IDENTITY
	preview_bg.fit_room = false
	preview_bg.follow_camera = true
	preview_bg.cover_view = true
	if p_size.x > 0.0 and p_size.y > 0.0:
		room_size = p_size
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
	var k := maxf(vs.y / MDSEnvironmentEffect.screen_height(), 0.01) * zoom
	_view.canvas_transform = Transform2D(0.0, Vector2(k, k), 0.0, vs * 0.5 - camera_pos * k)
	if is_instance_valid(preview_bg) and preview_bg.is_inside_tree():
		preview_bg._tick(0.0)
	if _readout:
		_readout.text = MDSL10n.tf("Camera: %d, %d (%+d, %+d from the middle), zoom %.2f", [int(p.x), int(p.y), int(p.x - camera_center.x), int(p.y - camera_center.y), zoom])

func _process(delta: float) -> void:
	if not visible or not is_instance_valid(preview_bg):
		return
	if _view_3d.visible:
		_view_3d.step(delta)
		_view_3d.set_hidden(_hidden)
		return
	if playing and motion != Motion.STILL and not _dragging:
		step(delta)
	else:
		move_camera(camera_pos)
	_apply_hidden()

func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				set_playing(false)
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom * (1.1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 0.1, 8.0)
			move_camera(camera_pos)
	elif event is InputEventMouseMotion and _dragging:
		var k := maxf(float(_view.size.y) / MDSEnvironmentEffect.screen_height(), 0.01) * zoom
		move_camera(camera_pos - (event as InputEventMouseMotion).relative / k)

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_Z and (event as InputEventKey).is_command_or_control_pressed():
		undo()
		set_input_as_handled()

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
			q.self_modulate.a = 0.0 if _hidden.has(i) else 1.0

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
	_undo.append(preview_bg.to_data())
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()

## Takes back the last change. Returns false when there is none.
func undo() -> bool:
	if _undo.is_empty() or not is_instance_valid(preview_bg):
		return false
	MDSEnvironmentEffect.apply_data(preview_bg, _undo.pop_back())
	preview_bg.transform = Transform2D.IDENTITY
	preview_bg.size = room_size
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
	if is_instance_valid(source_node):
		if source_painter:
			source_painter.checkpoint()
		source_node.preset = MDSParallaxBackground.Preset.CUSTOM
		source_node.foreground = MDSParallaxBackground.Foreground.CUSTOM
		source_node.horizon_from_view = preview_bg.horizon_from_view
		source_node.layers = back
		source_node.foreground_layers = front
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
	if is_instance_valid(source_node):
		_start(source_node.to_data())
	elif not source_path.is_empty():
		var packed := load(source_path) as PackedScene if ResourceLoader.exists(source_path) else null
		var inst := packed.instantiate() if packed else null
		var bg := MDSParallaxImport.background_in(inst)
		if bg:
			_start(bg.to_data())
		if inst:
			inst.free()
