@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSObjectiveBanner
extends Control
## A banner with the area's objective ([code]areas[name].objective[/code] in the world
## file), shown when the player arrives in an area whose objective isn't done, and again,
## marked done, when it is completed ([signal MDSWorldGame.objective_completed]). Put it in
## the UI (a CanvasLayer) of an [MDSWorldGame] scene.
##
## With [member show_quests] it also shows each quest's next step as it starts or moves on, and
## the quest's title when it is done ([MDSGameplay] quests).

## The game whose objectives are shown. Empty: [member MDSWorldGame.instance].
@export var game: MDSWorldGame
## Show it every time an area is entered, done or not (off: only while it isn't done).
@export var every_visit := false
# l10n: game
@export var heading := "Objective"
# l10n: game
@export var done_heading := "Objective complete"
## Also show quests starting, moving on to a new step and being done.
@export var show_quests := true
# l10n: game
@export var quest_heading := "Quest"
# l10n: game
@export var quest_done_heading := "Quest complete"
@export var fade_time := 0.5
@export var hold_time := 4.0
@export var text_color := Color(0.95, 0.9, 0.75)
@export var done_color := Color(0.65, 1.0, 0.6)

## What the banner shows (or last showed).
var shown_text := ""
var shown_done := false
## The heading of what the banner shows (or last showed), untranslated.
var shown_heading := ""
var _head: Label
var _body: Label
var _tween: Tween
var _panel: PanelContainer
var _look: MDSMenuTheme

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.03, 0.72)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.anchor_top = 0.82
	panel.anchor_bottom = 0.82
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_panel = panel
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	_head = Label.new()
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.add_theme_font_size_override("font_size", 14)
	box.add_child(_head)
	_body = Label.new()
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_theme_font_size_override("font_size", 20)
	box.add_child(_body)
	_connect.call_deferred()

func _connect() -> void:
	if not game:
		game = MDSWorldGame.instance
	if game and not game.area_changed.is_connected(_on_area_changed):
		game.area_changed.connect(_on_area_changed)
		game.objective_completed.connect(_on_completed)
	var kit := MDSGameplay.find(game) if game else null
	if show_quests and kit and not kit.quest_started.is_connected(_on_quest_started):
		kit.quest_started.connect(_on_quest_started.bind(kit))
		kit.quest_step_completed.connect(_on_quest_step.bind(kit))
		kit.quest_completed.connect(_on_quest_completed.bind(kit))

func _on_quest_started(id: String, kit: MDSGameplay) -> void:
	_show_quest_step(id, kit)

func _on_quest_step(id: String, _step: int, kit: MDSGameplay) -> void:
	if not kit.is_quest_done(id):
		_show_quest_step(id, kit)

func _show_quest_step(id: String, kit: MDSGameplay) -> void:
	var step := kit.get_current_quest_step(id)
	var q := kit.get_quest_data(id)
	if q == null:
		return
	show_quest(MDSGameText.t(step.text) if step and not step.text.is_empty() else q.get_display_name())

func _on_quest_completed(id: String, kit: MDSGameplay) -> void:
	var q := kit.get_quest_data(id)
	if q:
		show_quest(q.get_display_name(), true)

## Shows quest text [param text] under the quest heading (marked done with [param done]) now.
func show_quest(text: String, done := false) -> void:
	_show(quest_done_heading if done else quest_heading, text, done)

func _on_area_changed(_from: String, area: String) -> void:
	var text := game.get_objective(area)
	if text.is_empty():
		return
	var done := game.is_objective_complete(area)
	if every_visit or not done:
		show_objective(text, done)

func _on_completed(area: String) -> void:
	if area == game.current_area or every_visit:
		show_objective(game.get_objective(area), true)

## Shows [param text] (marked done with [param done]) now.
func show_objective(text: String, done := false) -> void:
	_show(done_heading if done else heading, text, done)

## Puts it in the game's menu theme ([MDSMenuTheme], for the whole game), when it has one.
func _dress() -> void:
	var look := MDSMenuTheme.of_game(self)
	if look == _look or not look:
		return
	_look = look
	MDSMenuBoard.dress(_panel, look, Vector2(26, 12), true)
	_head.add_theme_font_override(&"font", look.get_title_font())
	_body.add_theme_font_override(&"font", look.get_body_font())
	_head.add_theme_font_size_override(&"font_size", MDSGameplayUi.font(maxi(15, look.body_size - 3)))
	_body.add_theme_font_size_override(&"font_size", MDSGameplayUi.font(look.body_size + 1))

func _show(head: String, text: String, done: bool) -> void:
	_dress()
	shown_heading = head
	shown_text = text
	shown_done = done
	_head.text = MDSGameText.t(head).to_upper()
	_head.add_theme_color_override("font_color", done_color if done else text_color.darkened(0.25))
	_body.text = ("✓ " if done else "") + text
	_body.add_theme_color_override("font_color", done_color if done else text_color)
	if _look:
		_head.add_theme_color_override("font_color", _look.accent)
		_body.add_theme_color_override("font_color", _look.text)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, fade_time)
	_tween.tween_interval(hold_time)
	_tween.tween_property(self, "modulate:a", 0.0, fade_time)
