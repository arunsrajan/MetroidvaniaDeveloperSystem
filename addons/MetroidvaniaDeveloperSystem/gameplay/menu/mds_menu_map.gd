@tool
class_name MDSMenuMap
extends RefCounted
## Draws an [MDSWorldMapView]'s map the way its menu theme says ([member MDSWorldMapView.menu_theme]):
## the rooms in one of [enum MDSMenuTheme.Rooms], doorways, the areas' names, benches, items,
## markers and the player. What shows, and where, is the map view's own business: this only draws it.

const FADE := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/menu/mds_menu_map.gdshader")
const _GAPS := {MDSMenuTheme.Rooms.GROWN: 2.5, MDSMenuTheme.Rooms.PAPER: 2.5, MDSMenuTheme.Rooms.PLATES: 3.0, MDSMenuTheme.Rooms.CRYSTAL: 2.5, MDSMenuTheme.Rooms.HOLOGRAM: 3.0, MDSMenuTheme.Rooms.RELIEF: 2.0, MDSMenuTheme.Rooms.PIXEL: 0.0}

static var _panes: Dictionary = {} ## a room's panes of glass, in world px
static var _textures: Dictionary = {}

var view: MDSWorldMapView
var theme: MDSMenuTheme
var rid: RID
var world: MDSWorld
var shown: Array[String]
var offset: Vector2
var scale: float
var _depth := 0.0
var _visible_rect: Rect2
var _taken: Array[Rect2] = [] ## what names keep off
var _keep := 4.0 ## how far names stay from the map's edge

## Draws rooms [param ids] of [param p_view]'s world, a world px at [code]offset + px * scale[/code].
static func draw(p_view: MDSWorldMapView, ids: Array[String], p_offset: Vector2, p_scale: float) -> void:
	var m := MDSMenuMap.new()
	m.view = p_view
	m.theme = p_view.menu_theme
	m.rid = p_view.get_canvas_item()
	m.world = p_view.world
	m.shown = ids
	m.offset = p_offset
	m.scale = p_scale
	m._draw_all()

func _to_screen(p: Vector2) -> Vector2:
	return offset + p * scale

func _is_known(id: String) -> bool:
	return view.reveal_all or view.visited_rooms.has(id)

## The rooms' shapes on the screen: [{id, points, color, known, here}], the far ones left out,
## upper rooms first (what stands lower is in front of them).
func _shapes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gap: float = _GAPS.get(theme.rooms, 0.0) * clampf(scale * 26.0, 0.35, 1.0)
	var xf := Transform2D(Vector2(scale, 0), Vector2(0, scale), offset)
	for id in shown:
		var b := world.get_room_bounds(id)
		var on := Rect2(_to_screen(b.position), b.size * scale)
		if not on.grow(60.0).intersects(_visible_rect):
			continue
		var color := theme.room_color(world.get_area_color(world.get_room_area(id)))
		for poly: PackedVector2Array in MDSMapStyle.room_polygons(world, id):
			var pts: PackedVector2Array = xf * poly
			if Geometry2D.is_polygon_clockwise(pts):
				pts.reverse()
			if theme.rooms == MDSMenuTheme.Rooms.GROWN:
				var r := minf(on.size.x, on.size.y) * 0.24
				pts = MDSMenuArt.grown(MDSMenuArt.grown(pts, -r - gap), r, true)
			elif gap > 0.0:
				pts = MDSMenuArt.grown(pts, -gap)
			out.append({"id": id, "points": pts, "color": color, "known": _is_known(id), "here": id == view.current_room, "bounds": on, "poly": poly})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.bounds.end.y < b.bounds.end.y)
	return out

func _draw_all() -> void:
	_visible_rect = Rect2(Vector2.ZERO, view.size)
	_depth = theme.room_depth * clampf(scale * 26.0, 0.3, 1.0)
	_keep = 24.0 if _is_soft() else 4.0
	var shapes := _shapes()
	var doors := _doors() if theme.show_doors else ([] as Array[Dictionary])
	match theme.rooms:
		MDSMenuTheme.Rooms.INK: _ink(shapes, doors)
		MDSMenuTheme.Rooms.STAINED_GLASS: _stained(shapes, doors)
		MDSMenuTheme.Rooms.GROWN: _grown(shapes, doors)
		MDSMenuTheme.Rooms.WIRE: _wire(shapes, doors)
		MDSMenuTheme.Rooms.PIXEL: _pixel(shapes, doors)
		MDSMenuTheme.Rooms.RELIEF: _relief(shapes, doors)
		MDSMenuTheme.Rooms.PAPER: _paper(shapes, doors)
		MDSMenuTheme.Rooms.PLATES: _plates(shapes, doors)
		MDSMenuTheme.Rooms.CRYSTAL: _crystal(shapes, doors)
		MDSMenuTheme.Rooms.HOLOGRAM: _hologram(shapes, doors)
		_: _flat(shapes, doors)
	_fade_edges()
	_marks(shapes)
	# The areas' names keep off the markers' titles.
	_taken.clear()
	if view.show_objective and not view.objective.is_empty():
		_objective()
	_pins(false)
	if view.show_area_names:
		_names()
	_pins(true)
	if world.has_room(view.current_room) and view.player_local_pos != Vector2.INF and world.get_room_layer(view.current_room) == view.layer:
		player_mark(rid, _to_screen(world.get_origin(view.current_room) + view.player_local_pos), theme)
	if view.show_pins and view.show_marker_info and view.pins.has(view.focused_pin) and int(view.pins[view.focused_pin].get("layer", 0)) == view.layer:
		_pin_info(view.pins[view.focused_pin])

# --- Doorways -----------------------------------------------------------------------------------

## The doorways between rooms that show: [{at, along (across the wall), width, known, to}].
func _doors() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var done: Dictionary = {}
	for id in shown:
		if not _is_known(id):
			continue
		for g: String in world.get_gates(id):
			var side := world.get_gate_side(id, g)
			if not side in ["left", "right", "top", "bottom"]:
				continue
			var gate := world.get_gate(id, g)
			var to := str(gate.get("to", ""))
			if done.has("%s:%s" % [to, str(gate.get("to_gate", ""))]):
				continue
			done["%s:%s" % [id, g]] = true
			var at := _to_screen(world.get_gate_world_pos(id, g))
			if not _visible_rect.grow(30.0).has_point(at):
				continue
			out.append({"at": at, "along": Vector2.RIGHT if side in ["left", "right"] else Vector2.DOWN, "width": clampf(scale * 170.0, 4.0, 16.0), "to_shown": to in shown, "color": theme.room_color(world.get_area_color(world.get_room_area(id)))})
	return out

