@tool
class_name MDSMenuArt
extends RefCounted
## What the menu themes ([MDSMenuTheme]) draw with: the shapes of their frames, soft shadows,
## ornaments and the pictures items without an icon of their own get. Everything is drawn in code
## on a canvas item's [RID], so a [StyleBox] and a [Control] draw the same shapes at any size.

## The shape of a frame: a panel, a tab, a button or an item's place.
enum Frame {
	ROUND, ## Rounded corners
	CUT, ## Two corners cut off
	TORN, ## The uneven edge of old paper
	ARCH, ## A pointed arch on top
	LEAF, ## Two opposite corners round, like a leaf
	PIXEL, ## Stepped corners
	SLANT, ## Leaning sides
	CONCAVE, ## Corners scooped out
	PLATE, ## All four corners cut a little, a metal plate
	HEX, ## Pointed left and right
	CIRCLE, ## A round place
	DOME, ## An onion arch on top
}
## What a frame carries along its border.
enum Ornament { NONE, CORNERS, RIVETS, LEAVES, BRACKETS, TAPE, DIAMONDS }
## How the pictures of items without an icon are drawn.
enum IconLook { SHADED, LINE, PIXEL }

# --- Shapes -------------------------------------------------------------------------------------

## The outline of [param frame] in [param r] with corners of [param corner] px.
static func frame_points(frame: Frame, r: Rect2, corner: float) -> PackedVector2Array:
	var c := minf(corner, minf(r.size.x, r.size.y) * 0.5)
	var a := r.position
	var b := r.end
	match frame:
		Frame.CUT:
			return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x, b.y), Vector2(a.x, a.y + c)])
		Frame.PLATE:
			return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, a.y + c), Vector2(b.x, b.y - c), Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, b.y - c), Vector2(a.x, a.y + c)])
		Frame.SLANT:
			return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x, a.y), Vector2(b.x - c, b.y), Vector2(a.x, b.y)])
		Frame.HEX:
			var m := r.get_center().y
			return PackedVector2Array([Vector2(a.x + c, a.y), Vector2(b.x - c, a.y), Vector2(b.x, m), Vector2(b.x - c, b.y), Vector2(a.x + c, b.y), Vector2(a.x, m)])
		Frame.PIXEL:
			var s := maxf(2.0, roundf(c / 2.0))
			return PackedVector2Array([
				Vector2(a.x + 2 * s, a.y), Vector2(b.x - 2 * s, a.y), Vector2(b.x - 2 * s, a.y + s), Vector2(b.x - s, a.y + s), Vector2(b.x - s, a.y + 2 * s), Vector2(b.x, a.y + 2 * s),
				Vector2(b.x, b.y - 2 * s), Vector2(b.x - s, b.y - 2 * s), Vector2(b.x - s, b.y - s), Vector2(b.x - 2 * s, b.y - s), Vector2(b.x - 2 * s, b.y), Vector2(a.x + 2 * s, b.y),
				Vector2(a.x + 2 * s, b.y - s), Vector2(a.x + s, b.y - s), Vector2(a.x + s, b.y - 2 * s), Vector2(a.x, b.y - 2 * s), Vector2(a.x, a.y + 2 * s), Vector2(a.x + s, a.y + 2 * s), Vector2(a.x + s, a.y + s), Vector2(a.x + 2 * s, a.y + s)])
		Frame.LEAF:
			var out := PackedVector2Array()
			_arc(out, Vector2(a.x + c, a.y + c), c, PI, PI * 1.5)
			_arc(out, Vector2(b.x - c * 0.25, a.y + c * 0.25), c * 0.25, PI * 1.5, TAU, 3)
			_arc(out, Vector2(b.x - c, b.y - c), c, 0.0, PI * 0.5)
			_arc(out, Vector2(a.x + c * 0.25, b.y - c * 0.25), c * 0.25, PI * 0.5, PI, 3)
			return out
		Frame.CONCAVE:
			var out := PackedVector2Array()
			for k in 4:
				var at: Vector2 = [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)][k]
				var from := PI * 0.5 + k * PI * 0.5
				for i in 7:
					var ang := from - i * PI * 0.5 / 6.0
					out.append(at + Vector2(cos(ang), sin(ang)) * c)
			return out
		Frame.CIRCLE:
			var out := PackedVector2Array()
			var h := r.size * 0.5
			var n := clampi(int(minf(h.x, h.y)), 20, 64)
			for i in n:
				var ang := TAU * i / n
				out.append(r.get_center() + Vector2(cos(ang) * h.x, sin(ang) * h.y))
			return out
		Frame.ARCH, Frame.DOME:
			return _arch(r, c, frame == Frame.DOME)
		Frame.TORN:
			return _torn(r)
	var out := PackedVector2Array()
	if c < 0.5:
		return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
	_arc(out, a + Vector2(c, c), c, PI, PI * 1.5)
	_arc(out, Vector2(b.x - c, a.y + c), c, PI * 1.5, TAU)
	_arc(out, b - Vector2(c, c), c, 0.0, PI * 0.5)
	_arc(out, Vector2(a.x + c, b.y - c), c, PI * 0.5, PI)
	return out

