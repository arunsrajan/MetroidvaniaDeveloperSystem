@tool
class_name MDSMenuItems
extends Control
## The items of a themed inventory, placed as [member MDSMenuTheme.layout] says ([MDSMenuInventory]
## puts it in a scroll box, and the details beside it).

const Kind := MDSMenuTheme.Layout
## How far one item is turned from the next in an orbit, and how many show each side of the picked.
const ORBIT_STEP := TAU / 11.0
const REACH := 5

var look: MDSMenuTheme
var slots: Array[MDSMenuSlot] = []
var _blank: Array[MDSMenuSlot] = []
var _heads: Array[Dictionary] = [] ## headings: {text, at, width}
var _shelves: Array[Dictionary] = [] ## {rect, text}
var _at := 0.0 ## the item in front of a carousel or an orbit, as it turns
var _to := 0.0
var _placed_width := -1.0

static func turns(theme_data: MDSMenuTheme) -> bool:
	return theme_data.layout in [Kind.CAROUSEL, Kind.ORBIT]

func setup(theme_data: MDSMenuTheme, entries: Array[Dictionary]) -> void:
	look = theme_data
	for s in slots + _blank:
		remove_child(s)
		s.queue_free()
	slots.clear()
	_blank.clear()
	for e in entries:
		var s := MDSMenuSlot.new()
		s.setup(e, look, slots.size())
		slots.append(s)
		add_child(s)
		if turns(look):
			s.focus_entered.connect(_turn_to.bind(s.index))
	if turns(look):
		_link()
	_at = clampf(_at, 0.0, maxf(0.0, slots.size() - 1.0))
	_to = _at
	_placed_width = -1.0
	_place()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place()

func _slot(i: int) -> MDSMenuSlot:
	return slots[i]

## Left and right go along the line, up and down to another category.
func _link() -> void:
	for i in slots.size():
		var s := slots[i]
		s.focus_neighbor_left = s.get_path_to(slots[maxi(0, i - 1)])
		s.focus_neighbor_right = s.get_path_to(slots[mini(slots.size() - 1, i + 1)])
		var cat: int = s.entry.category
		var before := i
		while before > 0 and int(slots[before].entry.category) == cat:
			before -= 1
		if int(slots[before].entry.category) != cat:
			while before > 0 and int(slots[before - 1].entry.category) == int(slots[before].entry.category):
				before -= 1
			s.focus_neighbor_top = s.get_path_to(slots[before])
		var after := i
		while after < slots.size() - 1 and int(slots[after].entry.category) == cat:
			after += 1
		if int(slots[after].entry.category) != cat:
			s.focus_neighbor_bottom = s.get_path_to(slots[after])

func _turn_to(i: int) -> void:
	_to = i
	set_process(true)

func _process(delta: float) -> void:
	if not look or not turns(look):
		set_process(false)
		return
	_at = lerpf(_at, _to, 1.0 - exp(-delta * 11.0))
	if absf(_at - _to) < 0.004:
		_at = _to
		set_process(false)
	_place()

func _place() -> void:
	if not look or size.x < 40.0:
		return
	_heads.clear()
	_shelves.clear()
	var height := 0.0
	match look.layout:
		Kind.CAROUSEL: _place_carousel()
		Kind.ORBIT: _place_orbit()
		Kind.HONEYCOMB: height = _place_honeycomb()
		Kind.CARDS: height = _place_cards()
		_: height = _place_groups()
	if not turns(look) and absf(custom_minimum_size.y - height) > 0.5:
		custom_minimum_size.y = height
	queue_redraw()

func _head_height() -> float:
	return look.get_title_font().get_height(MDSGameplayUi.font(look.title_size)) + 10.0

func _set_blanks(n: int) -> void:
	while _blank.size() < n:
		var s := MDSMenuSlot.new()
		s.setup({}, look, 0)
		_blank.append(s)
		add_child(s)
	for i in _blank.size():
		_blank[i].visible = i < n