func _door_points(d: Dictionary, reach: float, wider := 0.0) -> PackedVector2Array:
	var along: Vector2 = d.along * reach
	var across := Vector2(absf(d.along.y), absf(d.along.x)) * (float(d.width) * 0.5 + wider)
	return PackedVector2Array([d.at - along - across, d.at + along - across, d.at + along + across, d.at - along + across])

# --- The rooms ----------------------------------------------------------------------------------

func _flat(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	for s in shapes:
		MDSMenuArt.fill(rid, s.points, s.color if s.known else Color(s.color.darkened(0.4), 0.55))
	for s in shapes:
		MDSMenuArt.line(rid, s.points, theme.room_line, 2.0)
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 2.5), d.color.lightened(0.35))
	_here(shapes, 2.5)

## The room the player is in, its outline in the player's color.
func _here(shapes: Array[Dictionary], width: float) -> void:
	for s in shapes:
		if s.here:
			MDSMenuArt.line(rid, s.points, Color(theme.player_color, 0.28), width * 3.0)
			MDSMenuArt.line(rid, s.points, theme.player_color, width)

func _ink(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	# Hatching outside the walls, as on an old survey, then watercolor, then the pen.
	var known: Array[String] = []
	for s in shapes:
		if s.known and not s.id in known:
			known.append(s.id)
	var hatch := PackedVector2Array()
	for poly: PackedVector2Array in MDSMapStyle.area_outline(world, known):
		var turn := -1.0 if Geometry2D.is_polygon_clockwise(poly) else 1.0
		for i in poly.size():
			var a := _to_screen(poly[i])
			var b := _to_screen(poly[(i + 1) % poly.size()])
			var d := b - a
			var normal := Vector2(d.y, -d.x).normalized() * turn
			var n := int(d.length() / 5.0)
			for k in n:
				var at := a + d * ((k + 0.5) / n)
				if not _visible_rect.has_point(at):
					continue
				var h := MDSMenuArt.rand01(int(poly[i].x) + int(poly[i].y) * 3 + k * 7)
				var long := (5.0 + 5.5 * h) * clampf(scale * 18.0, 0.55, 1.0)
				hatch.append(at + normal * 2.5)
				hatch.append(at + normal * (2.5 + long) + d.normalized() * long * 0.55)
	if not hatch.is_empty():
		view.draw_multiline(hatch, Color(theme.room_line, 0.42), 1.1, true)
	for s in shapes:
		if not s.known:
			_dashes(s.points, Color(theme.room_line, 0.5), 1.4, 5.0, 5.0)
			continue
		var c: Color = s.color
		MDSMenuArt.fill(rid, s.points, Color(c, 0.46), Color(c.darkened(0.1), 0.66), true)
		# Paint gathers at the edge.
		MDSMenuArt.line(rid, MDSMenuArt.grown(s.points, -3.0), Color(c.darkened(0.28), 0.34), 5.0)
	for s in shapes:
		if s.known:
			_pen(s.points, theme.room_line, 2.0, int(s.poly[0].x) + int(s.poly[0].y))
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 3.0), theme.panel.lerp(d.color, 0.45))
		var pts := _door_points(d, 4.0)
		MDSMenuArt.stroke(rid, PackedVector2Array([pts[0], pts[1]]), theme.room_line, 1.6)
		MDSMenuArt.stroke(rid, PackedVector2Array([pts[3], pts[2]]), theme.room_line, 1.6)
	for s in shapes:
		if s.here:
			_pen(s.points, theme.player_color, 2.6, 3)
			_pen(MDSMenuArt.grown(s.points, -3.5), theme.player_color, 1.3, 9)

## A line drawn by hand: never quite straight, twice where the pen went back.
func _pen(points: PackedVector2Array, color: Color, width: float, seed_value: int) -> void:
	for pass_no in 2:
		for i in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			var d := b - a
			if d.length() < 1.0:
				continue
			var normal := Vector2(-d.y, d.x).normalized()
			var n := maxi(1, int(d.length() / 17.0))
			var out := PackedVector2Array()
			for k in n + 1:
				var h := MDSMenuArt.rand01(seed_value + i * 31 + k * 7 + pass_no * 101) - 0.5
				var over := d.normalized() * (2.0 if pass_no == 1 else 0.0) * (1.0 if k == n else (-1.0 if k == 0 else 0.0))
				out.append(a + d * (float(k) / n) + normal * h * 1.7 + over)
			MDSMenuArt.stroke(rid, out, color if pass_no == 0 else Color(color, color.a * 0.45), width if pass_no == 0 else width * 0.6)

func _dashes(points: PackedVector2Array, color: Color, width: float, dash: float, gap: float) -> void:
	var out := PackedVector2Array()
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var length := a.distance_to(b)
		var dir := a.direction_to(b)
		var x := 0.0
		while x < length:
			out.append(a + dir * x)
			out.append(a + dir * minf(length, x + dash))
			x += dash + gap
	if not out.is_empty():
		view.draw_multiline(out, color, width, true)

func _stained(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	var xf := Transform2D(Vector2(scale, 0), Vector2(0, scale), offset)
	for s in shapes:
		var panes: Array = _room_panes(s.id, s.poly)
		for i in panes.size():
			var pts: PackedVector2Array = xf * (panes[i] as PackedVector2Array)
			var h := MDSMenuArt.rand01(i * 17 + hash(s.id) % 997)
			var c: Color = s.color
			if s.known:
				c = Color.from_hsv(fposmod(c.h + (h - 0.5) * 0.09, 1.0), clampf(c.s * (0.8 + 0.4 * h), 0.0, 1.0), clampf(c.v * (0.62 + 0.75 * MDSMenuArt.rand01(i * 5 + 3)), 0.0, 1.0))
				MDSMenuArt.fill(rid, pts, c.lightened(0.14), c.darkened(0.16), true)
			else:
				var g := c.get_luminance() * (0.32 + 0.2 * h)
				MDSMenuArt.fill(rid, pts, Color(g, g, g * 1.15, 0.8))
		for pane: PackedVector2Array in panes:
			MDSMenuArt.line(rid, xf * pane, theme.room_line, 1.5)
	for s in shapes:
		MDSMenuArt.line(rid, s.points, theme.room_line, 5.0)
		MDSMenuArt.line(rid, s.points, Color(theme.accent, 0.75 if s.known else 0.25), 1.3)
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 4.0, 1.5), theme.room_line)
		MDSMenuArt.fill(rid, _door_points(d, 4.0, -1.0), theme.accent)
	_here(shapes, 2.6)

