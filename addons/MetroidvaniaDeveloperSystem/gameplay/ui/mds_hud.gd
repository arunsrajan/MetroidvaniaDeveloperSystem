@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_hud.svg")
class_name MDSHud
extends Control
## The heads-up display, in the game's UI layer: the player's health as masks or as one bar
## ([member health_look]), its mana as a bar, its currency (and level, with LEVELS progression) top
## left, and the boss's name and health at the bottom while a boss fight is on
## ([signal MDSGameplay.boss_started] to [signal MDSGameplay.boss_ended]). MDS's minimap stays where
## Create game scene put it. It reads the game through [method MDSGameplayUi.game_for]; delete it to
## use your own.
##
## [b]Its look.[/b] A game with a menu theme for the whole game ([MDSMenuTheme], the world setting
## [code]menu_theme[/code]) has its HUD in it, and the player can't change it. With none it has the
## colors set here.

enum HealthLook {
	MARKS, ## A mask for each health
	BAR, ## One bar ([MDSHealthBar]); see [member MDSGameplay.health_unit]
}

## How the player's health shows. BAR draws the mana and the boss's health the same way.
@export var health_look := HealthLook.MARKS:
	set(value):
		health_look = value
		if is_node_ready():
			_build_bars()
@export var mask_size := 26.0
@export var mask_gap := 6.0
@export var full_color := Color(0.95, 0.93, 0.88)
@export var empty_color := Color(0.25, 0.24, 0.28, 0.8)
@export var mana_color := Color(0.55, 0.7, 1.0)
## Mana bar width per point of mana.
@export var mana_px := 1.6
@export var margin := Vector2(24, 20)
@export var boss_bar_size := Vector2(560, 14)
## Show the player's statuses ([MDSStatusEffect]) under the mana bar, each with its time left.
@export var show_statuses := true
@export var status_icon_size := 22.0
@export_group("Health bar")
## Its length for each point of health (an upgrade makes it this much longer) and its height.
@export var bar_px := 54.0
@export var bar_height := 16.0
## It gets no longer than this: beyond it, a point is shorter.
@export var bar_max_length := 620.0
## At this share of its health the player's bar beats.
@export_range(0.0, 1.0, 0.01) var low_health := 0.3
## Small marks along its lower edge, one for each point.
@export var bar_marks := true

var currency_label: Label
var level_label: Label
var boss_label: Label
var boss_bar: ProgressBar
## The bars, with [member health_look] BAR (else null).
var health_bar: MDSHealthBar
var mana_bar: MDSHealthBar
var boss_health_bar: MDSHealthBar
var _emblem: Control
var _look: MDSMenuTheme
var _health := Vector2i(-1, -1)
var _mana := Vector2i(-1, -1)
var _kit: MDSGameplay
var _game: MDSWorldGame
var _boss_box: VBoxContainer
var _statuses: Array[Dictionary] = []
var _statuses_shown: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not theme:
		theme = MDSGameplayUi.get_theme()
	currency_label = MDSGameplayUi.label(self, "", 20, MDSGameplayUi.GOLD)
	level_label = MDSGameplayUi.label(self, "", 16, MDSGameplayUi.DIM)
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss_box)
	boss_label = MDSGameplayUi.label(_boss_box, "", 20)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = boss_bar_size
	_boss_box.add_child(boss_bar)
	_boss_box.visible = false
	_build_bars()
	_connect.call_deferred()

func _connect() -> void:
	_game = MDSGameplayUi.game_for(self)
	_kit = MDSGameplay.find(_game) if _game else null
	if not _kit:
		return
	_kit.boss_started.connect(func(_b: String) -> void: _update_boss())
	_kit.boss_ended.connect(func(_b: String, _won: bool) -> void: _update_boss())
	_kit.currency_changed.connect(func(_c: int) -> void: _update_labels())
	_kit.level_up.connect(func(_l: int) -> void: _update_labels())
	# A game loaded shows its health as it is: nothing was lost or healed.
	_game.game_loaded.connect(func() -> void: _health = Vector2i(-1, -1))
	set_menu_theme(MDSMenuTheme.of_game(self))
	_update_labels()
	_update_boss()

