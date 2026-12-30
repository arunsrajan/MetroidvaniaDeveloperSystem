@tool
class_name MDSMenuSlot
extends Button
## One item in a themed inventory ([MDSMenuInventory]): a button, so the keyboard, a gamepad and
## the mouse all reach it, that draws its item the way the theme's layout asks.

## What it shows: {id, name, count, category, description, icon, usable}. Empty: an empty place.
var entry: Dictionary = {}
var look: MDSMenuTheme
## Its place in the inventory, for what differs a little from one to the next.
var index := 0
## How near it is in a carousel or an orbit (1: in front).
var near := 1.0
var _on := 0.0 ## 0 to 1 as it gets the focus

func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	focus_entered.connect(_wake)
	focus_exited.connect(_wake)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	set_process(false)

func setup(p_entry: Dictionary, theme_data: MDSMenuTheme, p_index: int) -> void:
	entry = p_entry
	look = theme_data
	index = p_index
	if entry.is_empty():
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	set_meta(&"mds_item", entry.id)
	accessibility_name = "%s ×%d" % [entry.name, entry.count] if int(entry.count) > 1 else str(entry.name)

func _wake() -> void:
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	_on = move_toward(_on, to, delta * 7.0)
	if is_equal_approx(_on, to):
		set_process(false)
	queue_redraw()

func _is_flat_row() -> bool:
	return look.layout == MDSMenuTheme.Layout.LIST

func _draw() -> void:
	if not look:
		return
	var rid := get_canvas_item()
	var r := Rect2(Vector2.ZERO, size)
	match look.layout:
		MDSMenuTheme.Layout.LIST: _draw_row(rid, r)
		MDSMenuTheme.Layout.SHELVES: _draw_standing(rid, r)
		MDSMenuTheme.Layout.CARDS: _draw_card(rid, r)
		_: _draw_place(rid, r)

func _picked() -> bool:
	return has_focus()

func _frame(rid: RID, r: Rect2) -> void:
	var b := look.slot_box(_picked())
	if not _picked() and is_hovered():
		b.border = Color(look.focus, 0.65)
	if entry.is_empty():
		b.fill = Color(b.fill, b.fill.a * 0.45)
		b.border = Color(b.border, b.border.a * 0.45)
		b.depth = 0.0
		b.shadow_size = 0.0
	b.draw(rid, r)

func _picture(rid: RID, at: Vector2, side: float) -> void:
	paint_item(rid, entry, look, at, side)

## Draws [param item]'s icon, or the picture that stands for it.
static func paint_item(rid: RID, item: Dictionary, th: MDSMenuTheme, at: Vector2, side: float) -> void:
	var icon: Variant = item.get("icon")
	if icon is Texture2D:
		var t := icon as Texture2D
		var s := t.get_size() * minf(side / maxf(t.get_width(), 1.0), side / maxf(t.get_height(), 1.0))
		t.draw_rect(rid, Rect2(at - s * 0.5, s), false)
		return
	var kind := MDSMenuArt.picture_for("%s %s" % [item.get("id", ""), item.get("raw_name", "")], int(item.get("category", 0)))
	var tones := item_colors(item, th)
	MDSMenuArt.picture(rid, kind, at, side, tones[0], tones[1], th.pictures)

## The two colors [param item]'s picture is drawn in: the theme's, turned about for what is used
## up and for upgrades, so the categories are told apart.
static func item_colors(item: Dictionary, th: MDSMenuTheme) -> PackedColorArray:
	if int(item.get("category", 0)) in [MDSItemData.Category.CONSUMABLE, MDSItemData.Category.UPGRADE]:
		return [th.item_accent, th.item]
	return [th.item, th.item_accent]

