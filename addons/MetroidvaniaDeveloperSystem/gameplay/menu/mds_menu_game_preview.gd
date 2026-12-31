@tool
class_name MDSMenuGamePreview
extends Control
## A menu theme shown on what stands over a game being played: the health and mana bars, a notice, a
## prompt, a boss's bar and a line of dialogue, before a plain landscape. The Menu themes dialog shows
## it beside the map and the inventory ([MDSMenuPreview]); its parts are the ones the game uses. A hit
## and some healing come by turns.

var look: MDSMenuTheme
var health: MDSHealthBar
var mana: MDSHealthBar
var boss: MDSHealthBar
var _emblem: Control
var _money: Label
var _boss_name: Label
var _notice: PanelContainer
var _notice_words: Label
var _prompt: Label
var _box: PanelContainer
var _name: Label
var _words: Label
var _time := 0.0
var _beat := 0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	health = _bar(MDSHealthBar.Kind.HEALTH)
	health.mark_every = 20.0
	mana = _bar(MDSHealthBar.Kind.MANA)
	boss = _bar(MDSHealthBar.Kind.BOSS)
	boss.marks = PackedFloat32Array([0.6, 0.3])
	_emblem = Control.new()
	_emblem.size = Vector2(42, 42)
	_emblem.position = Vector2(24, 20)
	_emblem.draw.connect(func() -> void: MDSHud.draw_emblem(_emblem, look))
	add_child(_emblem)
	_money = MDSGameplayUi.label(self, "◆ 128", 20, MDSGameplayUi.GOLD) # l10n: skip
	_money.position = Vector2(24, 70)
	_boss_name = MDSGameplayUi.label(self, "The Warden", 20) # l10n: skip
	_notice = PanelContainer.new()
	add_child(_notice)
	_notice_words = MDSGameplayUi.label(_notice, "Red flask x2", 18) # l10n: skip
	_prompt = MDSGameplayUi.label(self, "Talk", 16) # l10n: skip
	_box = PanelContainer.new()
	add_child(_box)
	var col := VBoxContainer.new()
	_box.add_child(col)
	_name = MDSGameplayUi.label(col, "The Lamplighter", 20, MDSGameplayUi.GOLD) # l10n: skip
	_words = MDSGameplayUi.label(col, "You came up from the well. Nobody has done that since the bells stopped.", 18) # l10n: skip
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _bar(kind: MDSHealthBar.Kind) -> MDSHealthBar:
	var b := MDSHealthBar.new()
	b.kind = kind
	add_child(b)
	return b

## Shows theme [param theme_data] (again after a change to it).
func show_theme(theme_data: MDSMenuTheme) -> void:
	look = theme_data
	for b: MDSHealthBar in [health, mana, boss]:
		b.look = null # taken off first: a changed theme is the same one
		b.look = look
	health.position = Vector2(61, 26)
	health.size = Vector2(300, 16)
	mana.position = Vector2(63, 48)
	mana.size = Vector2(96, 7)
	boss.size = Vector2(520, 14)
	boss.position = Vector2((size.x - 520.0) * 0.5, 392)
	health.show_value(80, 100, true)
	mana.show_value(20, 33, true)
	boss.show_value(74, 100, true)
	MDSMenuSkin.over_world(_money, look, true)
	MDSMenuSkin.over_world(_boss_name, look, true)
	_boss_name.uppercase = look.capitals
	_boss_name.reset_size()
	_boss_name.position = Vector2((size.x - _boss_name.size.x) * 0.5, 388.0 - _boss_name.size.y)
	for panel: PanelContainer in [_notice, _box]:
		panel.theme = look.get_theme()
		MDSMenuSkin.retint(panel, look)
	MDSMenuBoard.dress(_notice, look, Vector2(22, 9), true)
	_notice.reset_size()
	_notice.position = Vector2((size.x - _notice.size.x) * 0.5, 64.0)
	MDSMenuBoard.dress(_box, look, Vector2(30, 18))
	_box.position = Vector2(48, size.y - 190.0)
	_box.size = Vector2(size.x - 96.0, 166.0)
	MDSMenuSkin.wear_prompt(_prompt, look)
	MDSMenuSkin.place_prompt(_prompt, Vector2(842, 262))
	_emblem.queue_redraw()
	queue_redraw()

func _process(delta: float) -> void:
	if not look or not is_visible_in_tree():
		return
	if _box.size.y > 166.5:
		# Its words had no width yet when it was made, and asked for a tall column.
		_box.size.y = 166.0
	_time += delta
	if _time > 2.6:
		_time = 0.0
		_beat = (_beat + 1) % 5
		health.show_value([80, 60, 20, 60, 100][_beat], 100)
		boss.show_value([74, 58, 44, 30, 74][_beat], 100)

func _draw() -> void:
	# A plain evening, light above and dark below: what stands over a game has to be read on both.
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([Color("86a7b8"), Color("a7b9b4"), Color("41596a"), Color("35485c")]))
	for i in 3:
		var hill := PackedVector2Array([Vector2(0, size.y)])
		for k in 33:
			var x := size.x * k / 32.0
			hill.append(Vector2(x, size.y * (0.36 + 0.13 * i) + sin(x * (0.006 + 0.002 * i) + i * 2.4) * (46.0 - 8.0 * i) + sin(x * 0.021 + i) * 9.0))
		hill.append(size)
		draw_colored_polygon(hill, [Color("5d7f8b"), Color("3f5e6c"), Color("25394a")][i])
	var ground := size.y * 0.52
	draw_rect(Rect2(0, ground, size.x, size.y), Color("172532"))
	for x: float in [size.x * 0.42, 842.0]:
		draw_circle(Vector2(x, ground - 74.0), 13.0, Color("0d1620"))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 11, ground - 60), Vector2(x + 11, ground - 60), Vector2(x + 17, ground), Vector2(x - 17, ground)]), Color("0d1620"))