# --- Its look ---------------------------------------------------------------------------------------

## The theme it wears, null for the colors set here.
func get_menu_theme() -> MDSMenuTheme:
	return _look

## Puts it in theme [param look] (null: the colors set here). The game does this with the world's own.
func set_menu_theme(look: MDSMenuTheme) -> void:
	if look == _look:
		return
	_look = look
	for l: Label in [currency_label, level_label, boss_label]:
		MDSMenuSkin.over_world(l, look, l != level_label)
	if look:
		boss_bar.theme = look.get_theme()
	else:
		boss_bar.theme = null
	for b: MDSHealthBar in [health_bar, mana_bar, boss_health_bar]:
		if b:
			b.look = look
	_health = Vector2i(-1, -1)
	if _emblem:
		_emblem.queue_redraw()
	queue_redraw()
	_update_labels()

func _build_bars() -> void:
	if (health_bar != null) == (health_look == HealthLook.BAR):
		return
	if health_bar:
		for n: Node in [health_bar, mana_bar, boss_health_bar, _emblem]:
			n.queue_free()
		health_bar = null
		mana_bar = null
		boss_health_bar = null
		_emblem = null
	else:
		health_bar = _bar(self, MDSHealthBar.Kind.HEALTH)
		health_bar.low_share = low_health
		mana_bar = _bar(self, MDSHealthBar.Kind.MANA)
		_emblem = Control.new()
		_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_emblem.draw.connect(_draw_emblem)
		add_child(_emblem)
		boss_health_bar = _bar(_boss_box, MDSHealthBar.Kind.BOSS)
		boss_health_bar.custom_minimum_size = boss_bar_size
	boss_bar.visible = boss_health_bar == null
	_health = Vector2i(-1, -1)
	queue_redraw()
	_update_labels()

func _bar(parent: Node, kind: MDSHealthBar.Kind) -> MDSHealthBar:
	var b := MDSHealthBar.new()
	b.kind = kind
	b.look = _look
	parent.add_child(b)
	return b

## The player's health now: (current, max).
func get_health() -> Vector2i:
	var h := MDSHealth.of(_game.player) if _game and is_instance_valid(_game.player) else null
	if h:
		return Vector2i(h.current, h.get_max())
	return Vector2i(_kit.health, _kit.player_max_health()) if _kit else Vector2i.ZERO

## The player's mana now: (current, max).
func get_mana() -> Vector2i:
	return Vector2i(_kit.mana, _kit.player_max_mana()) if _kit else Vector2i.ZERO

## Whether the boss bar shows.
func is_boss_bar_shown() -> bool:
	return _boss_box.visible

## The player's statuses as the HUD shows them: [{id, name, left (seconds, rounded up), stacks}].
func get_statuses() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := MDSHealth.of(_game.player) if _game and is_instance_valid(_game.player) else null
	if not h or not show_statuses:
		return out
	for e in h.statuses:
		var fx: MDSStatusEffect = e.effect
		out.append({"id": fx.id, "name": fx.get_display_name(), "left": ceili(float(e.left)), "stacks": int(e.stacks), "effect": fx})
	return out

func _process(delta: float) -> void:
	if not _kit:
		return
	var h := get_health()
	var m := get_mana()
	var st := get_statuses()
	var shown := st.map(func(e: Dictionary) -> String: return "%s:%d:%d" % [e.id, e.left, e.stacks])
	if h != _health or m != _mana or shown != _statuses_shown:
		if health_bar:
			var at_once := _health.x < 0
			health_bar.mark_every = maxf(1.0, _kit.health_unit) if bar_marks else 0.0
			health_bar.show_value(h.x, h.y, at_once)
			mana_bar.show_value(m.x, m.y, at_once)
			if at_once:
				_place_bars(1.0)
		var labels_move := h.y != _health.y or m.y != _mana.y
		_health = h
		_mana = m
		_statuses_shown = shown
		_statuses = st
		if labels_move:
			_update_labels()
		queue_redraw()
	if health_bar:
		_place_bars(1.0 - exp(-7.0 * delta))
	if _boss_box.visible:
		var b := MDSHealth.of(_kit.boss_node) if is_instance_valid(_kit.boss_node) else null
		if b:
			boss_bar.max_value = b.get_max()
			boss_bar.value = b.current
			if boss_health_bar and Vector2i(boss_health_bar.current, boss_health_bar.maximum) != Vector2i(b.current, b.get_max()):
				boss_health_bar.show_value(b.current, b.get_max())

