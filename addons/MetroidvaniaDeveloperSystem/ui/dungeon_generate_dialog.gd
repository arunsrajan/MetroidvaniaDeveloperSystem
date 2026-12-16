@tool
class_name MDSDungeonGenerateDialog
extends ConfirmationDialog
## The settings of a procedural dungeon ([MDSDungeonGenerator]) made from the panel (the Dungeon...
## buttons of Map tools and the Areas tab): style (Flowing or Interlocked), the area's name and
## color, the abilities found in it and those the player already has, how many rooms and the
## seed. It shows what the plan would hold (rooms, locks, loops, saves), a preview of the rooms it
## would lay out and the plan's graph, before Generate lays the rooms out beside the map of the
## world open in the panel, as one undo step.

## After Generate: the report of [method MDSDungeonGenerator.generate] ({ok, area, rooms, room_of,
## dropped, plan, check, attempts, issues}).
signal generated(report: Dictionary)

## The styles offered, in the order of the Style list: [preset name, label].
const STYLES := [["flowing", "Flowing: few large rooms, one route, an escape run"], ["interlocked", "Interlocked: many small rooms, loops, keys and levers"], ["screens", "Screens: rooms of whole screens, walled and filled"], ["hybrid", "Hybrid: whole screens of blocks and shafts, in the area's tiles"]]
## Preview colors by plan node kind (room fills); see [MDSPlanViews].
const KIND_COLORS := MDSPlanViews.KIND_COLORS
## Preview colors of doors: open, locked, one way.
const DOOR_OPEN := MDSPlanViews.DOOR_OPEN
const DOOR_LOCKED := MDSPlanViews.DOOR_LOCKED
const DOOR_ONE_WAY := MDSPlanViews.DOOR_ONE_WAY
## The abilities ticked when the dialog first opens (MDSDungeonGenerator's own list).
const DEFAULT_FOUND: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple"]

var world: MDSWorld
var layer := 0
## Top-left paint cell of the area.
var at := Vector2i.ZERO

var _world_label: Label
var _style: OptionButton
var _name: LineEdit
var _color: ColorPickerButton
var _passage_label: Label
var _passage_row: HBoxContainer
var _rock: ColorPickerButton ## the rock's color (passages: the Screens style)
var _tiles: Dictionary = {} ## the area's Tiles (see MDSRoomLooks)
var _tiles_button: Button
var _tiles_dialog: MDSAreaTilesDialog
var _back: ColorPickerButton ## the open space's color (passages)
var _found: Dictionary = {} ## ability -> CheckBox "found here"
var _held: Dictionary = {} ## ability -> CheckBox "already has"
var _rooms: SpinBox
var _seed: SpinBox
var _start: CheckBox
var _scenes: CheckBox
var _info: Label
var _plan_text := ""
var _plan_ok := false
var _preview_box: Control
var _views: TabContainer
var _graph_box: Control
var _plan: MDSProgressionGraph
var _preview: Dictionary = {}
var _preview_timer: Timer
var _preview_job := 0 ## bumped by each new preview; a finished layout for an older one is dropped
var _preview_tasks: Array[int] = [] ## WorkerThreadPool tasks still laying out a preview
var _syncing := false

