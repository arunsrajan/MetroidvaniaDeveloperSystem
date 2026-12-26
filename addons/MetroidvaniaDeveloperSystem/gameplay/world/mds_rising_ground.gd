@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_rising_ground.svg")
class_name MDSRisingGround
extends StaticBody2D
## Solid ground whose surface rises and sinks between set heights: sand, mud, snow, rubble, a floor on
## pistons. The story flag [member flag] says which of its [member heights] it stands at, so every
## one with the same flag moves together, in this room and in others, and it is kept in the save. An
## [MDSSwitch] with Mode CYCLE is the wheel that turns it; a requirement [code]flag:<name>=2[/code]
## is met at that level.
##
## Rising, it lifts the player and enemies who stand on it or in its way (and waits while a ceiling
## is in the way); sinking, it lets them down. High ground reaches high doors and covers low ones.
##
## With a [member thickness] it is a raft on that water rather than the ground itself: only its top so
## many px are solid, and with [member one_way] it is jumped through from below. With [member counts]
## it needs no number flag: it stands one level higher for each of those conditions that is met (each
## leak that is stopped lifts the water, in any order).
##
## With [member drops] it doesn't sink but falls, and strikes who is under it, enemies most: a float whose
## water is turned off.
##
## The node stands on the floor: its origin is the middle of its bottom. [MDSRoomCheck] counts it as
## a floor at each height.

## It came to rest at a level.
signal settled(level: int)
## It began to rise or sink toward a level.
signal started(level: int)
## It has fallen onto a lower level ([member drops]).
signal dropped

## The story flag that holds the level (0, 1, 2...). Several with the same flag move together.
@export var flag := "ground_level"
## Height of the surface above the node at each level, px (0: gone).
@export var heights := PackedFloat32Array([0.0, 96.0, 192.0]):
	set(v):
		heights = v
		_apply(_target() if Engine.is_editor_hint() else height)
## The level while the flag isn't set yet. Give all with one flag, and their switch, the same.
@export var start_level := 0:
	set(v):
		start_level = maxi(0, v)
		_apply(_target() if Engine.is_editor_hint() else height)
## Its level is how many of these are met ([code]flag:<name>[/code], an item, an ability), instead of
## what [member flag] says.
@export var counts: PackedStringArray = []
## Only this much of it is solid, below its surface (px; 0: all of it, down to the node): a raft.
@export var thickness := 0.0:
	set(v):
		thickness = maxf(0.0, v)
		_apply(height)
## With a [member thickness]: jumped through from below, and dropped through with down + jump.
@export var one_way := true
@export var width := 256.0:
	set(v):
		width = maxf(8.0, v)
		_apply(height)
## How fast it rises and sinks, px/s.
@export var speed := 120.0
## With a [member thickness]: going down it falls, and hurts who is under it.
@export var drops := false
## Damage to an enemy it falls on (0: none).
@export var enemy_damage := 5
## Damage to the player it falls on (0: none).
@export var damage := 1
## What it is made of, for the player's steps on it ([constant MDSSoundBank.DEFAULT_EVENTS]): sand,
## mud, snow... Empty: nothing special.
@export var surface: StringName = &""
@export var color := Color(0.62, 0.56, 0.45):
	set(v):
		color = v
		queue_redraw()

## Height of the surface now (px above the node).
var height := 0.0
var _shape: CollisionShape2D
var _kit: MDSGameplay
var _moving := false
var _falls := 0.0 ## how fast it falls (px/s)
var _hitbox: MDSHitbox

## How fast it falls faster (px/s²): less than the player, who falls with it.
const DROP := 1400.0
## It strikes from this fast on (px/s).
const STRIKES := 160.0

func _ready() -> void:
	if Engine.is_editor_hint():
		_apply(_target())
		return
	collision_layer = MDSGameplaySetup.bit("world")
	collision_mask = 0
	_shape = CollisionShape2D.new()
	_shape.shape = RectangleShape2D.new()
	add_child(_shape)
	_kit = MDSGameplay.find_from(self)
	if drops and thickness > 0.0:
		var a := MDSAttackData.make("drop", damage)
		a.knockback = Vector2(300, -200)
		_hitbox = MDSHitbox.make(MDSHitbox.Team.HAZARD, Vector2(width, 40.0), a)
		_hitbox.name = "Drops"
		_hitbox.hits_enemies = enemy_damage > 0
		_hitbox.enemy_damage = enemy_damage
		_hitbox.strikes_objects = true
		_hitbox.pogo = false
		_hitbox.active = false
		add_child(_hitbox)
	_apply(_target())

