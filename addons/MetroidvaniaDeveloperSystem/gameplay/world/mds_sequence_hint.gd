@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sequence_hint.svg")
class_name MDSSequenceHint
extends Area2D
## Tells the player the order of an [MDSSequence], or a part of it: they press [code]interact[/code]
## at it, and it sounds the notes one after another and shows each one's mark over itself. Two of
## them, each with half of a tune, make the player look for both. [member flag] is set once it has
## been heard to its end.

## It was heard to its end.
signal heard

## The [MDSSequence] it tells about.
@export var sequence: NodePath
## The first step of the order it tells (from 1).
@export_range(1, 64) var first := 1
## How many steps it tells (0: to the end).
@export_range(0, 64) var count := 0
## A story flag set once it has been heard (empty: none).
@export var flag := "":
	set(v):
		flag = v
		if flag.strip_edges().is_empty():
			if has_meta(&"mds_grants"):
				remove_meta(&"mds_grants")
		else:
			set_meta(&"mds_grants", PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)]))
# l10n: game
@export var prompt := "Listen"
## Seconds from one note to the next.
@export_range(0.1, 3.0, 0.05) var gap := 0.6
## Seconds the marks stay after the last note.
@export var stay := 3.0
@export var size := Vector2(48, 48):
	set(v):
		size = v
		queue_redraw()

var playing := false
var _inside := false
var _shown: Array[int] = []
var _label: Label
var _marks: Node2D
var _run := 0

func _ready() -> void:
	queue_redraw()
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
	_marks = Node2D.new()
	_marks.z_index = 30
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	body_entered.connect(func(b: Node) -> void:
		if b.is_in_group(&"player"):
			_inside = true
			_show_prompt(not playing))
	body_exited.connect(func(b: Node) -> void:
		if b.is_in_group(&"player"):
			_inside = false
			_show_prompt(false))

func get_sequence() -> MDSSequence:
	return get_node_or_null(sequence) as MDSSequence

## The numbers it tells, in order.
func get_steps() -> PackedInt32Array:
	var s := get_sequence()
	if not s:
		return PackedInt32Array()
	return s.order.slice(first - 1, s.order.size() if count <= 0 else mini(first - 1 + count, s.order.size()))

## Tells it now. Asynchronous: it returns once the marks are gone.
func play() -> void:
	var s := get_sequence()
	if playing or not s:
		return
	playing = true
	_run += 1
	var run := _run
	_show_prompt(false)
	_shown.clear()
	for n in get_steps():
		_shown.append(n)
		_marks.queue_redraw()
		s.sound(n, self)
		s.glow(n)
		await get_tree().create_timer(gap, false).timeout
		if not is_inside_tree() or not is_instance_valid(s):
			playing = false
			return
	playing = false
	_show_prompt(_inside)
	var kit := MDSGameplay.find_from(self)
	if kit and not flag.strip_edges().is_empty():
		kit.set_flag(flag)
	heard.emit()
	await get_tree().create_timer(stay, false).timeout
	if run == _run and not playing:
		_shown.clear()
		_marks.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not _inside or playing:
		return
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		play()

func _show_prompt(on: bool) -> void:
	if prompt.is_empty():
		return
	if on and not _label:
		_label = Label.new()
		_label.text = prompt
		_label.add_theme_constant_override(&"outline_size", 5)
		_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_label.position = Vector2(-24, -size.y - 30)
		add_child(_label)
		MDSMenuSkin.dress_prompt(_label, self)
	if _label:
		MDSMenuSkin.place_prompt(_label, Vector2(0, -size.y - 8))
		_label.visible = on

func _draw_marks() -> void:
	var s := get_sequence()
	for i in _shown.size():
		MDSSequence.draw_mark(_marks, Vector2((i - (_shown.size() - 1) * 0.5) * 44.0, -size.y * 0.5 - 88.0), _shown[i], s.mark_color if s else Color.WHITE, 1.0)

func _draw() -> void:
	draw_circle(Vector2.ZERO, size.x * 0.4, Color(0.45, 0.4, 0.3))
	draw_circle(Vector2.ZERO, size.x * 0.25, Color(0.1, 0.1, 0.1))
