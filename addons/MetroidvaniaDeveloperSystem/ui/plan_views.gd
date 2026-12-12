@tool
class_name MDSPlanViews
extends RefCounted
## The two pictures the generate dialogs show before Generate ([MDSDungeonGenerateDialog],
## [MDSWorldGenerateDialog]): the rooms the generator would lay out, colored by what each is in
## the plan, with their doors, and the plan's graph. Both draw from a view
## ({rooms, doors, area_colors}, see [method from_dungeon_preview] and
## [method MDSWorldGenerator.preview]) onto any [Control] in its [signal CanvasItem.draw].
##
## A view's rooms: [{cells (paint cells), kind, grants, area (index into area_colors), node (plan
## node id), id (room id, or ""), optional}]; its doors: [{a, b (indices into rooms), requires,
## one_way}].

## Room fills and plan dots by plan node kind.
const KIND_COLORS := {
	"start": Color(0.25, 0.62, 0.32), "save": Color(0.22, 0.42, 0.85), "boss": Color(0.8, 0.18, 0.2),
	"hub": Color(0.2, 0.55, 0.6), "item": Color(0.85, 0.7, 0.2), "reward": Color(0.85, 0.7, 0.2),
	"secret": Color(0.6, 0.4, 0.75), "": Color(0.36, 0.38, 0.45),
}
## Doors and links: open, locked, one way.
const DOOR_OPEN := Color(0.85, 0.85, 0.9)
const DOOR_LOCKED := Color(1.0, 0.62, 0.15)
const DOOR_ONE_WAY := Color(0.95, 0.4, 0.85)
const BACKGROUND := Color(0.07, 0.07, 0.09)
const SELECTED := Color(1.0, 1.0, 1.0)
const DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

## The view of a dungeon preview ([method MDSDungeonGenerator.preview]: {rooms, assign, plan})
## in one area of color [param color].
static func from_dungeon_preview(preview: Dictionary, color: Color) -> Dictionary:
	var view := {"rooms": [], "doors": [], "area_colors": [color]}
	if preview.is_empty():
		return view
	var plan: MDSProgressionGraph = preview.plan
	var assign: Dictionary = preview.assign
	var index_of: Dictionary = {} ## preview room index -> view room index
	for id: String in plan.get_node_ids():
		if not assign.has(id):
			continue
		var node := plan.get_node(id)
		index_of[assign[id]] = view.rooms.size()
		view.rooms.append({"cells": preview.rooms[assign[id]], "kind": str(node.kind), "grants": node.grants,
			"area": 0, "node": id, "id": "", "optional": node.get("optional", false)})
	for e: Dictionary in plan.edges:
		if assign.has(e.a) and assign.has(e.b):
			view.doors.append({"a": index_of[assign[e.a]], "b": index_of[assign[e.b]], "requires": e.requires, "one_way": e.one_way})
	return view

## What a room or plan place is called on the pictures: "Start", "Boss", or what it grants.
static func label_of(kind: String, grants: Array) -> String:
	if kind == "boss":
		return "Boss"
	if kind == "start":
		return "Start"
	if not grants.is_empty():
		return MDSDungeonGenerator.requirement_label(str(grants[0]))
	return ""

## A room's or plan place's color: by what it is, and [param area_color] (darkened) for plain ones.
static func kind_color(kind: String, grants: Array, area_color: Color) -> Color:
	if not grants.is_empty() and kind not in ["start", "save", "boss"]:
		return KIND_COLORS.item
	if KIND_COLORS.has(kind) and kind != "":
		return KIND_COLORS[kind]
	return area_color.darkened(0.25) if area_color.a > 0.0 else KIND_COLORS[""]