## How long the player's bar is for [param most] health.
func bar_length(most: int) -> float:
	var points := float(most) / maxi(1, _kit.health_unit if _kit else 1)
	return minf(points * bar_px, bar_max_length)

func _emblem_size() -> float:
	return bar_height * 2.6 if _look and _look.show_emblem else 0.0

## Puts the bars in their places, [param share] of the way to the length they should have.
func _place_bars(share: float) -> void:
	var e := _emblem_size()
	var row := maxf(e, bar_height)
	var x := margin.x + (e - 5.0 if e > 0.0 else 3.0)
	health_bar.position = Vector2(x, margin.y + (row - bar_height) * (0.36 if _mana.y > 0 and e > 0.0 else 0.5))
	var target := bar_length(_health.y)
	health_bar.size = Vector2(target if absf(target - health_bar.size.x) < 0.5 else lerpf(health_bar.size.x, target, share), bar_height)
	mana_bar.visible = _mana.y > 0
	mana_bar.position = Vector2(x + (2.0 if e > 0.0 else 0.0), health_bar.position.y + bar_height + 6.0)
	var mana_to := minf(_mana.y * mana_px, bar_max_length * 0.8)
	mana_bar.size = Vector2(mana_to if absf(mana_to - mana_bar.size.x) < 0.5 else lerpf(mana_bar.size.x, mana_to, share), roundf(bar_height * 0.42))
	_emblem.position = margin
	_emblem.size = Vector2(e, e)

## The lower edge of health and mana.
func _under_bars() -> float:
	if not health_bar:
		return margin.y + mask_size + (14.0 if _mana.y > 0 else 0.0)
	return maxf(margin.y + _emblem_size(), health_bar.position.y + bar_height + (8.0 + bar_height * 0.42 if _mana.y > 0 else 0.0))

## The player's mark at the head of the health bar.
func _draw_emblem() -> void:
	draw_emblem(_emblem, _look)

## Draws the player's mark of theme [param look] over all of [param on], framed as the theme's items are.
static func draw_emblem(on: Control, look: MDSMenuTheme) -> void:
	var e := on.size.x
	if e < 8.0 or not look or not look.show_emblem:
		return
	var rid := on.get_canvas_item()
	var r := Rect2(Vector2.ZERO, Vector2(e, e))
	var frame := look.slot_frame if look.slot_frame != MDSMenuArt.Frame.SLANT else MDSMenuArt.Frame.PLATE
	var tall: bool = frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME]
	var pts := MDSMenuArt.frame_points(frame, r, e * (0.34 if tall else 0.28))
	MDSMenuArt.soft(rid, pts, Color(0, 0, 0, 0.18), 6.0, Vector2(0, 2))
	if look.depth > 0.0:
		MDSMenuArt.sides(rid, pts, minf(4.0, look.depth * 0.5), Color(look.depth_color, 1.0))
	MDSMenuArt.fill(rid, pts, Color(look.panel_tone.lerp(look.panel, 0.4), 1.0), Color(look.panel, 1.0), true)
	MDSMenuArt.line(rid, pts, Color(look.line.darkened(0.72), 0.95), 5.0)
	MDSMenuArt.line(rid, pts, Color(look.line, 1.0), 2.2)
	var k := e / 46.0
	# Most marks stand on a point 15 px under their middle; a reticle is around it.
	var foot := 0.0 if look.player_mark == MDSMenuTheme.PlayerMark.RETICLE else 15.0
	MDSMenuMap.player_mark(rid, Vector2(e * 0.5, e * (0.57 if tall else 0.5) + foot * k), look, k)