## Lists, grids and shelves: a heading, then the category's items.
func _place_groups() -> float:
	var y := 0.0
	var i := 0
	var blanks: Array[Rect2] = []
	var cell := Vector2(size.x, maxf(46.0, MDSGameplayUi.font(look.body_size) + 24.0))
	var columns := 1
	var gap := Vector2(0, 2 + look.depth * 0.5)
	var is_shelf := look.layout == Kind.SHELVES
	if look.layout != Kind.LIST:
		cell = look.slot_size + Vector2(0, 40.0 + look.depth * 0.5 if look.show_names else 0.0)
		gap = Vector2(10, 8)
		if look.show_names:
			cell.x = maxf(cell.x, 88.0 * MDSOptions.text_scale())
		columns = maxi(1, int((size.x + gap.x) / (cell.x + gap.x)))
		if is_shelf:
			cell.y += 14.0
			gap = Vector2(6, 10)
			columns = maxi(1, int((size.x - 24.0 + gap.x) / (cell.x + gap.x)))
	while i < slots.size():
		var cat := int(slots[i].entry.category)
		var n := 0
		while i + n < slots.size() and int(slots[i + n].entry.category) == cat:
			n += 1
		_heads.append({"text": slots[i].entry.category_name, "at": Vector2(0, y), "width": size.x})
		y += _head_height()
		var rows := ceili(float(n) / columns)
		for k in n:
			var s := slots[i + k]
			s.position = Vector2(12.0 if is_shelf else 0.0, y) + Vector2(k % columns, k / columns) * (cell + gap)
			s.size = cell
		if look.empty_places and look.layout == Kind.GRID:
			for k in range(n, rows * columns):
				blanks.append(Rect2(Vector2(k % columns, k / columns) * (cell + gap) + Vector2(0, y), cell))
		if is_shelf:
			for row in rows:
				var foot := y + row * (cell.y + gap.y) + cell.y - (38.0 if look.show_names else 0.0) - 14.0
				_shelves.append({"rect": Rect2(0, foot, size.x, 11.0)})
		y += rows * (cell.y + gap.y) + 8.0
		i += n
	_set_blanks(blanks.size())
	for k in blanks.size():
		_blank[k].position = blanks[k].position
		_blank[k].size = blanks[k].size
	return y

func _place_honeycomb() -> float:
	var cell := look.slot_size
	var step := Vector2(cell.x + 6.0, cell.y * 0.88)
	var columns := maxi(2, int((size.x - cell.x * 0.5) / step.x))
	var left := (size.x - (columns + 0.5) * step.x) * 0.5
	var total := slots.size()
	if look.empty_places:
		total = maxi(ceili(float(total) / columns), int(get_parent_area_size().y / step.y)) * columns
	_set_blanks(total - slots.size())
	for k in total:
		var s := slots[k] if k < slots.size() else _blank[k - slots.size()]
		var row := k / columns
		s.position = Vector2(left + (k % columns) * step.x + (step.x * 0.5 if row % 2 == 1 else 0.0), row * step.y)
		s.size = cell
	return ceili(float(total) / columns) * step.y + cell.y * 0.14

func _place_cards() -> float:
	var cell := look.slot_size
	var columns := maxi(1, int(size.x / cell.x))
	var left := (size.x - columns * cell.x) * 0.5
	for k in slots.size():
		slots[k].position = Vector2(left + (k % columns) * cell.x, (k / columns) * (cell.y + 2.0) + 4.0)
		slots[k].size = cell
	return ceili(float(slots.size()) / columns) * (cell.y + 2.0) + 12.0

func _place_carousel() -> void:
	var cell := look.slot_size
	var mid := Vector2(size.x * 0.5, size.y * 0.56)
	for i in slots.size():
		var s := slots[i]
		var d := i - _at
		var far := absf(d)
		s.visible = far < REACH + 0.6
		var k := 1.0 / (1.0 + 0.30 * far)
		s.near = k
		s.size = cell
		s.pivot_offset = cell * 0.5
		s.scale = Vector2(k, k)
		var x := signf(d) * (1.0 - exp(-far * 0.30)) / 0.30 * cell.x * 1.13
		s.position = mid + Vector2(x, 0.22 * cell.y * (1.0 - k) * -1.0) - cell * 0.5
		s.z_index = 10 - int(far * 2.0)
		s.modulate = Color(1, 1, 1, clampf(1.25 - far * 0.20, 0.0, 1.0))

func _ring() -> Array:
	return [Vector2(size.x * 0.5, size.y * 0.63), Vector2(minf(size.x * 0.40, 420.0), minf(size.y * 0.24, 120.0))]

func _place_orbit() -> void:
	var cell := look.slot_size
	var ring := _ring()
	for i in slots.size():
		var s := slots[i]
		var d := i - _at
		s.visible = absf(d) < REACH + 0.5
		var a := clampf(d, -REACH - 0.5, REACH + 0.5) * ORBIT_STEP
		var front := (cos(a) + 1.0) * 0.5
		var k := lerpf(0.46, 1.12, front)
		s.near = front
		s.size = cell
		s.pivot_offset = cell * 0.5
		s.scale = Vector2(k, k)
		# Its foot on the ring.
		s.position = (ring[0] as Vector2) + Vector2(sin(a), cos(a)) * (ring[1] as Vector2) - Vector2(0, cell.y * 0.40 * k) - cell * 0.5
		s.z_index = int(front * 10.0)
		s.modulate = Color(1, 1, 1, lerpf(0.42, 1.0, front) * clampf((REACH + 0.5 - absf(d)) * 2.0, 0.0, 1.0))