func _init() -> void:
	title = "Generate dungeon"
	ok_button_text = "Generate"
	dialog_hide_on_ok = false
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", int(16 * MDSUi.editor_scale()))
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(content)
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
	_style.tooltip_text = "Flowing: 8 to 12 rooms of 2 to 3 screens, one main route for fast movement, a lock per segment, a boss and a one-way escape run. Interlocked: 20 to 40 rooms of 1 to 2 screens, three routes, 4 to 8 loops, shortcuts, keys and levers as well as abilities, saves every few rooms. Screens: 12 to 20 rooms, each a rectangle of 1 to 3 screens across and 1 to 3 down, walled all round and filled edge to edge, its openings lined up with the screen grid. Hybrid: as Screens, each room built from halls and bands of blocks and shafts of random number, width and place (Dead Cells' hybrid approach), painted in the area's tiles"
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
	grid.add_child(MDSUi.label("Color"))
	_color = ColorPickerButton.new()
	_color.edit_alpha = false
	_color.custom_minimum_size = Vector2(60, 24) * MDSUi.editor_scale()
	_color.tooltip_text = "The area's color on the map. It starts on a color far from your other areas"
	_color.color_changed.connect(func(_c: Color) -> void:
		_preview_box.queue_redraw()
		_graph_box.queue_redraw())
	grid.add_child(_color)
	_passage_label = MDSUi.label("Rock, space")
	grid.add_child(_passage_label)
	_passage_row = HBoxContainer.new()
	_rock = ColorPickerButton.new()
	_rock.color = MDSScreenRooms.ROCK_COLOR
	_rock.tooltip_text = "The color of the area's rock: the solid mass around its passages"
	_back = ColorPickerButton.new()
	_back.color = MDSScreenRooms.BACK_COLOR
	_back.tooltip_text = "The color of the area's open space: behind the passages the player moves through"
	for b: ColorPickerButton in [_rock, _back]:
		b.edit_alpha = false
		b.custom_minimum_size = Vector2(60, 24) * MDSUi.editor_scale()
		_passage_row.add_child(b)
	grid.add_child(_passage_row)
	grid.add_child(MDSUi.label("Tiles"))
	_tiles_button = MDSUi.button("World's tiles", "The tileset and the looks the area's rooms are painted in, one picked for each room, an accent and a frame")
	_tiles_button.pressed.connect(edit_tiles)
	grid.add_child(_tiles_button)
	_tiles_dialog = MDSAreaTilesDialog.new()
	_tiles_dialog.tiles_chosen.connect(set_tiles)
	add_child(_tiles_dialog)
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
	for a: String in MDSTraversal.GENERATOR_ABILITIES:
		abilities.add_child(MDSUi.label(a.capitalize()))
		var found := CheckBox.new()
		found.tooltip_text = "Found in this area, behind or before a lock"
		var held := CheckBox.new()
		held.tooltip_text = "The player has it on arriving. When the game starts in this area, the game starts the player with it"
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
	_start.text = "Start the game here"
	_start.button_pressed = true
	_start.toggled.connect(func(_on: bool) -> void: _changed())
	content.add_child(_start)
	_scenes = CheckBox.new()
	_scenes.text = "Create room scenes: a cave in each room, with its bench, pickups, levers, boss arena and door barriers"
	_scenes.tooltip_text = "After the map rooms are written, each gets a scene in the scene folder, a cave painted with the Room view's fills, and the objects its place in the plan calls for. Then every room is checked, as the Issues tab's Geometry check does. Scenes can't be taken back with Ctrl+Z."
	content.add_child(_scenes)
	_info = MDSUi.hint("")
	_info.custom_minimum_size.x = 380 * MDSUi.editor_scale()
	content.add_child(_info)
	var side := VBoxContainer.new()
	columns.add_child(side)
	_views = TabContainer.new()
	_views.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_views)
	_preview_box = Control.new()
	_preview_box.name = "Rooms"
	_preview_box.custom_minimum_size = Vector2(400, 400) * MDSUi.editor_scale()
	_preview_box.clip_contents = true
	_preview_box.tooltip_text = "The rooms Generate would lay out with these settings, beside the map"
	_preview_box.draw.connect(_draw_preview)
	_preview_box.resized.connect(func() -> void: _preview_box.queue_redraw())
	_views.add_child(_preview_box)
	_graph_box = Control.new()
	_graph_box.name = "Plan graph"
	_graph_box.custom_minimum_size = Vector2(400, 400) * MDSUi.editor_scale()
	_graph_box.clip_contents = true
	_graph_box.tooltip_text = "The progression plan: its places from the start (left) outward, and how they join. Orange links are locks, named by what opens them where there is room; hollow dots are optional places"
	_graph_box.draw.connect(_draw_graph)
	_graph_box.resized.connect(func() -> void: _graph_box.queue_redraw())
	_views.add_child(_graph_box)
	var legend := MDSUi.hint("Green start, blue save, red boss, yellow ability, key or lever, teal hub; plain rooms take the area's color. Doors and links: orange locked, pink one way.")
	legend.custom_minimum_size.x = 400 * MDSUi.editor_scale()
	side.add_child(legend)
	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = 0.25
	_preview_timer.timeout.connect(_start_preview_task)
	add_child(_preview_timer)
	MDSUi.scroll_content(self, columns)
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
	MDSUi.popup_fitted(self, 940)

## What [method open] does but showing it: fills the fields for [param p_world] (also for tests).
func setup(p_world: MDSWorld, p_at: Vector2i, p_layer: int) -> void:
	var first := world == null
	world = p_world
	at = p_at
	layer = p_layer
	_syncing = true
	_world_label.text = world.path.get_file() if not world.path.is_empty() else "(not saved yet)"
	_color.color = MDSAreaGenerator.free_color(world, world.get_areas().size())
	if first:
		# What the world already starts the player with stays ticked as had.
		var start := world.get_start_abilities()
		for a: String in _found:
			_found[a].button_pressed = a in DEFAULT_FOUND and not a in start
			_held[a].button_pressed = a in start
		_seed.value = randi() % 1000000
		show_start(_start, world, "Start the game here")
	if first or _name.text.strip_edges().is_empty() or world.has_area(_name.text.strip_edges()):
		var names := MDSAreaGenerator.new()
		names.seed_value = int(_seed.value)
		_name.text = names.random_name(world)
	_syncing = false
	_show_passage_colors()
	_refresh()
	_queue_preview()

