@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_returning_weapon.svg")
class_name MDSReturningWeapon
extends MDSHitbox
## A thrown weapon that comes back (a chakram, a glaive): the player's [code]throw[/code] (B,
## gamepad right trigger) with the [code]throw[/code] ability. It spins out at [member speed]
## toward where the player aims (left, right, up, down or between; forward with nothing pressed),
## and comes back on reaching [member throw_range] px or a wall, picking up speed, through walls,
## until the player catches it. It hits each enemy once on the way out and once on the way back,
## going through them. One is out at a time; it is gone after [member max_time] seconds if it
## can't get back. Without a shape of its own it is a [member radius] circle, drawn as a spinning
## blade.

## The weapon came back to the player's hand.
signal caught
## It turned back ([param at_wall]: on a wall, not at full range).
signal turned(at_wall: bool)

enum Leg { OUT, BACK }

## Out speed, px/s; back it starts slow and speeds up to [member return_speed].
@export var speed := 720.0
@export var return_speed := 900.0
## How far it goes before it comes back, px.
@export var throw_range := 280.0
## Seconds it lives at most.
@export var max_time := 4.0
## How near the player it is caught, px.
@export var catch_distance := 26.0
@export var radius := 12.0
@export var color := Color(0.95, 0.82, 0.45)

var leg: Leg = Leg.OUT
var direction := Vector2.RIGHT
## How far it has gone out, px.
var travelled := 0.0
var _age := 0.0
var _back_speed := 0.0
var _spin := 0.0

func _ready() -> void:
	super()
	top_level = true
	one_hit_per_target = true
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D).is_empty():
		var cs := CollisionShape2D.new()
		var c := CircleShape2D.new()
		c.radius = radius
		cs.shape = c
		add_child(cs)

## Throws one from [param from] toward [param dir] for [param thrower], hitting with
## [param p_attack], under [param parent]. [param scene] (null: a plain one) must be a
## [MDSReturningWeapon].
static func throw_from(scene: PackedScene, parent: Node, from: Vector2, dir: Vector2, thrower: Node2D, p_attack: MDSAttackData) -> MDSReturningWeapon:
	var w: MDSReturningWeapon = (scene.instantiate() as MDSReturningWeapon) if scene else MDSReturningWeapon.new()
	if not w:
		return null
	w.team = Team.PLAYER
	w.attack = p_attack
	w.source = thrower
	w.direction = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	# Drawn over the thrower, so it shows wherever the player does.
	if thrower and scene == null:
		w.z_index = thrower.z_index + 1
	parent.add_child(w)
	w.global_position = from
	return w

func _physics_process(delta: float) -> void:
	var p := source as Node2D if is_instance_valid(source) else null
	# The weapon is the player's: while time is slowed it keeps full speed.
	if p is MDSPlayer:
		delta *= (p as MDSPlayer).time_factor
	_age += delta
	_spin += delta * 22.0
	if _age >= max_time or not p:
		queue_free()
		return
	if leg == Leg.OUT:
		var step := direction * speed * delta
		var wall := _wall_on(global_position, global_position + step)
		if wall != Vector2.INF:
			global_position = wall - direction * 2.0
			turn_back(true)
		else:
			global_position += step
			travelled += step.length()
			if travelled >= throw_range:
				turn_back(false)
	else:
		var hand := p.global_position + Vector2(0, -8)
		var to := hand - global_position
		_back_speed = minf(_back_speed + return_speed * 3.0 * delta, return_speed)
		if to.length() <= maxf(catch_distance, _back_speed * delta):
			caught.emit()
			queue_free()
			return
		global_position += to.normalized() * _back_speed * delta
	super(delta)
	queue_redraw()

## Comes back now (hits can land again on the way back).
func turn_back(at_wall := false) -> void:
	if leg == Leg.BACK:
		return
	leg = Leg.BACK
	_back_speed = speed * 0.25
	reset_hits()
	turned.emit(at_wall)

## Where a line from [param a] to [param b] meets terrain, or [constant Vector2.INF].
func _wall_on(a: Vector2, b: Vector2) -> Vector2:
	if not is_inside_tree():
		return Vector2.INF
	var q := PhysicsRayQueryParameters2D.create(a, b, MDSGameplaySetup.bit("world"))
	q.collide_with_areas = false
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector2.INF

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius * 1.6, Color(color, 0.18))
	for k in 3:
		var a := _spin + TAU * k / 3.0
		var tip := Vector2(cos(a), sin(a)) * radius
		var side := Vector2(cos(a + 1.2), sin(a + 1.2)) * radius * 0.45
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, side, tip]), color)
	draw_circle(Vector2.ZERO, radius * 0.35, color.darkened(0.35))