## The level it stands at, or is on its way to.
func get_level() -> int:
	if not counts.is_empty():
		var met := 0
		for c in counts:
			met += 1 if _kit and _kit.are_met(PackedStringArray([c])) else 0
		return clampi(met, 0, maxi(0, heights.size() - 1))
	var v: Variant = _kit.get_flag(flag, start_level) if _kit else start_level
	return clampi(int(v) if v is int or v is float or v is bool else start_level, 0, maxi(0, heights.size() - 1))

func is_moving() -> bool:
	return _moving

func _target() -> float:
	return maxf(0.0, heights[get_level()]) if not heights.is_empty() else 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var to := _target()
	if not is_equal_approx(height, to):
		if not _moving:
			_moving = true
			started.emit(get_level())
		var falling := _hitbox != null and to < height
		_falls = minf(_falls + DROP * delta, 900.0) if falling else 0.0
		if _hitbox:
			if falling and not _hitbox.active and _falls > STRIKES:
				_hitbox.reset_hits()
			_hitbox.active = falling and _falls > STRIKES
		var next := move_toward(height, to, (_falls if falling else speed) * delta)
		if next < height or _lift(next, true):
			_apply(next)
		return
	if _moving:
		_moving = false
		if _hitbox:
			_hitbox.active = false
			if _falls > STRIKES:
				dropped.emit()
			_falls = 0.0
		settled.emit(get_level())
	# Someone put inside it (coming back to a room that filled up since): onto its surface.
	_lift(height, false)

## Raises whoever is lower than a surface at [param h] onto it. Rising ([param rising]), nobody moves
## and it returns false when one of them has no room above.
func _lift(h: float, rising: bool) -> bool:
	if h <= 0.0:
		return true
	var top := global_position.y - h
	var area := Rect2(global_position.x - width * 0.5, top, width, h if thickness <= 0.0 else minf(h, thickness))
	var bodies := get_tree().get_nodes_in_group(&"player")
	if rising:
		bodies.append_array(get_tree().get_nodes_in_group(&"enemy"))
	var raised: Array = []
	for b in bodies:
		var body := b as PhysicsBody2D
		if not body or not body.can_process():
			continue
		var r := body_rect(body)
		# Beside it, or only touching its surface, is not in it.
		if not r.has_area() or not area.intersects(r.grow_individual(-1.0, 0.0, -1.0, 0.0)) or r.end.y - top < 0.01:
			continue
		# A raft that is jumped through takes only who stands on it, not who is on the way through.
		if thickness > 0.0 and one_way and (r.end.y - top > maxf(12.0, speed * 0.05) or body is CharacterBody2D and (body as CharacterBody2D).velocity.y < -1.0):
			continue
		var by := Vector2(0, top - r.end.y)
		body.add_collision_exception_with(self)
		var blocked := body.test_move(body.global_transform, by)
		body.remove_collision_exception_with(self)
		if not blocked:
			raised.append([body, by])
		elif rising:
			return false
	for q: Array in raised:
		(q[0] as Node2D).global_position += q[1]
	return true

## The box around the first collision shape of [param body] in use (global).
static func body_rect(body: Node2D) -> Rect2:
	for c in body.get_children():
		var cs := c as CollisionShape2D
		if cs and cs.shape and not cs.disabled:
			return cs.global_transform * cs.shape.get_rect()
	return Rect2()

func _apply(h: float) -> void:
	height = h
	if _shape:
		var deep := maxf(h if thickness <= 0.0 else minf(h, thickness), 1.0)
		_shape.disabled = h < 1.0
		_shape.one_way_collision = thickness > 0.0 and one_way
		(_shape.shape as RectangleShape2D).size = Vector2(width, deep)
		_shape.position = Vector2(0, -maxf(h, 1.0) + deep * 0.5)
	if _hitbox:
		_hitbox.position = Vector2(0, -maxf(h, 1.0) + thickness + 20.0)
	queue_redraw()

## Its area at its highest (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	var top := 0.0
	for h in heights:
		top = maxf(top, h)
	return Rect2(-width * 0.5, -top, width, top)

## Where it can be stood on, for [MDSRoomCheck]: its surface at each height.
func room_check_floors() -> Array:
	var out: Array = []
	for h in heights:
		if h > 0.0:
			out.append({"outline": MDSGeometry.rect_polygon(Rect2(-width * 0.5, -h, width, minf(h, 8.0))), "one_way": true})
	return out

func _draw() -> void:
	if height >= 1.0:
		draw_rect(Rect2(-width * 0.5, -height, width, height), color if thickness <= 0.0 else Color(color, 0.25))
		if thickness > 0.0:
			draw_rect(Rect2(-width * 0.5, -height, width, minf(height, thickness)), color)
		draw_rect(Rect2(-width * 0.5, -height, width, minf(4.0, height)), color.lightened(0.25))
	if Engine.is_editor_hint():
		for h in heights:
			draw_dashed_line(Vector2(-width * 0.5, -h), Vector2(width * 0.5, -h), color.lightened(0.4), 1.0, 6.0)