## Room [param id]'s panes: its shape cut by slanting leads (kept, in world px).
func _room_panes(id: String, poly: PackedVector2Array) -> Array:
	var key := hash([id, poly])
	if _panes.has(key):
		return _panes[key]
	if _panes.size() > 2048:
		_panes.clear()
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	var cell := clampf(minf(r.size.x, r.size.y) * 0.92, 260.0, 900.0)
	var nx := maxi(2, roundi(r.size.x / cell))
	var ny := maxi(1, roundi(r.size.y / cell))
	var grid: Array = []
	for y in ny + 1:
		for x in nx + 1:
			var p := r.position + Vector2(r.size.x * x / nx, r.size.y * y / ny)
			var j := Vector2(MDSMenuArt.rand01(x * 7 + y * 13 + key % 1000) - 0.5, MDSMenuArt.rand01(x * 11 + y * 5 + key % 777) - 0.5) * cell * 0.62
			if x == 0 or x == nx:
				j.x = 0.0
			if y == 0 or y == ny:
				j.y = 0.0
			grid.append(p + j)
	var out: Array = []
	for y in ny:
		for x in nx:
			var a: Vector2 = grid[y * (nx + 1) + x]
			var b: Vector2 = grid[y * (nx + 1) + x + 1]
			var c: Vector2 = grid[(y + 1) * (nx + 1) + x + 1]
			var d: Vector2 = grid[(y + 1) * (nx + 1) + x]
			var pieces: Array = [PackedVector2Array([a, b, c]), PackedVector2Array([a, c, d])] if MDSMenuArt.rand01(x * 3 + y * 29 + key % 555) > 0.42 else [PackedVector2Array([a, b, c, d])]
			for piece: PackedVector2Array in pieces:
				for cut in Geometry2D.intersect_polygons(piece, poly):
					if cut.size() >= 3 and Geometry2D.triangulate_polygon(cut).size() >= 3:
						out.append(cut)
	_panes[key] = out
	return out

func _grown(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	for s in shapes:
		if s.known:
			MDSMenuArt.soft(rid, s.points, Color(s.color.lightened(0.2), 0.10), 9.0)
	for d in doors:
		var pts := MDSMenuArt.frame_points(MDSMenuArt.Frame.ROUND, _rect_of(_door_points(d, 7.0)), 3.0)
		MDSMenuArt.fill(rid, pts, d.color.lightened(0.42))
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			MDSMenuArt.fill(rid, s.points, Color(c.darkened(0.5), 0.42))
			_dots(s.points, Color(c.lightened(0.25), 0.7), 7.0, 1.1)
			continue
		MDSMenuArt.fill(rid, s.points, c.lightened(0.10), c.darkened(0.42), true)
		MDSMenuArt.line(rid, MDSMenuArt.grown(s.points, -4.0), Color(c.lightened(0.5), 0.13), 6.0)
		MDSMenuArt.line(rid, s.points, c.lightened(0.55), 1.8)
		# Seeds asleep inside.
		var b: Rect2 = s.bounds
		var n := clampi(int(b.get_area() / 2600.0), 1, 7)
		for i in n:
			var at := b.position + Vector2(MDSMenuArt.rand01(i * 7 + hash(s.id) % 91), MDSMenuArt.rand01(i * 13 + hash(s.id) % 47)) * b.size
			if Geometry2D.is_point_in_polygon(at, MDSMenuArt.grown(s.points, -5.0)):
				MDSMenuArt.dot(rid, at, 1.3 + MDSMenuArt.rand01(i), Color(c.lightened(0.6), 0.45))
	for s in shapes:
		if s.here:
			MDSMenuArt.soft(rid, s.points, Color(theme.player_color, 0.09), 10.0)
			MDSMenuArt.line(rid, s.points, theme.player_color.lightened(0.2), 2.8)

func _dots(points: PackedVector2Array, color: Color, step: float, radius: float) -> void:
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var n := int(a.distance_to(b) / step)
		for k in n:
			MDSMenuArt.dot(rid, a.lerp(b, float(k) / n), radius, color)
		if n == 0 and i % 3 == 0:
			MDSMenuArt.dot(rid, a, radius, color)

func _rect_of(points: PackedVector2Array) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r

func _wire(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	var font := theme.get_body_font()
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			_dashes(s.points, Color(c, 0.65), 1.0, 3.0, 5.0)
			continue
		_textured(s.points, Color(c, 0.40), "scan")
		MDSMenuArt.fill(rid, s.points, Color(c, 0.13))
		MDSMenuArt.line(rid, s.points, Color(c, 0.85), 1.2)
		# Corners marked.
		var pts: PackedVector2Array = s.points
		for i in pts.size():
			var p := pts[i]
			var u := p.direction_to(pts[(i + 1) % pts.size()])
			var v := p.direction_to(pts[posmod(i - 1, pts.size())])
			MDSMenuArt.stroke(rid, PackedVector2Array([p + u * 7.0, p, p + v * 7.0]), c.lightened(0.35), 2.6)
		if s.bounds.size.x > 64.0 and s.bounds.size.y > 26.0:
			var code := _code(s.id)
			font.draw_string(rid, s.bounds.position + Vector2(8, 15), code, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(c.lightened(0.3), 0.85))
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 2.0, -0.5), Color(theme.accent, 0.95))
	for s in shapes:
		if s.here:
			_textured(s.points, Color(theme.player_color, 0.28), "scan")
			MDSMenuArt.line(rid, s.points, theme.player_color, 2.2)

## A room's number as the scanner writes it: its area's first letters and the number in its id.
func _code(id: String) -> String:
	var digits := ""
	for i in range(id.length() - 1, -1, -1):
		if id[i].is_valid_int():
			digits = id[i] + digits
		elif not digits.is_empty():
			break
	var area := world.get_room_area(id).trim_prefix("the_").replace("_", "")
	return "%s-%s" % [area.substr(0, 3).to_upper(), digits if not digits.is_empty() else "%02d" % (hash(id) % 90 + 10)]

## Fills [param points] with one of the small textures drawn in code: "scan" lines, "dither" dots.
func _textured(points: PackedVector2Array, color: Color, texture: String) -> void:
	if not _textures.has(texture):
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		for y in 4:
			for x in 4:
				var on := y == 0 if texture == "scan" else ((x + y) % 2 == 0)
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 if on else 0.0))
		_textures[texture] = ImageTexture.create_from_image(img)
	var zoomed := 1.0 if texture == "scan" else 2.0
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append(p / (4.0 * zoomed))
	RenderingServer.canvas_item_add_polygon(rid, points, PackedColorArray([color]), uvs, (_textures[texture] as Texture2D).get_rid())