func _draw() -> void:
	if not look:
		return
	var rid := get_canvas_item()
	for h in _heads:
		_draw_head(rid, h.text, h.at, h.width)
	for shelf in _shelves:
		_draw_shelf(rid, shelf.rect)
	if look.layout == Kind.ORBIT:
		var ring := _ring()
		for k in 2:
			var pts := MDSMenuArt._disc((ring[0] as Vector2) + Vector2(0, k * 10.0), (ring[1] as Vector2) * (1.06 - 0.03 * k), 72)
			if k == 0:
				MDSMenuArt.fill(rid, pts, Color(look.accent, 0.05))
			MDSMenuArt.line(rid, pts, Color(look.accent, 0.50 - 0.28 * k), 2.0 - k)
		for i in 44:
			var a := (i + _at * 4.0) * TAU / 44.0
			var p := (ring[0] as Vector2) + Vector2(sin(a), cos(a)) * (ring[1] as Vector2) * 1.06
			var q := (ring[0] as Vector2) + Vector2(sin(a), cos(a)) * (ring[1] as Vector2) * (1.0 if i % 4 else 0.95)
			MDSMenuArt.stroke(rid, PackedVector2Array([p, q]), Color(look.accent, 0.20 + 0.30 * (cos(a) + 1.0) * 0.5), 1.4)
	if turns(look) and not slots.is_empty():
		var i := clampi(roundi(_at), 0, slots.size() - 1)
		_draw_head(rid, slots[i].entry.category_name, Vector2(0, 0), size.x, true)
	if look.layout == Kind.CAROUSEL:
		_draw_shelf(rid, Rect2(0, size.y * 0.56 + look.slot_size.y * 0.5 + 8.0, size.x, 12.0))

func _draw_head(rid: RID, words: String, at: Vector2, width: float, centered := false) -> void:
	var font := look.get_title_font()
	var fs := MDSGameplayUi.font(look.title_size)
	var text := look.heading(MDSGameText.t(words))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := at.x + (width - w) * 0.5 if centered else at.x + 2.0
	font.draw_string(rid, Vector2(x, at.y + font.get_ascent(fs) + 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, look.accent)
	var y := at.y + 2.0 + font.get_height(fs) * 0.55
	var rule := Color(look.accent, 0.42)
	for k in ([0, 1] if centered else [1]):
		var from := x + w + 12.0 if k == 1 else at.x + width * 0.22
		var to := (at.x + width * (0.78 if centered else 1.0) - 4.0) if k == 1 else x - 12.0
		if to - from < 12.0:
			continue
		match look.pictures:
			MDSMenuArt.IconLook.PIXEL:
				for i in int((to - from) / 9.0):
					RenderingServer.canvas_item_add_rect(rid, Rect2(roundf(from + i * 9.0), roundf(y), 3, 3), rule)
			_:
				MDSMenuArt.stroke(rid, PackedVector2Array([Vector2(from, y), Vector2(to, y)]), rule, 1.4)
				var tip := Vector2(from if k == 1 else to, y)
				MDSMenuArt.fill(rid, PackedVector2Array([tip + Vector2(0, -3.5), tip + Vector2(3.5, 0), tip + Vector2(0, 3.5), tip + Vector2(-3.5, 0)]), look.accent)

## A plank seen a little from above: its top, its edge and the shadow under it.
func _draw_shelf(rid: RID, r: Rect2) -> void:
	var lean := 12.0
	var top := PackedVector2Array([Vector2(r.position.x + lean, r.position.y - 7.0), Vector2(r.end.x - lean, r.position.y - 7.0), Vector2(r.end.x, r.position.y + 4.0), Vector2(r.position.x, r.position.y + 4.0)])
	var thick := maxf(6.0, look.depth)
	var wood := Color(look.slot.lerp(look.line, 0.45), 1.0)
	RenderingServer.canvas_item_add_polygon(rid, PackedVector2Array([Vector2(r.position.x + 4, r.position.y + 4 + thick), Vector2(r.end.x - 4, r.position.y + 4 + thick), Vector2(r.end.x - 16, r.position.y + 18 + thick), Vector2(r.position.x + 16, r.position.y + 18 + thick)]), PackedColorArray([Color(0, 0, 0, look.shadow * 0.55), Color(0, 0, 0, look.shadow * 0.55), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	MDSMenuArt.fill(rid, top, wood.darkened(0.12), wood.lightened(0.10), true)
	MDSMenuArt.fill(rid, PackedVector2Array([top[3], top[2], top[2] + Vector2(0, thick), top[3] + Vector2(0, thick)]), wood.darkened(0.22), wood.darkened(0.46), true)
	MDSMenuArt.stroke(rid, PackedVector2Array([top[3], top[2]]), wood.lightened(0.40), 1.5)
