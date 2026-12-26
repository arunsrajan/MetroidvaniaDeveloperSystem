@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_bell_jar.svg")
class_name MDSBellJar
extends Node2D
## A great bell of glass, or a cage, that hangs over the way and drops when it is struck, or when its cord
## is cut ([member cord_at]). Enemies it comes down over are caught: dazed, and shut in, until it is struck
## once more and bursts, which hurts them, or is drawn up again. Over the player it is cover: they go in and
## out as they like, but no shot and no enemy comes through it.
##
## What is too big for it ([member size]), and every boss, breaks it as it lands on them. Broken, a new one
## hangs there after [member mends_after] seconds.
##
## The node is the middle of its rim, where it hangs. It drops to the first floor under it. In MDS 2.5D an
## [code]MDS25DObject[/code] under it moves its [code]part[/code] of the room's 3D scene.

## It was struck, or its cord was, and comes down.
signal cut
## It stands on the floor, over [param caught] enemies.
signal landed(caught: int)
## It has burst.
signal burst
## It hangs again.
signal hung

enum State { HANGING, LOOSE, FALLING, STANDING, BROKEN, RISING }

## How wide and high it is inside (px).
@export var size := Vector2(144, 160):
	set(v):
		size = v.max(Vector2(16, 16))
		queue_redraw()
## Seconds from the blow until it drops.
@export_range(0.0, 5.0, 0.05) var delay := 0.15
## How fast it falls (px/s²).
@export_range(100.0, 10000.0, 10.0) var falls := 2200.0
## Seconds it stands, before it is drawn up again.
@export_range(0.5, 120.0, 0.1, "or_greater") var stands := 9.0
## Seconds it takes to be drawn up.
@export_range(0.1, 20.0, 0.1) var rise_time := 2.2
## Seconds until a new one hangs there when it has burst.
@export_range(0.1, 300.0, 0.1, "or_greater") var mends_after := 12.0
## Conditions to drop (empty: always).
@export var drops_when: PackedStringArray = []
@export_group("Cord")
## Where its cord is tied down, and can be cut too (px from the node; 0, 0: nowhere).
@export var cord_at := Vector2.ZERO:
	set(v):
		cord_at = v
		queue_redraw()
## How big that is (px).
@export var cord_size := Vector2(48, 96):
	set(v):
		cord_size = v.max(Vector2(8, 8))
		queue_redraw()
@export_group("Hurts")
## Damage to an enemy it catches (0: none).
@export var landing_damage := 1
## Damage to who is in it, or to what broke it, as it bursts.
@export var burst_damage := 6
## The particles that fly as it bursts ([constant MDSHitParticles.PARTICLES]).
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, MDSHitParticles.KINDS) var burst_particles := "crystal_shards"
@export_group("")
@export var color := Color(0.7, 0.95, 0.9, 0.45):
	set(v):
		color = v
		queue_redraw()

var state: State = State.HANGING
## The enemies it has caught.
var caught: Array[MDSEnemy] = []
var _left := 0.0
var _speed := 0.0
var _hung_at := Vector2.ZERO
var _floor := 0.0
var _down := 0.0 ## where it stood (local y)
var _body: MDSHurtbox
var _cord: MDSHurtbox
var _kit: MDSGameplay

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_hung_at = position
	_kit = MDSGameplay.find_from(self)
	_body = MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, size)
	_body.name = "Struck"
	_body.position.y = -size.y * 0.5
	add_child(_body)
	if cord_at != Vector2.ZERO:
		_cord = MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, cord_size)
		_cord.name = "Cord"
		add_child(_cord)
		_cord.top_level = true
		_cord.global_position = to_global(cord_at)

func mds_take_hit(_info: MDSDamageInfo) -> int:
	if state == State.HANGING:
		return 1 if drop() else 0
	if state == State.STANDING and not caught.is_empty():
		_burst(caught)
		return 1
	return 0

## Lets it drop (from game code, or a blow). Returns whether it does.
func drop() -> bool:
	if state != State.HANGING or not drops_when.is_empty() and not (_kit and _kit.are_met(drops_when)):
		return false
	_enter(State.LOOSE, delay)
	if _cord:
		_cord.enabled = false
	cut.emit()
	return true

func _enter(to: State, seconds: float) -> void:
	state = to
	_left = seconds
	queue_redraw()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or state == State.HANGING:
		return
	_left -= delta
	match state:
		State.LOOSE:
			if _left <= 0.0:
				var q := PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 8000), MDSGameplaySetup.bit("world"))
				var hit := get_world_2d().direct_space_state.intersect_ray(q)
				_floor = (hit.position as Vector2).y if not hit.is_empty() else global_position.y
				_speed = 0.0
				_enter(State.FALLING, 0.0)
		State.FALLING:
			_speed += falls * delta
			global_position.y = minf(global_position.y + _speed * delta, _floor)
			if global_position.y >= _floor:
				_land()
		State.STANDING:
			_keep()
			if _left <= 0.0:
				caught.clear()
				_down = position.y
				_enter(State.RISING, rise_time)
		State.RISING:
			position.y = lerpf(_hung_at.y, _down, smoothstep(0.0, 1.0, clampf(_left / rise_time, 0.0, 1.0)))
			if _left <= 0.0:
				_hang()
		State.BROKEN:
			if _left <= 0.0:
				_hang()

