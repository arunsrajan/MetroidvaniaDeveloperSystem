@tool
class_name MDSMenuThemeDialog
extends AcceptDialog
## Menu themes (the World panel's Scenes menu): the looks a game's menus, health bar, dialogue and
## everything else it shows a player can have ([MDSMenuTheme]), five for 2D games and five for 2.5D ones, and the developer's own. The one used
## in the game is the world's setting; players see that one and can't change it. A template is
## never changed: a copy of it, in [constant MDSMenuTheme.OWN_DIR], can be, with the panel on the
## right, and every change shows at once.

## A theme was picked for the game ([param path]), or none ("").
signal theme_used(path: String)

const GAME_SIZE := Vector2i(1152, 648)
## The panel's pages: [title, the resource's groups].
# l10n: text
const PAGES: PackedStringArray = ["Colors", "Type", "Frames", "Surface", "In the game", "Map", "Inventory"]

var world: MDSWorld
var path := "" ## the theme shown
var shown: MDSMenuTheme
var _list: VBoxContainer
var _cards: Dictionary = {} ## path -> Button
var _view: SubViewport
var _preview: MDSMenuPreview
var _map_tab: Button
var _items_tab: Button
var _game_tab: Button
var _name: Label
var _about: Label
var _use: Button
var _none: Button
var _copy: Button
var _undo_button: Button
var _designer: TabContainer
var _locked: VBoxContainer
var _title_edit: LineEdit
var _suits_edit: LineEdit
var _undo: Array = [] ## [[property, value before], ...]
var _fields: Dictionary = {} ## property -> a Callable that shows its value
var _filling := false
var _dirty := false
var _thumbs: Array[String] = []
var _busy := false

func _init() -> void:
	title = "Menu themes: health bar, dialogue, map, inventory"
	ok_button_text = "Close"
	var k := MDSUi.editor_scale()
	var all := HBoxContainer.new()
	all.custom_minimum_size = Vector2(1220, 600) * k
	all.add_theme_constant_override(&"separation", int(12 * k))
	add_child(all)
	# The gallery.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(238, 0) * k
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	# The preview.
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_child(middle)
	var top := HBoxContainer.new()
	middle.add_child(top)
	_name = MDSUi.title("", 18)
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_name)
	var group := ButtonGroup.new()
	_map_tab = _toggle(top, "Map", group, func() -> void: _preview.show_tab(MDSPauseMenu.Tab.MAP))
	_items_tab = _toggle(top, "Inventory", group, func() -> void: _preview.show_tab(MDSPauseMenu.Tab.INVENTORY))
	_game_tab = _toggle(top, "In the game", group, func() -> void: _preview.show_game())
	_map_tab.button_pressed = true
	var frame := AspectRatioContainer.new()
	frame.ratio = float(GAME_SIZE.x) / GAME_SIZE.y
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(frame)
	var box := SubViewportContainer.new()
	box.stretch = true
	frame.add_child(box)
	_view = SubViewport.new()
	_view.size_2d_override = GAME_SIZE
	_view.size_2d_override_stretch = true
	_view.msaa_2d = Viewport.MSAA_4X
	box.add_child(_view)
	_preview = MDSMenuPreview.new()
	_view.add_child(_preview)
	_about = MDSUi.hint("")
	_about.custom_minimum_size = Vector2(420, 0) * k
	middle.add_child(_about)
	var row := HBoxContainer.new()
	middle.add_child(row)
	_use = MDSUi.button("Use in this game", "The game's menus, health bar, dialogue and other screens get this look. Players see it and can't change it")
	_use.pressed.connect(func() -> void: use(path))
	row.add_child(_use)
	_copy = MDSUi.button("Copy it to design my own", "Makes a theme of your own from this one, in res://menu_themes, to change on the right")
	_copy.pressed.connect(func() -> void: make_copy())
	row.add_child(_copy)
	_none = MDSUi.button("Use no theme", "The game keeps the kit's own dark and gold menus")
	_none.pressed.connect(func() -> void: use(""))
	row.add_child(_none)
	# The designer.
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(330, 0) * k
	all.add_child(side)
	_locked = VBoxContainer.new()
	_locked.add_child(MDSUi.title("Design your own"))
	var how := MDSUi.hint("The templates stay as they are. Copy the one nearest to what you want, then change its colors, type, frames, bars, map and inventory here, and see each change at once.")
	how.custom_minimum_size = Vector2(320, 0) * k
	_locked.add_child(how)
	side.add_child(_locked)
	_designer = TabContainer.new()
	_designer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_designer)
	_undo_button = MDSUi.button("Undo the last change", "Puts back what the last change on this theme was before")
	_undo_button.pressed.connect(undo)
	side.add_child(_undo_button)
	_build_designer()
	visibility_changed.connect(func() -> void:
		_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if visible else SubViewport.UPDATE_DISABLED
		if not visible:
			save())

