@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_conveyor.svg")
class_name MDSConveyor
extends StaticBody2D
## A conveyor belt: solid ground of [member size] (centred on the node) that carries what stands
## on it at [member speed] px/s (positive: to the right), through the body's constant velocity, so
## the player walks faster one way and slower the other. [member running] stops and starts it
## (for a switch: [code]switched.connect(func(on): belt.running = on)[/code]).

@export var speed := 120.0:
	set(v):
		speed = v
		_apply_speed()
		queue_redraw()
@export var running := true:
	set(v):
		running = v
		_apply_speed()
@export var size := Vector2(192, 24):
	set(v):
		size = v.max(Vector2(16, 8))
		_fit_shape()
		queue_redraw()
@export var color := Color(0.32, 0.33, 0.36):
	set(v):
		color = v
		queue_redraw()

var _scroll := 0.0

func _ready() -> void:
	_fit_shape()
	if Engine.is_editor_hint():
		return
	collision_layer = MDSGameplaySetup.bit("world")
	collision_mask = 0
	_apply_speed()

func _apply_speed() -> void:
	constant_linear_velocity = Vector2(speed if running else 0.0, 0.0)

func _fit_shape() -> void:
	if not is_inside_tree():
		return
	var cs := get_node_or_null(^"Shape") as CollisionShape2D
	if not cs:
		cs = CollisionShape2D.new()
		cs.name = "Shape"
		add_child(cs)
	if not cs.shape is RectangleShape2D:
		cs.shape = RectangleShape2D.new()
	(cs.shape as RectangleShape2D).size = size

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not running:
		return
	_scroll = fmod(_scroll + speed * delta, 24.0)
	queue_redraw()

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size * 0.5, size)

## Where it can be stood on, for [MDSRoomCheck].
func room_check_floors() -> Array:
	return [{"outline": MDSGeometry.rect_polygon(get_effect_rect()), "one_way": false}]

func platform_kind() -> String:
	return "conveyor"

func _draw() -> void:
	var r := get_effect_rect()
	draw_rect(r, color)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4.0)), color.lightened(0.25))
	var dir := signf(speed) if speed != 0.0 else 1.0
	var x := r.position.x + fposmod(_scroll, 24.0)
	while x < r.end.x - 6.0:
		var y := r.position.y + r.size.y * 0.5
		draw_polyline(PackedVector2Array([Vector2(x - 4.0 * dir, y - 4.0), Vector2(x, y), Vector2(x - 4.0 * dir, y + 4.0)]), color.lightened(0.45), 2.0)
		x += 24.0
