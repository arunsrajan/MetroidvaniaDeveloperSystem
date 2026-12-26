@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_current.svg")
class_name MDSCurrent
extends Area2D
## Moving water or air that carries the player: a waterfall that runs up, a draught in a shaft, a
## stream along a tunnel. Inside its [member size] (centred on the node) the player is brought to the
## speed [member flow] at [member strength], and still steers and jumps as anywhere in the air. With
## [member runs_when] it only runs while those conditions are met: a valve ([MDSSwitch]) turns it on,
## or sends one stream to one of several (Mode SET or CYCLE, each current with its own
## [code]flag:<name>=<value>[/code]).
##
## An upward one holds the player at its top ([member holds_at_end]) unless it goes on, through a gate
## in the roof for one. Holding down against it sinks slowly through it ([member sink_speed]).

signal started
signal stopped
signal entered(body: Node2D)
signal left(body: Node2D)

@export var size := Vector2(128, 512):
	set(v):
		size = v.max(Vector2(16, 16))
		_fit_shape()
		queue_redraw()
## The speed it brings the player to (px/s): up is [code](0, -500)[/code].
@export var flow := Vector2(0, -520):
	set(v):
		flow = v
		queue_redraw()
## How hard it pulls (px/s²). Below the player's gravity an upward one only slows the fall.
@export_range(0.0, 20000.0, 10.0) var strength := 3600.0
## It runs only while all of these are met ([code]flag:<name>[/code], an ability, an item). Empty: always.
@export var runs_when: PackedStringArray = []
## The player comes to rest at its far end instead of being thrown out of it.
@export var holds_at_end := true
## How fast the player goes against it while holding the other way (px/s; 0: can't).
@export_range(0.0, 1000.0, 5.0) var sink_speed := 180.0
## It carries enemies too.
@export var carries_enemies := false
@export var color := Color(0.55, 0.85, 1.0, 0.35):
	set(v):
		color = v
		queue_redraw()

## Whether it runs now.
var running := true
var _kit: MDSGameplay
var _time := 0.0

func _ready() -> void:
	_fit_shape()
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = MDSGameplaySetup.player_detect_mask() | (MDSGameplaySetup.bit("enemy") if carries_enemies else 0)
	body_entered.connect(func(b: Node2D) -> void:
		if _carries(b):
			entered.emit(b))
	body_exited.connect(func(b: Node2D) -> void:
		if _carries(b):
			left.emit(b))
	_kit = MDSGameplay.find_from(self)
	if _kit and not runs_when.is_empty():
		_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _check())
		_kit.item_changed.connect(func(_id: String, _n: int) -> void: _check())
		if _kit.get_game():
			_kit.get_game().ability_gained.connect(func(_a: String) -> void: _check())
		running = _kit.are_met(runs_when)
		queue_redraw()

func _check() -> void:
	if not is_inside_tree():
		return
	var on := _kit.are_met(runs_when)
	if on == running:
		return
	running = on
	queue_redraw()
	if on:
		started.emit()
	else:
		stopped.emit()

func _carries(b: Node) -> bool:
	return b is CharacterBody2D and (b.is_in_group(&"player") or carries_enemies and b.is_in_group(&"enemy"))

## Who is in it now.
func bodies() -> Array[CharacterBody2D]:
	var out: Array[CharacterBody2D] = []
	if is_inside_tree() and monitoring and can_process():
		for b in get_overlapping_bodies():
			if _carries(b):
				out.append(b as CharacterBody2D)
	return out

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not running or flow.is_zero_approx():
		return
	var way := flow.normalized()
	for b in bodies():
		var speed := flow.length()
		var p := b as MDSPlayer
		if p:
			if _jumps_out(p):
				continue
			var state: Node = p.machine.current if p.machine else null
			if state is MDSPlayerLedgeGrabState or state is MDSPlayerLedgeClimbState or state is MDSPlayerSwimState or state is MDSPlayerDeadState:
				continue
			var steer := Vector2(p.input_x(), p.input_y()) if p.can_take_input() else Vector2.ZERO
			if sink_speed > 0.0 and steer.dot(way) < -0.5:
				speed = -sink_speed
		if speed > 0.0 and holds_at_end:
			speed = minf(speed, sqrt(_left_to_go(b, way) * strength * 0.35))
		var along := b.velocity.dot(way)
		b.velocity += way * (move_toward(along, speed, strength * delta) - along)

## Whether the player is jumping out of it, and isn't to be held back.
func _jumps_out(_p: MDSPlayer) -> bool:
	return false

## How far the last of [param b] still is from the current's far end (px).
func _left_to_go(b: Node2D, way: Vector2) -> float:
	var r := MDSRisingGround.body_rect(b)
	var end := global_position + size * 0.5 * way.sign()
	var last := Vector2(r.position.x if way.x > 0.0 else r.end.x, r.position.y if way.y > 0.0 else r.end.y)
	return maxf(0.0, (end - last).dot(way))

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

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size * 0.5, size)

func _process(delta: float) -> void:
	if running and is_visible_in_tree():
		_time += delta
		queue_redraw()

func _draw() -> void:
	if not running and not Engine.is_editor_hint():
		return
	draw_rect(get_effect_rect(), color)
	var way := flow.normalized()
	if way.is_zero_approx():
		return
	# Streaks going its way.
	var side := way.orthogonal()
	var length := absf(size.dot(way.abs()))
	var across := absf(size.dot(side.abs()))
	var n := maxi(3, int(across / 24.0))
	for i in n:
		var t := fposmod(_time * flow.length() / length + float(i * 7 % n) / n, 1.0)
		var at := side * ((i + 0.5) / n - 0.5) * across + way * (t - 0.5) * length
		draw_line(at - way * 14.0, at + way * 14.0, color.lightened(0.5), 2.0)
