@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_swing_gate.svg")
class_name MDSSwingGate
extends Node2D
## A gate on a post between two planes of the room ([MDSPlane]): it shuts the way in one of them and leaves
## it open in the other. A blow swings it round its post, away from who struck it, into the other plane: what
## was shut is open. On its way it knocks enemies aside, hurts and dazes them, and pushes the player out of
## its way without hurting them; shut, it stops what charges, and it can be stood on.
##
## The node is the foot of its post. One of its two planes is always open, so it never shuts anybody in.
## Nothing of it is saved unless it has a [member flag].
##
## In MDS 2.5D an [code]MDS25DObject[/code] under it that names a [code]part[/code] of the room's 3D scene
## turns that part about its upright: make it shut in the plane it starts in, its origin at the post's foot.

## It was struck, and swings to [param side] (-1 left, 1 right).
signal struck(side: int)
## It has come to rest, and shuts [param plane].
signal shut(plane: int)
## It has knocked [param enemy] aside.
signal shoved(enemy: MDSEnemy)

enum Sweeps { AWAY, LEFT, RIGHT }

## The two planes it swings between: the one in front, and the one behind.
@export var planes := Vector2i(0, 1)
## Which of them it shuts at first: the first or the second.
@export_enum("The first:0", "The second:1") var starts := 0:
	set(v):
		starts = v
		queue_redraw()
## How thick it is, and how high (px).
@export var size := Vector2(24, 256):
	set(v):
		size = v.max(Vector2(4, 16))
		queue_redraw()
## How long its leaf is (px): so far to the side it reaches as it swings by.
@export var leaf := 128.0:
	set(v):
		leaf = maxf(16.0, v)
		queue_redraw()
## Seconds it swings.
@export_range(0.1, 10.0, 0.05) var swing_time := 0.6
## The side it sweeps. AWAY: away from the blow.
@export var sweeps: Sweeps = Sweeps.AWAY:
	set(v):
		sweeps = v
		queue_redraw()
## Conditions to swing (empty: always).
@export var swings_when: PackedStringArray = []
## The story flag that keeps which of its planes it shuts, 0 or 1 (empty: it isn't kept).
@export var flag := ""
@export_group("Hits")
@export var enemy_damage := 3
## Seconds an enemy it hit is dazed.
@export var stun := 1.0
## How fast it knocks what is in its way aside (px/s).
@export var push := 520.0
@export_group("")
@export var color := Color(0.45, 0.55, 0.5):
	set(v):
		color = v
		queue_redraw()

## Which of [member planes] it shuts now, or swings to (0 or 1).
var shuts := 0
var swinging := false
var _side := 1.0
var _done := 1.0
var _from := 0.0
var _to := 0.0
var _leaf_at := 0.0 ## the leaf, from above: 0 to the front, 90 right, 180 back (degrees)
var _first := 0.0
var _shapes: Array[CollisionShape2D] = []
var _hit := {}
var _wait := false ## for who stands where it shuts
var _kit: MDSGameplay

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_kit = MDSGameplay.find_from(self)
	shuts = clampi(starts, 0, 1)
	_first = 180.0 * shuts
	if _kit and not flag.strip_edges().is_empty() and _kit.get_flag(flag) != null:
		shuts = 1 if int(_kit.get_flag(flag)) == 1 else 0
	_leaf_at = 180.0 * shuts
	for i in 2:
		var pl := MDSPlane.new()
		pl.name = "Shuts%d" % i
		pl.plane = planes[i]
		var body := StaticBody2D.new()
		body.name = "Leaf"
		body.collision_layer = MDSGameplaySetup.bit("world")
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		cs.shape = RectangleShape2D.new()
		(cs.shape as RectangleShape2D).size = size
		cs.position = Vector2(0, -size.y * 0.5)
		cs.disabled = i != shuts
		body.add_child(cs)
		pl.add_child(body)
		add_child(pl)
		_shapes.append(cs)
	var high := minf(size.y, 176.0)
	var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, Vector2(size.x + 40.0, high))
	hb.name = "Struck"
	hb.position.y = -high * 0.5
	add_child(hb)
	_turn()

func mds_take_hit(info: MDSDamageInfo) -> int:
	if swinging or _wait or not swings_when.is_empty() and not (_kit and _kit.are_met(swings_when)):
		return 0
	swing(-1.0 if info and info.origin != Vector2.INF and info.origin.x > global_position.x else 1.0)
	return 1