func _count(rid: RID, corner: Vector2, k := 1.0) -> void:
	if int(entry.get("count", 1)) <= 1:
		return
	var font := look.get_body_font()
	var fs := int(MDSGameplayUi.font(maxi(13, look.body_size - 3)) * k)
	var words := "×%d" % int(entry.count)
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var h := font.get_height(fs)
	var r := Rect2(corner - Vector2(w + 10, h + 1), Vector2(w + 10, h + 1))
	var frame := MDSMenuArt.Frame.PIXEL if look.button_frame == MDSMenuArt.Frame.PIXEL else (MDSMenuArt.Frame.PLATE if look.button_frame in [MDSMenuArt.Frame.PLATE, MDSMenuArt.Frame.CUT, MDSMenuArt.Frame.SLANT] else MDSMenuArt.Frame.ROUND)
	var pts := MDSMenuArt.frame_points(frame, r, 4.0)
	MDSMenuArt.fill(rid, pts, Color(look.tab_open, 1.0))
	MDSMenuArt.line(rid, pts, look.line, 1.0)
	font.draw_string(rid, r.position + Vector2(5, font.get_ascent(fs) + 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, look.tab_open_text)

func _words(rid: RID, words: String, r: Rect2, color: Color, font_size: int, lines: int, align := HORIZONTAL_ALIGNMENT_CENTER, font: Font = null) -> void:
	var p := TextParagraph.new()
	p.width = r.size.x
	p.alignment = align
	p.max_lines_visible = lines
	p.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	p.break_flags = TextServer.BREAK_WORD_BOUND | TextServer.BREAK_MANDATORY
	p.line_spacing = -2.0
	p.add_string(words, font if font else look.get_body_font(), font_size)
	p.draw(rid, r.position, color)

func name_size() -> int:
	return MDSGameplayUi.font(maxi(13, look.body_size - 3))

## A place with the item in it and its name under it (grid, honeycomb, carousel, orbit).
func _draw_place(rid: RID, r: Rect2) -> void:
	var names := look.show_names and look.layout == MDSMenuTheme.Layout.GRID
	var place := Rect2(r.position + Vector2(3, 6), Vector2(r.size.x - 6.0, minf(r.size.y - 9.0, (look.slot_size.y - 6.0) if names else INF)))
	_frame(rid, place)
	if entry.is_empty():
		return
	var lift := Vector2(0, -(look.depth * 0.4) if _picked() else 0.0)
	var low := Vector2(0, place.size.y * (0.09 if look.slot_frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME] else 0.0))
	var side := minf(place.size.x, place.size.y) * (0.56 + 0.06 * _on)
	_picture(rid, place.get_center() + lift + low, side)
	var corner := place.end + Vector2(-1, 1) + lift
	if look.slot_frame in [MDSMenuArt.Frame.CIRCLE, MDSMenuArt.Frame.HEX]:
		corner = place.get_center() + place.size * Vector2(0.44, 0.46) + lift
	_count(rid, corner)
	if names:
		_words(rid, entry.name, Rect2(r.position.x - 1.0, place.end.y + 5.0 + look.depth * 0.5, r.size.x + 2.0, 40), look.text if _picked() else look.text_dim, name_size(), 2)

func _draw_row(rid: RID, r: Rect2) -> void:
	var place := r.grow_individual(-3, -3, -3, -3)
	place.position.x += 5.0 * _on
	place.size.x -= 5.0
	var b := look.slot_box(_picked())
	b.frame = look.button_frame
	b.corner = minf(look.corner, 14.0)
	if not _picked() and is_hovered():
		b.border = Color(look.focus, 0.65)
	b.draw(rid, place)
	var lift := Vector2(0, -(look.depth * 0.4) if _picked() else 0.0)
	var h := place.size.y
	var inset := 12.0 if look.button_frame == MDSMenuArt.Frame.SLANT else 4.0
	_picture(rid, place.position + lift + Vector2(h * 0.5 + inset, h * 0.5), h * 0.72)
	var font := look.get_body_font()
	var fs := MDSGameplayUi.font(look.body_size)
	var y := place.position.y + lift.y + (h - font.get_height(fs)) * 0.5
	var color := look.text if look.slot.a > 0.4 or _picked() else look.text
	_words(rid, entry.name, Rect2(place.position.x + h + inset + 8.0, y, place.size.x - h - inset - 84.0, h), color, fs, 1, HORIZONTAL_ALIGNMENT_LEFT)
	if int(entry.count) > 1:
		_words(rid, "×%d" % int(entry.count), Rect2(place.end.x - 78.0, y, 62.0, h), look.accent, fs, 1, HORIZONTAL_ALIGNMENT_RIGHT)
	if _picked():
		var tip := Vector2(place.position.x - 6.0, place.get_center().y + lift.y)
		MDSMenuArt.fill(rid, PackedVector2Array([tip + Vector2(-5, -7), tip + Vector2(5, 0), tip + Vector2(-5, 7)]), look.focus)

