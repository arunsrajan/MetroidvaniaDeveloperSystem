@tool
class_name MDSPathStamps
extends RefCounted
## Lays the sprites of an [MDSStampSet] along a drawn path: the Stamps tool's Path mode and
## [code]mds_room_stamp_path[/code]. No editor dependencies.
##
## The path is a stroke (open, not a closed outline), smoothed through its points. Pieces go
## along it end to end (each piece's width, less [code]overlap[/code]), or every
## [code]spacing[/code] px. Each piece:
## - stands on the path with its anchor (the bottom middle), sunk [code]sink[/code] px into it,
##   or, with [code]stand[/code] under, hangs from it with its top on the path: terrain pieces
##   drawn along the ground's surface;
## - turns with the path ([code]align[/code], never more than [code]max_tilt[/code]): on a slope
##   it leans with the slope;
## - is picked by how steep the path is there: [code]flat[/code], [code]slope[/code] and
##   [code]wall[/code] name a category of the set for each (with [code]by_slope[/code], the set's
##   own categories are matched by name: ledge on the flat and, turned, on slopes, cliff on walls;
##   a ramp drawn sloped would lean twice as much turned, so it is used only when named). Pieces on
##   walls stand upright ([code]upright_walls[/code]) and are stacked by their height;
## - which side of the stroke is "up" ([code]side[/code]): auto takes the side that faces the
##   sky on average, so a stroke drawn right to left makes the same ground as one drawn left to
##   right.
##
## [method place] returns where the pieces go, [method describe] what was made of them.

## The options and their defaults.
const DEFAULTS := {
	"category": "", ## sprites used where flat/slope/wall name none ("" = every sprite)
	"flat": "", "slope": "", "wall": "", ## a category for each steepness ("" = category)
	"by_slope": false, ## match the set's categories by name (see SLOPE_NAMES) where flat/slope/wall are empty; slopes take the flat ones, turned
	"slope_angle": 20.0, ## steeper than this (degrees from level) is a slope
	"wall_angle": 60.0, ## steeper than this is a wall
	"spacing": 0.0, ## px between pieces; 0: end to end
	"overlap": 0.3, ## end to end: how much of a piece the next one covers (0..0.9)
	"align": 1.0, ## 0 upright .. 1 turned with the path
	"max_tilt": 70.0, ## never turned more than this (degrees)
	"upright_walls": true, ## pieces on walls stand upright, stacked by their height
	"side": "auto", ## which side of the stroke is up: auto, left (of the way it is drawn), right
	"scale": 1.0,
	"scale_jitter": 0.12, ## random: sizes vary this much either way
	"flip": "random", ## random, none, or outward (mirrored where the up side faces left)
	"stand": "on", ## on: pieces stand on the path (plants, rocks); under: they hang from it, their top on the path (terrain pieces)
	"sink": 8.0, ## on: px pieces sit into the path; under: px their top rises above it
	"smooth": true, ## round the stroke through its points
	"random": true, ## random pieces of the category, sizes and flips; off: one sprite (pick), as it is
	"pick": -1, ## random off: the sprite (index in the set) laid where its category is used; elsewhere, and when -1, each category's first
	"seed": 0,
}
## The category names [code]by_slope[/code] looks for, in order, for each steepness. Slopes
## take the flat pieces, turned to the slope: a piece drawn sloped (a ramp) leans twice as much
## turned, so name it for [code]slope[/code] when wanted (with [code]align[/code] 0 it stays as
## drawn).
const SLOPE_NAMES := {
	"flat": ["flat", "ledge", "ground", "floor", "platform", "top", "block", "moss", "grass"],
	"slope": ["flat", "ledge", "ground", "floor", "platform", "top", "block", "moss", "grass"],
	"wall": ["wall", "cliff", "column", "pillar", "side"],
}
const KINDS: PackedStringArray = ["flat", "slope", "wall"]
## Path points closer than this (px) are merged.
const MIN_STEP := 2.0
## Most pieces one path makes.
const MOST := 2000

## Flat, slope or wall: how steep the path is [param d] px along it.
static func _kind_at(path: PackedVector2Array, lengths: PackedFloat32Array, d: float, up_sign: float, o: Dictionary) -> String:
	var t: Vector2 = _sample(path, lengths, d).tangent
	var up := Vector2(t.y, -t.x) * up_sign
	var steep := rad_to_deg(acos(clampf(absf(up.dot(Vector2.UP)), 0.0, 1.0)))
	if steep > float(o.wall_angle):
		return "wall"
	if steep > float(o.slope_angle):
		return "slope"
	return "flat"

