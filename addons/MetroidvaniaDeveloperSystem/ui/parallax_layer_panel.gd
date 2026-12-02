@tool
class_name MDSParallaxLayerPanel
extends ScrollContainer
## Every property of [MDSParallaxLayer], for the layers selected in the Parallax tester (the
## layer editor). Made from the class's own exported properties, so a new one shows here too.
## A * marks a property the selected layers differ in; changing it sets it on all of them.

## The user changed property [param prop] ("in_front": the layer is in front of the room).
signal edited(prop: String, value: Variant)

const IN_FRONT := "in_front"

var _grid: GridContainer
var _labels: Dictionary = {} ## property -> Label
var _controls: Dictionary = {} ## property -> Control (a Vector2's: Array of two SpinBoxes)
var _props: Dictionary = {} ## property -> its get_property_list() entry
var _loading := false

func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0, 150) * MDSUi.editor_scale()
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_grid)
	_add_row(IN_FRONT, _check(IN_FRONT), "Drawn in front of the room and the player (a foreground layer), instead of behind it")
	for p in layer_properties():
		_props[p.name] = p
		_add_row(p.name, _make(p), "")
	show_layers([], [])

## The properties shown: every exported one of [MDSParallaxLayer] (its collision is drawn in the
## preview).
static func layer_properties() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in MDSParallaxLayer.new().get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE and not p.type in [TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY]:
			out.append(p)
	return out

func _add_row(prop: String, control: Control, tip: String) -> void:
	var l := MDSUi.label(prop.capitalize())
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(control)
	_labels[prop] = l

func _emit(prop: String, value: Variant) -> void:
	if not _loading:
		edited.emit(prop, value)

func _check(prop: String) -> CheckBox:
	var c := CheckBox.new()
	c.toggled.connect(func(on: bool) -> void: _emit(prop, on))
	_controls[prop] = c
	return c

func _spin(prop: Dictionary) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = -100000
	s.max_value = 100000
	s.step = 1.0 if prop.type == TYPE_INT else 0.001
	if prop.hint == PROPERTY_HINT_RANGE:
		var r: PackedStringArray = str(prop.hint_string).split(",")
		s.min_value = r[0].to_float()
		s.max_value = r[1].to_float()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s

func _make(p: Dictionary) -> Control:
	var prop: String = p.name
	if prop == "kind":
		var o := OptionButton.new()
		for k in MDSParallaxLayer.Kind.keys():
			o.add_item(String(k).capitalize())
		o.item_selected.connect(func(i: int) -> void: _emit(prop, i))
		_controls[prop] = o
		return o
	match int(p.type):
		TYPE_BOOL:
			return _check(prop)
		TYPE_COLOR:
			var c := ColorPickerButton.new()
			c.custom_minimum_size.y = 24 * MDSUi.editor_scale()
			c.color_changed.connect(func(v: Color) -> void: _emit(prop, v))
			_controls[prop] = c
			return c
		TYPE_VECTOR2:
			var row := HBoxContainer.new()
			var x := _spin(p)
			var y := _spin(p)
			x.prefix = "x"
			y.prefix = "y"
			# One part at a time, so layers that differ in the other keep theirs.
			x.value_changed.connect(func(v: float) -> void: _emit(prop + ":x", v))
			y.value_changed.connect(func(v: float) -> void: _emit(prop + ":y", v))
			row.add_child(x)
			row.add_child(y)
			_controls[prop] = [x, y]
			return row
		TYPE_OBJECT:
			if Engine.is_editor_hint():
				var pick := EditorResourcePicker.new()
				pick.base_type = "Texture2D"
				pick.resource_changed.connect(func(r: Resource) -> void: _emit(prop, r))
				_controls[prop] = pick
				return pick
			var e := LineEdit.new()
			e.editable = false
			_controls[prop] = e
			return e
	var s := _spin(p)
	s.value_changed.connect(func(v: float) -> void: _emit(prop, int(v) if p.type == TYPE_INT else v))
	_controls[prop] = s
	return s

## Shows the values of [param layers] (the first one's; [param in_front]: whether each is in front).
func show_layers(layers: Array, in_front: Array) -> void:
	_loading = true
	_grid.modulate.a = 1.0 if not layers.is_empty() else 0.4
	for prop: String in _controls:
		var c: Variant = _controls[prop]
		var parts: Array = c if c is Array else [c]
		for part: Control in parts:
			if part is BaseButton:
				(part as BaseButton).disabled = layers.is_empty()
			elif part is SpinBox:
				(part as SpinBox).editable = not layers.is_empty()
			elif part.is_class("EditorResourcePicker"):
				part.set("editable", not layers.is_empty())
		var values: Array = in_front if prop == IN_FRONT else layers.map(func(l: MDSParallaxLayer) -> Variant: return l.get(prop))
		var differ := values.any(func(v: Variant) -> bool: return v != values[0])
		var label: Label = _labels[prop]
		label.text = MDSL10n.t(prop.capitalize()) + (" *" if differ else "")
		if not values.is_empty():
			_show_value(c, values[0])
	_loading = false

func _show_value(c: Variant, v: Variant) -> void:
	if c is Array:
		(c[0] as SpinBox).value = v.x
		(c[1] as SpinBox).value = v.y
	elif c is OptionButton:
		(c as OptionButton).select(int(v))
	elif c is ColorPickerButton:
		(c as ColorPickerButton).color = v
	elif c is CheckBox:
		(c as CheckBox).button_pressed = v
	elif c is SpinBox:
		(c as SpinBox).value = v
	elif c is LineEdit:
		(c as LineEdit).text = (v as Resource).resource_path if v else ""
	else:
		(c as Object).set("edited_resource", v)

## The control of property [param prop] (a Vector2's: its two), for code and tests.
func control(prop: String) -> Variant:
	return _controls.get(prop)
