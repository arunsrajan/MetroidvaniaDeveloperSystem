@tool
@icon("res://addons/MDS25D/icons/mds25d_title.svg")
class_name MDS25DTitle
extends Node
## The beginning and the end of a game, over its own 3D world. Beside an [MDSTitleScreen] in the game
## scene it opens the title as the game starts, with the world behind it instead of a dark page: the
## camera rests on a place of the starting room ([member look_at]) while the wind goes on, a
## [member logo] or the title stands over it, and the game's own displays ([member hide]) wait.
## Until then the player is held still: nothing in the starting room (a conversation, a cutscene, an
## enemy) meets a player whose game hasn't begun. A slot chosen, the camera goes to the player.
##
## When all of [member credits_when] hold (conditions such as [code]flag:the_end[/code]) it rolls
## [member credits] up the screen over the world, then saves and shows the title again. A press skips
## them.

## The title opened, or was closed by choosing a slot.
signal title_shown
signal title_left
## The credits have gone by.
signal credits_ended

## The title screen. Empty: the one in the game's scene.
@export var title: MDSTitleScreen
## Opens it as the game starts.
@export var at_start := true
## A picture over the title's name.
@export var logo: Texture2D
## How tall the logo is, of the screen's height.
@export_range(0.05, 1.0, 0.01) var logo_height := 0.3
## Where the camera rests meanwhile (px in the starting room; zero: on the player).
@export var look_at := Vector2.ZERO
@export_range(0.1, 8.0, 0.01) var zoom := 1.0
## How far the camera drifts to and fro there (px), and how long a turn takes (s).
@export var drift := Vector2(60, 12)
@export_range(1.0, 120.0, 0.5) var drift_time := 24.0
## Nodes not seen while the title or the credits show (the HUD, the map).
@export var hide: Array[CanvasItem] = []
## How dark the world is behind the slots (0: not at all).
@export_range(0.0, 1.0, 0.01) var shade := 0.35
@export var shade_color := Color(0.09, 0.05, 0.14)
@export var music: AudioStream
@export_group("Credits")
@export_multiline var credits := ""
## MDS conditions that start them.
@export var credits_when: PackedStringArray = []
## Seconds they take to go by.
@export_range(2.0, 600.0, 0.5) var credits_time := 40.0
@export var credits_music: AudioStream
@export var credits_font_size := 30
## Back to the title afterwards (off: the game goes on).
@export var then_title := true

var rolling := false
var _game: MDSWorldGame
var _camera: Camera2D
var _was_loose := false ## the camera's top_level before the title took it
var _was_zoom := Vector2.ONE
var _hidden: Array = []
var _clock := 0.0
var _rest := false
var _layer: CanvasLayer
var _roll: Label
var _rolled := false
var _naming := false
var _logo_rect: TextureRect
var _options: MDSGameplayScreen
var _held: Node ## the player, held still until the title stands
var _held_mode := Node.PROCESS_MODE_INHERIT

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100 # after the room camera
	_begin.call_deferred()

func _begin() -> void:
	_game = MDSWorldGame.instance
	if not title:
		title = get_tree().get_first_node_in_group(&"mds_title_screen") as MDSTitleScreen
	if _game and _game.current_room.is_empty():
		if title and at_start:
			_game.room_placed.connect(_hold_player, CONNECT_ONE_SHOT)
		await _game.room_loaded
	# Its screen fades in: the title would stop that halfway.
	while _game and (_game.changing_room or _covered()):
		await get_tree().process_frame
	if _game:
		# A saved game that has ended: its credits have been seen.
		_game.game_loaded.connect(func() -> void: _rolled = is_ended())
	if title:
		_dress()
		title.opened.connect(_on_title)
		title.closed.connect(_on_left)
		var slots: Variant = title.get(&"_slots_container")
		if slots is Node:
			# The list is made anew each time a slot changes.
			(slots as Node).child_entered_tree.connect(func(_n: Node) -> void:
				if not _naming:
					_naming = true
					_name_rooms.call_deferred())
		if at_start:
			title.show_title()
			_free_player()