## Picks the style by its preset name ("flowing" or "interlocked"; the old names "ori" and
## "silksong" pick the same styles).
func set_style(preset: String) -> void:
	var style := MDSStyleProfile.preset(preset).style_name
	for i in STYLES.size():
		if STYLES[i][0] == style:
			_style.select(i)
	_changed()

func get_style() -> String:
	return STYLES[maxi(0, _style.selected)][0]

func set_area_name(text: String) -> void:
	_name.text = text

func get_area_name() -> String:
	return _name.text.strip_edges()

## Ticks the abilities found here (in [constant MDSTraversal.GENERATOR_ABILITIES] order) and those already had.
func set_abilities(found: Array, held: Array = []) -> void:
	_syncing = true
	for a: String in _found:
		_found[a].button_pressed = a in found and not a in held
		_held[a].button_pressed = a in held
	_syncing = false
	_changed()

## The new area's color (it starts on a free one each time the dialog opens).
func set_area_color(color: Color) -> void:
	_color.color = color
	_preview_box.queue_redraw()
	_graph_box.queue_redraw()

func get_area_color() -> Color:
	return _color.color

## Shows the room preview (0) or the plan graph (1).
func show_view(index: int) -> void:
	_views.current_tab = index

## The plan shown in the info and the plan graph (null before [method setup]).
func get_plan() -> MDSProgressionGraph:
	return _plan

func set_seed(value: int) -> void:
	_seed.value = value

## Whether Generate also makes the rooms' scenes ([MDSGeneratedScenes]); the report says it as
## [code]make_scenes[/code].
func set_make_scenes(on: bool) -> void:
	_scenes.button_pressed = on

func get_make_scenes() -> bool:
	return _scenes.button_pressed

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
	for a: String in MDSTraversal.GENERATOR_ABILITIES:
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
	gen.move_start = _start.button_pressed
	gen.area_color = _color.color
	gen.profile.passage_rock = _rock.color
	gen.profile.passage_back = _back.color
	if not _tiles.is_empty():
		MDSRoomLooks.apply(gen.profile, _tiles)
	return gen

## The area's Tiles: {room_tileset, looks, accent, accent_share, frame} (see [MDSRoomLooks]); an
## empty looks list paints with the world's tiles.
func set_tiles(tiles: Dictionary) -> void:
	_tiles = tiles.duplicate(true)
	_tiles_button.text = MDSRoomLooks.summary(_tiles)
	_changed()

func get_tiles() -> Dictionary:
	return _tiles.duplicate(true)

## Opens the area's Tiles (also for tests: the dialog is [method get_tiles_dialog]).
func edit_tiles() -> void:
	if is_inside_tree():
		_tiles_dialog.edit(world, _tiles)
	else:
		_tiles_dialog.setup(world, _tiles)

func get_tiles_dialog() -> MDSAreaTilesDialog:
	return _tiles_dialog

## The colors of a Screens area's rock and open space.
func set_passage_colors(rock: Color, back: Color) -> void:
	_rock.color = rock
	_back.color = back

## {rock, back}: the colors of a Screens area's rock and open space.
func get_passage_colors() -> Dictionary:
	return {"rock": _rock.color, "back": _back.color}

## Whether the rock and open-space colors show (a Screens area).
func is_passage_colors_shown() -> bool:
	return _passage_row.visible

func _show_passage_colors() -> void:
	var on := get_style() == "screens"
	_passage_label.visible = on
	_passage_row.visible = on

func _changed() -> void:
	_show_passage_colors()
	if _syncing or not world:
		return
	_refresh()
	_queue_preview()

func _queue_preview() -> void:
	if is_inside_tree():
		_preview_timer.start()
	else:
		refresh_preview()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for task in _preview_tasks:
			WorkerThreadPool.wait_for_task_completion(task)

# A big layout takes a few seconds, so the dialog lays the preview out on a worker thread and
# keeps answering meanwhile.
func _start_preview_task() -> void:
	if not world:
		return
	_preview_job += 1
	var job := _preview_job
	var gen := make_generator()
	var area := get_area_name()
	var p_world := world
	var p_at := at
	var me := weakref(self)
	_info.text = _plan_text + " Laying out the preview..."
	var task := WorkerThreadPool.add_task(func() -> void:
		var result := gen.preview(p_world, area, p_at)
		var dialog: Object = me.get_ref()
		if dialog:
			dialog.call_deferred("_preview_done", job, result))
	_preview_tasks.append(task)

