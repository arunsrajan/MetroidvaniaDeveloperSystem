@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_swing_state.svg")
class_name MDSPlayerSwingState
extends MDSPlayerState
## With [code]swing[/code]: hands coming within [member MDSMovementConfig.swing_catch] px of an
## [MDSSwingPoint] (a bar, or anywhere along a rope) in the air catch it, unless down is held. The
## player then swings below it like a pendulum, keeping the speed it came in with: left and right
## push the swing ([member MDSMovementConfig.swing_pump]), and it slows a little each second
## ([member MDSMovementConfig.swing_damping]), never past
## [member MDSMovementConfig.swing_max_angle] from straight down (a rope never past
## [member MDSMovementConfig.swing_rope_max_angle]). Jump lets go with the swing's
## speed and a push up ([member MDSMovementConfig.swing_jump_boost]), so a swing timed at the top
## of the arc flings the player far; down drops off. Catching a swing gives back the air jumps and
## air dashes, as landing does.

func _init() -> void:
	required_ability = "swing"
	trigger = Trigger.AIR
	priority = 64

## What the player hangs on.
var point: MDSSwingPoint
## From straight down below the point, radians (above 0: to the right of it).
var angle := 0.0
## How fast [member angle] changes, rad/s.
var speed := 0.0
## From the point to the player's middle, px.
var radius := 0.0
## When (ms, [method Time.get_ticks_msec]) a swing can catch the player again.
var regrab_at := 0

var _rope: Line2D

## Where the hands are: just over the head.
func hands() -> Vector2:
	return player.global_position + Vector2(0, -player.body_size.y * 0.5 - 2.0)

func can_enter() -> bool:
	if not super() or player.is_on_floor() or player.in_water() or Time.get_ticks_msec() < regrab_at:
		return false
	if player.input_y() > 0.5:
		return false
	return find_point() != null

## The swing point the hands are on now (the nearest in reach), or null.
func find_point() -> MDSSwingPoint:
	var best: MDSSwingPoint = null
	var best_d := player.config.swing_catch
	var h := hands()
	for n in player.get_tree().get_nodes_in_group(&"mds_swing_point"):
		var sp := n as MDSSwingPoint
		if not sp or not sp.enabled or not sp.is_inside_tree():
			continue
		var d := h.distance_to(_hold_on(sp, h))
		if d <= best_d:
			best = sp
			best_d = d
	return best

## The nearest place to [param h] that [param sp] can be held by: along a bar, or a rope.
static func _hold_on(sp: MDSSwingPoint, h: Vector2) -> Vector2:
	var p := sp.global_position
	if sp.kind == MDSSwingPoint.Kind.BAR:
		var half := sp.width * 0.5 * absf(sp.global_scale.x)
		return Vector2(clampf(h.x, p.x - half, p.x + half), p.y)
	return Geometry2D.get_closest_point_to_segment(h, p, p + Vector2(0, sp.hold_length()))

func enter(_previous: StringName, _data: Dictionary) -> void:
	point = find_point()
	if not point:
		return
	var h := hands()
	var held := _hold_on(point, h)
	var pivot := point.global_position
	var arm := player.body_size.y * 0.5 + 2.0
	if point.kind == MDSSwingPoint.Kind.BAR:
		pivot = held
		radius = arm
		angle = 0.0
	else:
		radius = clampf(pivot.distance_to(held), 16.0, maxf(point.hold_length(), 16.0)) + arm
		angle = atan2(player.global_position.x - pivot.x, player.global_position.y - pivot.y)
	_pivot = pivot
	var tangent := Vector2(cos(angle), -sin(angle))
	speed = player.velocity.dot(tangent) / radius
	player.buffer.consume("jump")
	point._held = true
	if point.kind == MDSSwingPoint.Kind.ROPE:
		_rope = Line2D.new()
		_rope.width = 3.0
		_rope.default_color = point.color
		_rope.top_level = true
		_rope.show_behind_parent = true
		# Under the player's look, so whatever hides that (a 3D view) hides the rope too.
		var under: Node = player.visual if player.visual is CanvasItem else player
		under.add_child(_rope)
	player.on_landed()
	_place()

## The point swung around, global (on a bar, where the hands caught it).
var _pivot := Vector2.ZERO

## Where the hands hold now (global).
func hold_point() -> Vector2:
	return _pivot + Vector2(sin(angle), cos(angle)) * (radius - player.body_size.y * 0.5 - 2.0)

## The point swung around (global).
func get_pivot() -> Vector2:
	return _pivot

func exit(_next: StringName) -> void:
	if is_instance_valid(point):
		point._held = false
	if is_instance_valid(_rope):
		_rope.queue_free()
	_rope = null
	if player.visual is Node2D:
		(player.visual as Node2D).rotation = 0.0

func physics_update(delta: float) -> void:
	if not is_instance_valid(point) or not point.enabled or not point.is_inside_tree():
		go(&"Fall")
		return
	var c := player.config
	speed += (-(c.gravity / radius) * sin(angle) + player.input_x() * c.swing_pump) * delta
	speed *= maxf(0.0, 1.0 - c.swing_damping * delta)
	angle += speed * delta
	var limit := deg_to_rad(c.swing_max_angle if point.kind == MDSSwingPoint.Kind.BAR else minf(c.swing_max_angle, c.swing_rope_max_angle))
	if absf(angle) > limit:
		angle = signf(angle) * limit
		speed = 0.0
	_place()
	player.velocity = Vector2(cos(angle), -sin(angle)) * speed * radius
	if absf(speed) > 0.4:
		player.facing = 1 if speed > 0.0 else -1
	elif absf(player.input_x()) > 0.01:
		player.facing = 1 if player.input_x() > 0.0 else -1
	if player.pressed("jump"):
		_let_go(true)
		return
	if player.input_y() > 0.5:
		_let_go(false)

## Moves the player to where the swing has it, stopping the swing on a wall.
func _place() -> void:
	var target := _pivot + Vector2(sin(angle), cos(angle)) * radius
	var hit := player.move_and_collide(target - player.global_position)
	if hit:
		speed *= -0.25
		var rel := player.global_position - _pivot
		angle = atan2(rel.x, rel.y)
	if is_instance_valid(_rope):
		_rope.points = PackedVector2Array([_pivot, _pivot + Vector2(sin(angle), cos(angle)) * (radius - player.body_size.y * 0.5 - 2.0)])
	# The body hangs along the swing.
	if player.visual is Node2D:
		(player.visual as Node2D).rotation = -angle

## Off the swing: with a jump (its speed and a push up) or dropping off.
func _let_go(jumping: bool) -> void:
	regrab_at = Time.get_ticks_msec() + int(player.config.swing_regrab_time * 1000.0)
	if not jumping:
		go(&"Fall")
		return
	player.velocity.y -= player.config.swing_jump_boost
	player.buffer.consume("jump")
	player.jumped.emit()
	if machine.has_node(^"Jump"):
		machine.force(&"Jump", {"keep_velocity": true})
	else:
		go(&"Fall")
