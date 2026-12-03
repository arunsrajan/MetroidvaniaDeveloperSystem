@tool
class_name MDSSpriteSheetView
extends Control
## A spritesheet with its frames outlined. Dragging over frames picks them in that order; with Shift
## they are added to those picked.

signal picked(frames: PackedInt32Array)

var sheet: MDSSpriteSheet:
	set(v):
		sheet = v
		_update_size()
var zoom := 2.0:
	set(v):
		zoom = clampf(v, 0.25, 16.0)
		_update_size()
var selected := PackedInt32Array():
	set(v):
		selected = v
		queue_redraw()

var _dragging := false
var _drag := PackedInt32Array()

func _init() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_CROSS

func _update_size() -> void:
	custom_minimum_size = sheet.texture.get_size() * zoom if sheet and sheet.texture else Vector2.ZERO
	queue_redraw()

func refresh() -> void:
	_update_size()

func _gui_input(event: InputEvent) -> void:
	if not sheet:
		return
	if event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				_dragging = true
				_drag = selected.duplicate() if b.shift_pressed else PackedInt32Array()
				_visit(b.position, true)
			elif _dragging:
				_dragging = false
				if not _drag.is_empty():
					picked.emit(_drag)
			accept_event()
		elif b.pressed and b.ctrl_pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom *= 1.25 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_visit((event as InputEventMouseMotion).position, false)

func _visit(at: Vector2, clicked: bool) -> void:
	var f := sheet.frame_at(at / zoom)
	if f >= 0 and (clicked or _drag.is_empty() or _drag[-1] != f):
		_drag.append(f)
		selected = _drag.duplicate()

func _draw() -> void:
	if not sheet or not sheet.texture:
		return
	draw_texture_rect(sheet.texture, Rect2(Vector2.ZERO, sheet.texture.get_size() * zoom), false)
	var font := get_theme_default_font()
	for i in sheet.frame_count():
		var r := Rect2(sheet.region(i))
		r = Rect2(r.position * zoom, r.size * zoom)
		draw_rect(r, Color(1, 1, 1, 0.25), false)
		var at := selected.find(i)
		if at >= 0:
			draw_rect(r, Color(0.3, 0.8, 1.0, 0.25))
			draw_rect(r, Color(0.3, 0.8, 1.0), false, 2.0)
			draw_string(font, r.position + Vector2(3, 13), str(at + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