## Where the pieces go along [param points] (scene px): an array of
## [code]{index, position, rotation (radians), scale (Vector2, x negative when mirrored), kind}[/code],
## [code]kind[/code] being flat, slope or wall. Empty when the path is shorter than two points or
## the set has no sprites.
static func place(points: PackedVector2Array, stamp_set: MDSStampSet, options := {}) -> Array[Dictionary]:
	var o := DEFAULTS.duplicate()
	o.merge(options, true)
	var out: Array[Dictionary] = []
	if not stamp_set or stamp_set.regions.is_empty():
		return out
	var path := _clean(points)
	if path.size() < 2:
		return out
	if o.smooth and path.size() >= 3:
		path = smooth_open(path)
	var lengths := _lengths(path)
	var total: float = lengths[lengths.size() - 1]
	if total < 1.0:
		return out
	var up_sign := _up_sign(path, str(o.side))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(int(o.seed))
	var picks := {}
	for k in KINDS:
		picks[k] = _picks_for(stamp_set, k, o)
	var pick := int(o.pick)
	var overlap := clampf(float(o.overlap), 0.0, 0.9)
	var spacing := maxf(float(o.spacing), 0.0)
	var max_tilt := deg_to_rad(clampf(float(o.max_tilt), 0.0, 180.0))
	var d := 0.0
	var first := true
	while d <= total + 0.01 and out.size() < MOST:
		var kind := _kind_at(path, lengths, d, up_sign, o)
		var list: Array[int] = picks[kind]
		if list.is_empty():
			break
		var index: int = list[rng.randi_range(0, list.size() - 1)] if o.random else (pick if pick in list else list[0])
		var k := float(o.scale) * (1.0 + (rng.randf_range(-1.0, 1.0) * float(o.scale_jitter) if o.random else 0.0))
		var size: Vector2 = stamp_set.regions[index].size * k
		var anchor := stamp_set.anchor(index)
		var wall_up := kind == "wall" and bool(o.upright_walls)
		# How much path a piece covers: its width, or its height when it stands on a wall.
		var extent := size.y if wall_up else size.x
		if first and spacing <= 0.0:
			# End to end, the first piece starts at the path's start rather than centred on it.
			d = minf(extent * (1.0 - overlap) * 0.5, total)
		first = false
		var at := _sample(path, lengths, d)
		var tangent: Vector2 = at.tangent
		var up := Vector2(tangent.y, -tangent.x) * up_sign
		var rot := 0.0
		if not wall_up:
			var lean := atan2(up.x, -up.y)
			if absf(lean) > PI * 0.5 + 0.001 and absf(lean) > max_tilt:
				# Up points down (under a ceiling): upright rather than tipped to the limit.
				lean = 0.0
			rot = clampf(lean, -max_tilt, max_tilt) * clampf(float(o.align), 0.0, 1.0)
		var flip := 1.0
		match str(o.flip):
			"random":
				flip = -1.0 if (o.random and rng.randf() < 0.5) else 1.0
			"outward":
				flip = -1.0 if up.x < -0.2 else 1.0
		var sink := float(o.sink)
		var under := str(o.stand) == "under"
		var pos: Vector2 = at.position
		if wall_up:
			# Upright, mirrored to face out of the wall, its middle level with this point:
			# standing out of the wall, or (under) set into it with its face on the line.
			flip = -1.0 if up.x < 0.0 else 1.0
			pos += up * ((size.x * 0.5 - sink) * (-1.0 if under else 1.0))
			pos.y += (anchor.y - 0.5) * size.y
		else:
			# The piece's own up, once turned.
			var u := Vector2(sin(rot), -cos(rot))
			if under:
				# Its top on the path, sink px above it (a lip of moss over the edge).
				pos += u * (sink - anchor.y * size.y)
			else:
				pos -= u * sink
		out.append({"index": index, "position": pos, "rotation": rot, "scale": Vector2(k * flip, k), "kind": kind})
		d += spacing if spacing > 0.0 else maxf(extent * (1.0 - overlap), 4.0)
	return out

