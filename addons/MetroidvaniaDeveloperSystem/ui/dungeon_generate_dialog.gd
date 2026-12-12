@tool
class_name MDSDungeonGenerateDialog
extends ConfirmationDialog
## The settings of a procedural dungeon ([MDSDungeonGenerator]) made from the panel (the Dungeon...
## buttons of Map tools and the Areas tab): style (Ori or Silksong), the area's name, the abilities
## found in it and those the player already has, how many rooms and the seed. It shows what the
## plan would hold (rooms, locks, loops, saves) before Generate lays it out beside the map of the
## world open in the panel, as one undo step.

## After Generate: the report of [method MDSDungeonGenerator.generate] ({ok, area, rooms, room_of,
## dropped, plan, check, attempts, issues}).
signal generated(report: Dictionary)

## The styles offered, in the order of the Style list: [preset name, label].
const STYLES := [["ori", "Ori: few large rooms, one route, an escape run"], ["silksong", "Silksong: many small rooms, loops, keys and levers"]]
## The abilities ticked when the dialog first opens (MDSDungeonGenerator's own list).
const DEFAULT_FOUND: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple"]

var world: MDSWorld
var layer := 0
## Top-left paint cell of the area.
var at := Vector2i.ZERO

var _world_label: Label
var _style: OptionButton
var _name: LineEdit
var _found: Dictionary = {} ## ability -> CheckBox "found here"
var _held: Dictionary = {} ## ability -> CheckBox "already has"
var _rooms: SpinBox
var _seed: SpinBox
var _start: CheckBox
var _info: Label
var _syncing := false

func _init() -> void:
	title = "Generate dungeon"
	ok_button_text = "Generate"
	dialog_hide_on_ok = false
	var content := VBoxContainer.new()
	content.add_child(MDSUi.hint("An area that plays like a metroidvania: a route split by locks (abilities, keys, levers), what opens each lock placed so the area can always be finished, saves, loops, shortcuts and a boss. It goes beside the map, as one undo step."))
	var grid := GridContainer.new()
	grid.columns = 2
	content.add_child(grid)
	grid.add_child(MDSUi.label("World"))
	_world_label = MDSUi.label("")
	_world_label.tooltip_text = "The world open in the panel. Pick another in the World list first to generate into it"
	grid.add_child(_world_label)
	grid.add_child(MDSUi.label("Style"))
	_style = OptionButton.new()
	for i in STYLES.size():
		_style.add_item(STYLES[i][1], i)
	_style.tooltip_text = "Ori: 8 to 12 rooms of 2 to 3 screens, one main route, a lock per segment, a boss and a one-way escape run. Silksong: 20 to 40 rooms of 1 to 2 screens, three routes, 4 to 8 loops, shortcuts, keys and levers as well as abilities, saves every few rooms"
	_style.item_selected.connect(func(_i: int) -> void: _changed())
	grid.add_child(_style)
	grid.add_child(MDSUi.label("Name"))
	var name_row := HBoxContainer.new()
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.tooltip_text = "The area's name. Its keys and levers are named after it"
	name_row.add_child(_name)
	var dice := MDSUi.button("Random", "Another name")
	dice.pressed.connect(func() -> void:
		var names := MDSAreaGenerator.new()
		names.seed_value = randi()
		_name.text = names.random_name(world))
	name_row.add_child(dice)
	grid.add_child(name_row)
	grid.add_child(MDSUi.label("Rooms"))
	_rooms = _spin(0, 60)
	_rooms.tooltip_text = "How many rooms. 0: the style's own range"
	grid.add_child(_rooms)
	grid.add_child(MDSUi.label("Seed"))
	var seed_row := HBoxContainer.new()
	_seed = _spin(0, 999999)
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.tooltip_text = "The same seed and settings make the same area"
	seed_row.add_child(_seed)
	var reroll := MDSUi.button("New", "Another layout")
	reroll.pressed.connect(func() -> void: _seed.value = randi() % 1000000)
	seed_row.add_child(reroll)
	grid.add_child(seed_row)
	content.add_child(MDSUi.hint("Abilities: those found here are handed out in this order, each opening a later lock. Those the player already has open nothing here."))
	var abilities := GridContainer.new()
	abilities.columns = 3
	content.add_child(abilities)
	abilities.add_child(MDSUi.label(""))
	abilities.add_child(MDSUi.label("Found here"))
	abilities.add_child(MDSUi.label("Already has"))
	for a: String in MDSTraversal.ABILITIES:
		abilities.add_child(MDSUi.label(a.capitalize()))
		var found := CheckBox.new()
		found.tooltip_text = "Found in this area, behind or before a lock"
		var held := CheckBox.new()
		held.tooltip_text = "The player has it on arriving"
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
	_start.text = "Start the game here if the world has no start room"
	_start.button_pressed = true
	content.add_child(_start)
	_info = MDSUi.hint("")
	_info.custom_minimum_size.x = 420
	content.add_child(_info)
	MDSUi.scroll_content(self, content)
	confirmed.connect(generate_now)