func _pixel(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	const PX := 3.0
	var snap := func(p: Vector2) -> Vector2: return (p / PX).round() * PX
	for s in shapes:
		var pts := PackedVector2Array()
		for p: Vector2 in s.points:
			pts.append(snap.call(p))
		s.points = pts
		_blocks(pts, theme.room_line, PX * 2.0, PX)
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			RenderingServer.canvas_item_add_polygon(rid, s.points, PackedColorArray([theme.room_line.lerp(c, 0.22)]))
			_textured(s.points, Color(c, 0.35), "dither")
			_blocks(s.points, theme.room_line, PX, 0.0)
			continue
		RenderingServer.canvas_item_add_polygon(rid, s.points, PackedColorArray([c]))
		# The lower half dithered darker.
		var b := _rect_of(s.points)
		for half in Geometry2D.intersect_polygons(s.points, PackedVector2Array([Vector2(b.position.x, snap.call(b.get_center()).y), Vector2(b.end.x, snap.call(b.get_center()).y), b.end, Vector2(b.position.x, b.end.y)])):
			_textured(half, c.darkened(0.28), "dither")
		_lit_edges(s.points, c.lightened(0.45), c.darkened(0.45), PX)
		_blocks(s.points, theme.room_line, PX, 0.0)
	for d in doors:
		var r := _rect_of(_door_points(d, PX * 1.5))
		r.position = snap.call(r.position)
		r.size = snap.call(r.size).max(Vector2(PX * 2, PX * 2))
		RenderingServer.canvas_item_add_rect(rid, r, theme.accent)
	for s in shapes:
		if s.here:
			_blocks(s.points, theme.player_color, PX, 0.0)

## A border of whole pixels around [param points] (straight sides only), [param out] px outside it.
func _blocks(points: PackedVector2Array, color: Color, width: float, out: float) -> void:
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var r := Rect2(a, Vector2.ZERO).expand(b).grow(width * 0.5 + out * 0.0)
		RenderingServer.canvas_item_add_rect(rid, r, color)

func _lit_edges(points: PackedVector2Array, light: Color, dark: Color, px: float) -> void:
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var d := b - a
		var inward := Vector2(-d.y, d.x).normalized()
		var lit := inward.y > 0.5 or inward.x > 0.5
		var r := Rect2(a, Vector2.ZERO).expand(b).expand(a + inward * px * 1.6)
		RenderingServer.canvas_item_add_rect(rid, r, light if lit else dark)

func _relief(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	for s in shapes:
		if s.known:
			MDSMenuArt.soft(rid, s.points, Color(0.10, 0.05, 0.02, 0.10), 7.0, Vector2(3, _depth + 4.0))
	for s in shapes:
		if s.known:
			MDSMenuArt.sides(rid, s.points, _depth, s.color.darkened(0.46))
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			# Only scratched into the stone.
			MDSMenuArt.fill(rid, s.points, Color(theme.room_line, 0.10))
			MDSMenuArt.line(rid, MDSMenuArt.moved(s.points, Vector2(1, 1.3)), Color(1, 1, 1, 0.30), 1.4)
			MDSMenuArt.line(rid, s.points, Color(theme.room_line, 0.55), 1.4)
			continue
		MDSMenuArt.fill(rid, s.points, c.lightened(0.16), c.darkened(0.08), true)
		MDSMenuArt.bevel(rid, s.points, Color(1, 0.97, 0.88, 0.85), Color(theme.room_line, 0.55), 2.6)
		if minf(s.bounds.size.x, s.bounds.size.y) > 24.0:
			var groove := MDSMenuArt.grown(s.points, -6.0)
			MDSMenuArt.line(rid, MDSMenuArt.moved(groove, Vector2(0.8, 1.1)), Color(1, 0.98, 0.9, 0.45), 1.2)
			MDSMenuArt.line(rid, groove, Color(theme.room_line, 0.42), 1.2)
		if minf(s.bounds.size.x, s.bounds.size.y) > 34.0:
			_star(s.bounds.get_center() if Geometry2D.is_point_in_polygon(s.bounds.get_center(), s.points) else (s.points as PackedVector2Array)[0] + Vector2(14, 14), minf(9.0, minf(s.bounds.size.x, s.bounds.size.y) * 0.16), Color(theme.room_line, 0.30))
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 6.0), d.color.darkened(0.42))
		var pts := _door_points(d, 6.0)
		MDSMenuArt.stroke(rid, PackedVector2Array([pts[3], pts[2]]), Color(1, 0.98, 0.9, 0.5), 1.3)
	_here(shapes, 2.8)

func _star(at: Vector2, radius: float, color: Color) -> void:
	for k in 2:
		var pts := PackedVector2Array()
		for i in 4:
			var a := i * PI * 0.5 + k * PI * 0.25 + PI * 0.25
			pts.append(at + Vector2(cos(a), sin(a)) * radius)
		MDSMenuArt.line(rid, pts, color, 1.2)

