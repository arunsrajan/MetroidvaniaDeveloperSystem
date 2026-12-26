@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_springboard.svg")
class_name MDSSpringboard
extends MDSPlatform
## A platform that is fixed at one end and bends under who stands on it, and then throws them up as it
## springs back: the bough of a tree, a diving board, a leaf spring. The player is thrown
## [member throw_height] high; enemies too, and they are hurt and dazed. Who holds down keeps it bent, and
## is thrown when they let go. Jumped through from below like any [member MDSPlatform.one_way] one.
##
## The node is the middle of it, as of every platform; [member fixed_at] is the end it bends about.
## [MDSRoomCheck] counts it as an extra jump of [member throw_height].
##
## In MDS 2.5D an [code]MDS25DObject[/code] under it that names a [code]part[/code] of the room's 3D scene
## bends that part with it.

## Somebody has stepped on it, and it bends.
signal bent
## It has thrown [param body].
signal threw(body: Node2D)

enum State { STILL, BENDING, BENT, SWINGING }

## How high it throws (px).
@export_range(16.0, 2000.0, 1.0, "or_greater") var throw_height := 320.0:
	set(v):
		throw_height = v
		queue_redraw()
## How fast it throws to the side (px/s; + right, 0: straight up).
@export var throw_aside := 0.0
## Where it is fixed: this far from its middle (px; - left).
@export var fixed_at := -96.0:
	set(v):
		fixed_at = v
		queue_redraw()
## How far it bends (degrees).
@export_range(1.0, 45.0, 0.5) var bends := 11.0
## Seconds it takes to bend.
@export_range(0.05, 5.0, 0.05) var bend_time := 0.4
## Seconds it swings after a throw, less and less.
@export_range(0.1, 10.0, 0.05) var swing_time := 1.1
@export_group("Enemies")
## Damage to an enemy it throws.
@export var throw_damage := 2
## Seconds an enemy it threw is dazed.
@export var throw_stun := 1.2

var state: State = State.STILL
var _bend := 0.0 ## how far it is bent now (1: all of it)
var _time := 0.0
var _off := 0.0 ## seconds since anybody stood on it
var _placed := Vector2.ZERO

func _init() -> void:
	size = Vector2(160, 16)

func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		_placed = position
		process_physics_priority = -10

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not solid:
		return
	_time += delta
	var on := _standing()
	_off = _off + delta if on.is_empty() else 0.0
	match state:
		State.STILL, State.SWINGING:
			if state == State.SWINGING:
				var done := _time / swing_time
				_bend = -0.55 * sin(done * TAU * 2.5) * (1.0 - done) * (1.0 - done)
				if done >= 1.0:
					_bend = 0.0
					state = State.STILL
			if not on.is_empty() and (state == State.STILL or _time > 0.2):
				state = State.BENDING
				_time = 0.0
				bent.emit()
		State.BENDING:
			_bend = minf(1.0, _bend + delta / bend_time)
			if _off > 0.12: # they can lose touch for a moment as it goes down
				_swing_back()
			elif _bend >= 1.0:
				state = State.BENT
		State.BENT:
			if _off > 0.12:
				_swing_back()
			elif not on.is_empty() and not on.any(_waits):
				for b in on:
					throw_up(b, throw_height, throw_aside, throw_damage, throw_stun, self)
					threw.emit(b)
				_swing_back()
	_lean()

## Whether [param b] is the player, holding down.
func _waits(b: CharacterBody2D) -> bool:
	var p := b as MDSPlayer
	return p != null and p.can_take_input() and p.input_y() > 0.5

func _swing_back() -> void:
	state = State.SWINGING
	_time = 0.0

## About the end it is fixed at.
func _lean() -> void:
	var eased := sin(_bend * PI * 0.5) if _bend > 0.0 else _bend
	var turn := deg_to_rad(bends) * eased * (-1.0 if fixed_at > 0.0 else 1.0)
	var root := Vector2(fixed_at, 0.0)
	# At once: a body that is synced to physics takes only the last change of a frame.
	transform = Transform2D(turn, _placed + root - root.rotated(turn))

func _standing() -> Array[CharacterBody2D]:
	var out: Array[CharacterBody2D] = []
	for g: StringName in [&"player", &"enemy"]:
		for n in get_tree().get_nodes_in_group(g):
			var b := n as CharacterBody2D
			if not b or not b.is_on_floor():
				continue
			for i in b.get_slide_collision_count():
				var c := b.get_slide_collision(i)
				if c.get_collider() == self and c.get_normal().y < -0.5:
					out.append(b)
					break
	return out

## Throws [param b] [param height] px up: the player as by a spring; an enemy is hurt and dazed by it.
static func throw_up(b: CharacterBody2D, height: float, aside := 0.0, damage := 0, dazed := 0.0, by: Node = null) -> void:
	var p := b as MDSPlayer
	if p:
		p.velocity.y = -p.config.launch_velocity(height)
		if aside != 0.0:
			p.velocity.x = aside
		p.air_dashes_left = p.config.air_dashes
		p.air_jumps_left = p.config.max_air_jumps if p.has_ability("double_jump") else 0
		if p.machine and p.machine.has_state(&"Jump"):
			p.machine.force(&"Jump", {"keep_velocity": true})
		return
	var pull := 1400.0
	var e := b as MDSEnemy
	if e:
		pull = maxf(e.gravity, 1.0)
		if damage > 0 and e.health:
			e.health.apply_damage(MDSDamageInfo.make(damage, "physical", by))
		if not e.dying and dazed > 0.0:
			e.stun(dazed)
	# After the hurt, whose own push would take it back.
	b.velocity = Vector2(b.velocity.x + aside, -sqrt(2.0 * pull * height))

## For [MDSRoomCheck]: where the throw starts (node-local) and how high it goes.
func room_check_launch() -> Dictionary:
	return {"feet": Vector2(0, -size.y * 0.5), "height": throw_height}

func platform_kind() -> String:
	return "springboard"

func _draw() -> void:
	super()
	if Engine.is_editor_hint():
		draw_circle(Vector2(fixed_at, 0), 5.0, Color(0.95, 0.8, 0.45))
		draw_line(Vector2(0, -size.y * 0.5), Vector2(0, -throw_height), Color(color, 0.4), 1.0)
		draw_line(Vector2(-10, -throw_height), Vector2(10, -throw_height), Color(color, 0.7), 2.0)
