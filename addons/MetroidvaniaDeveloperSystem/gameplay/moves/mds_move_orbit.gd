@tool
class_name MDSMoveOrbit
extends MDSMove
## Orbs that circle it, a shield that hurts to touch, then fly off: at the player, outward all
## around, or not at all (they fade when it is over).

enum Launch { AT_PLAYER, OUTWARD, NONE }

@export_range(1, 32, 1, "or_greater") var count := 6
## Pixels from its middle.
@export var orbit_radius := 100.0
## Degrees a second they turn.
@export var spin := 240.0
## Seconds they circle before they fly.
@export_range(0.0, 20.0, 0.05, "or_greater") var seconds := 1.4
@export var launch: Launch = Launch.AT_PLAYER
## Seconds between one orb flying off and the next (0: all at once).
@export_range(0.0, 2.0, 0.01, "or_greater") var launch_interval := 0.08
@export_range(0.0, 3000.0, 10.0, "or_greater") var speed := 480.0
## Seconds before it moves on once the last has flown.
@export_range(0.0, 10.0, 0.01, "or_greater") var recovery := 0.3
@export var radius := 11.0
@export var color := Color(0.55, 0.85, 1.0)

func animation_seconds() -> float:
	return seconds + launch_interval * count + recovery

func hit_seconds() -> float:
	return seconds

func _start(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	var orbs: Array = []
	for i in count:
		var shot := MDSBossShot.new()
		shot.team = MDSHitbox.Team.ENEMY
		shot.attack = get_attack(ctx)
		shot.source = ctx.enemy
		shot.velocity = Vector2.ZERO
		shot.radius = radius
		shot.color = color
		shot.look = look_in(ctx)
		shot.lifetime = 30.0
		shot.pierce = 1000
		ctx.spawn_parent().add_child(shot)
		shot.ignore_terrain = true
		ctx.track(shot)
		orbs.append(shot)
	m[&"orbs"] = orbs
	ctx.fx(MDSFightFX.Kind.CAST, Vector2.INF, 1.0, true, self)
	m[&"flown"] = 0
	m[&"turn"] = 0.0
	_circle(ctx, 0.0)

func _circle(ctx: MDSMoveContext, delta: float) -> void:
	var m := mem(ctx)
	m[&"turn"] = float(m[&"turn"]) + deg_to_rad(spin) * delta * ctx.speed()
	var orbs: Array = m[&"orbs"]
	for i in range(int(m[&"flown"]), orbs.size()):
		var o: Variant = orbs[i]
		if is_instance_valid(o):
			var at := float(m[&"turn"]) + TAU * float(i) / float(orbs.size())
			(o as Node2D).global_position = ctx.enemy.global_position + Vector2.RIGHT.rotated(at) * orbit_radius

func _update(ctx: MDSMoveContext, delta: float) -> Status:
	var m := mem(ctx)
	var t := elapsed(ctx)
	var orbs: Array = m[&"orbs"]
	while int(m[&"flown"]) < orbs.size() and t >= seconds + launch_interval * int(m[&"flown"]):
		_fly(ctx, orbs[int(m[&"flown"])])
		m[&"flown"] = int(m[&"flown"]) + 1
	_circle(ctx, delta)
	var end := seconds + launch_interval * orbs.size() + recovery
	return Status.DONE if t >= end else Status.RUNNING

func _fly(ctx: MDSMoveContext, orb: Variant) -> void:
	if not is_instance_valid(orb):
		return
	var shot := orb as MDSBossShot
	if launch == Launch.NONE:
		shot.queue_free()
		return
	var from := ctx.enemy.global_position
	var dir := (shot.global_position - from).normalized()
	if launch == Launch.AT_PLAYER:
		dir = (ctx.player_position() - shot.global_position).normalized()
	shot.velocity = dir * speed * ctx.speed()
	shot.pierce = 0
	shot._hits = 0
	shot.reset_hits()
	shot.ignore_terrain = false
	shot.lifetime = shot._age + 4.0

func _stop(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	var orbs: Array = m.get(&"orbs", [])
	# Those still circling go with it.
	for i in range(int(m.get(&"flown", 0)), orbs.size()):
		if is_instance_valid(orbs[i]):
			(orbs[i] as Node).queue_free()

## Orbs (for code).
static func of(p_count: int, p_launch := Launch.AT_PLAYER, p_seconds := 1.4, p_radius := 100.0, p_damage := 1) -> MDSMoveOrbit:
	var o := MDSMoveOrbit.new()
	o.count = p_count
	o.launch = p_launch
	o.seconds = p_seconds
	o.orbit_radius = p_radius
	o.damage = p_damage
	return o
