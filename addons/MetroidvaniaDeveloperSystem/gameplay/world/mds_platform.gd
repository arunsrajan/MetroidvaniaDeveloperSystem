@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_platform.svg")
class_name MDSPlatform
extends AnimatableBody2D
## A platform the player stands on: a body of [member size], centred on the node, on the world
## layer. [member one_way]: jumped through from below and dropped through with down + jump;
## otherwise solid. Placed as it is, it is a still platform; [MDSMovingPlatform],
## [MDSCrumblingPlatform], [MDSTimedPlatform], [MDSFallingPlatform] and [MDSElevator] build on it.
##
## It moves as an [AnimatableBody2D] synced to physics, so a player standing on it rides along
## ([CharacterBody2D]'s moving floors). [MDSRoomCheck] asks [method room_check_floors] where it can
## be stood on, so a ledge reached only by a platform isn't reported as out of reach.

## Its size (px), centred on the node.
@export var size := Vector2(96, 16):
	set(v):
		size = v.max(Vector2(8, 4))
		_fit_shape()
		queue_redraw()
## Jumped through from below (and dropped through with down + jump). Off: solid on every side.
@export var one_way := true:
	set(v):
		one_way = v
		_fit_shape()
		queue_redraw()
@export var color := Color(0.55, 0.5, 0.42):
	set(v):
		color = v
		queue_redraw()

## It is there only while all of these are met ([code]flag:hands_set[/code], an ability, an item):
## steps that come with a solved puzzle, a bridge that is up at high water (empty: always). It waits
## while the player is where it comes. Conditions are looked at again whenever a flag, an item or an
## ability changes.
@export var solid_when: PackedStringArray = []
## What it is made of, for the player's steps on it ([constant MDSSoundBank.DEFAULT_EVENTS]): ice,
## wood, metal... Empty: nothing special.
@export var surface: StringName = &""

## Whether it can be stood on now (a crumbled or vanished platform can't).
var solid := true
## Drawn this far off its place (px): a shake before it breaks or falls.
var shake := Vector2.ZERO:
	set(v):
		shake = v
		queue_redraw()
var _shape: CollisionShape2D

func _ready() -> void:
	_fit_shape()
	if Engine.is_editor_hint():
		return
	collision_layer = MDSGameplaySetup.bit("world")
	collision_mask = 0
	if not solid_when.is_empty():
		var kit := MDSGameplay.find_from(self)
		if kit:
			kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _check_solid())
			kit.item_changed.connect(func(_id: String, _n: int) -> void: _check_solid())
			if kit.get_game():
				kit.get_game().ability_gained.connect(func(_a: String) -> void: _check_solid())
			set_solid(kit.are_met(solid_when))

## Comes and goes with [member solid_when].
func _check_solid() -> void:
	if not is_inside_tree():
		return
	var kit := MDSGameplay.find_from(self)
	var on := kit != null and kit.are_met(solid_when)
	if on and not solid and _player_in_way():
		get_tree().create_timer(0.1, false).timeout.connect(_check_solid)
		return
	set_solid(on)

func _player_in_way() -> bool:
	var r := Rect2(global_position - size * 0.5, size).grow(-1.0)
	for p in get_tree().get_nodes_in_group(&"player"):
		if p is Node2D and MDSRisingGround.body_rect(p as Node2D).intersects(r):
			return true
	return false

## Its collision covers [member size] (made when missing, never saved with the scene).
func _fit_shape() -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_shape):
		_shape = get_node_or_null(^"Shape") as CollisionShape2D
	if not _shape:
		_shape = CollisionShape2D.new()
		_shape.name = "Shape"
		add_child(_shape)
	if not _shape.shape is RectangleShape2D:
		_shape.shape = RectangleShape2D.new()
	(_shape.shape as RectangleShape2D).size = size
	_shape.one_way_collision = one_way
	_shape.disabled = not solid

## Turns its collision on or off (and dims its look while off).
func set_solid(on: bool) -> void:
	if solid == on:
		return
	solid = on
	if is_instance_valid(_shape):
		_shape.set_deferred(&"disabled", not on)
	queue_redraw()

## Its area (node-local), for the Room view's handles.
func get_effect_rect() -> Rect2:
	return Rect2(-size * 0.5, size)

## Where it can be stood on, for [MDSRoomCheck]: [code][{outline, one_way}][/code], node-local.
func room_check_floors() -> Array:
	return [{"outline": MDSGeometry.rect_polygon(get_effect_rect()), "one_way": one_way}]

## What kind of platform it is, for the scanner's list of the room's platforms.
func platform_kind() -> String:
	return "still"

## Whether the player stands on it now.
func is_stood_on() -> bool:
	if not is_inside_tree():
		return false
	for p in get_tree().get_nodes_in_group(&"player"):
		var body := p as CharacterBody2D
		if not body or not body.is_on_floor():
			continue
		for i in body.get_slide_collision_count():
			var c := body.get_slide_collision(i)
			if c.get_collider() == self and c.get_normal().y < -0.5:
				return true
	return false

## Whether the player's body overlaps [member size] (a platform coming back waits for it to leave).
func player_inside() -> bool:
	if not is_inside_tree():
		return false
	var r := Rect2(global_position - size * 0.5, size)
	for p in get_tree().get_nodes_in_group(&"player"):
		if p is Node2D and r.grow(24.0).has_point((p as Node2D).global_position):
			return true
	return false

func _draw() -> void:
	var r := get_effect_rect()
	r.position += shake
	var c := color if solid else Color(color, 0.18)
	if not solid and not Engine.is_editor_hint():
		draw_rect(r, c, false, 1.0)
		return
	draw_rect(r, c)
	draw_rect(Rect2(r.position, Vector2(r.size.x, minf(3.0, r.size.y))), c.lightened(0.3))
	if not one_way:
		draw_rect(Rect2(r.position.x, r.end.y - minf(3.0, r.size.y), r.size.x, minf(3.0, r.size.y)), c.darkened(0.3))
