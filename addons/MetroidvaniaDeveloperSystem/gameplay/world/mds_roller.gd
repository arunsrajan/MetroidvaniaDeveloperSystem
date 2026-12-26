@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_roller.svg")
class_name MDSRoller
extends MDSPlatform
## Something round and heavy that rolls when it is struck, away from who struck it: a garden roller, a
## millstone, a barrel. It knocks aside every enemy in its way, hurts and dazes them, runs out, and then
## stands as cover: solid, to jump over or stand on, and what charges runs into it. It never moves by
## itself, doesn't roll off an edge, and doesn't hurt the player: it pushes them along, and stops where they
## can't go on.
##
## [member size] is what is solid of it, centred on the node, its bottom on the floor. [member rolls] is the
## child that turns as it goes (its drum; what isn't under that one, a handle, stays level).

## It was struck, and rolls to [param side] (-1 left, 1 right).
signal struck(side: int)
## It has come to rest.
signal stopped
## It has knocked [param enemy] aside.
signal ran_over(enemy: MDSEnemy)

## How fast it sets off (px/s).
@export_range(50.0, 3000.0, 5.0) var speed := 620.0
## How soon it runs out (px/s²).
@export_range(10.0, 5000.0, 5.0) var slows := 330.0
## What turns as it rolls.
@export var rolls: NodePath
## Conditions to be moved (empty: always).
@export var moves_when: PackedStringArray = []
@export_group("Hits")
## Damage to an enemy it runs into.
@export var enemy_damage := 5
## Seconds an enemy it hit is dazed.
@export var stun := 1.6
## How high it throws an enemy (px).
@export var throw_height := 90.0

## How fast it goes now (px/s; + right).
var going := 0.0
var _hit := {}
var _apart: Array = [] ## who it went over, until they are clear of it
var _drum: Node2D
var _kit: MDSGameplay

func _init() -> void:
	size = Vector2(96, 96)
	one_way = false

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	process_physics_priority = -10
	_kit = MDSGameplay.find_from(self)
	_drum = get_node_or_null(rolls) as Node2D if not rolls.is_empty() else null
	var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, size + Vector2(8, 0))
	hb.name = "Struck"
	add_child(hb)

func mds_take_hit(info: MDSDamageInfo) -> int:
	if absf(going) > speed * 0.4 or not moves_when.is_empty() and not (_kit and _kit.are_met(moves_when)):
		return 0
	roll(-1.0 if info and info.origin != Vector2.INF and info.origin.x > global_position.x else 1.0)
	return 1

## Sends it off to [param side] (-1 left, 1 right).
func roll(side: float) -> void:
	going = speed * (1.0 if side >= 0.0 else -1.0)
	_hit.clear()
	struck.emit(int(signf(going)))

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_part()
	if going == 0.0:
		return
	var way := signf(going)
	var wanted := absf(going) * delta
	_run_over(way, wanted)
	var go := minf(wanted, _room_ahead(way, wanted))
	if go > 0.0:
		go = _push_player(way, go)
	global_position.x += way * go
	if _drum:
		_drum.rotation += way * go / (size.y * 0.5)
	going = move_toward(going, 0.0, slows * delta) if go >= wanted * 0.25 else 0.0
	queue_redraw()
	if going == 0.0:
		stopped.emit()

## How far it can go on: to a wall, or to the edge of its floor (px).
func _room_ahead(way: float, go: float) -> float:
	var space := get_world_2d().direct_space_state
	var bit := MDSGameplaySetup.bit("world")
	var half := size.x * 0.5
	var far := go
	for k: float in [-0.42, 0.0, 0.42]:
		var from := global_position + Vector2(0, size.y * k)
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(from, from + Vector2(way * (half + go + 1.0), 0), bit, [get_rid()]))
		if hit.is_empty() or hit.collider is MDSPlatform and (hit.collider as MDSPlatform).one_way:
			continue
		far = minf(far, absf((hit.position as Vector2).x - from.x) - half - 1.0)
	var down := global_position + Vector2(way * (half * 0.6 + go), size.y * 0.5 - 4.0)
	if space.intersect_ray(PhysicsRayQueryParameters2D.create(down, down + Vector2(0, 14), bit, [get_rid()])).is_empty():
		return 0.0
	return maxf(0.0, far)

## Enemies in its way fly up, and it goes on under them.
func _run_over(way: float, go: float) -> void:
	var r := Rect2(global_position - size * 0.5, size).grow(-2.0)
	r = r.merge(Rect2(r.position + Vector2(way * (go + 8.0), 0), r.size))
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var en := n as MDSEnemy
		if not en or en.dying or not en.can_process() or _hit.has(en) or MDSPlane.apart(self, en) or not MDSRisingGround.body_rect(en).intersects(r):
			continue
		if (en.global_position.x - global_position.x) * way < 0.0:
			continue
		_hit[en] = true
		if enemy_damage > 0 and en.health:
			en.health.apply_damage(MDSDamageInfo.make(enemy_damage, "physical", self))
		if en.dying or en is MDSBoss:
			continue
		en.stun(stun)
		en.velocity = Vector2(way * absf(going) * 0.35, -sqrt(2.0 * maxf(en.gravity, 1.0) * throw_height))
		en.add_collision_exception_with(self)
		_apart.append(en)
		ran_over.emit(en)

## Who it went over touches it again once they are clear of it.
func _part() -> void:
	var r := Rect2(global_position - size * 0.5, size)
	for i in range(_apart.size() - 1, -1, -1):
		if not is_instance_valid(_apart[i]):
			_apart.remove_at(i)
			continue
		var e := _apart[i] as CharacterBody2D
		var its := MDSRisingGround.body_rect(e)
		if not its.grow(2.0).intersects(r):
			e.remove_collision_exception_with(self)
			_apart.remove_at(i)
		elif going == 0.0 and e.is_on_floor():
			var side := 1.0 if its.get_center().x >= r.get_center().x else -1.0
			if e.test_move(e.global_transform, Vector2(side * 8.0, 0)):
				side = -side
			e.move_and_collide(Vector2(side * 6.0, 0))

## The player in its way goes along with it. Returns how far it goes then (px).
func _push_player(way: float, go: float) -> float:
	var front := global_position.x + way * size.x * 0.5
	for n in get_tree().get_nodes_in_group(&"player"):
		var b := n as CharacterBody2D
		if not b or not b.can_process() or MDSPlane.apart(self, b):
			continue
		var r := MDSRisingGround.body_rect(b)
		if r.end.y <= global_position.y - size.y * 0.5 + 4.0 or r.position.y >= global_position.y + size.y * 0.5:
			continue
		var gap := ((r.position.x if way > 0.0 else r.end.x) - front) * way
		if (r.get_center().x - global_position.x) * way < 0.0 or gap >= go + 1.0:
			continue
		b.add_collision_exception_with(self)
		var hit := b.move_and_collide(Vector2(way * (go + 1.0 - gap), 0))
		b.remove_collision_exception_with(self)
		if hit:
			go = maxf(0.0, go - hit.get_remainder().length())
	return go

func platform_kind() -> String:
	return "roller"

func _draw() -> void:
	var r := size.y * 0.5
	draw_circle(Vector2.ZERO, r, color)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, color.lightened(0.3), 3.0)
	var a := _drum.rotation if _drum else 0.0
	for i in 3:
		draw_line(Vector2.ZERO, Vector2.from_angle(a + TAU * i / 3.0) * r, color.darkened(0.3), 2.0)
	if Engine.is_editor_hint():
		draw_rect(get_effect_rect(), Color(0.95, 0.8, 0.45), false, 1.0)