func _paper(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	var step := maxf(1.5, _depth / 3.0)
	for s in shapes:
		if s.known:
			MDSMenuArt.soft(rid, s.points, Color(0.12, 0.10, 0.22, 0.085), 7.0, Vector2(2.0, _depth + 4.0))
	for k in [3, 2, 1]:
		for s in shapes:
			if not s.known:
				continue
			var c: Color = Color.from_hsv(fposmod(s.color.h - 0.03 * k, 1.0), minf(1.0, s.color.s * (1.0 + 0.10 * k)), s.color.v * (1.0 - 0.13 * k))
			var sheet := MDSMenuArt.moved(s.points, Vector2(0.6 * k, step * k))
			MDSMenuArt.fill(rid, sheet, c)
			MDSMenuArt.line(rid, sheet, c.lightened(0.30), 1.0)
	for d in doors:
		MDSMenuArt.fill(rid, MDSMenuArt.moved(_door_points(d, 6.0), Vector2(0, 2.0)), d.color.darkened(0.3))
		MDSMenuArt.fill(rid, _door_points(d, 6.0), Color(1, 0.99, 0.95))
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			MDSMenuArt.fill(rid, s.points, Color(1, 1, 1, 0.30))
			_dashes(s.points, Color(c.darkened(0.25), 0.85), 1.6, 6.0, 4.0)
			continue
		MDSMenuArt.fill(rid, s.points, c.lightened(0.10), c, true)
		MDSMenuArt.line(rid, s.points, Color(1, 0.99, 0.96), 2.6)
		# Stitches.
		if minf(s.bounds.size.x, s.bounds.size.y) > 26.0:
			_dashes(MDSMenuArt.grown(s.points, -5.5), Color(1, 1, 1, 0.62), 1.3, 4.0, 3.5)
	for s in shapes:
		if s.here:
			MDSMenuArt.line(rid, s.points, theme.player_color, 3.4)

func _plates(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	var metal := theme.room_mix
	for d in doors:
		# Pipes.
		var pipe := _door_points(d, 9.0, 1.0)
		MDSMenuArt.fill(rid, pipe, metal.darkened(0.55))
		MDSMenuArt.fill(rid, _door_points(d, 9.0, -1.2), metal.lightened(0.12))
		MDSMenuArt.fill(rid, MDSMenuArt.moved(_door_points(d, 9.0, -float(d.width) * 0.36), -Vector2(d.along.y, d.along.x) * d.width * 0.16), metal.lightened(0.6))
	for s in shapes:
		if s.known:
			MDSMenuArt.soft(rid, s.points, Color(0, 0, 0, 0.12), 7.0, Vector2(2, _depth + 4.0))
	for s in shapes:
		if s.known:
			MDSMenuArt.sides(rid, s.points, _depth, metal.darkened(0.58))
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			MDSMenuArt.fill(rid, s.points, Color(theme.room_line, 0.35))
			MDSMenuArt.line(rid, s.points, Color(metal, 0.55), 1.3)
			_corner_rivets(s, 0.55, metal.darkened(0.35))
			continue
		MDSMenuArt.fill(rid, s.points, metal.lightened(0.28), metal.darkened(0.26), true)
		MDSMenuArt.bevel(rid, s.points, Color(1, 0.94, 0.78, 0.9), Color(0, 0, 0, 0.55), 2.0)
		var small := minf(s.bounds.size.x, s.bounds.size.y)
		var rim := clampf(small * 0.17, 3.0, 8.0)
		var enamel := MDSMenuArt.grown(s.points, -rim)
		var glass := c.lerp(Color(c.r, c.g, c.b), 0.0)
		MDSMenuArt.fill(rid, enamel, glass.darkened(0.12), glass.lightened(0.12), true)
		MDSMenuArt.line(rid, enamel, theme.room_line, 1.6)
		MDSMenuArt.bevel(rid, enamel, Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.28), 2.0)
		if small > 26.0:
			_corner_rivets(s, 1.0, metal.lightened(0.1))
	for d in doors:
		# A collar where the pipe comes in.
		for side in [-1.0, 1.0]:
			var at := {"at": d.at + d.along * side * 5.0, "along": d.along, "width": d.width}
			MDSMenuArt.fill(rid, _door_points(at, 1.8, 2.6), metal.lightened(0.32))
			MDSMenuArt.line(rid, _door_points(at, 1.8, 2.6), theme.room_line, 1.0)
	_here(shapes, 2.6)

func _corner_rivets(s: Dictionary, k: float, color: Color) -> void:
	var pts: PackedVector2Array = s.points
	if pts.size() > 12:
		return
	var inside := MDSMenuArt.grown(pts, -4.0)
	for p in inside:
		MDSMenuArt.rivet(rid, p, 1.7 * k, color)

func _crystal(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	for s in shapes:
		if s.known:
			MDSMenuArt.soft(rid, s.points, Color(s.color.lightened(0.15), 0.075), 12.0, Vector2(0, _depth * 0.5))
	for s in shapes:
		if s.known:
			var c: Color = s.color
			MDSMenuArt.sides(rid, s.points, _depth * 1.25, Color(c.lightened(0.1), 0.72), Color(c.darkened(0.35), 0.04), true)
			# The far edges, seen through it.
			MDSMenuArt.line(rid, MDSMenuArt.moved(s.points, Vector2(0, _depth)), Color(c.lightened(0.45), 0.16), 1.0)
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 6.0, 1.5), Color(d.color.lightened(0.4), 0.35))
		MDSMenuArt.fill(rid, _door_points(d, 6.0, -1.0), Color(d.color.lightened(0.72), 0.95))
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			MDSMenuArt.fill(rid, s.points, Color(c.darkened(0.55), 0.38))
			MDSMenuArt.line(rid, s.points, Color(c.lightened(0.2), 0.45), 1.2)
			continue
		MDSMenuArt.fill(rid, s.points, Color(c.lightened(0.30), 0.80), Color(c.darkened(0.30), 0.78), true)
		# Facets: the same light on a slant through every room.
		var b: Rect2 = s.bounds
		for k in 2:
			var x: float = lerpf(b.position.x, b.end.x, [0.16, 0.62][k]) + (hash(s.id) % 17) - 8.0
			var w: float = [0.20, 0.07][k] * minf(b.size.x, 150.0)
			var lean := b.size.y * 0.55
			var band := PackedVector2Array([Vector2(x + lean, b.position.y - 2.0), Vector2(x + lean + w, b.position.y - 2.0), Vector2(x + w, b.end.y + 2.0), Vector2(x, b.end.y + 2.0)])
			for cut in Geometry2D.intersect_polygons(band, s.points):
				if cut.size() >= 3 and Geometry2D.triangulate_polygon(cut).size() >= 3:
					MDSMenuArt.fill(rid, cut, Color(1, 1, 1, 0.15), Color(1, 1, 1, 0.03), true)
		MDSMenuArt.line(rid, s.points, Color(c.lightened(0.35), 0.30), 5.0)
		MDSMenuArt.line(rid, s.points, c.lightened(0.66), 1.7)
	for s in shapes:
		if s.here:
			MDSMenuArt.soft(rid, s.points, Color(theme.player_color, 0.10), 10.0)
			MDSMenuArt.line(rid, s.points, theme.player_color, 2.8)

func _hologram(shapes: Array[Dictionary], doors: Array[Dictionary]) -> void:
	var lift := Vector2(_depth * 0.42, -_depth)
	# The floor they float over, then each layer up to the room itself.
	for s in shapes:
		var c: Color = s.color
		if not s.known:
			_dashes(s.points, Color(c, 0.55), 1.2, 9.0, 5.0)
			continue
		MDSMenuArt.fill(rid, MDSMenuArt.moved(s.points, -lift), Color(c, 0.10))
		MDSMenuArt.line(rid, MDSMenuArt.moved(s.points, -lift), Color(c, 0.42), 1.0)
		MDSMenuArt.line(rid, MDSMenuArt.moved(s.points, -lift * 0.5), Color(c, 0.26), 1.0)
		if (s.points as PackedVector2Array).size() <= 12:
			for p: Vector2 in s.points:
				MDSMenuArt.stroke(rid, PackedVector2Array([p, p - lift]), Color(c, 0.40), 1.0)
	for s in shapes:
		if not s.known:
			continue
		var c: Color = s.color
		MDSMenuArt.fill(rid, s.points, Color(theme.panel.lerp(c, 0.30), 0.90), Color(theme.panel.lerp(c, 0.52), 0.90), true)
		_textured(s.points, Color(c, 0.24), "scan")
		MDSMenuArt.line(rid, s.points, Color(c, 0.26), 6.0)
		MDSMenuArt.line(rid, s.points, c.lightened(0.30), 1.8)
		var b: Rect2 = s.bounds
		if minf(b.size.x, b.size.y) > 22.0:
			var p := (s.points as PackedVector2Array)[0]
			var tl := b.position + Vector2(4, 4)
			if Geometry2D.is_point_in_polygon(tl, s.points):
				MDSMenuArt.fill(rid, PackedVector2Array([tl, tl + Vector2(12, 0), tl + Vector2(0, 12)]), Color(c.lightened(0.2), 0.9))
	for d in doors:
		MDSMenuArt.fill(rid, _door_points(d, 6.0, 0.5), Color(theme.panel, 1.0))
		MDSMenuArt.fill(rid, _door_points(d, 6.0, -1.2), theme.accent)
	for s in shapes:
		if s.here:
			MDSMenuArt.line(rid, s.points, Color(theme.player_color, 0.35), 7.0)
			MDSMenuArt.line(rid, s.points, theme.player_color, 2.6)

