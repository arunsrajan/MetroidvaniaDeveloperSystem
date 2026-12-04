@tool
class_name MDSMoveTrail
extends MDSMove
## Its move, leaving a trail behind it: flames along a dash, sparks after a leap. A zone is dropped
## every [member spacing] pixels it travels, and lingers there for a while.

@export var move: MDSMove
## Pixels between one zone and the next.
@export_range(4.0, 1000.0, 1.0, "or_greater") var spacing := 70.0
@export var shape: MDSCombatZone.Shape = MDSCombatZone.Shape.CIRCLE
@export var zone_size := Vector2(70, 70)
## Seconds a zone warns before it hurts.
@export_range(0.0, 10.0, 0.01, "or_greater") var telegraph := 0.15
## Seconds a zone hurts.
@export_range(0.01, 60.0, 0.01, "or_greater") var linger := 0.8
@export var color := Color(1.0, 0.55, 0.25)

func animation_key() -> StringName:
	return &""

func get_children_moves() -> Array[MDSMove]:
	var out: Array[MDSMove] = []
	if move:
		out.append(move)
	return out

func _start(ctx: MDSMoveContext) -> void:
	mem(ctx)[&"last"] = ctx.enemy.global_position
	if move:
		move.begin(ctx)

func _update(ctx: MDSMoveContext, delta: float) -> Status:
	if not move:
		return Status.DONE
	var m := mem(ctx)
	var at := ctx.enemy.global_position
	if not ctx.hidden and at.distance_to(m[&"last"]) >= spacing:
		m[&"last"] = at
		_drop(ctx, at)
	return move.tick(ctx, delta)

func _drop(ctx: MDSMoveContext, at: Vector2) -> void:
	var z := MDSCombatZone.new()
	z.shape = shape
	z.size = zone_size
	z.telegraph = telegraph / ctx.speed()
	z.active_time = linger
	z.color = color
	z.attack = get_attack(ctx)
	z.look = look_in(ctx)
	z.source = ctx.enemy
	ctx.spawn_parent().add_child(z)
	z.global_position = at
	ctx.track(z)

func _stop(ctx: MDSMoveContext) -> void:
	if move:
		move.end(ctx)

## A trail behind [param p_move] (for code).
static func of(p_move: MDSMove, p_spacing := 70.0, p_size := Vector2(70, 70), p_linger := 0.8, p_damage := 1) -> MDSMoveTrail:
	var t := MDSMoveTrail.new()
	t.move = p_move
	t.spacing = p_spacing
	t.zone_size = p_size
	t.linger = p_linger
	t.damage = p_damage
	return t
