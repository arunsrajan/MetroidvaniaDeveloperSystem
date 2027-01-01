@tool
class_name MDSMoveWind
extends MDSMove
## A gust that pushes the player away, or a pull that drags them in, for a few seconds. It moves the
## player as an environment effect's wind does: never through a wall. It does no damage of its own.
## With a [member MDSMove.look], its streaks are a gust in the look's colors (embers, snow, sand...).

## Pixels a second it moves the player.
@export_range(0.0, 3000.0, 10.0, "or_greater") var force := 420.0
## It drags the player in. Off: it pushes them away.
@export var pull := false
## Seconds it blows.
@export_range(0.05, 20.0, 0.05, "or_greater") var seconds := 1.5
## Seconds of warning first (the streaks show).
@export_range(0.0, 10.0, 0.01, "or_greater") var windup := 0.35
@export var color := Color(0.8, 0.9, 1.0, 0.35)

func animation_seconds() -> float:
	return windup + seconds

func hit_seconds() -> float:
	return windup

func _start(ctx: MDSMoveContext) -> void:
	ctx.enemy.face_player()
	var r := ctx.arena_rect()
	var y := ctx.player_position().y
	var mark := MDSCombatZone.marker(Vector2(r.get_center().x, y), Vector2(r.size.x, 60.0), (windup + seconds) / ctx.speed(), ctx.tint(color))
	var lk := look_in(ctx)
	if lk:
		var gust := lk.duplicate() as MDSMoveLook
		gust.area = "wind"
		var way := signf(ctx.player_position().x - ctx.enemy.global_position.x)
		if way == 0.0:
			way = float(ctx.enemy.facing)
		gust.flow = absf(lk.flow) * (-way if pull else way)
		mark.look = gust
	ctx.spawn_parent().add_child(mark)
	MDSMoveLook.set_warning(mark.get_look_node(), false)
	mark.global_position = Vector2(r.get_center().x, y)
	ctx.track(mark)
	mem(ctx)[&"mark"] = mark
	ctx.fx(MDSFightFX.Kind.CAST, Vector2.INF, 1.2, false, self)

func _update(ctx: MDSMoveContext, delta: float) -> Status:
	var t := elapsed(ctx)
	if t >= windup:
		var player := ctx.enemy.get_player()
		if player:
			var away := signf(player.global_position.x - ctx.enemy.global_position.x)
			if away == 0.0:
				away = float(ctx.enemy.facing)
			push(player, Vector2((-away if pull else away) * force * ctx.speed(), 0.0), delta)
	return Status.DONE if t >= windup + seconds else Status.RUNNING

func _stop(ctx: MDSMoveContext) -> void:
	var mark: Variant = mem(ctx).get(&"mark")
	if is_instance_valid(mark):
		(mark as Node).queue_free()

## Moves [param body] along [param velocity] for this frame, never through a wall (as
## [method MDSEnvironmentEffect.push_body] does). A body outside a physics space (the player, held
## still while the room changes) isn't moved.
static func push(body: Node2D, velocity: Vector2, delta: float) -> void:
	if body.has_method(&"mds_environment_push"):
		body.call(&"mds_environment_push", velocity, delta, null)
	elif body is PhysicsBody2D and not PhysicsServer2D.body_get_space((body as PhysicsBody2D).get_rid()).is_valid():
		return
	elif body is CharacterBody2D:
		(body as CharacterBody2D).move_and_collide(velocity * delta)
	else:
		body.global_position += velocity * delta

## A wind (for code).
static func of(p_force: float, p_pull := false, p_seconds := 1.5) -> MDSMoveWind:
	var w := MDSMoveWind.new()
	w.force = p_force
	w.pull = p_pull
	w.seconds = p_seconds
	w.damage = 0
	return w