## Out of the world as soon as it is put in it: the room is running while its screen fades in.
func _hold_player(_room: String) -> void:
	if not _game.player:
		return
	_held = _game.player
	_held_mode = _held.process_mode
	_held.process_mode = Node.PROCESS_MODE_DISABLED

## The open title holds the whole game still, the player with it.
func _free_player() -> void:
	if is_instance_valid(_held):
		_held.process_mode = _held_mode
	_held = null

## Whether the game's black curtain is still (partly) down.
func _covered() -> bool:
	var fade := _game.get(&"_fade") as ColorRect
	return fade != null and fade.color.a > 0.0

## Lets the world show through the title and puts the logo on it.
func _dress() -> void:
	for c in title.get_children():
		if c is PanelContainer:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(shade_color, shade)
			(c as PanelContainer).add_theme_stylebox_override(&"panel", box)
			break
	_dress_options()
	if not logo or _logo_rect:
		return
	var label: Variant = title.get(&"_title_label")
	if label is Label:
		_logo_rect = TextureRect.new()
		_logo_rect.name = "Logo"
		_logo_rect.texture = logo
		_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_logo_rect.custom_minimum_size.y = title.get_viewport_rect().size.y * logo_height
		(label as Label).visible = false
		(label as Label).add_sibling(_logo_rect)

## The 3D world goes on behind while the game stands still.
func _world_goes_on(on: bool) -> void:
	var view := MDS25DView.find(get_tree())
	if view:
		view.process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT

## The saved games name their room as the map does, not by its id.
func _name_rooms() -> void:
	_naming = false
	if not _game or not _game.world:
		return
	for slot in range(1, title.slot_count + 1):
		var id := str(title.read_slot(slot).get("room", ""))
		var named := _game.get_room_name(id) if _game.world.has_room(id) else id
		if named == id:
			continue
		for label: Label in title.find_children("*", "Label", true, false):
			if label.text.begins_with(id + " "):
				label.text = named + label.text.substr(id.length())

func _on_title() -> void:
	_rest = true
	_world_goes_on(true)
	_clock = 0.0
	_show_others(false)
	_music(music)
	title_shown.emit()

func _on_left() -> void:
	_rest = false
	_world_goes_on(false)
	_show_others(true)
	if _camera:
		_camera.zoom = _was_zoom
		_camera.top_level = _was_loose
		if _was_loose:
			# It follows on its own (a room camera moves it): over the player at once, not from afar.
			if _game and _game.player and _camera.get_parent() == _game.player:
				_camera.global_position = _game.player.global_position
			_camera.reset_smoothing.call_deferred()
		else:
			_camera.position = Vector2.ZERO
		_camera = null
	_music(null)
	_rolled = is_ended()
	title_left.emit()

## The title's Options button opens the options as a page over the title.
func _dress_options() -> void:
	var button: Button
	for b: Button in title.find_children("*", "Button", true, false):
		if b.text == "Options" or b.text == MDSGameText.t("Options"):
			button = b
	if not button:
		return
	for c in button.pressed.get_connections():
		button.pressed.disconnect(c.callable)
	button.pressed.connect(open_options)

## Opens the options over the title.
func open_options() -> void:
	if not _options:
		_options = MDSGameplayScreen.new()
		_options.name = "Options"
		_options.theme = title.theme
		title.add_sibling(_options)
		var panel := PanelContainer.new()
		_options.add_child(panel)
		panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		panel.anchor_left = 0.22
		panel.anchor_right = 0.78
		panel.anchor_top = 0.08
		panel.anchor_bottom = 0.92
		# Moving an anchor keeps the panel where it was, which here is nowhere yet.
		for side in 4:
			panel.set_offset(side, 0.0)
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 12)
		panel.add_child(box)
		box.add_child(MDSOptionsMenu.new())
		var back := MDSGameplayUi.button(box, "Back", _options.close)
		back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_options.closed.connect(title.focus_first)
	_options.open_screen()
	MDSMenuBoard.dress(_options.get_child(0) as PanelContainer, _options.get_menu_theme(), Vector2(34, 26))

