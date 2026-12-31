@tool
class_name MDSMenuBoard
extends Node2D
## The panel of a menu theme ([MDSMenuTheme]) behind a [PanelContainer]'s contents: what the theme's
## panels are made of, their frame, shadow and ornament, as the pause menu's own panel has them. The
## dialogue box, the shop, notices and the other screens the kit shows use it ([method dress]).
## It is drawn under its parent and follows its size.

const KIT_BOX := &"mds_kit_panel" ## kept on a panel: the style it had before

var look: MDSMenuTheme
## Its frame, when not the theme's panels' own, and its corners (px; under 0: the theme's).
var frame := -1
var corner := -1.0
## Without the theme's ornament (what is small).
var plain := false
## How much of what is behind it a board hides, over the theme's own panel.
var cover := 0.0
## How far inside its parent's edges it stays (px).
var inset := 0.0
var _under: Node2D
var _face: Node2D
var _trim: Node2D

func _init() -> void:
	show_behind_parent = true
	_under = _layer(_draw_under)
	_face = _layer(_draw_face)
	_trim = _layer(_draw_trim)

func _layer(on_draw: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(on_draw)
	add_child(n)
	return n

## Puts [param panel] in theme [param theme_data] (null: gives it back the look it had). [param margin]
## is kept free inside; [param small] is for a panel of a line or two: no ornament, small corners.
## Returns its board, null for none.
static func dress(panel: PanelContainer, theme_data: MDSMenuTheme, margin := Vector2(24, 18), small := false) -> MDSMenuBoard:
	var board: MDSMenuBoard
	for c in panel.get_children(true):
		if c is MDSMenuBoard:
			board = c
	if not theme_data:
		if board:
			panel.remove_child(board)
			board.queue_free()
			var kit_box: Variant = panel.get_meta(KIT_BOX) if panel.has_meta(KIT_BOX) else null
			if kit_box is StyleBox:
				panel.add_theme_stylebox_override(&"panel", kit_box)
			else:
				panel.remove_theme_stylebox_override(&"panel")
		return null
	if not board:
		if panel.has_theme_stylebox_override(&"panel"):
			panel.set_meta(KIT_BOX, panel.get_theme_stylebox(&"panel"))
		board = MDSMenuBoard.new()
		panel.add_child(board, false, Node.INTERNAL_MODE_FRONT)
	board.look = theme_data
	board.plain = small
	var arch: bool = theme_data.panel_frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME]
	if arch:
		# An arch's shoulders need a panel's height: low ones get scooped corners.
		board.frame = MDSMenuArt.Frame.CONCAVE
		board.corner = 9.0 if small else 14.0
	else:
		board.frame = -1
		board.corner = minf(theme_data.corner, 12.0 if small else 26.0)
	var keep := margin + Vector2.ONE * (theme_data.line_width + (6.0 if theme_data.double_line and not small else 0.0))
	if theme_data.panel_frame in [MDSMenuArt.Frame.HEX, MDSMenuArt.Frame.SLANT]:
		keep.x += board.corner * 0.6
	var inside := StyleBoxEmpty.new()
	inside.content_margin_left = keep.x
	inside.content_margin_right = keep.x
	inside.content_margin_top = keep.y
	inside.content_margin_bottom = keep.y + theme_data.depth * (0.2 if small else 0.0)
	panel.add_theme_stylebox_override(&"panel", inside)
	var m := theme_data.make_surface(false)
	m.set_shader_parameter(&"cover", maxf(theme_data.panel.a, board.cover))
	board._face.material = m
	if not panel.resized.is_connected(board.redraw):
		panel.resized.connect(board.redraw)
	board.redraw()
	return board

## Puts a board behind [param host], a control that draws its own contents (a small map).
static func behind(host: Control, theme_data: MDSMenuTheme) -> MDSMenuBoard:
	var board := MDSMenuBoard.new()
	board.look = theme_data
	board.plain = true
	board.inset = 5.0
	var arch: bool = theme_data.panel_frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME]
	board.frame = MDSMenuArt.Frame.CONCAVE if arch else -1
	board.corner = 14.0 if arch else minf(theme_data.corner, 16.0)
	board._face.material = theme_data.make_surface(false)
	host.add_child(board, false, Node.INTERNAL_MODE_FRONT)
	host.resized.connect(board.redraw)
	return board

func redraw() -> void:
	position = Vector2(inset, inset)
	for n: Node2D in [_under, _face, _trim]:
		n.queue_redraw()

func _size() -> Vector2:
	var host := get_parent() as Control
	return host.size - Vector2(inset, inset) * 2.0 if host else Vector2.ZERO

func _depth() -> float:
	return look.depth * (0.4 if plain else 0.8)

func _points() -> PackedVector2Array:
	return MDSMenuArt.frame_points(look.panel_frame if frame < 0 else frame as MDSMenuArt.Frame, Rect2(Vector2.ZERO, _size()), corner if corner >= 0.0 else look.corner)

func _draw_under() -> void:
	if not look or _size().x < 8.0 or _size().y < 8.0:
		return
	var rid := _under.get_canvas_item()
	var pts := _points()
	if look.shadow > 0.0:
		MDSMenuArt.soft(rid, pts, Color(0, 0, 0, look.shadow * 0.24), 6.0 if plain else 12.0, Vector2(0, 4.0 + _depth()))
	MDSMenuArt.sides(rid, pts, _depth(), look.depth_color)

func _draw_face() -> void:
	if not look or _size().x < 8.0 or _size().y < 8.0:
		return
	(_face.material as ShaderMaterial).set_shader_parameter(&"area", _size())
	RenderingServer.canvas_item_add_polygon(_face.get_canvas_item(), _points(), PackedColorArray([Color.WHITE]))

func _draw_trim() -> void:
	if not look or _size().x < 8.0 or _size().y < 8.0:
		return
	var b := look.panel_box()
	if frame >= 0:
		b.frame = frame as MDSMenuArt.Frame
	if corner >= 0.0:
		b.corner = corner
	b.bevel = 2.0 if look.depth > 0.0 else 0.0
	if plain:
		b.ornament = MDSMenuArt.Ornament.NONE
		b.inner_gap = 0.0
		b.border_width = minf(b.border_width, 2.0)
	else:
		b.ornament_size = minf(b.ornament_size, 18.0)
	b.draw(_trim.get_canvas_item(), Rect2(Vector2.ZERO, _size()))