func _preview_done(job: int, result: Dictionary) -> void:
	for task in _preview_tasks.duplicate():
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			_preview_tasks.erase(task)
	if job == _preview_job:
		_show_preview(result)

## Whether a preview is still being laid out.
func is_preview_pending() -> bool:
	return not _preview_tasks.is_empty() or not _preview_timer.is_stopped()

## Sets the start check box [param box] for [param p_world]: ticked when the world has no start
## room yet; when it starts in a room already, the box says it moves the start from there, and
## is left unticked ([param text] is its words for a world with no start).
static func show_start(box: CheckBox, p_world: MDSWorld, text: String) -> void:
	var start := p_world.get_start_room()
	if start.is_empty() or not p_world.has_room(start):
		box.text = text
		box.button_pressed = true
	else:
		box.text = "%s (the game starts in %s now)" % [text, start]
		box.button_pressed = false

## A line for the dialog when Already has can't reach the game: [param held] is ticked, but the
## world starts elsewhere and [param start_here] is off, so the game wouldn't start the player
## with them. Empty when there is nothing to say. [param where] names the place ("area").
static func start_note(p_world: MDSWorld, held: PackedStringArray, start_here: bool, where: String) -> String:
	if held.is_empty() or start_here:
		return ""
	var start := p_world.get_start_room()
	if start.is_empty() or not p_world.has_room(start):
		return "Already has (%s) is given only where the game starts: tick the start box so the game starts in the %s." % [", ".join(Array(held).map(func(a: String) -> String: return a.capitalize())), where]
	return "Already has (%s) is given only where the game starts, and the game starts in %s: tick the start box to start the game in the %s." % [", ".join(Array(held).map(func(a: String) -> String: return a.capitalize())), start, where]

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
	_plan = plan
	_graph_box.queue_redraw()
	var report := plan.check()
	var locks: Array = plan.meta.get("locks", [])
	var saves := 0
	for id in plan.get_node_ids():
		if plan.get_node(id).kind == "save":
			saves += 1
	var names: Array[String] = []
	for r: String in locks:
		names.append(MDSDungeonGenerator.requirement_label(r))
	_plan_text = "Plan: %d rooms before corridors, locks in order: %s; %d loop(s), %d save room(s)%s. %s" % [plan.get_node_ids().size(),
		", ".join(names) if not names.is_empty() else "none",
		plan.loop_count(), saves, ", a boss" if gen.profile.boss else "",
		"It can be finished." if report.ok else "It can't be finished: try another seed or more abilities."]
	var note := start_note(world, gen.held, _start.button_pressed, "area")
	if not note.is_empty():
		_plan_text += " " + note
	_info.text = _plan_text
	_plan_ok = report.ok
	get_ok_button().disabled = not report.ok

## Lays the dungeon out as Generate would, without writing it, and redraws the preview, now
## (the dialog does this on a worker thread a moment after a setting changes).
func refresh_preview() -> void:
	_preview_timer.stop()
	_preview_job += 1
	if not world:
		return
	_show_preview(make_generator().preview(world, get_area_name(), at))

func _show_preview(result: Dictionary) -> void:
	_preview = result
	if _preview.is_empty():
		_info.text = _plan_text + " No layout fits these settings: try another seed, fewer rooms or the other style."
		get_ok_button().disabled = true
	elif _plan_ok:
		var doors := 0
		var locked := 0
		for e: Dictionary in _preview.plan.edges:
			doors += 1
			if not e.requires.is_empty():
				locked += 1
		_info.text = _plan_text + " Laid out: %d rooms, %d doors (%d locked)." % [_preview.plan.nodes.size(), doors, locked]
		get_ok_button().disabled = false
	_preview_box.queue_redraw()

## The last preview: {} when nothing fits, else what [method MDSDungeonGenerator.preview] returns.
func get_preview() -> Dictionary:
	return _preview

func _draw_preview() -> void:
	MDSPlanViews.draw_rooms(_preview_box, MDSPlanViews.from_dungeon_preview(_preview, _color.color))

func _graph_positions(plan: MDSProgressionGraph, area: Rect2) -> Dictionary:
	return MDSPlanViews.graph_positions(plan, area)

func _draw_graph() -> void:
	MDSPlanViews.draw_graph(_graph_box, _plan, _color.color)

## Makes the dungeon now (what Generate does). Returns the generator's report ({} without a world).
func generate_now() -> Dictionary:
	if not world:
		return {}
	var make_scenes := _scenes.button_pressed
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
	report["make_scenes"] = make_scenes
	hide()
	generated.emit(report)
	return report