# --- Over the rooms -----------------------------------------------------------------------------

## The map goes out into the panel at its edges instead of being cut.
func _fade_edges() -> void:
	var m := view.material as ShaderMaterial
	if not m or m.shader != FADE:
		if view.material:
			return # the game's own
		m = ShaderMaterial.new()
		m.shader = FADE
		view.material = m
	m.set_shader_parameter(&"area", view.size)
	m.set_shader_parameter(&"edge", 26.0 if _is_soft() else 0.0)

func _is_soft() -> bool:
	return view.clip_contents and not view.follow_player and not theme.rooms in [MDSMenuTheme.Rooms.PIXEL, MDSMenuTheme.Rooms.WIRE]

func _marks(shapes: Array[Dictionary]) -> void:
	if view.show_save_points:
		for id: String in view.save_points:
			if not world.has_room(id) or world.get_room_layer(id) != view.layer or not view.is_room_revealed(id):
				continue
			for p: Vector2 in view.save_points[id]:
				var here: bool = id == view.respawn_room and p.distance_to(view.respawn_pos) < 48.0
				var at := _to_screen(world.get_origin(id) + p)
				var badge := _badge(at, 10.0 if here else 8.5, theme.accent if here else theme.accent.lerp(theme.panel, 0.3))
				_bench(badge, _on_badge(theme.accent), 1.0 if here else 0.85)
	if theme.show_checks:
		for s in shapes:
			if s.known and minf(s.bounds.size.x, s.bounds.size.y) >= MDSWorldMapView.EXPLORED_MARK_MIN:
				MDSWorldMapView.draw_explored_mark(view, _to_screen(world.get_room_label_pos(s.id)), theme.accent)
	if view.show_item_marks:
		view._draw_items(shown, _to_screen, scale)

func _bench(at: Vector2, color: Color, k: float) -> void:
	for r: Rect2 in [Rect2(-5.5, -0.5, 11, 2.2), Rect2(-4.6, -4.6, 9.2, 1.8), Rect2(-4.4, 1.5, 1.7, 3.4), Rect2(2.7, 1.5, 1.7, 3.4), Rect2(-4.2, -4.0, 1.3, 3.6), Rect2(2.9, -4.0, 1.3, 3.6)]:
		RenderingServer.canvas_item_add_rect(rid, Rect2(at + r.position * k, r.size * k), color)

func _on_badge(color: Color) -> Color:
	var back := _badge_fill()
	return color if absf(color.get_luminance() - back.get_luminance()) > 0.28 else (color.darkened(0.55) if back.get_luminance() > 0.5 else color.lightened(0.5))

func _badge_fill() -> Color:
	return Color(theme.slot.lerp(theme.panel, 0.25), 1.0)

## A mark's plate in the shape of the theme's items, its middle on [param at]. Returns the middle.
func _badge(at: Vector2, radius: float, color: Color) -> Vector2:
	var frame := theme.slot_frame
	if frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME, MDSMenuArt.Frame.TORN]:
		frame = MDSMenuArt.Frame.PLATE if frame != MDSMenuArt.Frame.TORN else MDSMenuArt.Frame.CIRCLE
	var pts := MDSMenuArt.frame_points(frame, Rect2(at - Vector2(radius, radius), Vector2(radius, radius) * 2.0), radius * 0.55)
	MDSMenuArt.soft(rid, pts, Color(0, 0, 0, 0.10), 3.0, Vector2(0, 1.5))
	MDSMenuArt.fill(rid, pts, _badge_fill())
	MDSMenuArt.line(rid, pts, _on_badge(color), 1.8)
	return at

## The markers, or ([param shown_now] off) only the places they take.
func _pins(shown_now: bool) -> void:
	if not view.show_pins:
		return
	for id: String in view.pins:
		var pin: Dictionary = view.pins[id]
		var wp := MDSWorldMapView.pin_position(pin)
		if int(pin.get("layer", 0)) != view.layer or wp == Vector2.INF:
			continue
		var at := _to_screen(wp)
		if not _visible_rect.has_point(at):
			continue
		var st := MDSWorldMapView.marker_style(pin, view.pin_colors)
		var k := 1.2 if id == view.focused_pin else 1.0
		var c := at + Vector2(0, -MDSWorldMapView.MARKER_LIFT) * k
		var label := str(pin.get("label", ""))
		var titled := not label.is_empty() and (not (view.zoomable and view.zoom < 1.0) or id == view.focused_pin)
		var fs := MDSGameplayUi.font(maxi(13, theme.body_size - 4))
		if not shown_now:
			_taken.append(Rect2(c - Vector2(11, 11), Vector2(22, 26)))
			if titled:
				_taken.append(_plate_rect(at + Vector2(14, -MDSWorldMapView.MARKER_LIFT), label, theme.get_body_font(), fs, false))
			continue
		var color := _on_badge(st.color)
		MDSMenuArt.fill(rid, PackedVector2Array([at, c + Vector2(-5, 6) * k, c + Vector2(5, 6) * k]), color)
		_badge(c, 10.0 * k, st.color)
		if st.icon is Texture2D:
			view.draw_texture_rect(st.icon, Rect2(c - Vector2(6, 6) * k, Vector2(12, 12) * k), false)
		else:
			MDSWorldMapView._draw_icon(view, c, str(st.icon), color, 5.6 * k)
		if titled:
			_plate(at + Vector2(14, -MDSWorldMapView.MARKER_LIFT), label, theme.get_body_font(), fs, false)

func _plate_rect(at: Vector2, words: String, font: Font, size: int, centered: bool, strong := false) -> Rect2:
	var pad := Vector2(10 if strong else 6, 3 if strong else 1)
	var inner := Vector2(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, font.get_height(size))
	var r := Rect2(at + Vector2(-inner.x * 0.5 if centered else pad.x, -inner.y * 0.5) - pad, inner + pad * 2.0)
	if not centered and r.end.x > view.size.x - _keep:
		r.position.x = at.x - 28.0 - r.size.x # a marker's title on its other side
	r.position = r.position.clamp(Vector2(_keep, _keep), (view.size - r.size - Vector2(_keep, _keep)).max(Vector2(_keep, _keep)))
	return r

