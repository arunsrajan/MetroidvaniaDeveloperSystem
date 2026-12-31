@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_elevator.svg")
class_name MDSElevator
extends MDSPlatform
## An elevator inside one room: a platform that travels between its [member stops] (offsets from
## where it is placed; it starts at the first). Standing on it, the player presses interact to ride
## to the next stop (after the last, back to the first). With [member call_switches], each stop has
## a call switch beside it ([member call_offset]): interact there brings the elevator. Code calls
## [method go_to_stop] with a stop's index or name ([member stop_names]). A shaft that crosses
## rooms keeps using vertical gates.
##
## The Room view draws its stops and call switches. [MDSRoomCheck] counts it as a floor at each
## stop and along the way between them.

## It reached a stop.
signal arrived(stop: int, stop_name: String)
## It set off for a stop.
signal departed(stop: int)

## Its stops (px) from where it is placed, in the room's axes. It starts at the first.
@export var stops := PackedVector2Array([Vector2.ZERO, Vector2(0, -256)]):
	set(v):
		stops = v
		queue_redraw()
## The stops' names, in the order of [member stops], for [method go_to_stop].
@export var stop_names := PackedStringArray()
## Speed between stops (px/s).
@export var speed := 140.0
## Each stop gets a call switch beside it.
@export var call_switches := true:
	set(v):
		call_switches = v
		queue_redraw()
## Where a stop's call switch stands, from the elevator at that stop (px).
@export var call_offset := Vector2(-96, -16):
	set(v):
		call_offset = v
		queue_redraw()
## Shown over it while the player stands on it.
# l10n: game
@export var prompt := "Ride"
## Shown over a call switch while the player is at it.
# l10n: game
@export var call_prompt := "Call"

## The stop it is at (or left last).
var stop := 0
## The stop it is going to, -1 while it stands still.
var target := -1
var _origin := Vector2.ZERO
var _label: Label
var _calls: Array[Area2D] = []

func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_origin = position
	if call_switches:
		_add_call_switches.call_deferred()

## Index of the stop called [param stop_name] (or a number given as text), -1 when none.
func stop_index(stop_name: String) -> int:
	var i := stop_names.find(stop_name)
	if i < 0 and stop_name.is_valid_int():
		i = int(stop_name)
	return i if i >= 0 and i < stops.size() else -1

## Sends it to a stop, by index or by name. Returns whether it goes.
func go_to_stop(which: Variant) -> bool:
	var i: int = which if which is int else stop_index(str(which))
	if i < 0 or i >= stops.size() or (i == stop and target < 0):
		return false
	target = i
	departed.emit(i)
	return true

## Rides on to the next stop (after the last, the first).
func ride() -> bool:
	return go_to_stop((stop + 1) % maxi(stops.size(), 1)) if target < 0 else false

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_show_prompt(target < 0 and is_stood_on())
	if target < 0:
		return
	var goal := _origin + stops[target]
	position = position.move_toward(goal, speed * delta)
	if position.distance_to(goal) < 0.5:
		position = goal
		stop = target
		target = -1
		arrived.emit(stop, stop_names[stop] if stop < stop_names.size() else "")

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not InputMap.has_action(&"interact") or not event.is_action_pressed(&"interact"):
		return
	if target < 0 and is_stood_on():
		get_viewport().set_input_as_handled()
		ride()

func _show_prompt(on: bool) -> void:
	if prompt.is_empty():
		return
	if on and not _label:
		_label = MDSElevator.prompt_label(MDSGameText.t(prompt), Vector2(-40, -size.y * 0.5 - 30))
		add_child(_label)
		MDSMenuSkin.dress_prompt(_label, self)
	if _label:
		MDSMenuSkin.place_prompt(_label, Vector2(0, -size.y * 0.5 - 8))
		_label.visible = on

## A prompt over something the player can use.
static func prompt_label(text: String, at: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_constant_override(&"outline_size", 5)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	l.position = at
	return l

func _add_call_switches() -> void:
	var parent := get_parent()
	if not parent:
		return
	for i in stops.size():
		var sw := CallSwitch.new()
		sw.elevator = self
		sw.index = i
		sw.name = "%sCall%d" % [String(name).validate_node_name().replace("@", ""), i]
		sw.position = _origin + stops[i] + call_offset
		parent.add_child(sw)
		_calls.append(sw)

func _exit_tree() -> void:
	for sw in _calls:
		if is_instance_valid(sw):
			sw.queue_free()
	_calls.clear()

func room_check_floors() -> Array:
	var out: Array = []
	var outline := MDSGeometry.rect_polygon(get_effect_rect())
	var pts := stops if not stops.is_empty() else PackedVector2Array([Vector2.ZERO])
	for off in MDSMovingPlatform.samples(pts, 32.0):
		var local := transform.basis_xform_inv(off)
		var moved := PackedVector2Array()
		for q in outline:
			moved.append(q + local)
		out.append({"outline": moved, "one_way": one_way})
	return out

func platform_kind() -> String:
	return "elevator"

func _draw() -> void:
	super()
	if not Engine.is_editor_hint():
		return
	var local := PackedVector2Array()
	for q in stops:
		local.append(transform.basis_xform_inv(q))
	if local.size() >= 2:
		draw_polyline(local, Color(color.lightened(0.4), 0.8), 2.0)
	for q in local:
		draw_rect(Rect2(q - size * 0.5, size), Color(color, 0.25), false, 1.0)
		if call_switches:
			draw_rect(Rect2(q + call_offset - Vector2(8, 12), Vector2(16, 24)), Color(0.9, 0.8, 0.5, 0.6))

## A stop's call switch: interact at it calls the elevator there.
class CallSwitch extends Area2D:
	var elevator: MDSElevator
	var index := 0
	var _inside := false
	var _label: Label

	func _ready() -> void:
		collision_layer = MDSGameplaySetup.bit("interact")
		collision_mask = MDSGameplaySetup.player_detect_mask()
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = Vector2(40, 48)
		cs.shape = r
		add_child(cs)
		body_entered.connect(func(b: Node) -> void: _set_inside(b, true))
		body_exited.connect(func(b: Node) -> void: _set_inside(b, false))

	func _set_inside(b: Node, on: bool) -> void:
		if not b.is_in_group(&"player"):
			return
		_inside = on
		if is_instance_valid(elevator) and not elevator.call_prompt.is_empty():
			if on and not _label:
				_label = MDSElevator.prompt_label(MDSGameText.t(elevator.call_prompt), Vector2(-24, -48))
				add_child(_label)
				MDSMenuSkin.dress_prompt(_label, self)
			if _label:
				MDSMenuSkin.place_prompt(_label, Vector2(0, -26))
				_label.visible = on

	func _unhandled_input(event: InputEvent) -> void:
		if not _inside or not is_instance_valid(elevator) or not InputMap.has_action(&"interact") or not event.is_action_pressed(&"interact"):
			return
		get_viewport().set_input_as_handled()
		elevator.go_to_stop(index)

	func _draw() -> void:
		draw_rect(Rect2(-6, -20, 12, 20), Color(0.35, 0.3, 0.26))
		draw_circle(Vector2(0, -14), 3.5, Color(0.95, 0.8, 0.4))

	func _enter_tree() -> void:
		queue_redraw()