func _spin(lo: float, hi: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1
	s.value_changed.connect(func(_v: float) -> void: _changed())
	return s

## Opens the dialog for a dungeon at paint cell [param p_at] on [param p_layer] of [param p_world].
func open(p_world: MDSWorld, p_at: Vector2i, p_layer: int) -> void:
	setup(p_world, p_at, p_layer)
	MDSUi.popup_fitted(self, 560)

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
			_found[a].button_pressed = a in DEFAULT_FOUND
			_held[a].button_pressed = false
		_seed.value = randi() % 1000000
	if first or _name.text.strip_edges().is_empty() or world.has_area(_name.text.strip_edges()):
		var names := MDSAreaGenerator.new()
		names.seed_value = int(_seed.value)
		_name.text = names.random_name(world)
	_syncing = false
	_refresh()

## Picks the style by its preset name ("ori" or "silksong").
func set_style(preset: String) -> void:
	for i in STYLES.size():
		if STYLES[i][0] == preset:
			_style.select(i)
	_changed()

func get_style() -> String:
	return STYLES[maxi(0, _style.selected)][0]

func set_area_name(text: String) -> void:
	_name.text = text

func get_area_name() -> String:
	return _name.text.strip_edges()

## Ticks the abilities found here (in [constant MDSTraversal.ABILITIES] order) and those already had.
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

## The text under the settings: what the plan holds, or why it can't be made.
func get_info() -> String:
	return _info.text

## A generator set up as the dialog says.
func make_generator() -> MDSDungeonGenerator:
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.preset(get_style())
	var found := PackedStringArray()
	var held := PackedStringArray()
	for a: String in MDSTraversal.ABILITIES:
		if _found[a].button_pressed:
			found.append(a)
		elif _held[a].button_pressed:
			held.append(a)
	gen.abilities = found
	gen.held = held
	gen.seed_value = int(_seed.value)
	gen.room_count = int(_rooms.value)
	gen.layer = layer
	gen.set_start = _start.button_pressed
	return gen

func _changed() -> void:
	if _syncing or not world:
		return
	_refresh()

func _refresh() -> void:
	var gen := make_generator()
	var planner := MDSProgressionGenerator.new()
	planner.profile = gen.profile
	planner.abilities = gen.abilities
	planner.held = gen.held
	planner.seed_value = gen.seed_value
	planner.room_count = gen.room_count
	planner.prefix = MDSDungeonGenerator.key_prefix(get_area_name())
	var plan := planner.generate()
	var report := plan.check()
	var locks: Array = plan.meta.get("locks", [])
	var saves := 0
	for id in plan.get_node_ids():
		if plan.get_node(id).kind == "save":
			saves += 1
	var names: Array[String] = []
	for r: String in locks:
		names.append(MDSDungeonGenerator.requirement_label(r))
	_info.text = "Plan: %d rooms before corridors, locks in order: %s; %d loop(s), %d save room(s)%s. %s" % [plan.get_node_ids().size(),
		", ".join(names) if not names.is_empty() else "none",
		plan.loop_count(), saves, ", a boss" if gen.profile.boss else "",
		"It can be finished." if report.ok else "It can't be finished: try another seed or more abilities."]
	get_ok_button().disabled = not report.ok

## Makes the dungeon now (what Generate does). Returns the generator's report ({} without a world).
func generate_now() -> Dictionary:
	if not world:
		return {}
	var name := get_area_name()
	if name.is_empty() or world.has_area(name):
		var names := MDSAreaGenerator.new()
		names.seed_value = int(_seed.value)
		name = names.random_name(world)
		_name.text = name
	var report := make_generator().generate(world, name, at)
	if not report.ok:
		_info.text = "Could not lay it out: %s Try another seed, fewer rooms or the other style." % " ".join(report.issues)
		return report
	hide()
	generated.emit(report)
	return report
