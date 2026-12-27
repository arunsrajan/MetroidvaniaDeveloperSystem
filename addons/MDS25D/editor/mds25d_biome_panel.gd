@tool
class_name MDS25DBiomePanel
extends VBoxContainer
## The biome part of the 2.5D dock ([MDS25DPreview]): a gallery of looks ([MDS25DBiome]) for the room
## shown, its area or the whole world with one click, and simple controls for the one chosen: how
## much grows and lies about, ruins, haze, the main color and [b]Shuffle[/b]; the rest is under
## [b]Advanced[/b]. [b]Play in 3D[/b] makes the game itself 3D. Under them it says in plain words
## what to know about the room ([MDS25DRoomChecks]).
## [br][br]
## Everything is saved at once, in the world and in a file for each place ([MDS25DBiomePlaces]), and
## each step is taken back with Ctrl+Z.

const ICONS := "res://addons/MDS25D/icons/biomes/%s.png"
const TILE := Vector2i(104, 58)
const KINDS := ["room", "area", "world"]

## The editor's EditorUndoRedoManager. Null: changes can't be taken back.
var undo: Object
## Called with a world file's path: {world, save} when the World panel has that world open (its copy
## and how to save it), else {}. Empty: the world is read from its file.
var panel_world := Callable()
var _preview: MDS25DPreview
var _room := ""
var _fill := false ## the controls are being set from the biome, not by the user
var _body: VBoxContainer
var _scope: OptionButton
var _strip: ScrollContainer
## The biome last brought into view.
var _chosen := ""
var _tiles := {} ## biome ("": none) -> Button
var _simple: Control
var _sliders := {} ## name -> HSlider
var _color: ColorPickerButton
var _haze_color: ColorPickerButton
var _shuffle: Button
var _more: Button
var _advanced: VBoxContainer
var _switches := {} ## kit property -> CheckBox
var _play: CheckBox
var _said: Label
var _checks: Label
## Baking and the changes to single pieces.
var pieces: MDS25DPiecePanel

func _init(preview: MDS25DPreview = null) -> void:
	_preview = preview
	var head := HFlowContainer.new()
	add_child(head)
	var fold := Button.new()
	fold.text = "Biome"
	fold.toggle_mode = true
	fold.button_pressed = true
	fold.tooltip_text = "Shows or hides the biomes."
	head.add_child(fold)
	_scope = OptionButton.new()
	for t in ["This room", "This area", "Whole world"]:
		_scope.add_item(t)
	_scope.tooltip_text = "What the biome is for. A room's own wins over its area's, and an area's over the world's."
	_scope.item_selected.connect(func(_i: int) -> void: refresh())
	head.add_child(_scope)
	_play = CheckBox.new()
	_play.text = "Play in 3D"
	_play.tooltip_text = "On: the game shows this world in 3D. Off: it stays flat. It plays the same either way."
	_play.toggled.connect(func(on: bool) -> void:
		if not _fill:
			set_play_3d(on))
	head.add_child(_play)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 210
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	fold.toggled.connect(func(on: bool) -> void: scroll.visible = on)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	_strip = ScrollContainer.new()
	_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_strip)
	var gallery := HBoxContainer.new()
	_strip.add_child(gallery)
	for id: String in [""] + MDS25DBiome.NAMES:
		gallery.add_child(_tile(id))
	_said = _note()
	_said.visible = false
	_body.add_child(_said)
	_simple = VBoxContainer.new()
	_body.add_child(_simple)
	_build_controls()
	pieces = MDS25DPiecePanel.new(self, preview)
	_body.add_child(pieces)
	_checks = _note()
	_body.add_child(_checks)
	refresh()

