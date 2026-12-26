@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_seesaw.svg")
class_name MDSSeesaw
extends MDSPlatform
## A plank or slab balanced on its middle: it tips to the side that carries more, so running up it to its
## high end leaves a moment to jump from there before it goes down. Who lands hard on its high end, or
## strikes it, brings that end down at once and throws who is on the other one: enemies are hurt and dazed
## ([member throw_damage], [member throw_stun]), the player only flies ([member throw_height]).
##
## [member size] is its length and thickness, the node its pivot: with [member one_way] it is walked past
## below its high end, so it never shuts the way. Place it so low
## that its ends sink into the floor (the Room view does), or they are a step. A big enemy ([member MDSEnemy.body_size]) weighs more
## than a small one.
##
## In MDS 2.5D an [code]MDS25DObject[/code] under it that names a [code]part[/code] of the room's 3D scene
## turns that part about its origin.

## An end comes down on its stop: -1 left, 1 right.
signal tipped(side: int)
## A blow or a hard landing threw [param body] off its other end.
signal threw(body: Node2D)

## How far it tips to each side (degrees).
@export_range(1.0, 40.0, 0.5) var tilt := 14.0:
	set(v):
		tilt = v
		queue_redraw()
## Seconds from one side to the other under one player's weight at its end.
@export_range(0.1, 10.0, 0.05, "or_greater") var tip_time := 0.8
## Which end is down with nobody on it.
@export_enum("As it was left:0", "Left:-1", "Right:1") var rests := -1
@export_group("Throws")
## How high it throws at most (px).
@export var throw_height := 320.0
## A landing this fast throws (px/s); one twice as fast throws as high as it can.
@export var hard_landing := 330.0
## Damage to an enemy it throws.
@export var throw_damage := 2
## Seconds an enemy it threw is dazed.
@export var throw_stun := 1.2

## How far it is tipped now: -1 its left end down, 1 its right end.
var tipped_to := -1.0
var _speed := 0.0
var _falls := {} ## body -> how fast it fell the frame before
var _on: Array[CharacterBody2D] = []
var _snaps := false ## a blow brings it down, whatever lies on it

func _init() -> void:
	size = Vector2(320, 16)

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	if rests != 0:
		tipped_to = float(rests)
	rotation = deg_to_rad(tilt) * tipped_to
	# Who runs into its low end gets deeper into it in a frame than a one-way shape lets go of.
	_shape.one_way_collision_margin = size.y * 0.5
	var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, Vector2(size.x, size.y + 24.0))
	hb.name = "Struck"
	add_child(hb)

## A blow on its high end brings that down; one on its low end does nothing.
func mds_take_hit(info: MDSDamageInfo) -> int:
	if info == null or absf(tipped_to) < 0.5 or _snaps:
		return 0
	var off := info.origin.x - global_position.x
	if signf(off) != -signf(tipped_to) or absf(off) < size.x * 0.25:
		return 0
	_slam(signf(off), 0.8)
	return 1

## Brings the end on [param side] down at once and throws who is on the other one, with [param force]
## (0 to 1) of [member throw_height].
func _slam(side: float, force: float) -> void:
	for b in _on:
		var off := (b.global_position.x - global_position.x) * side if is_instance_valid(b) else 0.0
		if off < -size.x * 0.12:
			_throw(b, throw_height * clampf(force, 0.3, 1.0) * clampf(-off / (size.x * 0.4), 0.4, 1.0))
	_snaps = true
	_speed = side * 14.0

func _throw(b: CharacterBody2D, height: float) -> void:
	if b is MDSPlayer:
		var p := b as MDSPlayer
		p.velocity.y = -p.config.launch_velocity(height)
		p.air_dashes_left = p.config.air_dashes
		p.air_jumps_left = p.config.max_air_jumps if p.has_ability("double_jump") else 0
		if p.machine and p.machine.has_state(&"Jump"):
			p.machine.force(&"Jump", {"keep_velocity": true})
	elif b is MDSEnemy:
		var e := b as MDSEnemy
		if throw_damage > 0 and e.health:
			e.health.apply_damage(MDSDamageInfo.make(throw_damage, "physical", self))
		if not e.dying:
			e.stun(throw_stun)
		# After the hurt, whose own push would take it back.
		e.velocity.y = -sqrt(2.0 * maxf(e.gravity, 1.0) * height)
	else:
		b.velocity.y = -sqrt(2800.0 * height)
	threw.emit(b)

## What [param b] weighs: 1 the player and what is as big.
static func weight_of(b: Node) -> float:
	if b is MDSEnemy:
		var s := (b as MDSEnemy).body_size
		return clampf(s.x * s.y / 5000.0, 0.4, 4.0)
	return 1.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not solid:
		return
	var now: Array[CharacterBody2D] = []
	var falls := {}
	var pull := 0.0
	for g: StringName in [&"player", &"enemy"]:
		for n in get_tree().get_nodes_in_group(g):
			var b := n as CharacterBody2D
			if not b:
				continue
			falls[b] = b.velocity.y
			if not _carries(b):
				continue
			now.append(b)
			var side := clampf((b.global_position.x - global_position.x) / (size.x * 0.5), -1.0, 1.0)
			pull += side * weight_of(b)
	var before := _on
	_on = now
	for b in now:
		var hit := float(_falls.get(b, 0.0))
		var side := (b.global_position.x - global_position.x) / (size.x * 0.5)
		if not _snaps and not before.has(b) and hit >= hard_landing and side * -signf(tipped_to) > 0.3 and absf(tipped_to) > 0.5:
			_slam(signf(side), hit / (hard_landing * 2.0))
	_falls = falls
	if now.is_empty():
		pull = rests * 0.5
	if not _snaps:
		# From one side to the other is 2: under a pull of 1 it takes tip_time from rest.
		_speed = _speed + pull * 4.0 / (tip_time * tip_time) * delta if absf(pull) > 0.06 else move_toward(_speed, 0.0, delta * 8.0)
	tipped_to += _speed * delta
	if absf(tipped_to) >= 1.0:
		tipped_to = signf(tipped_to)
		if absf(_speed) > 0.4:
			tipped.emit(int(tipped_to))
		_speed = 0.0
		_snaps = false
	rotation = deg_to_rad(tilt) * tipped_to

func _carries(b: CharacterBody2D) -> bool:
	if not b.is_on_floor():
		return false
	for i in b.get_slide_collision_count():
		var c := b.get_slide_collision(i)
		if c.get_collider() == self and c.get_normal().y < -0.5:
			return true
	return false

## Tipped to either side.
func room_check_floors() -> Array:
	var out: Array = []
	for side: float in [-1.0, 1.0]:
		out.append({"outline": Transform2D(deg_to_rad(tilt) * side - rotation, Vector2.ZERO) * MDSGeometry.rect_polygon(get_effect_rect()), "one_way": one_way})
	return out

func platform_kind() -> String:
	return "seesaw"

func _draw() -> void:
	super()
	if not Engine.is_editor_hint():
		return
	for side: float in [-1.0, 1.0]:
		draw_set_transform(Vector2.ZERO, deg_to_rad(tilt) * side - rotation)
		draw_rect(get_effect_rect(), Color(0.95, 0.8, 0.45, 0.6), false, 1.0)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 4), Vector2(-14, 30), Vector2(14, 30)]), Color(0.95, 0.8, 0.45, 0.6))