## How the rooms of [param view] fit a picture of [param size]: {lo (paint cell at the corner),
## k (px per cell), offset}. With [param focus] (an area index), only that area's rooms are fitted.
static func fit(view: Dictionary, size: Vector2, focus := -1) -> Dictionary:
	var lo := Vector2i(2147483647, 2147483647)
	var hi := -lo
	for r: Dictionary in view.get("rooms", []):
		if focus >= 0 and int(r.area) != focus:
			continue
		for c: Vector2i in r.cells:
			lo = lo.min(c)
			hi = hi.max(c)
	if hi.x < lo.x:
		return {}
	var span := Vector2(hi - lo + Vector2i.ONE)
	var k := maxf(0.01, minf((size.x - 16.0) / span.x, (size.y - 16.0) / span.y))
	return {"lo": lo, "k": k, "offset": (size - span * k) / 2.0}

## The room of [param view] under [param point] of a picture of [param size] (fitted as
## [method fit] with [param focus]); -1 where there is none.
static func room_at(view: Dictionary, size: Vector2, point: Vector2, focus := -1) -> int:
	var f := fit(view, size, focus)
	if f.is_empty():
		return -1
	var cell: Vector2i = Vector2i(((point - f.offset) / f.k).floor()) + f.lo
	var rooms: Array = view.get("rooms", [])
	for i in rooms.size():
		if rooms[i].cells.has(cell):
			return i
	return -1

## Draws the rooms of [param view] on [param canvas]: a fill per cell colored by what the room is,
## walls between rooms, a dot on each door (orange locked, pink one way) and labels (Start, Boss,
## what a room grants). With [param focus] (an area index) the picture is fitted to that area and
## the others are drawn faded; [param selected] (a room index) is outlined.
static func draw_rooms(canvas: Control, view: Dictionary, focus := -1, selected := -1) -> void:
	var area := Rect2(Vector2.ZERO, canvas.size)
	canvas.draw_rect(area, BACKGROUND)
	var rooms: Array = view.get("rooms", [])
	if rooms.is_empty():
		return
	var f := fit(view, canvas.size, focus)
	if f.is_empty():
		return
	var k: float = f.k
	var lo: Vector2i = f.lo
	var offset: Vector2 = f.offset
	var colors: Array = view.get("area_colors", [])
	var room_at_cell: Dictionary = {}
	for i in rooms.size():
		for c: Vector2i in rooms[i].cells:
			room_at_cell[c] = i
	var to_screen := func(c: Vector2) -> Vector2: return offset + (c - Vector2(lo)) * k
	var faded := func(i: int) -> bool: return focus >= 0 and int(rooms[i].area) != focus
	for c: Vector2i in room_at_cell:
		var i: int = room_at_cell[c]
		var r: Dictionary = rooms[i]
		var color: Color = colors[int(r.area)] if int(r.area) < colors.size() else Color.TRANSPARENT
		var fill := kind_color(r.kind, r.grants, color)
		if faded.call(i):
			fill = fill.lerp(BACKGROUND, 0.7)
		canvas.draw_rect(Rect2(to_screen.call(Vector2(c)), Vector2(k, k)), fill)
	var wall := Color(0.05, 0.05, 0.07)
	var width := maxf(1.0, k * 0.12)
	for c: Vector2i in room_at_cell:
		var p: Vector2 = to_screen.call(Vector2(c))
		for d in DIRS:
			if room_at_cell.get(c + d, -1) == room_at_cell[c]:
				continue
			var ends := _cell_side(p, d, k)
			canvas.draw_line(ends[0], ends[1], wall, width)
	for e: Dictionary in view.get("doors", []):
		var spot := door_spot(rooms, room_at_cell, int(e.a), int(e.b))
		if spot == Vector2.INF:
			continue
		var locked := not (e.requires as Array).is_empty()
		var color := DOOR_ONE_WAY if e.one_way else (DOOR_LOCKED if locked else DOOR_OPEN)
		if faded.call(int(e.a)) and faded.call(int(e.b)):
			color = color.lerp(BACKGROUND, 0.7)
		var radius := maxf(2.0, k * (0.4 if locked or e.one_way else 0.28))
		canvas.draw_circle(to_screen.call(spot), radius, color)
	if selected >= 0 and selected < rooms.size():
		for c: Vector2i in rooms[selected].cells:
			var p: Vector2 = to_screen.call(Vector2(c))
			for d in DIRS:
				if room_at_cell.get(c + d, -1) != selected:
					var ends := _cell_side(p, d, k)
					canvas.draw_line(ends[0], ends[1], SELECTED, maxf(2.0, k * 0.2))
	var font := canvas.get_theme_default_font()
	var font_size := int(clampf(k * 1.1, 9.0, 13.0) * MDSUi.editor_scale())
	for i in rooms.size():
		if faded.call(i):
			continue
		var text := label_of(rooms[i].kind, rooms[i].grants)
		if text.is_empty():
			continue
		var at_p: Vector2 = to_screen.call(room_center(rooms[i].cells))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		# Kept inside the picture, so a label on an edge room isn't cut off.
		var pos := Vector2(clampf(at_p.x - w / 2.0, 3.0, maxf(3.0, area.size.x - w - 3.0)), at_p.y + font_size * 0.35)
		canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.85))
		canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

