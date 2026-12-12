@tool
class_name MDSWorldGenerateDialog
extends ConfirmationDialog
## The settings of several connected areas generated at once ([MDSWorldGenerator]), made from the
## panel (the World... buttons beside Dungeon...): how many areas, the style and name of each, the
## abilities handed out across the world and those the player starts with, the rooms in each area
## and the seed. It shows which area hands out what and which door opens each area, before Generate
## lays the areas out beside the map of the world open in the panel, as one undo step.

## After Generate: the report of [method MDSWorldGenerator.generate] ({ok, areas, rooms, start,
## check, doors, attempts, issues}), with [code]make_scenes[/code].
signal generated(report: Dictionary)

const MAX_AREAS := 6

var world: MDSWorld
var layer := 0
## The paint cell the first area's box starts at.
var at := Vector2i.ZERO

var _world_label: Label
var _count: SpinBox
var _rooms: SpinBox
var _seed: SpinBox
var _found: Dictionary = {} ## ability -> CheckBox "handed out"
var _held: Dictionary = {} ## ability -> CheckBox "already has"
var _area_rows: VBoxContainer
var _names: Array[LineEdit] = []
var _styles: Array[OptionButton] = []
var _start: CheckBox
var _scenes: CheckBox
var _info: Label
var _syncing := false

func _init() -> void:
	title = "Generate world"
	ok_button_text = "Generate"
	dialog_hide_on_ok = false
	var content := VBoxContainer.new()
	content.add_child(MDSUi.hint("Several areas joined into one world. The abilities are shared out between the areas in order, each area opens off an earlier one through a door that needs the last ability the area before it hands out, and the whole world is played through to check it can be finished. It goes beside the map, as one undo step."))
	var grid := GridContainer.new()
	grid.columns = 2
	content.add_child(grid)
	grid.add_child(MDSUi.label("World"))
	_world_label = MDSUi.label("")
	_world_label.tooltip_text = "The world open in the panel. Pick another in the World list first to generate into it"
	grid.add_child(_world_label)
	grid.add_child(MDSUi.label("Areas"))
	_count = _spin(2, MAX_AREAS)
	_count.value = 3
	_count.tooltip_text = "How many areas the world has"
	grid.add_child(_count)
	grid.add_child(MDSUi.label("Rooms per area"))
	_rooms = _spin(0, 60)
	_rooms.tooltip_text = "How many rooms in each area. 0: each style's own range"
	grid.add_child(_rooms)
	grid.add_child(MDSUi.label("Seed"))
	var seed_row := HBoxContainer.new()
	_seed = _spin(0, 999999)
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.tooltip_text = "The same seed and settings make the same world"
	seed_row.add_child(_seed)
	var reroll := MDSUi.button("New", "Another world")
	reroll.pressed.connect(func() -> void: _seed.value = randi() % 1000000)
	seed_row.add_child(reroll)
	grid.add_child(seed_row)
	content.add_child(MDSUi.hint("Each area's style and name. An empty name gets a random one."))
	_area_rows = VBoxContainer.new()
	content.add_child(_area_rows)
	content.add_child(MDSUi.hint("Abilities: those handed out are shared out between the areas in this order. Those the player already has open nothing."))
	var abilities := GridContainer.new()
	abilities.columns = 3
	content.add_child(abilities)
	abilities.add_child(MDSUi.label(""))
	abilities.add_child(MDSUi.label("Handed out"))
	abilities.add_child(MDSUi.label("Already has"))
	for a: String in MDSTraversal.ABILITIES:
		abilities.add_child(MDSUi.label(a.capitalize()))
		var found := CheckBox.new()
		found.tooltip_text = "Found somewhere in the world"
		var held := CheckBox.new()
		held.tooltip_text = "The player has it from the start"
		found.toggled.connect(func(on: bool) -> void:
			if on and held.button_pressed:
				held.set_pressed_no_signal(false)
			_changed())
		held.toggled.connect(func(on: bool) -> void:
			if on and found.button_pressed:
				found.set_pressed_no_signal(false)
			_changed())
		abilities.add_child(found)
		abilities.add_child(held)
		_found[a] = found
		_held[a] = held
	_start = CheckBox.new()
	_start.text = "Start the game in the first area if the world has no start room"
	_start.button_pressed = true
	content.add_child(_start)
	_scenes = CheckBox.new()
	_scenes.text = "Create room scenes: a cave in each room, with its bench, pickups, levers, boss arena and door barriers"
	_scenes.tooltip_text = "After the map rooms are written, each gets a scene in the scene folder, a cave painted with each area's style, and the objects its place in the plan calls for. Then every room is checked, as the Issues tab's Geometry check does. Scenes can't be taken back with Ctrl+Z."
	content.add_child(_scenes)
	_info = MDSUi.hint("")
	_info.custom_minimum_size.x = 420 * MDSUi.editor_scale()
	content.add_child(_info)
	_rebuild_rows()
	MDSUi.scroll_content(self, content)
	confirmed.connect(generate_now)