func _toggle(parent: Node, words: String, group: ButtonGroup, on: Callable) -> Button:
	var b := Button.new()
	b.text = words # l10n: skip
	b.toggle_mode = true
	b.button_group = group
	b.pressed.connect(on)
	parent.add_child(b)
	return b

# --- Opening --------------------------------------------------------------------------------------

## Opens it for [param p_world], on the theme its game has.
func edit(p_world: MDSWorld) -> void:
	setup(p_world)
	MDSUi.popup_fitted(self, 1260)

## What [method edit] does but showing it (also for tests).
func setup(p_world: MDSWorld) -> void:
	world = p_world
	_preview.show_world(world)
	fill_list()
	var used := get_used()
	select(used if _cards.has(used) else _first())

func _first() -> String:
	# A 2.5D game's gallery opens on the 2.5D ones.
	for p in MDSMenuTheme.templates():
		var t := MDSMenuTheme.load_from(p)
		if t and (t.made_for == MDSMenuTheme.MadeFor.GAMES_25D) == is_25d():
			return p
	return MDSMenuTheme.templates()[0]

## Whether the world's game is shown in 2.5D.
func is_25d() -> bool:
	return world != null and bool(world.get_setting("view_25d", false))

## The theme the world's game has ("": none).
func get_used() -> String:
	return str(world.get_setting(MDSMenuTheme.SETTING, "")) if world else ""

## The gallery: the kind of the world's game first, then the other, then the developer's own.
func fill_list() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_cards.clear()
	_thumbs.clear()
	var own := MDSMenuTheme.own()
	if not own.is_empty():
		_heading("Your themes")
		for p in own:
			_card(p)
	var kinds := [MDSMenuTheme.MadeFor.GAMES_2D, MDSMenuTheme.MadeFor.GAMES_25D]
	if is_25d():
		kinds.reverse()
	for kind: int in kinds:
		var of_kind: PackedStringArray = []
		for p in MDSMenuTheme.templates():
			var t := MDSMenuTheme.load_from(p)
			if t and t.made_for == kind:
				of_kind.append(p)
		if of_kind.is_empty():
			continue
		_heading("For 2D games" if kind == MDSMenuTheme.MadeFor.GAMES_2D else "For 2.5D games")
		for p in of_kind:
			_card(p)
	_mark_used()
	_draw_thumbs()

func _heading(words: String) -> void:
	_list.add_child(MDSUi.title(words)) # l10n: skip

func _card(p: String) -> void:
	var t := MDSMenuTheme.load_from(p)
	if not t:
		return
	var b := Button.new()
	b.toggle_mode = true
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = t.title
	b.tooltip_text = t.suits
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	for state in [&"icon_pressed_color", &"icon_hover_color", &"icon_hover_pressed_color", &"icon_focus_color"]:
		b.add_theme_color_override(state, Color.WHITE)
	b.custom_minimum_size = Vector2(220, 150) * MDSUi.editor_scale()
	b.pressed.connect(func() -> void: select(p))
	_list.add_child(b)
	_cards[p] = b
	_thumbs.append(p)

## Draws the gallery's pictures one after the other, in a viewport of their own.
func _draw_thumbs() -> void:
	if _busy or DisplayServer.get_name() == "headless":
		return
	_busy = true
	var v := SubViewport.new()
	v.size = Vector2i(384, 216)
	v.size_2d_override = GAME_SIZE
	v.size_2d_override_stretch = true
	v.msaa_2d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var p := MDSMenuPreview.new()
	v.add_child(p)
	p.show_world(null)
	for i in 4:
		if is_inside_tree():
			await get_tree().process_frame
	while not _thumbs.is_empty() and is_inside_tree():
		var at: String = _thumbs.pop_front()
		if not _cards.has(at):
			continue
		p.show_theme(MDSMenuTheme.load_from(at))
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if _cards.has(at):
			(_cards[at] as Button).icon = ImageTexture.create_from_image(v.get_texture().get_image())
	v.queue_free()
	_busy = false

func _mark_used() -> void:
	var used := get_used()
	for p: String in _cards:
		var t := MDSMenuTheme.load_from(p)
		(_cards[p] as Button).text = ("✓ " if p == used else "") + t.title

## Shows theme [param p].
func select(p: String) -> void:
	save()
	path = p
	shown = MDSMenuTheme.load_from(p)
	_undo.clear()
	for c: String in _cards:
		(_cards[c] as Button).set_pressed_no_signal(c == p)
	if not shown:
		return
	_preview.show_theme(shown)
	_show_state()

