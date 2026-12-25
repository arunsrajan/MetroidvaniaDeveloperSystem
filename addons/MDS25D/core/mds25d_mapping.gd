@tool
class_name MDS25DMapping
extends RefCounted
## Where the 2D world is drawn in 3D, for everything an [MDS25DView] shows (rooms, characters, props,
## objects, lights, effects) and its cameras. Plainly it is [MDS25DSpace]: a 2D point (x, y) at
## (x / ppm, -y / ppm, depth). Two things change it:
## - [b]An orthographic camera with a tilt[/b] ([member tilt]): the camera looks down at the play
##   plane by that angle, and the 3D world is stretched up by 1 / cos(tilt), so the play plane is
##   still drawn exactly where the 2D world is, while the tops of the ground and things behind the
##   play plane show (higher on screen the further back they are).
## - [b]A depth path[/b] ([MDS25DPath], [method set_path]): the play plane bends in 3D at the path's
##   bends (a corridor turning into the screen or out of it). The 2D game still runs straight; only
##   the drawing bends, and the camera turns with it.
## - [b]An area that is a ring[/b] ([method MDSWorld.get_area_ring], [method set_ring]): the play plane
##   goes once round a circle over the area's width, so its right edge meets its left one: a walk
##   round a tower, seen from outside, with what the tower holds in the middle behind it.

## Pixels in one metre.
var ppm := MDS25DSpace.DEFAULT_PPM
## The orthographic camera's tilt (degrees down; 0: straight on, and no stretch).
var tilt := 0.0
## The bends of the play plane, sorted by where they start: {u0, u1 (m along x), a0, a1 (heading,
## rad), p0 (Vector2: the rail's x, z where the bend starts)}.
var _bends: Array = []

func _init(p_ppm := MDS25DSpace.DEFAULT_PPM, p_tilt := 0.0) -> void:
	ppm = p_ppm
	tilt = p_tilt

## How much the 3D world is stretched up (1 without a tilt).
func stretch() -> float:
	return 1.0 / cos(deg_to_rad(clampf(tilt, 0.0, 80.0)))

## Bends the play plane by [param path] (null: straight again).
func set_path(path: MDS25DPath) -> void:
	set_bends(path.world_bends() if path else [])

## Bends the play plane: [param bends] is a list of Vector3(x px, angle degrees, radius px), x in
## the 2D world. A positive angle turns the corridor into the screen (away from the camera).
func set_bends(bends: Array) -> void:
	_bends.clear()
	var list := bends.duplicate()
	list.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var heading := 0.0
	var u_end := -INF ## where the last bend ended (m)
	var pos := Vector2.ZERO ## the rail at u_end (x, z)
	for b: Vector3 in list:
		var turn := deg_to_rad(b.y)
		if is_zero_approx(turn):
			continue
		var radius_m := maxf((b.z if b.z > 0.0 else 256.0) / ppm, 0.01)
		var length := radius_m * absf(turn)
		var u0 := b.x / ppm - length * 0.5
		if u0 < u_end:
			u0 = u_end
		# The rail where this bend starts: straight on from the last one.
		var p0: Vector2
		if _bends.is_empty():
			p0 = Vector2(u0, 0.0)
		else:
			p0 = pos + _dir(heading) * (u0 - u_end)
		var bend := {"u0": u0, "u1": u0 + length, "a0": heading, "a1": heading + turn, "p0": p0}
		_bends.append(bend)
		pos = _arc(bend, length)
		heading += turn
		u_end = u0 + length

## Bends the play plane into a circle that is [param width] px round, x and x + width the same place in
## 3D, from [param x] px. It is laid a turn further to each side too, for a view over its edges.
func set_ring(x: float, width: float) -> void:
	set_bends([Vector3(x + width * 0.5, 1080.0, width / TAU)] if width > 0.0 else [])

