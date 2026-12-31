@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSAreaTitle
extends Control
## An area's name, faded in near the top of the screen when the player enters the area (the
## way Hollow Knight and Silksong title their areas), held, and faded out. Put it in the UI
## (a CanvasLayer) of an [MDSWorldGame] scene.
##
## The text is the area's [code]title[/code] in the world file (else its name) and its
## [code]subtitle[/code] under it.

## Emitted as a title starts showing.
signal shown(area: String)

## The game whose areas are titled. Empty: [member MDSWorldGame.instance].
@export var game: MDSWorldGame
## Only the first time each area is entered.
@export var first_visit_only := false
@export var fade_time := 0.8
@export var hold_time := 2.5
@export var title_size := 44
@export var subtitle_size := 18
@export var title_color := Color(0.95, 0.92, 0.84)
## Where the title sits, as a share of the screen's height from its top.
@export_range(0.0, 1.0) var height := 0.14

## The area last titled (for your own UI or tests).
var shown_area := ""
var _title: Label
var _subtitle: Label
var _tween: Tween
var _look: MDSMenuTheme
var _rule: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	box.anchor_top = height
	box.anchor_bottom = height
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_title = _label(title_size, title_color)
	box.add_child(_title)
	_subtitle = _label(subtitle_size, title_color.darkened(0.2))
	box.add_child(_subtitle)
	_connect.call_deferred()

func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _connect() -> void:
	if not game:
		game = MDSWorldGame.instance
	if game and not game.area_changed.is_connected(_on_area_changed):
		game.area_changed.connect(_on_area_changed)

func _on_area_changed(_from: String, area: String) -> void:
	if area.is_empty():
		return
	if first_visit_only and int(game.area_visits.get(area, 0)) > 1:
		return
	show_title(area)

## Writes it in the game's menu theme ([MDSMenuTheme], for the whole game), when it has one.
func _dress() -> void:
	var look := MDSMenuTheme.of_game(self)
	if look == _look or not look:
		return
	_look = look
	var ink := MDSMenuSkin.world_ink(look)
	for l: Label in [_title, _subtitle]:
		l.add_theme_font_override(&"font", look.get_title_font() if l == _title else look.get_body_font())
		l.add_theme_color_override(&"font_outline_color", ink[1])
		l.add_theme_color_override(&"font_color", ink[0])
	if not _rule:
		_rule = Control.new()
		_rule.custom_minimum_size = Vector2(0, 18)
		_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_rule.draw.connect(_draw_rule)
		_title.add_sibling(_rule)
	_rule.queue_redraw()

## A line under the name, with the theme's own ornament in its middle.
func _draw_rule() -> void:
	var rid := _rule.get_canvas_item()
	var mid := _rule.size * 0.5
	var ink := MDSMenuSkin.world_ink(_look)
	var bright := _look.ornament_color if _look.text.get_luminance() > 0.45 or _look.ornament_color.get_luminance() > 0.4 else ink[0]
	var reach := clampf(_title.get_theme_font(&"font").get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _title.get_theme_font_size(&"font_size")).x * 0.5, 90.0, 320.0)
	for side: float in [-1.0, 1.0]:
		var from := mid + Vector2(side * 14.0, 0)
		var to := mid + Vector2(side * reach, 0)
		RenderingServer.canvas_item_add_line(rid, from, to, ink[1], 5.0, true)
		RenderingServer.canvas_item_add_polyline(rid, PackedVector2Array([from, to]), PackedColorArray([bright, Color(bright, 0.0)]), 2.0, true)
	var gem := PackedVector2Array([mid + Vector2(0, -7), mid + Vector2(7, 0), mid + Vector2(0, 7), mid + Vector2(-7, 0)])
	MDSMenuArt.line(rid, gem, ink[1], 4.0)
	MDSMenuArt.fill(rid, gem, bright)

## Shows [param area]'s title now.
func show_title(area: String) -> void:
	var data: Dictionary = game.world.get_areas().get(area, {}) if game and game.world else {}
	var title := str(data.get("title", ""))
	_title.text = MDSGameText.t(title if not title.is_empty() else area).to_upper()
	_subtitle.text = MDSGameText.t(str(data.get("subtitle", ""))) # l10n: skip
	_subtitle.visible = not _subtitle.text.is_empty()
	shown_area = area
	_dress()
	if _rule:
		_rule.queue_redraw()
	shown.emit(area)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, fade_time).from(0.0)
	_tween.tween_interval(hold_time)
	_tween.tween_property(self, "modulate:a", 0.0, fade_time)