static func _arc(out: PackedVector2Array, at: Vector2, radius: float, from: float, to: float, steps := 0) -> void:
	var n := steps if steps > 0 else clampi(int(radius * 0.6), 4, 14)
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n)
		out.append(at + Vector2(cos(a), sin(a)) * radius)

## A frame whose top is an arch as high as [param rise]: pointed, or an onion ([param dome]). A
## wide one (a panel) keeps a flat top with an arch's shoulders at its corners.
static func _arch(r: Rect2, rise: float, dome: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var a := r.position
	var b := r.end
	var half := minf(r.size.x * 0.5, rise * 2.2)
	var n := 9
	var side := func(t: float) -> Vector2:
		# From the shoulder (t 0) to the point (t 1): x inward, y up, both 0 to 1.
		if dome:
			var x := t
			var y := pow(sin(minf(t * 1.25, 1.0) * PI * 0.5), 0.7) * 0.74 + maxf(0.0, t - 0.62) / 0.38 * 0.26
			return Vector2(x, y)
		return Vector2(1.0 - cos(t * PI * 0.5) * 1.0 if false else pow(t, 1.55), sin(t * PI * 0.5) * 0.86 + 0.14 * t)
	out.append(Vector2(a.x, b.y))
	for i in n + 1:
		var p: Vector2 = side.call(float(i) / n)
		out.append(Vector2(a.x + p.x * half, a.y + rise * (1.0 - p.y)))
	for i in range(n, -1, -1):
		var p: Vector2 = side.call(float(i) / n)
		var q := Vector2(b.x - p.x * half, a.y + rise * (1.0 - p.y))
		if q.distance_to(out[-1]) > 0.5:
			out.append(q)
	out.append(b)
	return out

static func _torn(r: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var amp := clampf(minf(r.size.x, r.size.y) * 0.03, 1.0, 4.5)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for k in 4:
		var from: Vector2 = corners[k]
		var to: Vector2 = corners[(k + 1) % 4]
		var d := to - from
		var normal := Vector2(-d.y, d.x).normalized() # points into the frame
		var n := maxi(3, int(d.length() / 13.0))
		for i in n:
			var h := rand01(i * 7 + k * 131)
			var deep := amp * (0.15 + 0.85 * h * h) + (amp * 1.6 if rand01(i * 13 + k * 57) > 0.93 else 0.0)
			out.append(from + d * (float(i) + (0.0 if i == 0 else rand01(i * 3 + k * 17) * 0.6 - 0.3)) / n + normal * deep)
	return out

## A number from 0 to 1 that is always the same for [param n].
static func rand01(n: int) -> float:
	var v := sin(float(n) * 12.9898 + 4.137) * 43758.5453
	return v - floorf(v)

## [param points] moved by [param by].
static func moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * points

## [param points] grown by [param by] px (shrunk when negative); the points when nothing is left.
static func grown(points: PackedVector2Array, by: float, round := false) -> PackedVector2Array:
	var p := Geometry2D.offset_polygon(points, by, Geometry2D.JOIN_ROUND if round else Geometry2D.JOIN_MITER)
	var best := PackedVector2Array()
	for q in p:
		if q.size() > best.size() or best.is_empty():
			best = q
	return best if best.size() >= 3 else points

# --- Drawing ------------------------------------------------------------------------------------

## Fills [param points] with [param color], going over to [param to] at the bottom.
static func fill(rid: RID, points: PackedVector2Array, color: Color, to := Color(0, 0, 0, 0), gradient := false) -> void:
	if points.size() < 3 or (color.a <= 0.0 and not gradient):
		return
	var colors := PackedColorArray([color])
	if gradient:
		var top := INF
		var bottom := -INF
		for p in points:
			top = minf(top, p.y)
			bottom = maxf(bottom, p.y)
		colors.resize(points.size())
		for i in points.size():
			colors[i] = color.lerp(to, (points[i].y - top) / maxf(bottom - top, 0.001))
	RenderingServer.canvas_item_add_polygon(rid, points, colors)

## The line around [param points].
static func line(rid: RID, points: PackedVector2Array, color: Color, width: float) -> void:
	if width <= 0.0 or color.a <= 0.0 or points.size() < 2:
		return
	var closed := points.duplicate()
	closed.append(points[0])
	# Over its own start, so the corner it begins at is joined like the others.
	closed.append(points[1])
	RenderingServer.canvas_item_add_polyline(rid, closed, PackedColorArray([color]), width, true)

static func stroke(rid: RID, points: PackedVector2Array, color: Color, width: float) -> void:
	if points.size() >= 2 and color.a > 0.0:
		RenderingServer.canvas_item_add_polyline(rid, points, PackedColorArray([color]), width, true)

static func dot(rid: RID, at: Vector2, radius: float, color: Color) -> void:
	RenderingServer.canvas_item_add_circle(rid, at, radius, color, true)

## A soft shadow (or a glow) of [param points], [param spread] px wide.
static func soft(rid: RID, points: PackedVector2Array, color: Color, spread: float, by := Vector2.ZERO) -> void:
	if spread <= 0.0 or color.a <= 0.0:
		return
	var p := moved(points, by) if by != Vector2.ZERO else points
	var steps := 5
	for i in steps:
		# Rings of the outline, each wider and fainter, over a filled middle.
		line(rid, p, Color(color, color.a * 0.34), spread * 2.0 * (i + 1) / steps)
	fill(rid, p, Color(color, minf(1.0, color.a * 1.2)))

## [param points] pushed out [param depth] px down: the sides that show under its face.
static func sides(rid: RID, points: PackedVector2Array, depth: float, color: Color, to := Color(0, 0, 0, 0), fade := false) -> void:
	if depth <= 0.0:
		return
	var clockwise := Geometry2D.is_polygon_clockwise(points)
	for i in points.size():
		var p := points[i]
		var q := points[(i + 1) % points.size()]
		var d := q - p
		var normal := (Vector2(d.y, -d.x) if clockwise else Vector2(-d.y, d.x)).normalized()
		# On the screen y goes down: outward normals that point down are the sides that show.
		if -normal.y <= 0.02:
			continue
		var shade := 1.0 - 0.28 * absf(normal.x) if normal.x < 0.0 else 1.0
		var c := Color(color.r * shade, color.g * shade, color.b * shade, color.a)
		var e := to if fade else c.darkened(0.35)
		var down := Vector2(0, depth)
		RenderingServer.canvas_item_add_polygon(rid, PackedVector2Array([p, q, q + down, p + down]), PackedColorArray([c, c, e, e]))

## Light on the edges that face up and to the left, shade on the others: a raised face.
static func bevel(rid: RID, points: PackedVector2Array, light: Color, dark: Color, width: float) -> void:
	var clockwise := Geometry2D.is_polygon_clockwise(points)
	for i in points.size():
		var p := points[i]
		var q := points[(i + 1) % points.size()]
		var d := q - p
		if d.length() < 0.5:
			continue
		var out := (Vector2(d.y, -d.x) if clockwise else Vector2(-d.y, d.x)).normalized() * -1.0
		var lit := out.dot(Vector2(-0.5, -0.86))
		var c := Color(light, light.a * clampf(lit, 0.0, 1.0)) if lit > 0.0 else Color(dark, dark.a * clampf(-lit, 0.0, 1.0))
		var into := -out * width * 0.5
		RenderingServer.canvas_item_add_line(rid, p + into, q + into, c, width, true)

## Puts [param ornament] on a frame in [param r].
static func ornament(rid: RID, kind: Ornament, r: Rect2, color: Color, size: float) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	match kind:
		Ornament.RIVETS:
			for k in 4:
				var into := Vector2(1 if k in [0, 3] else -1, 1 if k < 2 else -1)
				rivet(rid, corners[k] + into * size * 1.15, size * 0.32, color)
		Ornament.BRACKETS:
			for k in 4:
				var into := Vector2(1 if k in [0, 3] else -1, 1 if k < 2 else -1)
				var c: Vector2 = corners[k] - into * 3.0
				stroke(rid, PackedVector2Array([c + Vector2(into.x * size, 0), c, c + Vector2(0, into.y * size)]), color, 2.5)
		Ornament.DIAMONDS:
			for k in 4:
				var mid: Vector2 = (corners[k] + corners[(k + 1) % 4]) * 0.5
				var s := size * 0.42
				var pts := PackedVector2Array([mid + Vector2(0, -s), mid + Vector2(s, 0), mid + Vector2(0, s), mid + Vector2(-s, 0)])
				fill(rid, pts, color)
				line(rid, pts, color.darkened(0.5), 1.2)
		Ornament.CORNERS:
			for k in 4:
				var into := Vector2(1 if k in [0, 3] else -1, 1 if k < 2 else -1)
				_flourish(rid, corners[k] + into * size * 0.35, into, size, color)
		Ornament.LEAVES:
			_vine(rid, corners[0], Vector2(1, 1), size, color)
			_vine(rid, corners[2], Vector2(-1, -1), size, color)
		Ornament.TAPE:
			for k in [0, 1]:
				var into := Vector2(1 if k == 0 else -1, 1)
				var mid: Vector2 = corners[k] + into * size * 0.30
				var along := Vector2(into.x, -1).normalized() * size * 0.85
				var across := Vector2(along.y, -along.x).normalized() * size * 0.26
				var pts := PackedVector2Array([mid - along - across, mid + along - across, mid + along + across, mid - along + across])
				soft(rid, pts, Color(0, 0, 0, 0.10), 3.0, Vector2(0, 1.5))
				fill(rid, pts, color)
				for i in 4:
					var x := lerpf(-0.8, 0.8, i / 3.0)
					stroke(rid, PackedVector2Array([mid + along * x - across, mid + along * x + across]), Color(1, 1, 1, 0.16), 2.0)

static func rivet(rid: RID, at: Vector2, radius: float, color: Color) -> void:
	dot(rid, at + Vector2(0.6, 1.0), radius * 1.18, Color(0, 0, 0, 0.45))
	dot(rid, at, radius, color.darkened(0.22))
	dot(rid, at + Vector2(-radius, -radius) * 0.18, radius * 0.72, color)
	dot(rid, at + Vector2(-radius, -radius) * 0.34, radius * 0.28, color.lightened(0.55))

## Curls in a corner, growing [param into] the frame.
static func _flourish(rid: RID, at: Vector2, into: Vector2, size: float, color: Color) -> void:
	for flip in [false, true]:
		var pts := PackedVector2Array()
		for i in 26:
			var t := i / 25.0
			var ang := t * TAU * 1.05
			var rad := size * 0.30 * (1.0 - t * 0.86)
			var base := Vector2(size * 1.35 * minf(1.0, t * 2.2) - maxf(0.0, t - 0.45) * size * 0.2, 0.0)
			var p := base + Vector2(sin(ang) * rad * 0.9, (1.0 - cos(ang)) * rad)
			pts.append(at + (Vector2(p.y, p.x) if flip else p) * into)
		stroke(rid, pts, color, maxf(1.2, size * 0.07))
	dot(rid, at + into * size * 0.12, size * 0.12, color)

static func leaf(rid: RID, at: Vector2, angle: float, length: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(Vector2(t * length, -sin(t * PI) * length * 0.24 * (1.25 - t * 0.5)))
	for i in range(11, 0, -1):
		var t := i / 12.0
		pts.append(Vector2(t * length, sin(t * PI) * length * 0.24 * (1.25 - t * 0.5)))
	var xf := Transform2D(angle, at)
	fill(rid, xf * pts, color)
	stroke(rid, xf * PackedVector2Array([Vector2.ZERO, Vector2(length * 0.86, 0)]), color.darkened(0.35), 1.0)

static func _vine(rid: RID, corner: Vector2, into: Vector2, size: float, color: Color) -> void:
	for along in 2:
		var pts := PackedVector2Array()
		var reach := size * (7.0 if along == 0 else 3.6)
		for i in 24:
			var t := i / 23.0
			var p := Vector2(t * reach, sin(t * PI * 3.0) * size * 0.16 * (1.0 - t * 0.6))
			pts.append(corner + (Vector2(p.y, p.x) if along == 1 else p) * into)
		stroke(rid, pts, color.darkened(0.3), maxf(1.4, size * 0.09))
		var n := int(reach / size * 1.6)
		for i in n:
			var t := (i + 0.4) / n
			var p := pts[clampi(int(t * 23.0), 0, 23)]
			var dir := (Vector2(0, 1) if along == 1 else Vector2(1, 0)) * into
			var side := 1.0 if i % 2 == 0 else -1.0
			leaf(rid, p, dir.angle() + side * (0.75 + 0.25 * rand01(i * 5 + along)), size * (0.66 - 0.28 * t), color.lerp(color.lightened(0.25), rand01(i * 3)))

## A gear with [param teeth] teeth.
static func gear_points(at: Vector2, radius: float, teeth: int, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in teeth:
		for j in 4:
			var a := turn + (i + float([0.0, 0.22, 0.5, 0.72][j])) * TAU / teeth
			out.append(at + Vector2(cos(a), sin(a)) * radius * (0.82 if j in [0, 3] else 1.0))
	return out

# --- Pictures of items --------------------------------------------------------------------------

## The pictures an item without an icon can get, and the words in its id or name that pick one.
const PICTURES := {
	"key": ["key"],
	"flask": ["flask", "potion", "vial", "elixir", "tonic", "phial", "brew"],
	"jar": ["salve", "jar", "balm", "ointment", "oil"],
	"food": ["cake", "bread", "food", "berry", "fruit", "meal", "soup", "pie"],
	"heart": ["heart", "life", "vitality"],
	"shard": ["shard", "glass", "crystal", "gem", "splinter", "fragment", "prism"],
	"page": ["page", "letter", "note", "scroll", "map", "chart"],
	"book": ["book", "journal", "ledger", "tome", "diary"],
	"coin": ["coin", "token", "seal", "medal", "badge", "crest"],
	"feather": ["feather", "wing", "plume"],
	"orb": ["orb", "pearl", "eye", "soul", "spirit", "lantern"],
}
## The picture of each category ([enum MDSItemData.Category]) when no word picks one.
const CATEGORY_PICTURES: PackedStringArray = ["key", "flask", "orb", "shard", "coin"]

## Which of [constant PICTURES] stands for an item called [param words] of [param category].
static func picture_for(words: String, category: int) -> String:
	var parts := words.to_lower().replace("_", " ").replace("'", " ").split(" ", false)
	# The last word says what a thing is ("Rusted key", "Ledger page").
	for i in range(parts.size() - 1, -1, -1):
		for kind: String in PICTURES:
			if parts[i].trim_suffix("s") in PICTURES[kind]:
				return kind
	return CATEGORY_PICTURES[clampi(category, 0, CATEGORY_PICTURES.size() - 1)]

static var _pixels: Dictionary = {}

## Draws picture [param kind], [param size] px across, its middle on [param at].
static func picture(rid: RID, kind: String, at: Vector2, size: float, color: Color, accent: Color, look := IconLook.SHADED) -> void:
	var parts := _parts(kind)
	var s := size * 0.5
	if look == IconLook.PIXEL:
		_pixel_picture(rid, kind, parts, at, size, color, accent)
		return
	var xf := Transform2D(Vector2(s, 0), Vector2(0, s), at)
	if look == IconLook.LINE:
		for part in parts:
			var pts: PackedVector2Array = xf * (part[0] as PackedVector2Array)
			if part[1] == "light":
				continue
			fill(rid, pts, Color(accent if part[1] == "accent" else color, 0.16))
			line(rid, pts, accent if part[1] == "accent" else color, maxf(1.4, size * 0.035))
		return
	for part in parts:
		var pts: PackedVector2Array = xf * (part[0] as PackedVector2Array)
		match part[1]:
			"main":
				line(rid, pts, color.darkened(0.62), maxf(2.0, size * 0.06))
				fill(rid, pts, color.lightened(0.18), color.darkened(0.24), true)
			"dark":
				fill(rid, pts, color.darkened(0.5))
			"accent":
				line(rid, pts, accent.darkened(0.55), maxf(1.5, size * 0.04))
				fill(rid, pts, accent.lightened(0.15), accent.darkened(0.2), true)
			"light":
				fill(rid, pts, Color(1, 1, 1, 0.42))

static func _pixel_picture(rid: RID, kind: String, parts: Array, at: Vector2, size: float, color: Color, accent: Color) -> void:
	const N := 16
	if not _pixels.has(kind):
		var grid: Array = []
		for y in N:
			for x in N:
				var p := Vector2((x + 0.5) / N * 2.0 - 1.0, (y + 0.5) / N * 2.0 - 1.0)
				var role := ""
				for part in parts:
					if Geometry2D.is_point_in_polygon(p, part[0]):
						role = part[1]
				grid.append(role)
		_pixels[kind] = grid
	var g: Array = _pixels[kind]
	var px := maxf(1.0, roundf(size / N))
	var o := (at - Vector2(px, px) * N * 0.5).round()
	var filled := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < N and y < N and g[y * N + x] != ""
	for y in range(-1, N + 1):
		for x in range(-1, N + 1):
			var r := Rect2(o + Vector2(x, y) * px, Vector2(px, px))
			if not filled.call(x, y):
				if filled.call(x - 1, y) or filled.call(x + 1, y) or filled.call(x, y - 1) or filled.call(x, y + 1):
					RenderingServer.canvas_item_add_rect(rid, r, color.darkened(0.78))
				continue
			var c: Color = {"main": color, "dark": color.darkened(0.45), "accent": accent, "light": color.lightened(0.65)}[g[y * N + x]]
			if g[y * N + x] in ["main", "accent"]:
				if not filled.call(x, y + 1) or not filled.call(x + 1, y):
					c = c.darkened(0.32)
				elif not filled.call(x, y - 1) or not filled.call(x - 1, y):
					c = c.lightened(0.3)
			RenderingServer.canvas_item_add_rect(rid, r, c)

static func _ring(at: Vector2, r1: float, r2: float, n := 18) -> PackedVector2Array:
	# A ring as one outline, cut open at its right.
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(at + Vector2(cos(TAU * i / n), sin(TAU * i / n)) * r1)
	for i in range(n, -1, -1):
		out.append(at + Vector2(cos(TAU * i / n), sin(TAU * i / n) + 0.001) * r2)
	return out

static func _disc(at: Vector2, r: Vector2, n := 18) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(at + Vector2(cos(TAU * i / n) * r.x, sin(TAU * i / n) * r.y))
	return out

static func _box(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])

## The parts of picture [param kind]: [[points from -1 to 1, role (main, dark, accent, light)], ...].
static func _parts(kind: String) -> Array:
	match kind:
		"key":
			var tilt := Transform2D(PI * 0.25, Vector2.ZERO)
			return [
				[tilt * PackedVector2Array([Vector2(-0.12, -0.2), Vector2(0.12, -0.2), Vector2(0.12, 0.5), Vector2(0.42, 0.5), Vector2(0.42, 0.68), Vector2(0.12, 0.68), Vector2(0.12, 0.78), Vector2(0.36, 0.78), Vector2(0.36, 0.98), Vector2(-0.12, 0.98)]), "main"],
				[tilt * _disc(Vector2(0, -0.52), Vector2(0.42, 0.42)), "main"],
				[tilt * _disc(Vector2(0, -0.52), Vector2(0.18, 0.18)), "dark"],
				[tilt * _box(-0.2, -0.16, 0.4, 0.12), "accent"],
			]
		"flask":
			return [
				[_box(-0.16, -0.86, 0.32, 0.2), "accent"],
				[PackedVector2Array([Vector2(-0.2, -0.66), Vector2(0.2, -0.66), Vector2(0.2, -0.28), Vector2(0.52, 0.04), Vector2(0.64, 0.4), Vector2(0.5, 0.74), Vector2(0.22, 0.88), Vector2(-0.22, 0.88), Vector2(-0.5, 0.74), Vector2(-0.64, 0.4), Vector2(-0.52, 0.04), Vector2(-0.2, -0.28)]), "main"],
				[PackedVector2Array([Vector2(-0.5, 0.22), Vector2(-0.2, 0.14), Vector2(0.16, 0.24), Vector2(0.52, 0.16), Vector2(0.56, 0.42), Vector2(0.44, 0.68), Vector2(0.2, 0.79), Vector2(-0.2, 0.79), Vector2(-0.44, 0.68), Vector2(-0.56, 0.42)]), "accent"],
				[PackedVector2Array([Vector2(-0.36, 0.0), Vector2(-0.24, -0.08), Vector2(-0.34, 0.5), Vector2(-0.46, 0.4)]), "light"],
			]
		"jar":
			return [
				[PackedVector2Array([Vector2(-0.52, -0.38), Vector2(0.52, -0.38), Vector2(0.64, -0.1), Vector2(0.6, 0.6), Vector2(0.42, 0.8), Vector2(-0.42, 0.8), Vector2(-0.6, 0.6), Vector2(-0.64, -0.1)]), "main"],
				[PackedVector2Array([Vector2(-0.6, -0.72), Vector2(0.6, -0.72), Vector2(0.6, -0.38), Vector2(-0.6, -0.38)]), "accent"],
				[_box(-0.34, 0.02, 0.68, 0.42), "dark"],
				[_box(-0.5, -0.2, 0.12, 0.76), "light"],
			]
		"food":
			var loaf := PackedVector2Array()
			for i in 13:
				var a := PI + PI * i / 12.0
				loaf.append(Vector2(cos(a) * 0.82, 0.18 + sin(a) * 0.68))
			loaf.append_array(PackedVector2Array([Vector2(0.74, 0.6), Vector2(0.6, 0.7), Vector2(-0.6, 0.7), Vector2(-0.74, 0.6)]))
			return [
				[loaf, "main"],
				[PackedVector2Array([Vector2(-0.46, -0.16), Vector2(-0.34, -0.24), Vector2(-0.2, 0.16), Vector2(-0.32, 0.22)]), "accent"],
				[PackedVector2Array([Vector2(-0.06, -0.3), Vector2(0.06, -0.34), Vector2(0.14, 0.12), Vector2(0.02, 0.16)]), "accent"],
				[PackedVector2Array([Vector2(0.32, -0.22), Vector2(0.44, -0.2), Vector2(0.46, 0.16), Vector2(0.34, 0.18)]), "accent"],
			]
		"heart":
			var h := PackedVector2Array()
			for i in 28:
				var t := TAU * i / 28.0
				h.append(Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) / 19.0)
			return [[h, "main"], [_disc(Vector2(-0.38, -0.34), Vector2(0.16, 0.12), 10), "light"]]
		"page":
			return [
				[PackedVector2Array([Vector2(-0.56, -0.86), Vector2(0.28, -0.86), Vector2(0.58, -0.54), Vector2(0.58, 0.86), Vector2(-0.56, 0.86)]), "main"],
				[PackedVector2Array([Vector2(0.28, -0.86), Vector2(0.58, -0.54), Vector2(0.28, -0.54)]), "dark"],
				[_box(-0.36, -0.42, 0.62, 0.08), "dark"], [_box(-0.36, -0.16, 0.74, 0.08), "dark"], [_box(-0.36, 0.1, 0.7, 0.08), "dark"], [_box(-0.36, 0.36, 0.4, 0.08), "dark"],
				[_disc(Vector2(0.3, 0.56), Vector2(0.17, 0.17), 12), "accent"],
			]
		"book":
			return [
				[PackedVector2Array([Vector2(-0.68, -0.72), Vector2(-0.54, -0.86), Vector2(0.62, -0.86), Vector2(0.62, 0.62), Vector2(0.7, 0.86), Vector2(-0.56, 0.86), Vector2(-0.68, 0.72)]), "main"],
				[PackedVector2Array([Vector2(-0.54, 0.6), Vector2(0.6, 0.6), Vector2(0.62, 0.76), Vector2(-0.54, 0.76)]), "light"],
				[_box(-0.44, -0.86, 0.1, 1.44), "dark"],
				[PackedVector2Array([Vector2(0.14, -0.56), Vector2(0.4, -0.16), Vector2(0.14, 0.24), Vector2(-0.12, -0.16)]), "accent"],
			]
		"coin":
			return [
				[_disc(Vector2.ZERO, Vector2(0.82, 0.82), 26), "main"],
				[_ring(Vector2.ZERO, 0.68, 0.58, 24), "dark"],
				[PackedVector2Array([Vector2(0, -0.44), Vector2(0.13, -0.13), Vector2(0.44, 0), Vector2(0.13, 0.13), Vector2(0, 0.44), Vector2(-0.13, 0.13), Vector2(-0.44, 0), Vector2(-0.13, -0.13)]), "accent"],
			]
		"feather":
			var f := PackedVector2Array([Vector2(-0.7, 0.86), Vector2(-0.5, 0.3), Vector2(-0.34, -0.2), Vector2(0.06, -0.66), Vector2(0.66, -0.88), Vector2(0.62, -0.4), Vector2(0.4, -0.22), Vector2(0.42, 0.02), Vector2(0.1, 0.18), Vector2(0.06, 0.38), Vector2(-0.36, 0.46)])
			return [[f, "main"], [PackedVector2Array([Vector2(-0.68, 0.8), Vector2(0.5, -0.74), Vector2(0.54, -0.7), Vector2(-0.6, 0.8)]), "dark"]]
		"orb":
			return [
				[_disc(Vector2(0, -0.08), Vector2(0.68, 0.68), 24), "main"],
				[_disc(Vector2(0.04, 0.02), Vector2(0.36, 0.36), 16), "accent"],
				[_disc(Vector2(-0.28, -0.38), Vector2(0.16, 0.11), 10), "light"],
				[PackedVector2Array([Vector2(-0.42, 0.62), Vector2(0.42, 0.62), Vector2(0.56, 0.88), Vector2(-0.56, 0.88)]), "dark"],
			]
	# shard
	return [
		[PackedVector2Array([Vector2(-0.12, -0.94), Vector2(0.4, -0.42), Vector2(0.5, 0.36), Vector2(0.08, 0.94), Vector2(-0.42, 0.5), Vector2(-0.5, -0.34)]), "main"],
		[PackedVector2Array([Vector2(0.4, -0.42), Vector2(0.5, 0.36), Vector2(0.08, 0.94), Vector2(0.02, -0.12)]), "accent"],
		[PackedVector2Array([Vector2(-0.12, -0.94), Vector2(0.02, -0.12), Vector2(-0.5, -0.34)]), "light"],
	]