## How far (m) the middle of a ring [param width] px round is behind the play plane.
func ring_radius(width: float) -> float:
	return width / TAU / ppm

## Whether the play plane bends anywhere.
func has_bends() -> bool:
	return not _bends.is_empty()

## Where the bends start and end, in 2D x (px): for cutting ground into straight strips.
func bend_cuts(step_px := 0.0) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for b: Dictionary in _bends:
		var x0: float = b.u0 * ppm
		var x1: float = b.u1 * ppm
		out.append(x0)
		var n := maxi(2, ceili(absf(b.a1 - b.a0) / deg_to_rad(7.5)))
		if step_px > 0.0:
			n = maxi(n, ceili((x1 - x0) / step_px))
		for i in range(1, n):
			out.append(lerpf(x0, x1, float(i) / n))
		out.append(x1)
	return out

static func _dir(heading: float) -> Vector2:
	# Along the rail, in (x, z): heading 0 runs along +x, turning toward -z (into the screen).
	return Vector2(cos(heading), -sin(heading))

static func _normal(heading: float) -> Vector2:
	# Toward the camera, in (x, z).
	return Vector2(sin(heading), cos(heading))

## The rail at [param s] metres into a bend (x, z).
static func _arc(b: Dictionary, s: float) -> Vector2:
	var length: float = b.u1 - b.u0
	var a0: float = b.a0
	if length <= 0.000001:
		return b.p0
	var k: float = (b.a1 - b.a0) / length
	if absf(k) < 0.000001:
		return (b.p0 as Vector2) + _dir(a0) * s
	return (b.p0 as Vector2) + Vector2(sin(a0 + k * s) - sin(a0), cos(a0 + k * s) - cos(a0)) / k

## The rail (x, z) and heading (rad) at 2D x [param x] (px).
func rail(x: float) -> Array:
	var u := x / ppm
	if _bends.is_empty() or u <= _bends[0].u0:
		return [Vector2(u, 0.0), 0.0]
	var last: Dictionary = _bends[0]
	for b: Dictionary in _bends:
		if u < b.u0:
			# On the straight between the last bend and this one.
			return [_arc(last, last.u1 - last.u0) + _dir(last.a1) * (u - last.u1), last.a1]
		if u <= b.u1:
			var s: float = u - b.u0
			var length: float = b.u1 - b.u0
			return [_arc(b, s), lerpf(b.a0, b.a1, s / length if length > 0.0 else 1.0)]
		last = b
	return [_arc(last, last.u1 - last.u0) + _dir(last.a1) * (u - last.u1), last.a1]

## The 3D point the 2D point [param p] (px) is drawn at, [param depth] metres in front of (+) or
## behind (-) the play plane.
func to_world(p: Vector2, depth := 0.0) -> Vector3:
	var y := -p.y / ppm * stretch()
	if _bends.is_empty():
		return Vector3(p.x / ppm, y, depth)
	var r := rail(p.x)
	var at: Vector2 = r[0] + _normal(r[1]) * depth
	return Vector3(at.x, y, at.y)

## Which way the corridor runs at 2D x [param x] (rad about up; 0 along +x).
func heading_at(x: float) -> float:
	return 0.0 if _bends.is_empty() else float(rail(x)[1])

## Toward the camera at 2D x [param x] (a level unit vector).
func normal_at(x: float) -> Vector3:
	var n := _normal(heading_at(x))
	return Vector3(n.x, 0.0, n.y)

## The basis of a thing standing at 2D x [param x]: turned with the corridor, stretched up with the
## tilt.
func basis_at(x: float) -> Basis:
	return Basis.from_scale(Vector3(1.0, stretch(), 1.0)) * Basis(Vector3.UP, heading_at(x))

## Where a thing standing at the 2D point [param p] (px) is and how it is turned, in one.
func place_at(p: Vector2, depth := 0.0) -> Transform3D:
	return Transform3D(basis_at(p.x), to_world(p, depth))