func _music(stream: AudioStream) -> void:
	if not _game:
		return
	for c in _game.get_children():
		var m := c as MDSMusic
		if m:
			# The title holds the game still; its music goes on.
			m.process_mode = Node.PROCESS_MODE_ALWAYS if stream else Node.PROCESS_MODE_INHERIT
			if stream:
				m.play(stream)
			else:
				m.follow_area()

func _show_others(on: bool) -> void:
	if on:
		for h: Array in _hidden:
			if is_instance_valid(h[0]):
				(h[0] as CanvasItem).visible = h[1]
		_hidden.clear()
	elif _hidden.is_empty():
		for n in hide:
			if is_instance_valid(n):
				_hidden.append([n, n.visible])
				n.visible = false

## Whether the story has ended ([member credits_when]).
func is_ended() -> bool:
	if credits_when.is_empty() or not _game:
		return false
	for c in credits_when:
		if not _game.is_condition_met(c):
			return false
	return true

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _game:
		return
	_clock += delta
	if _rest and look_at != Vector2.ZERO and _game.player and not _game.changing_room:
		_look()
	if rolling:
		_go_on(delta)
	elif _rest or _game.changing_room:
		pass
	elif not is_ended():
		_rolled = false # a new game, whose end is still to come
	elif not _rolled and not credits.is_empty():
		roll()

func _look() -> void:
	if not _camera:
		_camera = get_viewport().get_camera_2d()
		if not _camera:
			return
		_was_zoom = _camera.zoom
		_was_loose = _camera.top_level
	_camera.top_level = true
	_camera.zoom = Vector2.ONE * zoom
	var a := TAU * _clock / drift_time
	_camera.global_position = _game.world.get_origin(_game.current_room) + look_at + drift * Vector2(sin(a), sin(a * 2.0))
	_camera.reset_smoothing()

## Rolls the credits now.
func roll() -> void:
	if rolling or credits.is_empty():
		return
	rolling = true
	_rolled = true
	_show_others(false)
	get_tree().paused = true
	_world_goes_on(true)
	if credits_music:
		_music(credits_music)
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(shade_color, minf(shade + 0.2, 1.0))
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	_roll = Label.new()
	_roll.text = credits
	_roll.theme = title.theme if title and title.theme else MDSGameplayUi.get_theme()
	_roll.add_theme_font_size_override(&"font_size", credits_font_size)
	var look := MDSMenuTheme.of_game(self)
	if look:
		# Over the world, in the game's own menu theme.
		var ink := MDSMenuSkin.world_ink(look)
		_roll.add_theme_font_override(&"font", look.get_title_font())
		_roll.add_theme_color_override(&"font_color", ink[0])
		_roll.add_theme_color_override(&"font_outline_color", ink[1])
		_roll.add_theme_constant_override(&"outline_size", 6)
	_roll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var screen := get_viewport().get_visible_rect().size
	_roll.size.x = screen.x
	_roll.position.y = screen.y
	_layer.add_child(_roll)
	_clock = 0.0

func _go_on(_delta: float) -> void:
	var screen := get_viewport().get_visible_rect().size
	_roll.position.y = lerpf(screen.y, -_roll.size.y, _clock / credits_time)
	if _clock >= credits_time:
		end_credits()

func _input(event: InputEvent) -> void:
	if rolling and _clock > 1.5 and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		end_credits()

## Lets go of the player if the cutscene that ended the story still holds it: going on from the title
## loads the room anew, and a cutscene that goes with its room never does.
func _let_go() -> void:
	var player := _game.player as MDSPlayer if _game else null
	if player:
		for reason in player.lock_reasons():
			if String(reason).begins_with("cutscene_"):
				player.unlock_input(reason)

## Ends them (they went by, or were skipped).
func end_credits() -> void:
	if not rolling:
		return
	rolling = false
	_layer.queue_free()
	_layer = null
	get_tree().paused = false
	_world_goes_on(false)
	_show_others(true)
	_let_go()
	credits_ended.emit()
	if _game and _game.has_method(&"save_game"):
		_game.save_game()
	if then_title and title:
		title.show_title()
	else:
		_music(null)
