@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_switch.svg")
class_name MDSSwitch
extends Area2D
## A lever, a pressure plate or a crystal to strike: it sets the story flag [member flag]
## ([method MDSGameplay.set_flag]), so barriers and gates that require [code]flag:<name>[/code] open,
## objectives complete and dialogue changes. [member trigger]: hit it with an attack (HIT), interact
## at it (INTERACT) or step on it (STEP). [member mode]: ONE_SHOT stays on (kept by the flag, also
## after a save and load), TOGGLE flips it on and off, TIMED turns it off again after
## [member time] seconds (several on one flag: when the last of them runs out), CYCLE counts the flag round [member steps] values (0, 1, 2, then 0 again): a
## wheel with several settings, such as the level of an [MDSRisingGround]
## ([code]flag:<name>=2[/code] is met at the third), SET sets the flag to [member value]: several
## switches with one flag, each its own setting (a valve for each level). With [member requires] it does nothing until
## those conditions are met.
##
## It writes [code]mds_grants = ["flag:<name>"][/code] metadata, so the analysis treats it as
## granting the flag.

signal switched(on: bool)
## CYCLE: it was turned to [param value].
signal turned(value: int)
## The player tried it while [member requires] isn't met.
signal refused

enum Mode { ONE_SHOT, TOGGLE, TIMED, CYCLE, SET }
enum Trigger { HIT, INTERACT, STEP }

@export var flag := "":
	set(v):
		flag = v
		_update_meta()
@export var mode: Mode = Mode.ONE_SHOT:
	set(v):
		mode = v
		_update_meta()
@export var time := 5.0
## How many values the flag goes round (CYCLE).
@export_range(2, 16) var steps := 3:
	set(v):
		steps = maxi(2, v)
		_update_meta()
## The flag's value before it is first turned (CYCLE).
@export var start_step := 0
## The value it sets the flag to (SET).
@export var value := 1:
	set(v):
		value = v
		_update_meta()
## The flag stands at [member value] before any of the switches that set it is used (SET), so that
## what goes by [code]flag:<name>=<value>[/code] is right from the start.
@export var at_start := false
## Conditions it needs to work: [code]item:crank[/code], [code]flag:power[/code], an ability.
@export var requires: PackedStringArray = []
## Told to the player while [member requires] isn't met (empty: what is missing).
# l10n: game
@export var locked_text := ""
@export var trigger: Trigger = Trigger.HIT:
	set(v):
		trigger = v
		queue_redraw()
## Shown over it while the player can interact (INTERACT).
# l10n: game
@export var prompt := "Pull"
@export var size := Vector2(40, 48):
	set(v):
		size = v
		queue_redraw()
@export var on_color := Color(0.5, 1.0, 0.6)
@export var off_color := Color(0.85, 0.5, 0.35)

var is_on := false:
	set(v):
		is_on = v
		if _label:
			_show_prompt(_inside)
var _left := 0.0
var _inside := false
var _label: Label

func _ready() -> void:
	_update_meta()
	if Engine.is_editor_hint():
		return
	collision_layer = MDSGameplaySetup.bit("interact")
	collision_mask = MDSGameplaySetup.player_detect_mask()
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D).is_empty():
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = size
		cs.shape = r
		add_child(cs)
	if trigger == Trigger.HIT:
		var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, size + Vector2(8, 8))
		hb.name = "Hurtbox"
		add_child(hb)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var kit := MDSGameplay.find_from(self)
	if trigger == Trigger.STEP and mode not in [Mode.TOGGLE, Mode.CYCLE] and kit and kit.get_game():
		kit.get_game().room_loaded.connect(func(_room: String) -> void: _step_again.call_deferred())
	if kit and (mode == Mode.CYCLE or mode == Mode.SET and at_start) and not flag.is_empty() and not kit.flags.has(MDSGameplay.normalize_id(flag)):
		kit.set_flag(flag, start_step if mode == Mode.CYCLE else value)
	if kit and mode != Mode.TIMED:
		is_on = _is_on_at(kit.get_flag(flag))
		kit.flag_changed.connect(func(f: String, v: Variant) -> void:
			if f == MDSGameplay.normalize_id(flag):
				is_on = _is_on_at(v)
				queue_redraw())
	queue_redraw()

## Whether the flag at [param v] has it on.
func _is_on_at(v: Variant) -> bool:
	if mode == Mode.SET:
		return (v is int or v is float) and int(v) == value
	return MDSGameplay.truthy(v)

func _update_meta() -> void:
	if flag.strip_edges().is_empty():
		if has_meta(&"mds_grants"):
			remove_meta(&"mds_grants")
	else:
		var id := "flag:" + MDSGameplay.normalize_id(flag)
		var grants := PackedStringArray([id])
		if mode == Mode.CYCLE:
			for i in steps:
				grants.append("%s=%d" % [id, i])
		elif mode == Mode.SET:
			grants.append("%s=%d" % [id, value])
		set_meta(&"mds_grants", grants)

## CYCLE: the value it stands at.
func get_value() -> int:
	var kit := MDSGameplay.find_from(self)
	var v: Variant = kit.get_flag(flag, start_step) if kit else start_step
	return int(v) if v is int or v is float else start_step

## Whether [member requires] is met; if not, the player is told what is missing.
func _is_allowed() -> bool:
	if requires.is_empty():
		return true
	var kit := MDSGameplay.find_from(self)
	if not kit:
		return false
	var missing: PackedStringArray = []
	for r in requires:
		if not kit.are_met(PackedStringArray([r])):
			missing.append(kit.describe_requirement(r))
	if not missing.is_empty():
		kit.notice.emit(MDSGameText.t(locked_text) if not locked_text.is_empty() else MDSGameText.tf("Requires %s", ", ".join(missing)))
	return missing.is_empty()