## Standing on its shelf, its shadow behind it.
func _draw_standing(rid: RID, r: Rect2) -> void:
	var names := 38.0 if look.show_names else 0.0
	var foot := r.end.y - names - 14.0
	var side := minf(r.size.x * 0.66, foot - r.position.y - 6.0)
	var at := Vector2(r.get_center().x, foot - side * 0.44 - 5.0 * _on)
	if _picked() or is_hovered():
		# A niche lit behind it.
		var niche := Rect2(r.position + Vector2(5, 1), Vector2(r.size.x - 10.0, foot - r.position.y + 1.0))
		var b := look.slot_box(_picked())
		b.lift = 0.0
		b.depth = 0.0
		if not _picked():
			b.fill = Color(look.slot, 0.5)
		b.draw(rid, niche)
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D(0.0, Vector2(side * 0.10, 4)))
	MDSMenuArt.dot(rid, Vector2(at.x, foot - 3.0), side * 0.30, Color(0, 0, 0, 0.0))
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D(Vector2(1, 0), Vector2(0, 0.22), Vector2(at.x + side * 0.08, foot - 1.0)))
	for i in 3:
		MDSMenuArt.dot(rid, Vector2.ZERO, side * (0.46 - i * 0.07), Color(0, 0, 0, 0.16))
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)
	_picture(rid, at, side * (1.0 + 0.08 * _on))
	_count(rid, Vector2(minf(r.end.x - 4.0, at.x + side * 0.72), foot - 1.0))
	if look.show_names:
		_words(rid, entry.name, Rect2(r.position.x + 2.0, foot + 13.0 + look.depth, r.size.x - 4.0, names), look.text if _picked() else look.text_dim, name_size(), 2)

func _draw_card(rid: RID, r: Rect2) -> void:
	var tilt := (MDSMenuArt.rand01(index * 7 + 2) - 0.5) * 0.10 * (1.0 - _on)
	var k := 1.0 + 0.05 * _on
	var mid := r.get_center()
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D(tilt, Vector2(k, k), 0.0, mid))
	var place := Rect2(-r.size * 0.5, r.size).grow(-9.0)
	var b := look.slot_box(_picked())
	b.shadow = Color(0, 0, 0, look.shadow * 0.28)
	b.shadow_size = 6.0
	b.shadow_offset = Vector2(2, 5 + 4.0 * _on)
	b.lift = 0.0
	b.draw(rid, place)
	# A picture window in the card, tinted by the item's kind.
	var window := Rect2(place.position + Vector2(9, 9), Vector2(place.size.x - 18.0, place.size.y * 0.58))
	var tone := item_colors(entry, look)[0]
	var pts := MDSMenuArt.frame_points(look.button_frame, window, minf(look.corner * 0.7, 10.0))
	MDSMenuArt.fill(rid, pts, tone.lerp(look.slot, 0.62), tone.lerp(look.slot, 0.36), true)
	MDSMenuArt.line(rid, pts, Color(look.slot_line, 0.5), 1.0)
	_picture(rid, window.get_center(), minf(window.size.x, window.size.y) * 0.80)
	_count(rid, window.end + Vector2(5, 5))
	_words(rid, entry.name, Rect2(place.position.x + 5.0, window.end.y + 7.0, place.size.x - 10.0, 50), look.text, name_size(), 2)
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)
