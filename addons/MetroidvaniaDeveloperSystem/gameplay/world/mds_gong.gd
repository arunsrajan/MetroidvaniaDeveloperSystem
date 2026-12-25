@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_gong.svg")
class_name MDSGong
extends MDSSwitch
## A gong, a bell, a crystal: struck by an attack it sends out a ring that stuns every enemy it reaches
## ([method MDSEnemy.stun]), out to [member reach]. Then it has to come to rest for [member time] seconds
## before it can be struck again. It is an [MDSSwitch] in Mode TIMED: [member flag], when it has one, is
## set while it rings (a clip of the room's 3D scene that swings it, a door that opens to it).

## It was struck.
signal rang
## Its ring reached [param enemy].
signal reached(enemy: MDSEnemy)

## How far its ring goes (px).
@export_range(16.0, 4000.0, 1.0, "or_greater") var reach := 640.0
## How fast (px/s).
@export_range(50.0, 8000.0, 10.0, "or_greater") var ring_speed := 1400.0
## Seconds an enemy it reaches is stunned.
@export_range(0.0, 30.0, 0.1, "or_greater") var stun_time := 2.5
## Bosses are stunned too.
@export var stuns_bosses := false
@export var ring_color := Color(1.0, 0.85, 0.5, 0.8)

func _init() -> void:
	mode = Mode.TIMED
	trigger = Trigger.HIT
	time = 6.0
	size = Vector2(72, 96)

func _validate_property(property: Dictionary) -> void:
	if property.name in ["mode", "steps", "start_step", "value", "at_start"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR

func activate() -> void:
	if is_on:
		return
	super()
	if not is_on:
		return
	var ring := Ring.new()
	ring.gong = self
	get_parent().add_child(ring)
	ring.global_position = global_position
	rang.emit()

## The ring going out.
class Ring extends Node2D:
	var gong: MDSGong
	var radius := 0.0
	var _done: Dictionary = {}

	func _ready() -> void:
		z_index = 50

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(gong):
			queue_free()
			return
		radius += gong.ring_speed * delta
		for n in get_tree().get_nodes_in_group(&"enemy"):
			var en := n as MDSEnemy
			if not en or _done.has(en) or en.dying or not en.can_process() or MDSPlane.apart(gong, en) or en is MDSBoss and not gong.stuns_bosses:
				continue
			if en.global_position.distance_to(global_position) <= minf(radius, gong.reach):
				_done[en] = true
				en.stun(gong.stun_time)
				gong.reached.emit(en)
		queue_redraw()
		if radius >= gong.reach:
			queue_free()

	func _draw() -> void:
		var k := 1.0 - radius / gong.reach
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(gong.ring_color, gong.ring_color.a * k), 4.0 + 10.0 * k)