func _hang() -> void:
	position = _hung_at
	visible = true
	_body.enabled = true
	if _cord:
		_cord.enabled = true
	_enter(State.HANGING, 0.0)
	hung.emit()

## Its inside now (global).
func inside() -> Rect2:
	return Rect2(global_position - Vector2(size.x * 0.5, size.y), size)

## The enemies that are about here.
func _foes() -> Array[MDSEnemy]:
	var out: Array[MDSEnemy] = []
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var en := n as MDSEnemy
		if en and not en.dying and en.can_process() and en.is_visible_in_tree() and not MDSPlane.apart(self, en):
			out.append(en)
	return out

func _land() -> void:
	_enter(State.STANDING, stands)
	caught.clear()
	var r := inside()
	var too_big: Array[MDSEnemy] = []
	for en in _foes():
		var b := MDSRisingGround.body_rect(en)
		if not b.intersects(r):
			continue
		if en is MDSBoss or b.size.x > size.x or b.size.y > size.y:
			too_big.append(en)
		elif absf(b.get_center().x - global_position.x) < size.x * 0.5:
			caught.append(en)
	if not too_big.is_empty():
		caught.append_array(too_big)
		landed.emit(0)
		_burst(caught)
		return
	for en: MDSEnemy in caught.duplicate():
		if landing_damage > 0 and en.health:
			en.health.apply_damage(MDSDamageInfo.make(landing_damage, "physical", self))
		if en.dying:
			caught.erase(en)
	landed.emit(caught.size())

## Who is in it stays in it, and what isn't stays out.
func _keep() -> void:
	var r := inside()
	for i in range(caught.size() - 1, -1, -1):
		if not is_instance_valid(caught[i]) or caught[i].dying:
			caught.remove_at(i)
	for en in _foes():
		var b := MDSRisingGround.body_rect(en)
		if caught.has(en):
			en.stun(0.2)
			en.velocity = Vector2(0, maxf(en.velocity.y, 0.0))
			en.global_position.x += clampf(b.get_center().x, r.position.x + b.size.x * 0.5, r.end.x - b.size.x * 0.5) - b.get_center().x
			en.global_position.y += maxf(0.0, r.position.y - b.position.y)
		elif not en is MDSBoss and b.intersects(r):
			var away := r.end.x - b.position.x if b.get_center().x > r.get_center().x else r.position.x - b.end.x
			en.move_and_collide(Vector2(away, 0))
	for h in get_tree().get_nodes_in_group(MDSHitbox.GROUP):
		var shot := h as MDSProjectile
		if shot and not shot.is_queued_for_deletion() and shot.team != MDSHitbox.Team.PLAYER and r.grow(shot.radius).has_point(shot.global_position) and not MDSPlane.apart(self, shot):
			MDSHitParticles.burst("sparks", get_parent(), shot.global_position, -shot.velocity.normalized())
			shot.queue_free()

func _burst(on: Array[MDSEnemy]) -> void:
	var those := on.duplicate()
	caught.clear()
	_enter(State.BROKEN, mends_after)
	visible = false
	_body.enabled = false
	for i in 4:
		var way := Vector2(i % 2 - 0.5, -0.4)
		MDSHitParticles.burst(burst_particles, get_parent(), global_position + Vector2(way.x * size.x * 0.6, -size.y * (0.25 if i < 2 else 0.75)), way.normalized())
	for en: MDSEnemy in those:
		if is_instance_valid(en) and not en.dying and burst_damage > 0 and en.health:
			en.health.apply_damage(MDSDamageInfo.make(burst_damage, "physical", self))
	burst.emit()

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size.x * 0.5, -size.y, size.x, size.y)

func _draw() -> void:
	var w := size.x * 0.5
	var glass := PackedVector2Array([Vector2(-w, 0)])
	for i in 13:
		var a := PI + PI * i / 12.0
		glass.append(Vector2(w * cos(a), -size.y * 0.55 + size.y * 0.45 * sin(a)))
	glass.append(Vector2(w, 0))
	draw_colored_polygon(glass, color)
	draw_polyline(glass, color.lightened(0.5), 2.0)
	if Engine.is_editor_hint() and cord_at != Vector2.ZERO:
		draw_dashed_line(Vector2(0, -size.y), cord_at, Color(0.95, 0.8, 0.45), 1.0, 8.0)
		draw_rect(Rect2(cord_at - cord_size * 0.5, cord_size), Color(0.95, 0.8, 0.45), false, 1.0)
