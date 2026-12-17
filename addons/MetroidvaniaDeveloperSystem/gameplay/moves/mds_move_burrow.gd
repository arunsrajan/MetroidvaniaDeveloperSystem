@tool
class_name MDSMoveBurrow
extends MDSMove
## It digs in and hunts the player under the floor: a trail of dust follows them for [member seconds],
## then stops, warns, and it bursts out of the ground there with a column that hurts, and a hop.

## Seconds it hunts under the floor.
@export_range(0.0, 20.0, 0.05, "or_greater") var seconds := 1.2
## Pixels a second the dust follows the player.
@export_range(0.0, 3000.0, 10.0, "or_greater") var track_speed := 420.0
## Seconds the dust holds still, warning, before it bursts out.
@export_range(0.0, 10.0, 0.01, "or_greater") var telegraph := 0.4
## The column it bursts out with (wide, tall; on the floor).
@export var erupt_size := Vector2(110, 260)
@export_range(0.01, 10.0, 0.01, "or_greater") var erupt_active := 0.3
## Upward speed as it comes out (0: it just stands there).
@export var hop := 520.0
@export var color := Color(0.75, 0.6, 0.4)

func animation_seconds() -> float:
	return seconds + telegraph

func hit_seconds() -> float:
	return seconds + telegraph

func _start(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	var e := ctx.enemy
	m[&"x"] = e.global_position.x
	m[&"y"] = e.global_position.y - 10.0
	m[&"out"] = false
	m[&"erupted"] = false
	ctx.hide_body(self)
	var mark := MDSCombatZone.marker(Vector2.ZERO, Vector2(e.body_size.x * 1.3, 18.0), (seconds + telegraph) / ctx.speed() + 0.2, ctx.tint(Color(color, 0.8)))
	mark.anchor_bottom = true
	ctx.spawn_parent().add_child(mark)
	ctx.track(mark)
	m[&"mark"] = mark
	_place(ctx)

func _floor(ctx: MDSMoveContext) -> Vector2:
	var m := mem(ctx)
	return ctx.floor_at(Vector2(float(m[&"x"]), float(m[&"y"])))

func _place(ctx: MDSMoveContext) -> void:
	var mark: Variant = mem(ctx)[&"mark"]
	if is_instance_valid(mark):
		(mark as Node2D).global_position = _floor(ctx)

func _update(ctx: MDSMoveContext, delta: float) -> Status:
	var m := mem(ctx)
	var t := elapsed(ctx)
	if t < seconds:
		var to := ctx.player_position().x - float(m[&"x"])
		m[&"x"] = float(m[&"x"]) + clampf(to, -track_speed * ctx.speed() * delta, track_speed * ctx.speed() * delta)
		var r := ctx.arena_rect()
		m[&"x"] = clampf(float(m[&"x"]), r.position.x + 24.0, r.end.x - 24.0)
		_place(ctx)
		return Status.RUNNING
	if not m[&"erupted"]:
		m[&"erupted"] = true
		var z := MDSCombatZone.new()
		z.shape = MDSCombatZone.Shape.BOX
		z.size = erupt_size
		z.anchor_bottom = true
		z.telegraph = telegraph / ctx.speed()
		z.active_time = erupt_active
		z.color = color
		z.attack = get_attack(ctx)
		z.look = look_in(ctx)
		z.source = ctx.enemy
		z.shake = 6.0
		ctx.spawn_parent().add_child(z)
		z.global_position = _floor(ctx)
		ctx.track(z)
	if t < seconds + telegraph:
		return Status.RUNNING
	_come_out(ctx)
	return Status.DONE

func _come_out(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	if m[&"out"]:
		return
	m[&"out"] = true
	var e := ctx.enemy
	e.global_position = _floor(ctx) - Vector2(0, e.body_size.y * 0.5 + 2.0)
	ctx.show_body(self)
	e.face_player()
	ctx.fx(MDSFightFX.Kind.HEAVY, _floor(ctx), 1.2, false, self)
	if hop > 0.0:
		e.velocity.y = -hop
	var mark: Variant = m.get(&"mark")
	if is_instance_valid(mark):
		(mark as Node).queue_free()

func _stop(ctx: MDSMoveContext) -> void:
	if ctx.hidden:
		_come_out(ctx)

## A burrow (for code).
static func of(p_seconds := 1.2, p_track_speed := 420.0, p_erupt_size := Vector2(110, 260), p_damage := 2) -> MDSMoveBurrow:
	var b := MDSMoveBurrow.new()
	b.seconds = p_seconds
	b.track_speed = p_track_speed
	b.erupt_size = p_erupt_size
	b.damage = p_damage
	return b