## Flips it as its mode says.
func activate() -> void:
	if mode in [Mode.ONE_SHOT, Mode.SET] and is_on:
		return
	if not _is_allowed():
		refused.emit()
		return
	match mode:
		Mode.ONE_SHOT:
			_switch_to(true)
		Mode.TOGGLE:
			_switch_to(not is_on)
		Mode.TIMED:
			_left = time
			if not has_node(^"Clock"):
				add_child(Clock.new())
				add_to_group(&"mds_timed_switch")
			# (Something else may have put its flag off while it ran.)
			var kit := MDSGameplay.find_from(self)
			if not is_on or kit and not flag.is_empty() and not MDSGameplay.truthy(kit.get_flag(flag)):
				_switch_to(true)
		Mode.CYCLE:
			var kit := MDSGameplay.find_from(self)
			var next := (get_value() + 1) % steps
			is_on = next > 0
			if kit and not flag.is_empty():
				kit.set_flag(flag, next)
			turned.emit(next)
			switched.emit(is_on)
			queue_redraw()
		Mode.SET:
			var kit := MDSGameplay.find_from(self)
			is_on = true
			if kit and not flag.is_empty():
				kit.set_flag(flag, value)
			turned.emit(value)
			switched.emit(true)
			queue_redraw()

func _switch_to(on: bool) -> void:
	is_on = on
	var kit := MDSGameplay.find_from(self)
	if kit and not flag.is_empty():
		kit.set_flag(flag, on)
	switched.emit(on)
	queue_redraw()

## An attack hit it (HIT): it flips.
func mds_take_hit(_info: MDSDamageInfo) -> int:
	if trigger != Trigger.HIT:
		return 0
	activate()
	return 1

func _on_body_entered(body: Node) -> void:
	if not body.is_in_group(&"player"):
		return
	_inside = true
	if trigger == Trigger.STEP:
		activate()
	elif trigger == Trigger.INTERACT:
		_show_prompt(true)

## Its room has just become the player's, who may stand on it already: rooms side by side are there
## before the player is in them, and what the room puts back as it is entered ([member
## MDSPuzzle.reset_flags]) put it off again.
func _step_again() -> void:
	var kit := MDSGameplay.find_from(self)
	var game := kit.get_game() if kit else null
	if _inside and game and game.room_node and game.room_node.is_ancestor_of(self) and (not is_on or mode == Mode.TIMED and not flag.is_empty() and not MDSGameplay.truthy(kit.get_flag(flag))):
		activate()

func _on_body_exited(body: Node) -> void:
	if body.is_in_group(&"player"):
		_inside = false
		_show_prompt(false)

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or trigger != Trigger.INTERACT or not _inside:
		return
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		activate()

## Shows the prompt, unless there is nothing left to do: a lever thrown for good.
func _show_prompt(on: bool) -> void:
	if prompt.is_empty():
		return
	on = on and not (is_on and mode in [Mode.ONE_SHOT, Mode.SET])
	if on and not _label:
		_label = Label.new()
		_label.text = prompt
		_label.add_theme_constant_override(&"outline_size", 5)
		_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_label.position = Vector2(-40, -size.y - 30)
		add_child(_label)
		MDSMenuSkin.dress_prompt(_label, self)
	if _label:
		MDSMenuSkin.place_prompt(_label, Vector2(0, -size.y - 8))
		_label.visible = on

## The time of a TIMED switch, which runs on while the plane of the room it is in is out of the world
## ([MDSPlane]).
class Clock extends Node:
	func _init() -> void:
		name = "Clock"
		process_mode = Node.PROCESS_MODE_PAUSABLE
	func _process(delta: float) -> void:
		(get_parent() as MDSSwitch)._count(delta)

func _count(delta: float) -> void:
	if mode != Mode.TIMED or not is_on:
		return
	_left -= delta
	if _left > 0.0:
		return
	for s in get_tree().get_nodes_in_group(&"mds_timed_switch"):
		# Another one holds the flag still: this one only goes dark.
		if s != self and (s as MDSSwitch).is_on and (s as MDSSwitch).flag == flag:
			is_on = false
			switched.emit(false)
			queue_redraw()
			return
	_switch_to(false)

func _draw() -> void:
	var c := on_color if is_on else off_color
	match trigger:
		Trigger.STEP:
			var plate := Rect2(-size.x * 0.5, size.y * 0.5 - (6.0 if is_on else 12.0), size.x, 12.0 if not is_on else 6.0)
			draw_rect(Rect2(-size.x * 0.6, size.y * 0.5 - 4, size.x * 1.2, 4), Color(0.25, 0.22, 0.2))
			draw_rect(plate, c)
		Trigger.HIT:
			var pts := PackedVector2Array([Vector2(0, -size.y * 0.5), Vector2(size.x * 0.4, 0), Vector2(0, size.y * 0.5), Vector2(-size.x * 0.4, 0)])
			draw_colored_polygon(pts, c)
			draw_circle(Vector2.ZERO, size.x * 0.15, Color(1, 1, 1, 0.8))
		_:
			draw_rect(Rect2(-size.x * 0.3, size.y * 0.25, size.x * 0.6, size.y * 0.25), Color(0.3, 0.26, 0.22))
			var tip := Vector2(size.x * (0.35 if is_on else -0.35), -size.y * 0.35)
			draw_line(Vector2(0, size.y * 0.3), tip, Color(0.6, 0.55, 0.5), 4.0)
			draw_circle(tip, 6.0, c)
