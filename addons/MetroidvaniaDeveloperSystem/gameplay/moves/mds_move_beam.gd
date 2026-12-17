@tool
class_name MDSMoveBeam
extends MDSMove
## A beam of light from a point: drawn faintly while it aims, then it burns along its whole length for
## [member active] seconds. With [member sweep] it turns while it burns, from high up down to the
## floor or across the arena.

enum Aim { AT_PLAYER, AT_WHERE_PLAYER_WAS, ANGLE }

## Where it starts.
@export var from: MDSMove.Anchor = MDSMove.Anchor.SELF
@export var offset := Vector2.ZERO
## AT_PLAYER follows the player while it aims, and holds still just before it burns.
@export var aim: Aim = Aim.AT_PLAYER
## ANGLE: degrees, 0 forward, 90 straight down. Added to the other aims.
@export_range(-360.0, 360.0, 1.0) var angle := 0.0
## Degrees it turns while it burns (forward and down are positive).
@export_range(-360.0, 360.0, 1.0) var sweep := 0.0
@export_range(10.0, 4000.0, 10.0, "or_greater") var length := 1400.0
@export_range(4.0, 400.0, 1.0, "or_greater") var width := 36.0
## It burns both ways from its point (a line through it). Off: one way, from its point.
@export var centered := false
## Seconds of warning, while it aims.
@export_range(0.0, 10.0, 0.01, "or_greater") var telegraph := 0.8
## Seconds it burns.
@export_range(0.01, 10.0, 0.01, "or_greater") var active := 0.5
@export var color := Color(1.0, 0.95, 0.6)
## Shakes the camera when it starts burning (pixels).
@export var shake := 0.0

func animation_seconds() -> float:
	return telegraph + active

func hit_seconds() -> float:
	return telegraph

func _start(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	ctx.enemy.face_player()
	m[&"side"] = float(ctx.enemy.facing)
	m[&"origin"] = ctx.point(from, offset)
	m[&"was_at"] = ctx.player_position()
	m[&"base"] = _aim_angle(ctx, m[&"origin"])
	var z := MDSCombatZone.new()
	z.shape = MDSCombatZone.Shape.BOX
	z.size = Vector2(length, width)
	z.telegraph = telegraph / ctx.speed()
	z.active_time = active / ctx.speed()
	z.color = color
	z.attack = get_attack(ctx)
	z.look = look_in(ctx)
	z.source = ctx.enemy
	z.shake = shake
	ctx.spawn_parent().add_child(z)
	ctx.track(z)
	m[&"zone"] = z
	ctx.fx(MDSFightFX.Kind.CAST, m[&"origin"], 0.8, false, self)
	_place(ctx, z, 0.0)

func _aim_angle(ctx: MDSMoveContext, origin: Vector2) -> float:
	var side: float = mem(ctx)[&"side"]
	var turn := deg_to_rad(angle) * side
	match aim:
		Aim.AT_PLAYER:
			return (ctx.player_position() - origin).angle() + turn
		Aim.AT_WHERE_PLAYER_WAS:
			return (Vector2(mem(ctx)[&"was_at"]) - origin).angle() + turn
	return (Vector2.LEFT if side < 0.0 else Vector2.RIGHT).angle() + turn

func _place(ctx: MDSMoveContext, z: MDSCombatZone, burned: float) -> void:
	var m := mem(ctx)
	var origin: Vector2 = m[&"origin"]
	if from == MDSMove.Anchor.SELF:
		origin = ctx.point(from, offset)
		m[&"origin"] = origin
	var at: float = m[&"base"] + deg_to_rad(sweep) * float(m[&"side"]) * burned
	z.global_rotation = at
	z.global_position = origin if centered else origin + Vector2.RIGHT.rotated(at) * length * 0.5

func _update(ctx: MDSMoveContext, _delta: float) -> Status:
	var m := mem(ctx)
	var t := elapsed(ctx)
	var held: Variant = m.get(&"zone")
	if not is_instance_valid(held):
		return Status.DONE
	var z := held as MDSCombatZone
	# It follows the player while it aims, then holds still for the last moment of warning.
	if aim == Aim.AT_PLAYER and t < telegraph - minf(0.25, telegraph * 0.3):
		m[&"base"] = _aim_angle(ctx, m[&"origin"])
	_place(ctx, z, clampf((t - telegraph) / active, 0.0, 1.0))
	return Status.DONE if t >= telegraph + active else Status.RUNNING

func _stop(ctx: MDSMoveContext) -> void:
	var z: Variant = mem(ctx).get(&"zone")
	if is_instance_valid(z):
		(z as Node).queue_free()

## A beam (for code).
static func of(p_aim: Aim, p_length := 1400.0, p_telegraph := 0.8, p_active := 0.5, p_sweep := 0.0, p_damage := 2) -> MDSMoveBeam:
	var b := MDSMoveBeam.new()
	b.aim = p_aim
	b.length = p_length
	b.telegraph = p_telegraph
	b.active = p_active
	b.sweep = p_sweep
	b.damage = p_damage
	return b