## How many pieces of each kind [param placed] (from [method place]) has.
static func describe(placed: Array) -> Dictionary:
	var counts := {"flat": 0, "slope": 0, "wall": 0}
	for p: Dictionary in placed:
		counts[p.kind] = int(counts.get(p.kind, 0)) + 1
	return counts

## The sprites a steepness [param kind] uses: its own category, a category matched by name
## (by_slope), else [code]category[/code], else every sprite.
static func _picks_for(stamp_set: MDSStampSet, kind: String, o: Dictionary) -> Array[int]:
	var name := str(o.get(kind, ""))
	if name.is_empty() and o.by_slope:
		name = match_category(stamp_set, kind)
	if not name.is_empty():
		var own := stamp_set.indices(name)
		if not own.is_empty():
			return own
	var fallback := stamp_set.indices(str(o.category))
	return fallback if not fallback.is_empty() else stamp_set.indices("")

## The category of [param stamp_set] whose name says it is for [param kind] (flat, slope,
## wall): the first of [constant SLOPE_NAMES] found among its categories (or contained in one).
## "" when none.
static func match_category(stamp_set: MDSStampSet, kind: String) -> String:
	var cats := stamp_set.get_categories()
	for want: String in SLOPE_NAMES.get(kind, []):
		for c in cats:
			if c.to_lower() == want:
				return c
	for want: String in SLOPE_NAMES.get(kind, []):
		for c in cats:
			if c.to_lower().contains(want):
				return c
	return ""

## An open stroke rounded through its points (centripetal Catmull-Rom), its ends kept.
static func smooth_open(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size()
	if n < 3:
		return pts
	var out := PackedVector2Array()
	for i in n - 1:
		var p0 := pts[maxi(i - 1, 0)] if i > 0 else pts[0] * 2.0 - pts[1]
		var p1 := pts[i]
		var p2 := pts[i + 1]
		var p3 := pts[i + 2] if i + 2 < n else pts[n - 1] * 2.0 - pts[n - 2]
		var steps := clampi(int(p1.distance_to(p2) / 8.0), 1, 32)
		for s in steps:
			out.append(MDSFreeform._centripetal(p0, p1, p2, p3, float(s) / steps))
	out.append(pts[n - 1])
	return out

static func _clean(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		if out.is_empty() or p.distance_to(out[out.size() - 1]) >= MIN_STEP:
			out.append(p)
	return out

static func _lengths(path: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		out.append(out[i - 1] + path[i].distance_to(path[i - 1]))
	return out

## The point [param d] px along the path, and the way it goes there (averaged over a few px,
## so a jittery stroke doesn't jitter the pieces).
static func _sample(path: PackedVector2Array, lengths: PackedFloat32Array, d: float) -> Dictionary:
	var total := lengths[lengths.size() - 1]
	var pos := _point_at(path, lengths, clampf(d, 0.0, total))
	var a := _point_at(path, lengths, clampf(d - 12.0, 0.0, total))
	var b := _point_at(path, lengths, clampf(d + 12.0, 0.0, total))
	var t := (b - a).normalized()
	if t == Vector2.ZERO:
		t = (path[path.size() - 1] - path[0]).normalized()
	return {"position": pos, "tangent": t}

static func _point_at(path: PackedVector2Array, lengths: PackedFloat32Array, d: float) -> Vector2:
	var i := lengths.bsearch(d)
	if i <= 0:
		return path[0]
	if i >= path.size():
		return path[path.size() - 1]
	var seg := lengths[i] - lengths[i - 1]
	var t := (d - lengths[i - 1]) / seg if seg > 0.0 else 0.0
	return path[i - 1].lerp(path[i], t)

## 1 when the left side of the way the stroke is drawn is up, -1 when the right side is.
static func _up_sign(path: PackedVector2Array, side: String) -> float:
	match side:
		"left":
			return 1.0
		"right":
			return -1.0
	# auto: the side that faces the sky over the whole stroke; for a stroke mostly up or down
	# (a wall), the side the stroke's ends bend towards is the open one.
	var sum := Vector2.ZERO
	for i in range(1, path.size()):
		var t := path[i] - path[i - 1]
		sum += Vector2(t.y, -t.x)
	if absf(sum.y) >= absf(sum.x) * 0.25:
		return 1.0 if sum.y <= 0.0 else -1.0
	return 1.0 if sum.x * (path[path.size() - 1] - path[0]).y >= 0.0 else -1.0
