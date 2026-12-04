@tool
class_name MDSMoveWave
extends MDSMove
## A shockwave that runs along the floor: from its feet after a slam, one way or both, or from the
## arena's walls toward each other. Jump it.

enum From { SELF, ARENA_WALLS }

@export var from: From = From.SELF
## From itself: both ways. Off: only the way it faces.
@export var both_ways := true
@export_range(10.0, 3000.0, 10.0, "or_greater") var speed := 520.0
## Wide, tall: it stands on the floor.
@export var size := Vector2(60, 90)
## Pixels it runs (0: to the arena's wall, or its middle from the walls).
@export var distance := 0.0
## Seconds it shows where it starts before it runs.
@export_range(0.0, 10.0, 0.01, "or_greater") var telegraph := 0.3
@export var color := Color(1.0, 0.85, 0.5)
## Shakes the camera when it starts (pixels).
@export var shake := 0.0

func _start(ctx: MDSMoveContext) -> void:
	var m := mem(ctx)
	var e := ctx.enemy
	var r := ctx.arena_rect()
	var starts: Array = []
	if from == From.ARENA_WALLS:
		var y := e.global_position.y - 10.0
		starts.append([Vector2(r.position.x + size.x * 0.5, y), 1.0])
		starts.append([Vector2(r.end.x - size.x * 0.5, y), -1.0])
	else:
		e.face_player()
		starts.append([e.global_position, float(e.facing)])
		if both_ways:
			starts.append([e.global_position, -float(e.facing)])
	var reach := distance
	if reach <= 0.0:
		reach = (r.size.x - size.x) * 0.5 if from == From.ARENA_WALLS else r.size.x
	m[&"reach"] = reach
	var waves: Array = []
	for s: Array in starts:
		var start: Vector2 = s[0]
		var z := MDSCombatZone.new()
		z.shape = MDSCombatZone.Shape.BOX
		z.size = size
		z.anchor_bottom = true
		z.telegraph = telegraph / ctx.speed()
		z.active_time = 60.0
		z.color = color
		z.attack = get_attack(ctx)
		z.look = look_in(ctx)
		z.source = e
		z.shake = shake
		ctx.spawn_parent().add_child(z)
		z.global_position = ctx.floor_at(start)
		ctx.track(z)
		ctx.fx(MDSFightFX.Kind.HEAVY, z.global_position, clampf(size.y / 120.0, 0.7, 1.8), false, self)
		waves.append({"zone": z, "x": start.x, "dir": s[1], "y": start.y, "ran": 0.0})
	m[&"waves"] = waves

func _update(ctx: MDSMoveContext, delta: float) -> Status:
	var m := mem(ctx)
	if elapsed(ctx) < telegraph:
		return Status.RUNNING
	var r := ctx.arena_rect()
	var left := 0
	for w: Dictionary in m[&"waves"]:
		var z: Variant = w["zone"]
		if not is_instance_valid(z):
			continue
		var step := speed * ctx.speed() * delta
		w["ran"] = float(w["ran"]) + step
		w["x"] = float(w["x"]) + float(w["dir"]) * step
		var x: float = w["x"]
		if float(w["ran"]) >= float(m[&"reach"]) or x < r.position.x or x > r.end.x:
			(z as Node).queue_free()
			continue
		(z as Node2D).global_position = ctx.floor_at(Vector2(x, float(w["y"])))
		left += 1
	return Status.RUNNING if left > 0 else Status.DONE

func _stop(ctx: MDSMoveContext) -> void:
	for w: Dictionary in mem(ctx).get(&"waves", []):
		if is_instance_valid(w["zone"]):
			(w["zone"] as Node).queue_free()

## A wave (for code).
static func of(p_from: From, p_speed := 520.0, p_size := Vector2(60, 90), p_both_ways := true, p_damage := 1) -> MDSMoveWave:
	var w := MDSMoveWave.new()
	w.from = p_from
	w.speed = p_speed
	w.size = p_size
	w.both_ways = p_both_ways
	w.damage = p_damage
	return w