func _spin(lo: float, hi: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value_changed.connect(func(_v: float) -> void: _changed())
	return s

## Opens the dialog for a world starting at paint cell [param p_at] on [param p_layer] of [param p_world].
func open(p_world: MDSWorld, p_at: Vector2i, p_layer: int) -> void:
	setup(p_world, p_at, p_layer)
	MDSUi.popup_fitted(self, 620)

## What [method open] does but showing it: fills the fields for [param p_world] (also for tests).
func setup(p_world: MDSWorld, p_at: Vector2i, p_layer: int) -> void:
	var first := world == null
	world = p_world
	at = p_at
	layer = p_layer
	_syncing = true
	_world_label.text = world.path.get_file() if not world.path.is_empty() else "(not saved yet)"
	if first:
		for a: String in _found:
			_found[a].button_pressed = a in MDSDungeonGenerateDialog.DEFAULT_FOUND
			_held[a].button_pressed = false
		_seed.value = randi() % 1000000
	_syncing = false
	_refresh()

func set_area_count(count: int) -> void:
	_count.value = count

func get_area_count() -> int:
	return int(_count.value)

## Picks area [param index]'s style by its preset name ("flowing" or "interlocked").
func set_area_style(index: int, preset: String) -> void:
	if index >= _styles.size():
		return
	var style := MDSStyleProfile.preset(preset).style_name
	for i in MDSDungeonGenerateDialog.STYLES.size():
		if MDSDungeonGenerateDialog.STYLES[i][0] == style:
			_styles[index].select(i)
	_changed()

func get_area_style(index: int) -> String:
	return MDSDungeonGenerateDialog.STYLES[maxi(0, _styles[index].selected)][0]

func set_area_name(index: int, text: String) -> void:
	if index < _names.size():
		_names[index].text = text

## Ticks the abilities handed out (in [constant MDSTraversal.ABILITIES] order) and those already had.
func set_abilities(found: Array, held: Array = []) -> void:
	_syncing = true
	for a: String in _found:
		_found[a].button_pressed = a in found and not a in held
		_held[a].button_pressed = a in held
	_syncing = false
	_changed()

func set_seed(value: int) -> void:
	_seed.value = value

func set_room_count(value: int) -> void:
	_rooms.value = value

## Whether Generate also makes the rooms' scenes ([MDSGeneratedScenes]); the report says it as
## [code]make_scenes[/code].
func set_make_scenes(on: bool) -> void:
	_scenes.button_pressed = on

func get_make_scenes() -> bool:
	return _scenes.button_pressed

## The text under the settings: which area hands out what, or why the world couldn't be made.
func get_info() -> String:
	return _info.text

## A generator set up as the dialog says.
func make_generator() -> MDSWorldGenerator:
	var gen := MDSWorldGenerator.new()
	gen.area_count = get_area_count()
	var found := PackedStringArray()
	var held := PackedStringArray()
	for a: String in MDSTraversal.ABILITIES:
		if _found[a].button_pressed:
			found.append(a)
		elif _held[a].button_pressed:
			held.append(a)
	gen.abilities = found
	gen.held = held
	var styles: Array = []
	var names := PackedStringArray()
	for i in gen.area_count:
		styles.append(get_area_style(i))
		names.append(_names[i].text.strip_edges())
	gen.styles = styles
	gen.names = names
	gen.seed_value = int(_seed.value)
	gen.room_count = int(_rooms.value)
	gen.layer = layer
	gen.set_start = _start.button_pressed
	return gen

func _changed() -> void:
	if _syncing:
		return
	if _styles.size() != get_area_count():
		_rebuild_rows()
	_refresh()

func _rebuild_rows() -> void:
	var count := get_area_count()
	while _styles.size() < count:
		var i := _styles.size()
		var row := HBoxContainer.new()
		row.add_child(MDSUi.label("Area %d" % (i + 1)))
		var style := OptionButton.new()
		for k in MDSDungeonGenerateDialog.STYLES.size():
			style.add_item(MDSDungeonGenerateDialog.STYLES[k][1], k)
		style.select(i % 2)
		style.tooltip_text = "Flowing: a few large rooms and one route. Interlocked: many small rooms, loops, keys and levers"
		style.item_selected.connect(func(_k: int) -> void: _changed())
		row.add_child(style)
		var name := LineEdit.new()
		name.placeholder_text = "Random name"
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.tooltip_text = "The area's name. Its keys and levers are named after it"
		row.add_child(name)
		_area_rows.add_child(row)
		_styles.append(style)
		_names.append(name)
	while _styles.size() > count:
		_area_rows.get_child(_area_rows.get_child_count() - 1).free()
		_styles.pop_back()
		_names.pop_back()

func _refresh() -> void:
	if not world:
		return
	var lines: PackedStringArray = []
	for e: Dictionary in make_generator().make_plan():
		var what := ", ".join(Array(e.found).map(func(a: String) -> String: return a.capitalize())) if not e.found.is_empty() else "keys and levers only"
		var line := "%d. %s, hands out %s" % [e.index + 1, str(e.style).capitalize(), what]
		if e.index > 0:
			line += "; opens off area %d" % (e.parent + 1)
			if not e.requires.is_empty():
				line += " behind a door that needs %s" % str(e.requires[0]).capitalize()
		lines.append(line + ".")
	_info.text = "\n".join(lines)

func generate_now() -> Dictionary:
	if not world:
		return {}
	var report := make_generator().generate(world, at)
	if not report.ok:
		_info.text = "Could not make the world: %s Try another seed, fewer areas or fewer rooms." % " ".join(report.issues)
		return report
	report["make_scenes"] = _scenes.button_pressed
	hide()
	generated.emit(report)
	return report