func _update_labels() -> void:
	if not _kit or not is_node_ready():
		return
	currency_label.text = "◆ %d" % _kit.currency
	var y := margin.y + mask_size + 18.0
	if health_bar:
		_place_bars(0.0)
		y = _under_bars() + 6.0
	currency_label.position = Vector2(margin.x, y)
	level_label.visible = _kit.uses_levels()
	level_label.text = MDSGameText.tf("Lv %d", _kit.get_level())
	level_label.position = Vector2(margin.x + 120.0, y + 2.0)

func _update_boss() -> void:
	var on := _kit != null and not _kit.current_boss.is_empty()
	var started := on and not _boss_box.visible
	_boss_box.visible = on
	if on:
		boss_label.text = _look.heading(MDSGameText.t(_kit.current_boss)) if _look else _kit.current_boss
		if boss_health_bar:
			if started:
				boss_health_bar.maximum = 0 # its first value shows at once
			var at := PackedFloat32Array()
			var boss := _kit.boss_node as MDSBoss
			if boss:
				for p in boss.phases:
					if p and p.health_threshold > 0.01 and p.health_threshold < 0.99:
						at.append(p.health_threshold)
			boss_health_bar.marks = at
			boss_health_bar.custom_minimum_size = Vector2(minf(boss_bar_size.x, size.x * 0.6), boss_bar_size.y)
		_boss_box.reset_size()
		_boss_box.position = Vector2((size.x - _boss_box.size.x) * 0.5, size.y - _boss_box.size.y - 28.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _boss_box and _boss_box.visible:
		_update_boss()

func _draw() -> void:
	if not _kit:
		return
	var m := _mana
	if health_bar:
		_draw_statuses(Vector2(margin.x, _under_bars() + 38.0))
		return
	var h := _health
	for i in h.y:
		var c := Vector2(margin.x + mask_size * 0.5 + i * (mask_size + mask_gap), margin.y + mask_size * 0.5)
		_draw_mask(c, i < h.x)
	if m.y > 0:
		var r := Rect2(margin.x, margin.y + mask_size + 6.0, m.y * mana_px, 8.0)
		draw_rect(r, _empty())
		draw_rect(Rect2(r.position, Vector2(r.size.x * float(m.x) / m.y, r.size.y)), _look.mana if _look else mana_color)
	_draw_statuses(Vector2(margin.x, margin.y + mask_size + (22.0 if m.y > 0 else 8.0)))

func _full() -> Color:
	return _look.health if _look else full_color

func _empty() -> Color:
	return _look.bar_empty if _look else empty_color

func _draw_statuses(at: Vector2) -> void:
	var font := _look.get_body_font() if _look else get_theme_default_font()
	var s := status_icon_size
	for e in _statuses:
		var fx: MDSStatusEffect = e.effect
		var r := Rect2(at, Vector2(s, s))
		if fx.icon:
			draw_texture_rect(fx.icon, r, false)
		else:
			draw_rect(r, Color(fx.tint, 0.9))
			draw_rect(r, _look.line if _look else Color(0, 0, 0, 0.5), false, 1.0)
		var label := str(e.left) + ("×%d" % e.stacks if int(e.stacks) > 1 else "")
		if font:
			var words_at := at + Vector2(s + 3.0, s * 0.78)
			if _look:
				draw_string_outline(font, words_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, MDSMenuSkin.world_ink(_look)[1])
				draw_string(font, words_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MDSMenuSkin.world_ink(_look)[0])
			else:
				draw_string(font, words_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, full_color)
		at.x += s + 30.0

func _draw_mask(c: Vector2, full: bool) -> void:
	var s := mask_size * 0.5
	var pts := PackedVector2Array([c + Vector2(-s, -s * 0.6), c + Vector2(0, -s), c + Vector2(s, -s * 0.6), c + Vector2(s * 0.8, s * 0.4), c + Vector2(0, s), c + Vector2(-s * 0.8, s * 0.4)])
	draw_colored_polygon(pts, _full() if full else _empty())
	if full:
		for x in [-0.35, 0.35]:
			draw_circle(c + Vector2(s * x, -s * 0.1), s * 0.16, Color(0.1, 0.1, 0.14))