func _tile(id: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.text = MDS25DBiome.TITLES.get(id, "None")
	b.tooltip_text = MDS25DBiome.ABOUT.get(id, "No biome here: a room then shows its area's, or the world's.")
	b.custom_minimum_size = Vector2(TILE) + Vector2(10, 30)
	b.expand_icon = true
	# The editor's theme tints the icon of a pressed button: these are pictures.
	for c: StringName in [&"icon_normal_color", &"icon_pressed_color", &"icon_hover_color", &"icon_hover_pressed_color", &"icon_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override(&"icon_max_width", TILE.x)
	if not id.is_empty() and ResourceLoader.exists(ICONS % id):
		b.icon = load(ICONS % id)
	b.pressed.connect(func() -> void: choose(id))
	_tiles[id] = b
	return b

static func _note() -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", 12)
	return l

func _build_controls() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	_simple.add_child(grid)
	_slider(grid, "density", "Density", MDS25DBiome.MAX_DENSITY, "How much grows and lies about.")
	_slider(grid, "ruins", "Ruins", MDS25DBiome.MAX_RUINS, "Broken stone far behind the room.")
	_slider(grid, "haze", "Haze", 1.0, "How much far things fade away.")
	_color = _picker(grid, "Main color", "main_color", "The color of the stone (in a forest, of the green). The shades around it go with it.")
	var row := HFlowContainer.new()
	_simple.add_child(row)
	_shuffle = Button.new()
	_shuffle.text = "Shuffle"
	_shuffle.tooltip_text = "Another room of the same kind: puts the trees, stones and ruins in other places."
	_shuffle.pressed.connect(shuffle)
	row.add_child(_shuffle)
	_more = Button.new()
	_more.text = "Advanced"
	_more.toggle_mode = true
	_more.toggled.connect(func(on: bool) -> void: _advanced.visible = on)
	row.add_child(_more)
	_advanced = VBoxContainer.new()
	_advanced.visible = false
	_simple.add_child(_advanced)
	var checks := HFlowContainer.new()
	_advanced.add_child(checks)
	for s: Array in [["ledges", "Ledges", "A ledge along the front of every floor."], ["supports", "Pillars", "Pillars hold up the platforms."],
			["pillars_above", "Rooms on platforms", "Pillars and an arch above each platform too."], ["arcade", "Arches behind", "Rows of arches behind the room."],
			["cave_inside", "Rock inside", "Thick ground shows rough rock inside."], ["deep_platforms", "Deep platforms", "Platforms are built deep and thick."]]:
		var c := CheckBox.new()
		c.text = s[1]
		c.tooltip_text = s[2]
		c.toggled.connect(func(on: bool) -> void: set_control(s[0], on))
		checks.add_child(c)
		_switches[s[0]] = c
	var more := GridContainer.new()
	more.columns = 2
	_advanced.add_child(more)
	_slider(more, "depth_back", "Ground depth", 12.0, "How far the ground reaches back (m).", 1.0)
	_haze_color = _picker(more, "Haze color", "haze_color", "The color far things fade into, and of the very back.")
	var inspect := Button.new()
	inspect.text = "All settings (Inspector)"
	inspect.tooltip_text = "Opens this biome's file in the Inspector. Save it there with Ctrl+S."
	inspect.pressed.connect(func() -> void:
		var w := _fresh_world()
		var own := MDS25DBiomePlaces.own_style(w, place()) if w else null
		if own and Engine.is_editor_hint():
			EditorInterface.edit_resource(own))
	_advanced.add_child(inspect)

func _slider(grid: GridContainer, key: String, title: String, most: float, tip: String, least := 0.0) -> void:
	var l := Label.new()
	l.text = title
	grid.add_child(l)
	var s := HSlider.new()
	s.min_value = least
	s.max_value = most
	s.step = (most - least) / 100.0
	s.tooltip_text = tip
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size.x = 110
	# One step for a whole drag; the keys and the wheel set it at once.
	var held := [false]
	s.drag_started.connect(func() -> void: held[0] = true)
	s.drag_ended.connect(func(changed: bool) -> void:
		held[0] = false
		if changed:
			set_control(key, s.value))
	s.value_changed.connect(func(v: float) -> void:
		if not held[0]:
			set_control(key, v))
	grid.add_child(s)
	_sliders[key] = s

func _picker(grid: GridContainer, title: String, key: String, tip: String) -> ColorPickerButton:
	var l := Label.new()
	l.text = title
	grid.add_child(l)
	var p := ColorPickerButton.new()
	p.edit_alpha = false
	p.custom_minimum_size = Vector2(110, 24)
	p.tooltip_text = tip
	# One step for each time it is opened.
	p.popup_closed.connect(func() -> void: set_control(key, p.color))
	grid.add_child(p)
	return p

# --- What is shown ------------------------------------------------------------------------------------

## The place the biome is for: the one picked over the gallery.
func place() -> Dictionary:
	match KINDS[_scope.selected]:
		"room":
			return MDS25DBiomePlaces.room(_room)
		"area":
			return MDS25DBiomePlaces.area(_world().get_room_area(_room))
	return MDS25DBiomePlaces.whole_world()

## Picks what the biome is for: room, area or world.
func set_scope(kind: String) -> void:
	_scope.select(KINDS.find(kind))
	refresh()

func _world() -> MDSWorld:
	return _preview.world as MDSWorld if _preview and _preview.world is MDSWorld else null

## Shows the biome of the room shown, and what to know about it.
func refresh() -> void:
	var world := _world()
	var id := _preview.room_id() if world else ""
	var there := world != null and not id.is_empty()
	for b: Button in _tiles.values():
		b.disabled = not there
	_play.disabled = not there
	_scope.disabled = not there
	if not there:
		_room = ""
		_simple.visible = false
		_checks.text = ""
		pieces.refresh()
		_say("Open a room of your world to give it a biome: double-click it on the map in the MetDevSys tab.")
		return
	var area := world.get_room_area(id)
	_scope.set_item_disabled(1, area.is_empty())
	_scope.set_item_text(1, "This area" if area.is_empty() else "Area %s" % area)
	if id != _room:
		_room = id
		_say("")
		# Where its biome is from, so that the controls change that one and make no other.
		var from := MDS25DBiomePlaces.shown_from(world, id)
		_scope.select(KINDS.find(from.kind) if not from.is_empty() else 0 if area.is_empty() else 1)
	elif area.is_empty() and _scope.selected == 1:
		_scope.select(0)
	var at := place()
	var own := MDS25DBiomePlaces.own_style(world, at)
	var style := MDS25DBiomePlaces.style_at(world, at)
	_fill = true
	for name: String in _tiles:
		(_tiles[name] as Button).set_pressed_no_signal(name == MDS25DBiome.name_of(own) and name.is_empty() == (own == null))
	var chosen := MDS25DBiome.name_of(own)
	if chosen != _chosen:
		_chosen = chosen
		_show_chosen.call_deferred()
	_play.set_pressed_no_signal(MDS25DBiomePlaces.is_play_3d(world))
	_simple.visible = style != null and style.kit != null
	if _simple.visible:
		(_sliders.density as HSlider).set_value_no_signal(MDS25DBiome.density(style))
		(_sliders.density as HSlider).editable = MDS25DBiome.has_pieces(style)
		(_sliders.ruins as HSlider).set_value_no_signal(MDS25DBiome.ruins(style))
		(_sliders.haze as HSlider).set_value_no_signal(MDS25DBiome.haze(style))
		(_sliders.depth_back as HSlider).set_value_no_signal(style.depth_back)
		_color.color = MDS25DBiome.main_color(style)
		_haze_color.color = style.kit.haze_color
		for key: String in _switches:
			(_switches[key] as CheckBox).set_pressed_no_signal(bool(style.kit.get(key)))
	_fill = false
	pieces.refresh()
	_checks.text = "\n".join(notes())

## Tells what a click did; an empty line takes no room.
func _say(text: String) -> void:
	_said.text = text
	_said.visible = not text.is_empty()

## Brings the biome chosen into view.
func _show_chosen() -> void:
	for b: Button in _tiles.values():
		if b.button_pressed and _strip.is_inside_tree():
			_strip.ensure_control_visible(b)

## What to know about the room shown, a line each.
func notes() -> PackedStringArray:
	var out := PackedStringArray()
	var world := _world()
	if not world or _room.is_empty() or not _preview.room():
		return out
	var from := MDS25DBiomePlaces.shown_from(world, _room)
	if not from.is_empty() and KINDS.find(from.kind) < _scope.selected:
		out.append("This room shows %s biome, which wins over the one picked here." % ("its own" if from.kind == "room" else "its area's"))
	if not from.is_empty() and not MDS25DBiomePlaces.plays_3d(world):
		out.append("The game still shows this world flat. Tick Play in 3D to change that.")
	out.append_array(MDS25DRoomChecks.check(_preview.room(), _preview.shown_style, world, _room, _preview.shown_pieces))
	out.append_array(pieces.notes())
	return out

# --- What is changed ----------------------------------------------------------------------------------

## Gives the place picked the biome [param name] ("": takes its own away).
func choose(name: String) -> void:
	var world := _fresh_world()
	if not world:
		return
	var at := place()
	if name.is_empty():
		if MDS25DBiomePlaces.value(world, at) == null:
			refresh()
			return
		world.checkpoint()
		_commit("2.5D: no biome for %s" % _where(at), MDS25DBiomePlaces.put(world, at, null), world)
		_say("%s has no biome of its own now. Ctrl+Z puts it back." % _start(_where(at)))
	elif _give("2.5D: %s for %s" % [MDS25DBiome.TITLES[name], _where(at)], MDS25DBiome.make(name), world):
		_say("%s is the biome of %s. Ctrl+Z takes it back." % [MDS25DBiome.TITLES[name], _where(at)])

## Sets one control of the place's biome: density, ruins, haze, main_color, haze_color, depth_back or
## one of the kit's switches (such as ledges).
func set_control(key: String, v: Variant) -> void:
	if _fill:
		return
	_change("2.5D: %s" % key.replace("_", " "), func(style: MDS25DRoomStyle) -> bool:
		match key:
			"density":
				if is_equal_approx(MDS25DBiome.density(style), v):
					return false
				MDS25DBiome.set_density(style, v)
			"ruins":
				if is_equal_approx(MDS25DBiome.ruins(style), v):
					return false
				MDS25DBiome.set_ruins(style, v)
			"haze":
				if is_equal_approx(MDS25DBiome.haze(style), v):
					return false
				MDS25DBiome.set_haze(style, v)
			"main_color":
				if MDS25DBiome.main_color(style).is_equal_approx(v):
					return false
				MDS25DBiome.set_main_color(style, v)
			"depth_back":
				if is_equal_approx(style.depth_back, v):
					return false
				style.depth_back = v
			_:
				if style.kit.get(key) == v:
					return false
				style.kit.set(key, v)
		return true)

## Picks everything the biome picks at random again.
func shuffle() -> void:
	_change("2.5D: shuffle", func(style: MDS25DRoomStyle) -> bool:
		MDS25DBiome.shuffle(style)
		return true)

## Whether the game shows this world in 3D ([method MDS25DBiomePlaces.put_play_3d]).
func set_play_3d(on: bool) -> void:
	var world := _fresh_world()
	if not world:
		return
	world.checkpoint()
	_commit("2.5D: play in 3D", MDS25DBiomePlaces.put_play_3d(world, on), world)

static func _where(at: Dictionary) -> String:
	return "the whole world" if at.kind == "world" else "%s %s" % [at.kind, at.id]

static func _start(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)

## Changes a copy of the place's style with [param change] (which returns whether it did) and gives
## it to the place.
func _change(title: String, change: Callable) -> void:
	var world := _fresh_world()
	if not world:
		return
	var at := place()
	var style := MDS25DBiomePlaces.style_at(world, at)
	if not style or not style.kit:
		return
	var had := MDS25DBiomePlaces.own_style(world, at)
	var next := MDS25DBiome.copy(style)
	if not change.call(next):
		return
	if not _give(title, next, world):
		return
	_say("")
	if not had:
		_say("%s has a biome of its own now, made from the one it showed." % _start(_where(at)))
	elif not had.has_meta(MDS25DBiome.META):
		_say("The change went to a copy: %s stays as it is." % had.resource_path.get_file())

func _give(title: String, style: MDS25DRoomStyle, world: MDSWorld) -> bool:
	world.checkpoint()
	var step := MDS25DBiomePlaces.give(world, place(), style)
	if step.is_empty():
		world.discard_since_checkpoint()
		_say("The biome's file could not be saved.")
		return false
	_commit(title, step, world)
	return true

var _save := Callable() ## how to save the world last read (empty: its file is written)

## The world of the room shown, as it is now: the World panel's own copy, else read from its file, so
## nothing changed elsewhere since is written over.
func _fresh_world() -> MDSWorld:
	var world := _world()
	if not world or _room.is_empty():
		return null
	world = _open(world.path)
	if not world or not world.has_room(_room):
		_say("The room isn't in the world's file any more. Open the room again.")
		return null
	_preview.world = world
	return world

func _open(path: String) -> MDSWorld:
	var open: Dictionary = panel_world.call(path) if panel_world.is_valid() else {}
	_save = open.get("save", Callable())
	if not open.is_empty():
		return open.world
	return MDSWorld.load_world(path) if FileAccess.file_exists(path) else null

func _commit(title: String, step: Dictionary, world: MDSWorld) -> void:
	_store(world)
	if undo:
		undo.create_action(title)
		undo.add_do_method(self, &"_run", step, true)
		undo.add_undo_method(self, &"_run", step, false)
		undo.commit_action(false)
	_preview.request_rebuild()
	refresh()

func _store(world: MDSWorld) -> void:
	var err: Error = _save.call() if _save.is_valid() else MDSMcpHost.write_world_file(world)
	if err != OK:
		push_warning("MDS 2.5D: could not save %s (%s)." % [world.path, error_string(err)])

## Does [param step] again, or takes it back, whatever room is shown by now.
func _run(step: Dictionary, forward: bool) -> void:
	var world := _open(step.world)
	if not world:
		return
	world.checkpoint()
	var note := MDS25DBiomePlaces.run(world, step, forward)
	_store(world)
	if _world() and _world().path == step.world:
		_preview.world = world
	_say(note)
	_preview.request_rebuild()
	refresh()