## [param words] on a small plate, its left middle (or its middle, [param centered]) on [param at].
func _plate(at: Vector2, words: String, font: Font, size: int, centered: bool, strong := false) -> void:
	var pad := Vector2(10 if strong else 6, 3 if strong else 1)
	var r := _plate_rect(at, words, font, size, centered, strong)
	var frame := theme.tab_frame
	if frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME]:
		frame = MDSMenuArt.Frame.PLATE
	var pts := MDSMenuArt.frame_points(frame, r, minf(theme.corner, 7.0))
	MDSMenuArt.fill(rid, pts, Color(theme.tab_open if strong else theme.panel, 0.96 if strong else 0.84))
	if strong:
		MDSMenuArt.line(rid, pts, theme.line, minf(2.0, theme.line_width))
	font.draw_string(rid, r.position + pad + Vector2(0, font.get_ascent(size)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, theme.tab_open_text if strong else theme.text)

## The area's objective, in the lower left corner.
func _objective() -> void:
	var font := theme.get_body_font()
	var fs := MDSGameplayUi.font(maxi(14, theme.body_size - 3))
	var words := view.objective_line()
	while font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > view.size.x - _keep * 2.0 - 16.0 and words.length() > 8:
		words = words.left(-4) + "..."
	var at := Vector2(_keep, view.size.y - _keep)
	_taken.append(_plate_rect(at, words, font, fs, false))
	_plate(at, words, font, fs, false)

func _names() -> void:
	# Over the highest of each area's rooms in view.
	var areas: Dictionary = {}
	for id in shown:
		var a := world.get_room_area(id)
		if a.is_empty():
			continue
		var b := world.get_room_bounds(id)
		var on := Rect2(_to_screen(b.position), b.size * scale).intersection(_visible_rect.grow(-8.0))
		if on.size.x < 14.0 or on.size.y < 8.0:
			continue
		if not areas.has(a) or on.position.y < (areas[a] as Rect2).position.y - 1.0:
			areas[a] = on
		elif absf(on.position.y - (areas[a] as Rect2).position.y) <= 1.0:
			areas[a] = (areas[a] as Rect2).merge(on)
	var font := theme.get_title_font()
	var size := MDSGameplayUi.font(maxi(14, theme.title_size - 3))
	var player := _to_screen(world.get_origin(view.current_room) + view.player_local_pos) if world.has_room(view.current_room) and view.player_local_pos != Vector2.INF else Vector2.INF
	for a: String in areas:
		var r: Rect2 = areas[a]
		var value: Dictionary = world.get_areas().get(a, {})
		var name := str(value.get("title", ""))
		if name.is_empty():
			name = a.capitalize() if a == a.to_lower() else a
		name = theme.heading(MDSGameText.t(name))
		if view.show_area_completion and view.area_completion.has(a):
			name += "  %d%%" % floori(float(view.area_completion[a]))
		var at := Vector2(r.get_center().x, r.position.y - 4.0)
		var box := _plate_rect(at, name, font, size, true, true)
		# Up or down, whichever is free first, off the markers and the names before it.
		var best := at
		for i in 9:
			var y := at.y + (ceilf(i * 0.5) * (-1.0 if i % 2 == 1 else 1.0)) * 13.0
			box = _plate_rect(Vector2(at.x, y), name, font, size, true, true)
			var free := player == Vector2.INF or not box.grow(4.0).intersects(Rect2(player - Vector2(14, 30), Vector2(28, 32)))
			for other in _taken:
				if other.intersects(box):
					free = false
			if free:
				best = Vector2(at.x, y)
				break
		_taken.append(_plate_rect(best, name, font, size, true, true))
		_plate(best, name, font, size, true, true)

func _pin_info(pin: Dictionary) -> void:
	var wp := MDSWorldMapView.pin_position(pin)
	if wp == Vector2.INF:
		return
	var at := _to_screen(wp)
	var font := theme.get_body_font()
	var size := MDSGameplayUi.font(maxi(14, theme.body_size - 3))
	var title := str(pin.get("label", ""))
	if title.is_empty():
		title = str(MDSWorldMapView.marker_style(pin, view.pin_colors).name)
	var words := str(pin.get("description", ""))
	var w := 240.0
	var th := font.get_height(size + 2)
	var body := font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, w, size) if not words.is_empty() else Vector2.ZERO
	var box := Rect2(at + Vector2(18, -30), Vector2(maxf(minf(w, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size + 2).x), body.x) + 24.0, th + body.y + 18.0))
	if box.end.x > view.size.x - 4.0:
		box.position.x = at.x - 18.0 - box.size.x
	box.position = box.position.clamp(Vector2(4, 4), (view.size - box.size - Vector2(4, 4)).max(Vector2(4, 4)))
	var pts := MDSMenuArt.frame_points(theme.button_frame, box, minf(theme.corner, 8.0))
	MDSMenuArt.soft(rid, pts, Color(0, 0, 0, 0.12), 6.0, Vector2(0, 3))
	MDSMenuArt.fill(rid, pts, Color(theme.panel, 1.0))
	MDSMenuArt.line(rid, pts, theme.line, 2.0)
	font.draw_string(rid, box.position + Vector2(12, 8 + font.get_ascent(size + 2)), title, HORIZONTAL_ALIGNMENT_LEFT, w, size + 2, theme.accent)
	if not words.is_empty():
		font.draw_multiline_string(rid, box.position + Vector2(12, 10 + th + font.get_ascent(size)), words, HORIZONTAL_ALIGNMENT_LEFT, w, size, -1, theme.text)