## Whether the theme shown is one of the developer's own, to be changed here.
func is_own() -> bool:
	return path.begins_with(MDSMenuTheme.OWN_DIR + "/")

func _show_state() -> void:
	_name.text = shown.title
	var used := get_used()
	_use.disabled = world == null or path == used
	_none.disabled = world == null or used.is_empty()
	_designer.visible = is_own()
	_undo_button.visible = is_own()
	_undo_button.disabled = _undo.is_empty()
	_locked.visible = not is_own()
	var state := ""
	if path == used:
		state = "This game has it. Players see only this one."
	elif used.is_empty():
		state = "This game has no menu theme yet: its menus are dark and gold."
	else:
		var other := MDSMenuTheme.load_from(used)
		state = MDSL10n.tf("This game has %s.", other.title if other else used.get_file())
	_about.text = "%s\n%s" % [MDSL10n.t(shown.suits), MDSL10n.t(state)]
	if is_own():
		_fill_designer()

# --- Picking and making -----------------------------------------------------------------------------

## Gives the world's game theme [param p] ("": none), as one step to undo.
func use(p: String) -> void:
	if not world or p == get_used():
		return
	save()
	world.checkpoint()
	world.set_setting(MDSMenuTheme.SETTING, p)
	_mark_used()
	_show_state()
	theme_used.emit(p)

## Makes a theme of the developer's own from the one shown, and shows it. Returns its path.
func make_copy(as_title := "") -> String:
	if not shown:
		return ""
	DirAccess.make_dir_recursive_absolute(MDSMenuTheme.OWN_DIR)
	var copy := shown.copied(as_title)
	var p := copy.free_path()
	var err := ResourceSaver.save(copy, p)
	if err != OK:
		_about.text = MDSL10n.tf("Could not save %s.", p)
		return ""
	copy.take_over_path(p)
	_scan(p)
	fill_list()
	select(p)
	return p

func _scan(p: String) -> void:
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(p)

## Saves the changes made here.
func save() -> void:
	if _dirty and shown and is_own():
		_dirty = false
		ResourceSaver.save(shown, path)
		_scan(path)
		_thumbs.append(path)
		_draw_thumbs()

# --- The designer -----------------------------------------------------------------------------------

## Sets [param property] of the theme shown and shows it at once.
func change(property: StringName, value: Variant) -> void:
	if _filling or not is_own() or shown.get(property) == value:
		return
	if _undo.is_empty() or _undo[-1][0] != property or Time.get_ticks_msec() - int(_undo[-1][2]) > 700:
		_undo.append([property, shown.get(property), Time.get_ticks_msec()])
	else:
		_undo[-1][2] = Time.get_ticks_msec() # one drag of a slider is one change
	_apply(property, value)

func _apply(property: StringName, value: Variant) -> void:
	shown.set(property, value)
	shown.emit_changed()
	_dirty = true
	_preview.show_theme(shown)
	if property == &"title":
		_name.text = shown.title
		_mark_used()
	_undo_button.disabled = _undo.is_empty()

## Puts back what the last change was before.
func undo() -> void:
	if _undo.is_empty():
		return
	var last: Array = _undo.pop_back()
	_apply(last[0], last[1])
	_fill_designer()

func _build_designer() -> void:
	var pages: Dictionary = {}
	for name in PAGES:
		var scroll := ScrollContainer.new()
		scroll.name = name
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(grid)
		_designer.add_child(scroll)
		pages[name] = grid
	var type_page: GridContainer = pages["Type"]
	for property in [&"title", &"suits"]:
		_text_field(type_page, property)
	var group := ""
	for p in MDSMenuTheme.new().get_property_list():
		if p.usage & PROPERTY_USAGE_GROUP:
			group = p.name
		elif p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE and pages.has(group):
			_field(pages[group], p)

func _label_for(grid: GridContainer, property: StringName) -> void:
	var l := MDSUi.label(String(property).capitalize())
	grid.add_child(l)

func _text_field(grid: GridContainer, property: StringName) -> void:
	_label_for(grid, property)
	var e := LineEdit.new()
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.text_changed.connect(func(t: String) -> void: change(property, t))
	grid.add_child(e)
	_fields[property] = func() -> void:
		if e.text != str(shown.get(property)):
			e.text = str(shown.get(property)) # l10n: skip

