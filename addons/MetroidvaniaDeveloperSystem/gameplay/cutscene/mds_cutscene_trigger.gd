@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_cutscene_trigger.svg")
class_name MDSCutsceneTrigger
extends Area2D
## Starts [member cutscene] when the player walks in (TOUCH) or presses [code]interact[/code]
## while standing in it (INTERACT, showing [member prompt]). With [member once] it plays the
## first time only (kept like a collected item, also after a save and load). While
## [member condition] (an MDS condition string) is unmet it does nothing; when it comes true with
## the player already standing there, it starts (or shows its prompt) then. It plays through its
## own [MDSCutscenePlayer] child, made when the game runs if it has none. Its area of
## [member size] stands on its origin.

signal triggered(cutscene: MDSCutscene)

enum Trigger { TOUCH, INTERACT }

@export var cutscene: MDSCutscene:
	set(v):
		cutscene = v
		_update_grants()
@export var trigger: Trigger = Trigger.TOUCH
## Shown over it while the player can start it (INTERACT).
# l10n: game
@export var prompt := "Look"
@export var once := true
@export var condition := ""
@export var size := Vector2(96, 128):
	set(v):
		size = v.max(Vector2(8, 8))
		queue_redraw()

var _inside: Node2D
## The player came in while [member condition] was unmet, and is still there.
var _waiting := false
var _label: Label

func _ready() -> void:
	set_physics_process(false)
	queue_redraw()
	if Engine.is_editor_hint():
		return
	add_to_group(&"mds_cutscene_trigger")
	collision_layer = MDSGameplaySetup.bit("interact")
	collision_mask = MDSGameplaySetup.player_detect_mask()
	monitorable = trigger == Trigger.INTERACT
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D).is_empty():
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = size
		cs.shape = r
		cs.position = Vector2(0, -size.y * 0.5)
		add_child(cs)
	body_entered.connect(func(b: Node) -> void:
		if not b.is_in_group(&"player") or not b is Node2D:
			return
		_inside = b
		_wait_for_condition(not _is_condition_met())
		if trigger == Trigger.TOUCH:
			start()
		else:
			_show_prompt(can_start()))
	body_exited.connect(func(b: Node) -> void:
		if b == _inside:
			_inside = null
			_wait_for_condition(false)
			_show_prompt(false))

func _wait_for_condition(on: bool) -> void:
	_waiting = on
	set_physics_process(on)

func _physics_process(_delta: float) -> void:
	if not _waiting or not _is_condition_met():
		return
	_wait_for_condition(false)
	if not is_instance_valid(_inside):
		return
	if trigger == Trigger.TOUCH:
		start()
	else:
		_show_prompt(can_start())

## What its cutscene gives (abilities, story flags), for the world's analysis.
func _update_grants() -> void:
	var out := PackedStringArray()
	for s in cutscene.steps if cutscene else []:
		if s and s.kind == MDSCutsceneStep.Kind.ABILITY and s.ability:
			out.append(MDSGameplay.normalize_id(s.ability.id))
		elif s and s.kind == MDSCutsceneStep.Kind.SET_FLAG and not s.flag.begins_with("!") and not s.flag.strip_edges().is_empty():
			out.append("flag:" + MDSGameplay.normalize_id(s.flag))
	if not out.is_empty():
		set_meta(&"mds_grants", out)
	elif has_meta(&"mds_grants"):
		remove_meta(&"mds_grants")

## Its player: the first [MDSCutscenePlayer] child, made when there is none.
func get_cutscene_player() -> MDSCutscenePlayer:
	for c in get_children():
		if c is MDSCutscenePlayer:
			return c
	var p := MDSCutscenePlayer.new()
	p.name = "CutscenePlayer"
	add_child(p)
	return p

## Whether it played its one time already ([member once]).
func is_spent() -> bool:
	var game := MDSWorldGame.instance
	return once and game != null and game.is_object_stored(self)

func can_start() -> bool:
	if cutscene == null or is_spent() or not is_inside_tree():
		return false
	var p := get_cutscene_player()
	return not p.playing and _is_condition_met()

func _is_condition_met() -> bool:
	if condition.strip_edges().is_empty():
		return true
	var kit := MDSGameplay.find_from(self)
	return kit != null and kit.are_met(PackedStringArray([condition]))

## Starts its cutscene. Asynchronous: it returns when the cutscene ends.
func start() -> void:
	if not can_start():
		return
	_show_prompt(false)
	var game := MDSWorldGame.instance
	if once and game:
		game.store_object(self)
	triggered.emit(cutscene)
	var p := get_cutscene_player()
	await p.play(cutscene)
	_show_prompt(is_instance_valid(_inside) and trigger == Trigger.INTERACT and can_start())

func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or trigger != Trigger.INTERACT or not is_instance_valid(_inside) or not can_start():
		return
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		start()

func _show_prompt(on: bool) -> void:
	if prompt.is_empty():
		return
	if on and not _label:
		_label = Label.new()
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.add_theme_constant_override(&"outline_size", 5)
		_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_label.z_index = 40
		add_child(_label)
		MDSMenuSkin.dress_prompt(_label, self)
	if _label:
		_label.text = prompt
		_label.reset_size()
		_label.position = Vector2(-_label.size.x / 2.0, -size.y - 30.0)
		MDSMenuSkin.place_prompt(_label, Vector2(0, -size.y - 8))
		_label.visible = on

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := Rect2(-size.x * 0.5, -size.y, size.x, size.y)
	draw_rect(r, Color(0.85, 0.55, 0.3, 0.12))
	draw_rect(r, Color(0.85, 0.55, 0.3, 0.8), false, 1.5)
	var label := "Cutscene" + (": " + cutscene.id if cutscene and not cutscene.id.is_empty() else "")
	draw_string(ThemeDB.fallback_font, r.position + Vector2(4, 14), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8.0, 12, Color(1.0, 0.8, 0.6))
