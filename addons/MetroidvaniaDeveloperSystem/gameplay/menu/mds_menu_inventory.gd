@tool
class_name MDSMenuInventory
extends BoxContainer
## The Inventory tab in a menu theme ([MDSInventoryScreen] shows it when its menu has one, and the
## editor's preview does): the items, laid out as [member MDSMenuTheme.layout] says, and the picked
## one's picture, name and description beside or under them.

## Accept on an item that can be used.
signal use_requested(id: String)

var look: MDSMenuTheme
var items: MDSMenuItems
var _scroll: ScrollContainer
var _details: PanelContainer
var _picture: Control
var _name: Label
var _kind: Label
var _words: Label
var _hint: Label
var _nothing: Label
var _shown: Dictionary = {}

func setup(theme_data: MDSMenuTheme) -> void:
	look = theme_data
	for c in get_children():
		remove_child(c)
		c.queue_free()
	vertical = look.details == MDSMenuTheme.Details.BOTTOM
	add_theme_constant_override(&"separation", 18)
	items = MDSMenuItems.new()
	items.look = look
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var holder: Control = items
	_scroll = null
	if not MDSMenuItems.turns(look):
		_scroll = ScrollContainer.new()
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_scroll.follow_focus = true
		_scroll.add_child(items)
		holder = _scroll
	else:
		holder.clip_contents = true
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var beside := _make_details()
	if look.details == MDSMenuTheme.Details.LEFT:
		add_child(beside)
		add_child(holder)
	else:
		add_child(holder)
		add_child(beside)

func _make_details() -> Control:
	_details = PanelContainer.new()
	var b := look._box(look.button_frame, Color(look.slot.lerp(look.panel, 0.35), 0.72), look.slot_line, maxf(1.0, look.line_width * 0.6), Vector2(20, 16), minf(look.corner, 16.0))
	b.depth = look.depth * 0.6
	b.side = look.depth_color
	_details.add_theme_stylebox_override(&"panel", b)
	var low := look.details == MDSMenuTheme.Details.BOTTOM
	var box := BoxContainer.new()
	box.vertical = not low
	box.add_theme_constant_override(&"separation", 18 if low else 12)
	_details.add_child(box)
	_picture = Control.new()
	_picture.custom_minimum_size = Vector2(118, 104) if low else Vector2(0, 204)
	_picture.draw.connect(_draw_picture)
	box.add_child(_picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 5)
	box.add_child(column)
	_name = _label(column, look.get_title_font(), look.title_size + 4, look.accent)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_kind = _label(column, look.get_body_font(), look.body_size - 3, look.text_dim)
	_words = _label(column, look.get_body_font(), look.body_size, look.text)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hint = _label(column, look.get_body_font(), look.body_size - 2, look.accent)
	if not low:
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_details.custom_minimum_size = Vector2(318, 0)
	else:
		_details.custom_minimum_size = Vector2(0, 150)
	return _details

func _label(parent: Node, font: Font, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", MDSGameplayUi.font(fs))
	l.add_theme_color_override(&"font_color", color)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(l)
	return l

## Lists [param entries] ({id, name, count, category, category_name, description, icon, usable}),
## a category after the other.
func show_entries(entries: Array[Dictionary]) -> void:
	items.setup(look, entries)
	for s in items.slots:
		s.focus_entered.connect(_show.bind(s.entry))
		s.pressed.connect(func() -> void:
			if s.entry.get("usable", false):
				use_requested.emit(s.entry.id))
	if _nothing:
		_nothing.queue_free()
		_nothing = null
	if entries.is_empty():
		_nothing = _label(items, look.get_body_font(), look.body_size, look.text_dim)
		_nothing.text = MDSGameText.t("Nothing yet.")
		_nothing.position = Vector2(6, 6)
	_details.modulate = Color.WHITE if not entries.is_empty() else Color(1, 1, 1, 0.35)
	_show(entries[0] if not entries.is_empty() else {})

func _show(entry: Dictionary) -> void:
	_shown = entry
	# The entry's name and description come translated ([method MDSInventoryScreen.get_entries]).
	_name.text = look.heading(str(entry.get("name", ""))) # l10n: skip
	var kind := MDSGameText.t(str(entry.get("category_name", ""))) # l10n: skip
	_kind.text = kind + ("   ×%d" % int(entry.count) if int(entry.get("count", 1)) > 1 else "") # l10n: skip
	_words.text = str(entry.get("description", "")) # l10n: skip
	_hint.text = MDSGameText.t("Accept: use")
	_hint.visible = entry.get("usable", false)
	_picture.queue_redraw()

func _draw_picture() -> void:
	if _shown.is_empty():
		return
	var rid := _picture.get_canvas_item()
	var side := minf(_picture.size.y - 14.0 - look.depth, _picture.size.x - 10.0)
	var at := Vector2(_picture.size.x * 0.5, 4.0 + side * 0.5)
	var b := look.slot_box()
	b.border = look.line
	b.inner_gap = 5.0 if look.double_line else 0.0
	b.inner = Color(look.line, look.line.a * 0.5)
	b.depth = look.depth * 0.8
	b.draw(rid, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)))
	var low := side * (0.08 if look.slot_frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME] else 0.0)
	MDSMenuSlot.paint_item(rid, _shown, look, at + Vector2(0, low), side * 0.60)

## The item buttons listed.
func get_buttons() -> Array[Button]:
	var out: Array[Button] = []
	if items:
		out.assign(items.slots)
	return out
