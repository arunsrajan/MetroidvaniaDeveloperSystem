@tool
class_name MDSMoveThrow
extends MDSMove
## It throws something that comes back ([MDSReturnShot]): a spinning blade that flies out and
## returns, a needle that hangs for a moment, then is pulled back to its hand.

enum Aim { AT_PLAYER, FORWARD }

@export var aim: Aim = Aim.FORWARD
@export_range(0.0, 3000.0, 10.0, "or_greater") var speed := 760.0
## Pixels it flies out.
@export_range(10.0, 3000.0, 10.0, "or_greater") var distance := 420.0
## Seconds it hangs at the far end.
@export_range(0.0, 10.0, 0.01, "or_greater") var hang := 0.25
## Speed on the way back (0: as it went out).
@export var return_speed := 0.0
## It leaves this far above (below 0) or below its middle.
@export var height := 0.0
## Seconds it holds still before it throws: the warning.
@export_range(0.0, 10.0, 0.01, "or_greater") var windup := 0.3
## Seconds before it moves on, once it has thrown (and, with [member wait_for_return], caught).
@export_range(0.0, 10.0, 0.01, "or_greater") var recovery := 0.2
## It waits for it to come back before it does anything else.
@export var wait_for_return := true
## It spins (a blade). Off: it points the way it goes (a needle).
@export var spins := true
@export var radius := 14.0
@export var color := Color(0.85, 0.9, 1.0)

func animation_seconds() -> float:
	return windup + recovery

func hit_seconds() -> float:
	return windup

func _start(ctx: MDSMoveContext) -> void:
	mem(ctx)[&"thrown"] = false
	ctx.enemy.face_player()

func _update(ctx: MDSMoveContext, _delta: float) -> Status:
	var m := mem(ctx)
	var t := elapsed(ctx)
	if t < windup:
		ctx.enemy.face_player()
		return Status.RUNNING
	if not m[&"thrown"]:
		m[&"thrown"] = true
		m[&"shot"] = _throw(ctx)
		m[&"at"] = t
	if wait_for_return and is_instance_valid(m[&"shot"]):
		m[&"at"] = t
		return Status.RUNNING
	return Status.DONE if t >= float(m[&"at"]) + recovery else Status.RUNNING

func _throw(ctx: MDSMoveContext) -> MDSReturnShot:
	var e := ctx.enemy
	var at := e.global_position + Vector2(e.facing * e.body_size.x * 0.5, height)
	var dir := Vector2(e.facing, 0)
	if aim == Aim.AT_PLAYER:
		dir = (ctx.player_position() - at).normalized()
	var shot := MDSReturnShot.new()
	shot.team = MDSHitbox.Team.ENEMY
	shot.attack = get_attack(ctx)
	shot.source = e
	shot.velocity = dir * speed * ctx.speed()
	shot.distance = distance
	shot.hang = hang / ctx.speed()
	shot.return_speed = return_speed * ctx.speed()
	shot.spins = spins
	shot.radius = radius
	shot.color = color
	shot.look = look_in(ctx)
	ctx.spawn_parent().add_child(shot)
	shot.global_position = at
	ctx.fx(MDSFightFX.Kind.CAST, at, 0.7, false, self)
	ctx.track(shot)
	return shot

## A throw (for code).
static func of(p_aim: Aim, p_speed := 760.0, p_distance := 420.0, p_hang := 0.25, p_height := 0.0, p_damage := 1) -> MDSMoveThrow:
	var t := MDSMoveThrow.new()
	t.aim = p_aim
	t.speed = p_speed
	t.distance = p_distance
	t.hang = p_hang
	t.height = p_height
	t.damage = p_damage
	return t
