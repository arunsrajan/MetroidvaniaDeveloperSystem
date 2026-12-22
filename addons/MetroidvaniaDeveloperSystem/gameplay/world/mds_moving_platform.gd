@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_moving_platform.svg")
class_name MDSMovingPlatform
extends MDSPlatform
## A platform that moves along a route: [member points] (offsets from where it is placed), or the
## curve of the [Path2D] [member path] names. PING_PONG goes to the last point and back, LOOP goes
## round and back to the first, ONCE goes to the last point and stays there (a step that rises when a
## puzzle is solved: with ON_CONDITION it is there already when its room loads with the condition
## met). It waits [member wait] seconds at each end (LOOP: at the first
## point). [member start]: ALWAYS moves from the start, ON_TOUCH once the player stands on it,
## ON_CONDITION once [member condition] is met (a switch's [code]flag:lever_1[/code], an ability,
## an item). The player rides it.
##
## The Room view draws its route with a handle on each point to drag. [MDSRoomCheck] counts it as
## a floor at its ends and all along its route.

## It reached the point [param index] of its route (an end, or the first point of a loop).
signal arrived(index: int)

enum Mode { PING_PONG, LOOP, ONCE }
enum Start { ALWAYS, ON_TOUCH, ON_CONDITION }

## The route: points (px) from where it is placed, in the room's axes. The first is usually (0, 0).
@export var points := PackedVector2Array([Vector2.ZERO, Vector2(192, 0)]):
	set(v):
		points = v
		queue_redraw()
## A [Path2D] whose curve is the route instead of [member points] (from where the platform is placed).
@export var path: NodePath
@export var mode: Mode = Mode.PING_PONG:
	set(v):
		mode = v
		queue_redraw()
## Speed along the route (px/s).
@export var speed := 80.0
## Seconds it waits at each end (LOOP: at the first point).
@export var wait := 0.5
@export var start: Start = Start.ALWAYS
## ON_CONDITION: an MDS condition, such as [code]flag:lever_1[/code], [code]dash[/code] or
## [code]item:red_key[/code].
@export var condition := ""

var running := false
## How far along the route it is (px).
var distance := 0.0
var _origin := Vector2.ZERO
var _route := PackedVector2Array()
var _lengths := PackedFloat32Array() ## distance from the first point to each point
var _dir := 1.0
var _wait_left := 0.0
var _poll := 0.0

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_origin = position
	_route = route()
	_lengths = MDSMovingPlatform.lengths_of(_route)
	running = start == Start.ALWAYS
	_wait_left = wait if running else 0.0
	if mode == Mode.ONCE and start == Start.ON_CONDITION and _is_condition_met():
		distance = route_length()
		position = _origin + MDSMovingPlatform.point_along(_route, _lengths, distance)

## The route as offsets from where it was placed: [member path]'s curve, else [member points]
## (LOOP: closed back to the first point).
func route() -> PackedVector2Array:
	var out := PackedVector2Array()
	var p := get_node_or_null(path) as Path2D if not path.is_empty() and is_inside_tree() else null
	if p and p.curve and p.curve.point_count >= 2:
		var to_parent := (get_parent() as Node2D).get_global_transform().affine_inverse() * p.get_global_transform() if get_parent() is Node2D else p.transform
		var here := position if Engine.is_editor_hint() or _origin == Vector2.ZERO else _origin
		for q in p.curve.get_baked_points():
			out.append(to_parent * q - here)
	else:
		out = points.duplicate()
	if out.is_empty():
		out.append(Vector2.ZERO)
	if mode == Mode.LOOP and out.size() > 2 and out[0] != out[out.size() - 1]:
		out.append(out[0])
	return out

## Distances from the first point to each point of [param pts].
static func lengths_of(pts: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		out.append(out[i - 1] + pts[i - 1].distance_to(pts[i]))
	return out

## The point [param d] px along [param pts] ([param lengths] from [method lengths_of]).
static func point_along(pts: PackedVector2Array, lengths: PackedFloat32Array, d: float) -> Vector2:
	if pts.size() < 2:
		return pts[0] if not pts.is_empty() else Vector2.ZERO
	for i in range(1, pts.size()):
		if d <= lengths[i] or i == pts.size() - 1:
			var seg := lengths[i] - lengths[i - 1]
			return pts[i - 1].lerp(pts[i], clampf((d - lengths[i - 1]) / seg, 0.0, 1.0) if seg > 0.0 else 0.0)
	return pts[pts.size() - 1]

## Points every [param step] px along [param pts], its ends included.
static func samples(pts: PackedVector2Array, step: float) -> PackedVector2Array:
	var lengths := lengths_of(pts)
	var total := lengths[lengths.size() - 1]
	var out := PackedVector2Array()
	var n := maxi(1, ceili(total / maxf(step, 1.0)))
	for i in n + 1:
		out.append(point_along(pts, lengths, total * i / n))
	return out

## The length of its route (px).
func route_length() -> float:
	return _lengths[_lengths.size() - 1] if not _lengths.is_empty() else 0.0

## Starts it moving (as touching or its condition would).
func start_moving() -> void:
	running = true

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if mode == Mode.ONCE and distance >= route_length():
		return
	if not running:
		_check_start(delta)
		return
	if _wait_left > 0.0:
		_wait_left -= delta
		return
	var total := route_length()
	if total <= 0.0:
		return
	distance += speed * delta * _dir
	if mode == Mode.LOOP:
		if distance >= total:
			distance = fmod(distance, total)
			_wait_left = wait
			arrived.emit(0)
	elif distance >= total:
		distance = total
		_dir = -1.0
		_wait_left = wait
		arrived.emit(_route.size() - 1)
	elif distance <= 0.0:
		distance = 0.0
		_dir = 1.0
		_wait_left = wait
		arrived.emit(0)
	position = _origin + MDSMovingPlatform.point_along(_route, _lengths, distance)

func _check_start(delta: float) -> void:
	match start:
		Start.ON_TOUCH:
			if is_stood_on():
				start_moving()
		Start.ON_CONDITION:
			_poll -= delta
			if _poll <= 0.0:
				_poll = 0.25
				if _is_condition_met():
					start_moving()

func _is_condition_met() -> bool:
	var kit := MDSGameplay.find_from(self)
	return kit != null and kit.are_met(PackedStringArray([condition]))

func room_check_floors() -> Array:
	var out: Array = []
	var floor_outline := MDSGeometry.rect_polygon(get_effect_rect())
	for off in MDSMovingPlatform.samples(route(), 32.0):
		var local := transform.basis_xform_inv(off)
		var moved := PackedVector2Array()
		for q in floor_outline:
			moved.append(q + local)
		out.append({"outline": moved, "one_way": one_way})
	return out

func platform_kind() -> String:
	return "moving"

func _draw() -> void:
	super()
	if not Engine.is_editor_hint():
		return
	# The route, in the room's axes from where it is placed, with the platform at its last point.
	var pts := route()
	var local := PackedVector2Array()
	for q in pts:
		local.append(transform.basis_xform_inv(q))
	if local.size() >= 2:
		draw_polyline(local, Color(color.lightened(0.4), 0.8), 2.0)
		draw_rect(Rect2(local[local.size() - 1] - size * 0.5, size), Color(color, 0.25), false, 1.0)
	for q in local:
		draw_circle(q, 4.0, Color(1, 1, 1, 0.8))
