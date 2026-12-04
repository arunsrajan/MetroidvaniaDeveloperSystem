@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_projectile.svg")
class_name MDSReturnShot
extends MDSBossShot
## A thrown blade or needle: it flies [member distance], slows, hangs for [member hang] seconds, then
## comes back to whoever threw it and is gone. It goes through walls and can hit on the way out and
## on the way back. Thrown by [MDSMoveThrow].

## Pixels it flies out.
@export var distance := 420.0
## Seconds it hangs at the far end.
@export var hang := 0.25
## Speed on the way back (0: as it went out).
@export var return_speed := 0.0
## It spins as it flies (a blade). Off: it points the way it goes (a needle).
@export var spins := true

## Where it is: 0 out, 1 hanging, 2 coming back.
var leg := 0
var _out := 0.0
var _hung := 0.0
var _spin := 0.0
var _speed := 0.0

func _ready() -> void:
	ignore_terrain = true
	pierce = 1000
	lifetime = 30.0
	super()
	_speed = velocity.length()

func _physics_process(delta: float) -> void:
	_spin += delta * 18.0
	if not is_instance_valid(source) or not source is Node2D or (source is MDSEnemy and (source as MDSEnemy).dying):
		queue_free()
		return
	var thrower := source as Node2D
	match leg:
		0:
			_out += velocity.length() * delta
			if _out >= distance:
				leg = 1
				velocity = Vector2.ZERO
		1:
			_hung += delta
			if _hung >= hang:
				leg = 2
				reset_hits()
		2:
			var to := thrower.global_position - global_position
			var fast := (return_speed if return_speed > 0.0 else _speed)
			if to.length() <= maxf(24.0, fast * delta * 1.5):
				queue_free()
				return
			velocity = to.normalized() * fast
	super(delta)
	queue_redraw()

func _draw() -> void:
	if get_look_node():
		return
	if spins:
		for i in 3:
			var d := Vector2.RIGHT.rotated(_spin + TAU * float(i) / 3.0) * radius * 1.6
			draw_line(-d * 0.2, d, color, 3.0)
		draw_circle(Vector2.ZERO, radius * 0.45, Color(1, 1, 1, 0.9))
	else:
		var dir := velocity.normalized() if velocity != Vector2.ZERO else Vector2.RIGHT
		draw_line(-dir * radius * 2.0, dir * radius * 2.0, color, 3.0)
		draw_circle(dir * radius * 2.0, 3.0, Color(1, 1, 1, 0.9))