func _field(grid: GridContainer, p: Dictionary) -> void:
	var property := StringName(p.name)
	_label_for(grid, property)
	match int(p.type):
		TYPE_COLOR:
			var c := ColorPickerButton.new()
			c.custom_minimum_size = Vector2(120, 26) * MDSUi.editor_scale()
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			c.color_changed.connect(func(to: Color) -> void: change(property, to))
			grid.add_child(c)
			_fields[property] = func() -> void: c.color = shown.get(property)
		TYPE_BOOL:
			var b := CheckBox.new()
			b.text = "On"
			b.toggled.connect(func(on: bool) -> void: change(property, on))
			grid.add_child(b)
			_fields[property] = func() -> void: b.set_pressed_no_signal(shown.get(property))
		TYPE_VECTOR2:
			var row := HBoxContainer.new()
			var boxes: Array[SpinBox] = []
			for axis in 2:
				var s := SpinBox.new()
				s.min_value = 48
				s.max_value = 260
				s.step = 2
				boxes.append(s)
				row.add_child(s)
			for s in boxes:
				s.value_changed.connect(func(_v: float) -> void: change(property, Vector2(boxes[0].value, boxes[1].value)))
			grid.add_child(row)
			_fields[property] = func() -> void:
				var v: Vector2 = shown.get(property)
				boxes[0].set_value_no_signal(v.x)
				boxes[1].set_value_no_signal(v.y)
		TYPE_OBJECT:
			_font_field(grid, property)
		_:
			if p.hint == PROPERTY_HINT_ENUM:
				var o := OptionButton.new()
				o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				for part in str(p.hint_string).split(","):
					o.add_item(part.get_slice(":", 0).capitalize(), int(part.get_slice(":", 1)))
				o.item_selected.connect(func(i: int) -> void: change(property, o.get_item_id(i)))
				grid.add_child(o)
				_fields[property] = func() -> void: o.select(o.get_item_index(int(shown.get(property))))
				return
			var range_parts := str(p.hint_string).split(",")
			var row := HBoxContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var slider := HSlider.new()
			slider.min_value = float(range_parts[0]) if range_parts.size() > 1 else 0.0
			slider.max_value = float(range_parts[1]) if range_parts.size() > 1 else 100.0
			slider.step = 1.0 if p.type == TYPE_INT or slider.max_value >= 10.0 else 0.01
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var value := MDSUi.label("")
			value.custom_minimum_size = Vector2(38, 0) * MDSUi.editor_scale()
			slider.value_changed.connect(func(v: float) -> void:
				value.text = str(snappedf(v, slider.step)) # l10n: skip
				change(property, int(v) if p.type == TYPE_INT else v))
			row.add_child(slider)
			row.add_child(value)
			grid.add_child(row)
			_fields[property] = func() -> void:
				slider.set_value_no_signal(float(shown.get(property)))
				value.text = str(snappedf(float(shown.get(property)), slider.step)) # l10n: skip

func _font_field(grid: GridContainer, property: StringName) -> void:
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.fit_to_longest_item = false
	o.clip_text = true
	o.item_selected.connect(func(i: int) -> void:
		var f := str(o.get_item_metadata(i))
		change(property, load(f) if not f.is_empty() else null))
	grid.add_child(o)
	_fields[property] = func() -> void:
		var now := shown.get(property) as Font
		o.clear()
		o.add_item("The project's font")
		o.set_item_metadata(0, "")
		for f in find_fonts():
			o.add_item(f.get_file().get_basename().capitalize())
			o.set_item_metadata(o.item_count - 1, f)
			if now and now.resource_path == f:
				o.select(o.item_count - 1)

## The fonts to pick from: the themes' own, then the project's.
static func find_fonts() -> PackedStringArray:
	var out := PackedStringArray()
	for dir in MDSMenuTheme.TEMPLATE_DIRS:
		var fonts := dir.path_join("fonts") if dir.ends_with("menu_themes") else dir.get_base_dir().path_join("fonts")
		_fonts_in(fonts, out, 0)
	for d in DirAccess.get_directories_at("res://"):
		if not d.begins_with(".") and d != "addons":
			_fonts_in("res://" + d, out, 5)
	return out

static func _fonts_in(dir: String, out: PackedStringArray, deep: int) -> void:
	if not DirAccess.dir_exists_absolute(dir) or out.size() > 200:
		return
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() in ["ttf", "otf", "woff", "woff2", "fnt"]:
			out.append(dir.path_join(f))
	if deep > 0:
		for d in DirAccess.get_directories_at(dir):
			_fonts_in(dir.path_join(d), out, deep - 1)

func _fill_designer() -> void:
	_filling = true
	for property: StringName in _fields:
		(_fields[property] as Callable).call()
	_filling = false
	_undo_button.disabled = _undo.is_empty()