## Where the player is, as theme [param th] marks it.
static func player_mark(rid: RID, at: Vector2, th: MDSMenuTheme, k := 1.0) -> void:
	var c := th.player_color
	var rim := th.room_line if th.room_line.get_luminance() < 0.4 else Color(0.1, 0.06, 0.05)
	var c0 := at + Vector2(0, -15) * k
	var poly := func(points: Array, color: Color, outline := true) -> void:
		var pts := PackedVector2Array()
		for p: Vector2 in points:
			pts.append(c0 + p * k)
		if outline:
			MDSMenuArt.line(rid, pts, rim, 5.0 * k)
			MDSMenuArt.line(rid, pts, Color(1, 1, 1, 0.92), 2.4 * k)
		MDSMenuArt.fill(rid, pts, color)
	match th.player_mark:
		MDSMenuTheme.PlayerMark.COMPASS:
			MDSMenuArt.dot(rid, c0, 13.5 * k, rim)
			MDSMenuArt.dot(rid, c0, 12.0 * k, Color(1, 0.98, 0.92))
			for i in 4:
				var a := i * PI * 0.5
				MDSMenuArt.fill(rid, PackedVector2Array([c0 + Vector2.from_angle(a - PI * 0.5) * 11.0 * k, c0 + Vector2.from_angle(a) * 3.2 * k, c0, c0 + Vector2.from_angle(a + PI) * 3.2 * k]), c if i == 0 else rim)
			MDSMenuArt.fill(rid, PackedVector2Array([at, c0 + Vector2(-4, 12) * k, c0 + Vector2(4, 12) * k]), rim)
		MDSMenuTheme.PlayerMark.FLAME:
			MDSMenuArt.dot(rid, c0 + Vector2(0, -2) * k, 20.0 * k, Color(c, 0.16))
			MDSMenuArt.dot(rid, c0 + Vector2(0, -2) * k, 14.0 * k, Color(c, 0.20))
			poly.call([Vector2(0, -15), Vector2(5, -7), Vector2(7, -1), Vector2(4, 5), Vector2(-4, 5), Vector2(-7, -1), Vector2(-4, -6)], c)
			poly.call([Vector2(0, -7), Vector2(3, -1), Vector2(2, 3), Vector2(-2, 3), Vector2(-3, -1)], Color(1, 0.97, 0.8), false)
			poly.call([Vector2(-4, 6), Vector2(4, 6), Vector2(3, 15), Vector2(-3, 15)], Color(0.95, 0.92, 0.84), false)
		MDSMenuTheme.PlayerMark.LIGHT:
			for i in 5:
				MDSMenuArt.dot(rid, c0 + Vector2(0, 8) * k, (24.0 - i * 4.0) * k, Color(c.lightened(0.15 * i), 0.13))
			MDSMenuArt.dot(rid, c0 + Vector2(0, 8) * k, 7.0 * k, rim)
			MDSMenuArt.dot(rid, c0 + Vector2(0, 8) * k, 5.6 * k, Color(1, 1, 0.94))
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				MDSMenuArt.leaf(rid, c0 + Vector2(side * 2.0, 3) * k, -PI * 0.5 + side * 0.5, 13.0 * k, c)
		MDSMenuTheme.PlayerMark.RETICLE:
			var m := c0 + Vector2(0, 15) * k
			for i in 4:
				var a := i * PI * 0.5
				MDSMenuArt.stroke(rid, PackedVector2Array([m + Vector2.from_angle(a) * 8.0 * k, m + Vector2.from_angle(a) * 17.0 * k]), c, 2.4 * k)
			var ring := MDSMenuArt._disc(m, Vector2(10, 10) * k, 22)
			MDSMenuArt.line(rid, ring, rim, 5.0 * k)
			MDSMenuArt.line(rid, ring, c, 2.2 * k)
			MDSMenuArt.dot(rid, m, 3.4 * k, Color.WHITE)
		MDSMenuTheme.PlayerMark.PIXEL_FACE:
			var px := 3.0 * k
			var rows := ["..####..", ".#****#.", "#**@@**#", "#*@**@*#", "#******#", ".#****#.", "..#**#..", "...##..."]
			var o := (at + Vector2(-4 * px, -8 * px)).round()
			for y in rows.size():
				for x in 8:
					var ch: String = rows[y][x]
					if ch != ".":
						RenderingServer.canvas_item_add_rect(rid, Rect2(o + Vector2(x, y) * px, Vector2(px, px)), rim if ch == "#" else (Color.WHITE if ch == "@" else c))
		MDSMenuTheme.PlayerMark.STAR:
			var outer: Array = []
			for i in 16:
				outer.append(Vector2.from_angle(i * PI / 8.0 - PI * 0.5) * (13.0 if i % 2 == 0 else 8.6))
			poly.call(outer, c)
			MDSMenuArt.dot(rid, c0, 4.2 * k, Color(1, 0.97, 0.88))
			MDSMenuArt.fill(rid, PackedVector2Array([at, c0 + Vector2(-3, 13) * k, c0 + Vector2(3, 13) * k]), rim)
		MDSMenuTheme.PlayerMark.PENNANT:
			MDSMenuArt.dot(rid, at, 4.0 * k, Color(0, 0, 0, 0.25))
			MDSMenuArt.stroke(rid, PackedVector2Array([at, at + Vector2(0, -32) * k]), rim, 4.0 * k)
			MDSMenuArt.stroke(rid, PackedVector2Array([at, at + Vector2(0, -32) * k]), Color(1, 0.99, 0.94), 2.0 * k)
			poly.call([Vector2(1, -17), Vector2(19, -11), Vector2(1, -4)], c)
		MDSMenuTheme.PlayerMark.GEAR:
			var gear := MDSMenuArt.gear_points(c0, 13.0 * k, 9)
			MDSMenuArt.line(rid, gear, rim, 4.0 * k)
			MDSMenuArt.fill(rid, gear, c.lightened(0.2), c.darkened(0.2), true)
			MDSMenuArt.dot(rid, c0, 6.0 * k, rim)
			MDSMenuArt.dot(rid, c0, 4.2 * k, Color(1, 0.95, 0.8))
			MDSMenuArt.fill(rid, PackedVector2Array([at, c0 + Vector2(-4, 12) * k, c0 + Vector2(4, 12) * k]), rim)
		MDSMenuTheme.PlayerMark.PRISM:
			for i in 4:
				MDSMenuArt.dot(rid, c0, (22.0 - i * 4.0) * k, Color(c, 0.11))
			poly.call([Vector2(0, -14), Vector2(7, -4), Vector2(0, 14), Vector2(-7, -4)], c)
			poly.call([Vector2(0, -14), Vector2(7, -4), Vector2(0, -1)], Color(1, 1, 1, 0.75), false)
			poly.call([Vector2(0, -1), Vector2(7, -4), Vector2(0, 14)], Color(0, 0, 0, 0.22), false)
		MDSMenuTheme.PlayerMark.CHEVRON:
			for i in 2:
				var up := Vector2(0, -i * 9.0)
				poly.call([up + Vector2(-10, -4), up + Vector2(0, 4), up + Vector2(10, -4), up + Vector2(10, 2), up + Vector2(0, 11), up + Vector2(-10, 2)], c if i == 0 else Color(c, 0.75))
		_:
			poly.call([Vector2(0, 14), Vector2(-7, 2), Vector2(-7, -5), Vector2(0, -11), Vector2(7, -5), Vector2(7, 2)], c)
			MDSMenuArt.dot(rid, c0 + Vector2(0, -2) * k, 3.2 * k, Color.WHITE)