static func _cell_side(p: Vector2, d: Vector2i, k: float) -> Array:
	if d == Vector2i.LEFT:
		return [p, p + Vector2(0, k)]
	if d == Vector2i.RIGHT:
		return [p + Vector2(k, 0), p + Vector2(k, k)]
	if d == Vector2i.UP:
		return [p, p + Vector2(k, 0)]
	return [p + Vector2(0, k), p + Vector2(k, k)]

## Where the door between rooms [param a] and [param b] is drawn (in cells): on the wall they
## share nearest the middle between them; INF when they don't touch.
static func door_spot(rooms: Array, room_at_cell: Dictionary, a: int, b: int) -> Vector2:
	var spot := Vector2.INF
	var best := INF
	var mid := (room_center(rooms[a].cells) + room_center(rooms[b].cells)) / 2.0
	for c: Vector2i in rooms[a].cells:
		for d in DIRS:
			if room_at_cell.get(c + d, -1) == b:
				var here := Vector2(c) + Vector2(0.5, 0.5) + Vector2(d) * 0.5
				var dist := here.distance_squared_to(mid)
				if dist < best:
					best = dist
					spot = here
	return spot

static func room_center(cells: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for c: Vector2i in cells:
		sum += Vector2(c) + Vector2(0.5, 0.5)
	return sum / maxf(1.0, cells.size())

## Where each place of [param plan] goes in [param area]: columns by hops from the start, left to
## right; in each column the places are sorted by where their neighbours in the column before sit,
## so fewer links cross.
static func graph_positions(plan: MDSProgressionGraph, area: Rect2) -> Dictionary:
	var dist := plan.distances([plan.start])
	var columns: Dictionary = {}
	var deepest := 0
	for id in plan.get_node_ids():
		var d: int = dist.get(id, 0)
		deepest = maxi(deepest, d)
		if not columns.has(d):
			columns[d] = []
		columns[d].append(id)
	var row: Dictionary = {} ## id -> 0..1 down its column
	var pos: Dictionary = {}
	var margin := Vector2(22, 18) * MDSUi.editor_scale()
	var inner := area.grow_individual(-margin.x, -margin.y, -margin.x, -margin.y)
	for d in deepest + 1:
		var ids: Array = columns.get(d, [])
		var key: Dictionary = {}
		for id: String in ids:
			var sum := 0.0
			var n := 0
			for nb: Dictionary in plan.neighbors(id):
				if row.has(nb.to) and dist.get(nb.to, 0) < d:
					sum += row[nb.to]
					n += 1
			key[id] = sum / n if n > 0 else 0.5
		ids.sort_custom(func(a: String, b: String) -> bool: return key[a] < key[b] if key[a] != key[b] else a < b)
		for i in ids.size():
			row[ids[i]] = (i + 0.5) / ids.size()
			var x := inner.position.x + (inner.size.x * d / maxf(1.0, deepest))
			pos[ids[i]] = Vector2(x, inner.position.y + inner.size.y * row[ids[i]])
	return pos

## The place of [param plan] under [param point] of a picture of [param size] ("" where none).
static func node_at(plan: MDSProgressionGraph, size: Vector2, point: Vector2) -> String:
	if not plan or plan.nodes.is_empty():
		return ""
	var pos := graph_positions(plan, Rect2(Vector2.ZERO, size))
	var r := _dot_radius(plan, size) + 3.0
	var best := ""
	var best_d := r * r
	for id: String in pos:
		var d: float = (pos[id] as Vector2).distance_squared_to(point)
		if d <= best_d:
			best_d = d
			best = id
	return best

static func _dot_radius(plan: MDSProgressionGraph, size: Vector2) -> float:
	return clampf(minf(size.x, size.y) / (3.0 * sqrt(float(plan.nodes.size()))), 4.0, 11.0) * MDSUi.editor_scale()

## Draws [param plan]'s graph on [param canvas]: a dot per place colored by what it is (plain ones
## in [param color_of] (node id -> Color, the area's color) or [param color]), hollow when
## optional; links orange where locked (named where there is room), pink with an arrow one way.
## [param selected] (a node id) is ringed.
static func draw_graph(canvas: Control, plan: MDSProgressionGraph, color: Color, color_of: Dictionary = {}, selected := "") -> void:
	var area := Rect2(Vector2.ZERO, canvas.size)
	canvas.draw_rect(area, BACKGROUND)
	if not plan or plan.nodes.is_empty():
		return
	var pos := graph_positions(plan, area)
	var font := canvas.get_theme_default_font()
	var font_size := int(10 * MDSUi.editor_scale())
	var r := _dot_radius(plan, canvas.size)
	# Labels: the places' names claim their spot first; a lock's name goes on its link only
	# where it overlaps nothing already named, so the graph stays readable.
	var taken: Array[Rect2] = []
	var labels: Array = [] ## [position, text, color]
	var place := func(p: Vector2, text: String, text_color: Color, must: bool) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at_p := Vector2(clampf(p.x - w / 2.0, 2.0, maxf(2.0, area.size.x - w - 2.0)), p.y)
		var box := Rect2(at_p + Vector2(-1, -font_size), Vector2(w + 2, font_size + 3))
		for t in taken:
			if t.intersects(box) and not must:
				return
		taken.append(box)
		labels.append([at_p, text, text_color])
	for id: String in pos:
		taken.append(Rect2(pos[id] - Vector2(r, r), Vector2(r, r) * 2.0))
	for id: String in pos:
		var node := plan.get_node(id)
		var text := label_of(str(node.kind), node.grants)
		if not text.is_empty():
			place.call(pos[id] + Vector2(0, r + font_size), text, Color.WHITE, true)
	for e: Dictionary in plan.edges:
		var a: Vector2 = pos[e.a]
		var b: Vector2 = pos[e.b]
		var locked: bool = not e.requires.is_empty()
		var link := DOOR_ONE_WAY if e.one_way else (DOOR_LOCKED if locked else Color(0.6, 0.62, 0.68))
		canvas.draw_line(a, b, link, 2.0 if locked or e.one_way else 1.2, true)
		if e.one_way and a.distance_to(b) > r * 2.5:
			var dir := (b - a).normalized()
			var tip := b - dir * r
			var side := dir.orthogonal() * r * 0.6
			canvas.draw_colored_polygon(PackedVector2Array([tip, tip - dir * r * 1.2 + side, tip - dir * r * 1.2 - side]), link)
		if locked:
			place.call((a + b) / 2.0 + Vector2(0, -3), MDSDungeonGenerator.requirement_label(str(e.requires[0])), DOOR_LOCKED.lightened(0.3), false)
	for id: String in pos:
		var node := plan.get_node(id)
		canvas.draw_circle(pos[id], r, kind_color(str(node.kind), node.grants, color_of.get(id, color)))
		canvas.draw_arc(pos[id], r, 0.0, TAU, 24, Color(0.02, 0.02, 0.03), 1.5, true)
		if node.get("optional", false):
			canvas.draw_circle(pos[id], r * 0.45, BACKGROUND)
		if id == selected:
			canvas.draw_arc(pos[id], r + 3.0, 0.0, TAU, 28, SELECTED, 2.0, true)
	for l: Array in labels:
		canvas.draw_string_outline(font, l[0], l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.9))
		canvas.draw_string(font, l[0], l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, l[2])
