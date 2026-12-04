@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_hitbox.svg")
class_name MDSCombatZone
extends MDSHitbox
## A place that warns, then hurts: drawn faintly for [member telegraph] seconds, then its hit is on
## for [member active_time]. Left by [MDSMoveZones], and by a [MDSBossShot] when it goes off. With
## [member hits_to_break] the player can cut it down. With no [member attack] it is only a mark.
## With a [member look] that has an area, it is drawn in it (fire, ice, lava...): its warning
## first, then the real thing.

enum Shape { CIRCLE, BOX }

@export var shape: Shape = Shape.CIRCLE
## CIRCLE: x is the diameter.
@export var size := Vector2(120, 120)
@export var telegraph := 0.7
@export var active_time := 0.25
## Hits it takes to break (0: it can't be hit).
@export var hits_to_break := 0
## It goes when the enemy that left it is staggered or dies.
@export var clear_on_stagger := true
@export var color := Color(1.0, 0.75, 0.35)
## A BOX hangs from here: its top edge is where it was put.
@export var anchor_top := false
## A BOX stands here: its bottom edge is where it was put.
@export var anchor_bottom := false
## Shakes the camera when it goes off (pixels).
@export var shake := 0.0

## How it is drawn: in its [member MDSMoveLook.area] (null, or a look with none: plain shapes in
## [member color]).
var look: MDSMoveLook

var _age := 0.0
var _hits_taken := 0
var _on := false
var _guard: MDSHurtbox
var _look_node: Polygon2D

func _init() -> void:
	super()
	active = false
	one_hit_per_target = true

## A harmless mark at [param at].
static func marker(at: Vector2, p_size: Vector2, seconds: float, p_color: Color) -> MDSCombatZone:
	var z := MDSCombatZone.new()
	z.shape = Shape.BOX
	z.size = p_size
	z.telegraph = seconds
	z.active_time = 0.01
	z.color = p_color
	z.position = at
	z.mark_only = true
	return z

## It only warns, whatever its attack.
var mark_only := false

func _ready() -> void:
	super()
	top_level = true
	monitoring = false
	var theme := fight_fx()
	if theme:
		color = theme.tint(color)
	var cs := CollisionShape2D.new()
	cs.name = "Shape"
	if shape == Shape.CIRCLE:
		var c := CircleShape2D.new()
		c.radius = size.x * 0.5
		cs.shape = c
	else:
		var r := RectangleShape2D.new()
		r.size = size
		cs.shape = r
		cs.position = _box_center()
	add_child(cs)
	if hits_to_break > 0:
		_guard = MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, size)
		_guard.name = "Guard"
		_guard.position = _box_center()
		add_child(_guard)
	if look and not look.area.is_empty():
		_look_node = look.make_area(size, shape == Shape.CIRCLE, look_axis(), color, float(get_instance_id() % 997) * 0.37)
		_look_node.position = Vector2.ZERO if shape == Shape.CIRCLE else _box_center()
		add_child(_look_node)
	queue_redraw()

## Which way its look runs (see [method MDSMoveLook.make_area]): along a box that is wider than
## tall, else up a column from the floor, or down from the ceiling when it hangs.
func look_axis() -> int:
	if shape == Shape.CIRCLE or size.y <= size.x * 1.5:
		return 0
	return 2 if anchor_top else 1

## The node that draws it in its look (null: it is drawn plain).
func get_look_node() -> Polygon2D:
	return _look_node

func _box_center() -> Vector2:
	if anchor_top:
		return Vector2(0, size.y * 0.5)
	if anchor_bottom:
		return Vector2(0, -size.y * 0.5)
	return Vector2.ZERO

## The effects of the enemy that left it ([member MDSEnemy.fight_fx]), or null.
func fight_fx() -> MDSFightFX:
	if is_instance_valid(source) and source is MDSEnemy:
		return (source as MDSEnemy).fight_fx
	return null

## The player hits it (its hurtbox hands the hit here).
func mds_take_hit(_info: MDSDamageInfo) -> int:
	if hits_to_break <= 0:
		return 0
	_hits_taken += 1
	if _hits_taken >= hits_to_break:
		queue_free()
	return 1

func _physics_process(delta: float) -> void:
	_age += delta
	if not _on and _age >= telegraph:
		_on = true
		if mark_only:
			queue_free()
			return
		active = true
		monitoring = true
		MDSMoveLook.set_warning(_look_node, false)
		var theme: MDSFightFX = look if look and not look.zone.is_empty() else fight_fx()
		if theme:
			theme.play(MDSFightFX.Kind.ZONE, source as Node2D, to_global(_box_center()), 1.0, clampf(maxf(size.x, size.y) / 160.0, 0.6, 2.5))
		if shake > 0.0 and is_instance_valid(source):
			var game := MDSWorldGame.instance
			if game and game.room_camera and game.room_camera.has_method(&"shake"):
				game.room_camera.call(&"shake", shake, 0.2)
		queue_redraw()
	if _on and _age >= telegraph + active_time:
		queue_free()
		return
	super(delta)
	if not _on:
		queue_redraw()

func _draw() -> void:
	if _look_node:
		return
	var share := clampf(_age / maxf(0.01, telegraph), 0.0, 1.0)
	var fill := Color(color, 0.85) if _on else Color(color, 0.08 + 0.22 * share)
	var line := Color(color, 0.95 if _on else 0.35 + 0.5 * share)
	if shape == Shape.CIRCLE:
		draw_circle(Vector2.ZERO, size.x * 0.5 * (1.0 if _on else share), fill)
		draw_arc(Vector2.ZERO, size.x * 0.5, 0.0, TAU, 32, line, 2.0)
	else:
		var r := Rect2(_box_center() - size * 0.5, size)
		draw_rect(r, fill)
		draw_rect(r, line, false, 2.0)
