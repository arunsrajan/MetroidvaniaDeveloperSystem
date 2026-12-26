@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_wave.svg")
class_name MDSWave
extends Area2D
## A wave that runs along the floor when it is sent ([method send]: by an [MDSTippingBasin] it is under,
## or by game code), as far as [member run], or to the first wall. It knocks enemies off their feet, hurts
## and dazes them, and carries the player along without hurting them, faster than they run.
##
## Until it is sent, and after, it isn't there. In MDS 2.5D an [code]MDS25DObject[/code] under it that names
## a [code]part[/code] of the room's 3D scene is what is seen of it: made where the node is placed, its foot
## on the floor. It is turned round for a wave that runs to the left.

## It has set off to [param side] (-1 left, 1 right).
signal sent(side: int)
## It has run out.
signal ended
## It has knocked [param enemy] over.
signal knocked_over(enemy: MDSEnemy)

@export var size := Vector2(112, 72):
	set(v):
		size = v.max(Vector2(16, 16))
		_fit_shape()
		queue_redraw()
## How far it runs (px).
@export_range(32.0, 4000.0, 1.0, "or_greater") var run := 480.0:
	set(v):
		run = v
		queue_redraw()
## How fast (px/s).
@export_range(50.0, 2000.0, 5.0) var speed := 430.0
## The highest step it runs over (px); a higher one stops it.
@export_range(0.0, 200.0, 1.0) var climbs := 20.0
@export_group("Hits")
## Damage to an enemy it knocks over (0: only dazed).
@export var enemy_damage := 3
## Seconds an enemy it knocked over is dazed.
@export var stun := 1.6
## How high it throws an enemy (px).
@export var throw_height := 56.0
## It takes the player along.
@export var carries_player := true
@export_group("")
@export var color := Color(0.55, 0.85, 0.95, 0.6):
	set(v):
		color = v
		queue_redraw()

## Whether it runs now.
var running := false
var _way := 1.0
var _left := 0.0
var _hit := {}
var _up := 0.0 ## how much of it is out of the floor (0 to 1)
var _floor := 0.0

func _ready() -> void:
	_fit_shape()
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = MDSGameplaySetup.player_detect_mask() | MDSGameplaySetup.bit("enemy")
	monitorable = false
	visible = false
	monitoring = false

## Sends it off from [param from] (global; from the floor under it) to [param side] (-1 left, 1 right), to
## run [param part] (0 to 1) of [member run].
func send(from: Vector2, side: float, part := 1.0) -> void:
	var y := _floor_under(from, 4000.0)
	if y == INF:
		return
	running = true
	_way = 1.0 if side >= 0.0 else -1.0
	_left = run * clampf(part, 0.05, 1.0)
	_hit.clear()
	_up = 0.0
	_floor = y
	global_rotation = 0.0
	global_position = Vector2(from.x, y + size.y)
	set_meta(MDSInDepth.TURN, 0.0 if _way > 0.0 else PI)
	visible = true
	monitoring = true
	sent.emit(int(_way))

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not running:
		return
	# Out of the floor as it starts, back into it as it runs out.
	_up = minf(move_toward(_up, 1.0, delta * 8.0), clampf(_left / 90.0, 0.0, 1.0))
	var go := speed * delta
	_left -= go
	var ahead := global_position.x + _way * go
	var y := _floor_under(Vector2(ahead, _floor - climbs - 1.0), climbs + 600.0)
	if _left <= 0.0 or y == INF or _wall_ahead(ahead):
		_end()
		return
	_floor = y if y < _floor else move_toward(_floor, y, delta * 700.0)
	global_rotation = 0.0
	global_position = Vector2(ahead, _floor + (1.0 - _up) * size.y)
	for b in get_overlapping_bodies():
		_take(b, delta)

func _take(b: Node2D, delta: float) -> void:
	if b is MDSPlayer:
		var p := b as MDSPlayer
		var holds := p.machine != null and p.machine.get_state() in MDSPlatform.HOLDS_ON
		if carries_player and not holds and p.velocity.x * _way < speed:
			p.velocity.x = move_toward(p.velocity.x, _way * speed, 6000.0 * delta)
		return
	var en := b as MDSEnemy
	if not en or en.dying or _hit.has(en) or MDSPlane.apart(self, en):
		return
	_hit[en] = true
	if en is MDSBoss:
		return
	if enemy_damage > 0 and en.health:
		en.health.apply_damage(MDSDamageInfo.make(enemy_damage, "physical", self))
	if not en.dying:
		en.stun(stun)
	# After the hurt, whose own push would take it back.
	en.velocity = Vector2(_way * speed * 0.9, -sqrt(2.0 * maxf(en.gravity, 1.0) * throw_height))
	knocked_over.emit(en)

func _end() -> void:
	running = false
	visible = false
	set_deferred(&"monitoring", false)
	ended.emit()

func _ray(from: Vector2, to: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(from, to, MDSGameplaySetup.bit("world"))
	var over := get_parent() as CollisionObject2D
	if over:
		q.exclude = [over.get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(q)

func _floor_under(from: Vector2, deep: float) -> float:
	var hit := _ray(from, from + Vector2(0, deep))
	return (hit.position as Vector2).y if not hit.is_empty() else INF

func _wall_ahead(x: float) -> bool:
	var at := Vector2(global_position.x, _floor - climbs - 2.0)
	return not _ray(at, Vector2(x + _way * size.x * 0.25, at.y)).is_empty()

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
	cs.position = Vector2(0, -size.y * 0.5)

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size.x * 0.5, -size.y, size.x, size.y)

func _draw() -> void:
	var c := color if not Engine.is_editor_hint() else Color(color, 0.35)
	var top := PackedVector2Array([Vector2(-size.x * 0.5, 0)])
	for i in range(1, 12):
		var t := i / 12.0
		top.append(Vector2((t - 0.5) * size.x, -size.y * sin(PI * t)))
	top.append(Vector2(size.x * 0.5, 0))
	draw_colored_polygon(top, c)
	if Engine.is_editor_hint():
		draw_dashed_line(Vector2(-run, -4), Vector2(run, -4), c.lightened(0.3), 1.0, 8.0)