## Swings it into its other plane, by [param side] (-1 left, 1 right) unless [member sweeps] says which.
func swing(side: float) -> void:
	if swinging:
		return
	_side = -1.0 if sweeps == Sweeps.LEFT else 1.0 if sweeps == Sweeps.RIGHT else side
	# By the right from the front to the back it is 0 to 180, by the left 0 to -180.
	_from = 180.0 * _side * shuts
	_to = 180.0 * _side - _from
	_shapes[shuts].set_deferred(&"disabled", true)
	shuts = 1 - shuts
	_done = 0.0
	_hit.clear()
	swinging = true
	if _kit and not flag.strip_edges().is_empty():
		_kit.set_flag(flag, shuts)
	struck.emit(int(_side))

## The plane it shuts now, or swings to.
func shut_plane() -> int:
	return planes[shuts]

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if swinging:
		_done = minf(1.0, _done + delta / swing_time)
		# Off at once, and slower into its stop.
		_leaf_at = lerpf(_from, _to, sin(_done * PI * 0.5) * 0.35 + _done * 0.65)
		_shove(delta)
		if _done >= 1.0:
			swinging = false
			_wait = true
			shut.emit(planes[shuts])
		_turn()
		queue_redraw()
	elif _wait and _clear(delta):
		_wait = false
		_shapes[shuts].disabled = false

func _turn() -> void:
	set_meta(MDSInDepth.TURN, deg_to_rad(_leaf_at - _first))

## Whoever the leaf comes by, as far as it reaches out now.
func _shove(delta: float) -> void:
	var out := absf(sin(deg_to_rad(_leaf_at))) * leaf
	var to_front := cos(deg_to_rad(_leaf_at))
	for g: StringName in [&"player", &"enemy"]:
		for n in get_tree().get_nodes_in_group(g):
			var b := n as CharacterBody2D
			if not b or not b.can_process() or not b.is_visible_in_tree() or _hit.has(b):
				continue
			var r := MDSRisingGround.body_rect(b)
			var near := (r.get_center().x - global_position.x) * _side - r.size.x * 0.5
			if near > out or near < -r.size.x or r.end.y < global_position.y - size.y or r.position.y > global_position.y:
				continue
			# In its plane when it comes by there.
			var index := MDSPlane.index_of(b)
			if index == planes.x and to_front < -0.25 or index == planes.y and to_front > 0.25:
				continue
			var en := b as MDSEnemy
			if not en:
				b.move_and_collide(Vector2(_side * push * delta, 0))
				continue
			if en.dying or en is MDSBoss:
				continue
			_hit[b] = true
			if enemy_damage > 0 and en.health:
				en.health.apply_damage(MDSDamageInfo.make(enemy_damage, "physical", self))
			if not en.dying:
				en.stun(stun)
			en.velocity = Vector2(_side * push, -180.0)
			shoved.emit(en)

## Pushes who stands where it shuts out to the nearer side. Whether nobody does.
func _clear(delta: float) -> bool:
	var area := Rect2(global_position.x - size.x * 0.5, global_position.y - size.y, size.x, size.y).grow(-1.0)
	var clear := true
	for g: StringName in [&"player", &"enemy"]:
		for n in get_tree().get_nodes_in_group(g):
			var b := n as CharacterBody2D
			if not b or not b.can_process() or b is MDSEnemy and (b as MDSEnemy).dying:
				continue
			var index := MDSPlane.index_of(b)
			var r := MDSRisingGround.body_rect(b)
			if index >= 0 and index != planes[shuts] or not r.intersects(area):
				continue
			clear = false
			var way := 1.0 if r.get_center().x >= global_position.x else -1.0
			if b.test_move(b.global_transform, Vector2(way * 8.0, 0)):
				way = -way
			b.move_and_collide(Vector2(way * push * delta, 0))
	return clear

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size.x * 0.5, -size.y, size.x, size.y)

func _draw() -> void:
	var at := deg_to_rad(180.0 * starts if Engine.is_editor_hint() else _leaf_at)
	var out := sin(at) * leaf
	var near := 0.65 + 0.35 * cos(at)
	draw_rect(get_effect_rect(), Color(color, near))
	if absf(out) > 1.0:
		draw_rect(Rect2(minf(0.0, out), -size.y, absf(out), size.y), Color(color.lightened(0.2), near * 0.8))
	if Engine.is_editor_hint():
		for side: float in ([-1.0, 1.0] if sweeps == Sweeps.AWAY else [-1.0] if sweeps == Sweeps.LEFT else [1.0]):
			draw_dashed_line(Vector2(side * leaf, 0), Vector2(side * leaf, -size.y), Color(0.95, 0.8, 0.45, 0.7), 1.0, 8.0)
