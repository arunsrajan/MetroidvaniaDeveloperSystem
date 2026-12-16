@tool
class_name MDSWorldGenerateDialog
extends ConfirmationDialog
## The settings of several connected areas generated at once ([MDSWorldGenerator]), made from the
## panel (the World... buttons beside Dungeon...): how many areas, the style and name of each, the
## abilities handed out across the world and those the player starts with, the rooms in each area
## and the seed. It shows which area hands out what and which door opens each area, a preview of
## the rooms it would lay out and the plan's graph, as the Dungeon dialog does
## ([MDSDungeonGenerateDialog]), before Generate lays the areas out beside the map of the world open
## in the panel, as one undo step. The preview shows the whole world or one area (the Show list);
## a room clicked in it, or a place clicked in the graph, is selected in both and described under
## them.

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
var _colors: Array[ColorPickerButton] = [] ## each area's color on the map
var _rocks: Array[ColorPickerButton] = [] ## each area's rock (passages: the Screens style)
var _backs: Array[ColorPickerButton] = [] ## each area's open space (passages)
var _tiles: Array[Dictionary] = [] ## each area's Tiles (see MDSRoomLooks)
var _tile_buttons: Array[Button] = []
var _tiles_dialog: MDSAreaTilesDialog
var _tiles_index := -1 ## the area whose Tiles the tiles dialog edits
var _start: CheckBox
var _scenes: CheckBox
var _info: Label
var _plan_text := ""
var _views: TabContainer
var _preview_box: Control
var _graph_box: Control
var _show: OptionButton
var _selected_label: Label
var _preview: Dictionary = {}
var _view: Dictionary = {} ## what MDSPlanViews draws: the preview's rooms, doors, area colors
var _focus := -1 ## the area shown alone (-1: the whole world)
var _selected := -1 ## the selected room (index into the preview's rooms)
var _preview_timer: Timer
var _preview_job := 0 ## bumped by each new preview; a finished layout for an older one is dropped
var _preview_tasks: Array[int] = [] ## WorkerThreadPool tasks still laying out a preview
var _shown_job := -1 ## the preview job whose layout is shown
var _generate_when_laid := false ## Generate was pressed while the layout was still being made
var _syncing := false

func _init() -> void:
	title = "Generate world"
	ok_button_text = "Generate"
	dialog_hide_on_ok = false
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", int(16 * MDSUi.editor_scale()))
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(content)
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
	content.add_child(MDSUi.hint("Each area's style, its tiles, color on the map and name. An empty name gets a random one. A Screens area also takes the colors of its rock and of its open space. Tiles: the tileset and the looks the area's rooms are painted in, one picked for each room."))
	_area_rows = VBoxContainer.new()
	content.add_child(_area_rows)
	content.add_child(MDSUi.hint("Abilities: those handed out are shared out between the areas in this order. Those the player already has open nothing."))
	var abilities := GridContainer.new()
	abilities.columns = 3
	content.add_child(abilities)
	abilities.add_child(MDSUi.label(""))
	abilities.add_child(MDSUi.label("Handed out"))
	abilities.add_child(MDSUi.label("Already has"))
	for a: String in MDSTraversal.GENERATOR_ABILITIES:
		abilities.add_child(MDSUi.label(a.capitalize()))
		var found := CheckBox.new()
		found.tooltip_text = "Found somewhere in the world"
		var held := CheckBox.new()
		held.tooltip_text = "The player has it from the start, in the game too"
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
	_start.text = "Start the game in the first area"
	_start.button_pressed = true
	_start.toggled.connect(func(_on: bool) -> void:
		if not _syncing:
			_refresh()
			_queue_preview())
	content.add_child(_start)
	_scenes = CheckBox.new()
	_scenes.text = "Create room scenes: a cave in each room, with its bench, pickups, levers, boss arena and door barriers"
	_scenes.tooltip_text = "After the map rooms are written, each gets a scene in the scene folder, a cave painted with each area's style, and the objects its place in the plan calls for. Then every room is checked, as the Issues tab's Geometry check does. Scenes can't be taken back with Ctrl+Z."
	content.add_child(_scenes)
	_info = MDSUi.hint("")
	_info.custom_minimum_size.x = 420 * MDSUi.editor_scale()
	content.add_child(_info)
	columns.add_child(_make_views())
	_preview_timer = Timer.new()
	_preview_timer.one_shot = true
	_preview_timer.wait_time = 0.35
	_preview_timer.timeout.connect(_start_preview_task)
	add_child(_preview_timer)
	_tiles_dialog = MDSAreaTilesDialog.new()
	_tiles_dialog.tiles_chosen.connect(func(t: Dictionary) -> void:
		if _tiles_index >= 0:
			set_area_tiles(_tiles_index, t))
	add_child(_tiles_dialog)
	_rebuild_rows()
	MDSUi.scroll_content(self, columns)
	confirmed.connect(_on_generate_pressed)

# The right column: which area to show, the room preview and the plan graph, the selected room.
func _make_views() -> Control:
	var side := VBoxContainer.new()
	var show_row := HBoxContainer.new()
	show_row.add_child(MDSUi.label("Show"))
	_show = OptionButton.new()
	_show.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_show.tooltip_text = "The whole world, or one area alone (the others faded)"
	_show.item_selected.connect(func(i: int) -> void: show_area(i - 1))
	show_row.add_child(_show)
	side.add_child(show_row)
	_views = TabContainer.new()
	_views.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(_views)
	_preview_box = Control.new()
	_preview_box.name = "Rooms"
	_preview_box.custom_minimum_size = Vector2(420, 400) * MDSUi.editor_scale()
	# An area shown alone is fitted to the box; the other areas are drawn beyond it, cut off here.
	_preview_box.clip_contents = true
	_preview_box.tooltip_text = "The rooms Generate would lay out with these settings, beside the map. Click a room to select it"
	_preview_box.draw.connect(func() -> void: MDSPlanViews.draw_rooms(_preview_box, _view, _focus, _selected))
	_preview_box.resized.connect(func() -> void: _preview_box.queue_redraw())
	_preview_box.gui_input.connect(_on_preview_input)
	_views.add_child(_preview_box)
	_graph_box = Control.new()
	_graph_box.name = "Plan graph"
	_graph_box.custom_minimum_size = Vector2(420, 400) * MDSUi.editor_scale()
	_graph_box.clip_contents = true
	_graph_box.tooltip_text = "The progression plan: its places from the start (left) outward, and how they join. Orange links are locks, named by what opens them where there is room; hollow dots are optional places. Click a place to select its room"
	_graph_box.draw.connect(_draw_graph)
	_graph_box.resized.connect(func() -> void: _graph_box.queue_redraw())
	_graph_box.gui_input.connect(_on_graph_input)
	_views.add_child(_graph_box)
	_selected_label = MDSUi.hint("Click a room in the preview, or a place in the graph, to see what it is.")
	_selected_label.custom_minimum_size.x = 420 * MDSUi.editor_scale()
	side.add_child(_selected_label)
	var legend := MDSUi.hint("Green start, blue save, red boss, yellow ability, key or lever, teal hub; plain rooms take their area's color. Doors and links: orange locked, pink one way.")
	legend.custom_minimum_size.x = 420 * MDSUi.editor_scale()
	side.add_child(legend)
	return side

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
	MDSUi.popup_fitted(self, 1000)

## What [method open] does but showing it: fills the fields for [param p_world] (also for tests).
func setup(p_world: MDSWorld, p_at: Vector2i, p_layer: int) -> void:
	var first := world == null
	world = p_world
	at = p_at
	layer = p_layer
	_syncing = true
	_world_label.text = world.path.get_file() if not world.path.is_empty() else "(not saved yet)"
	if first:
		# What the world already starts the player with stays ticked as had.
		var start := world.get_start_abilities()
		for a: String in _found:
			_found[a].button_pressed = a in MDSDungeonGenerateDialog.DEFAULT_FOUND and not a in start
			_held[a].button_pressed = a in start
		_seed.value = randi() % 1000000
		MDSDungeonGenerateDialog.show_start(_start, world, "Start the game in the first area")
		for i in _colors.size():
			_colors[i].color = _free_color(i)
	_syncing = false
	_refresh()
	_queue_preview()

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

## Area [param index]'s color on the map.
func set_area_color(index: int, color: Color) -> void:
	if index < _colors.size():
		_colors[index].color = color
		_changed()

func get_area_color(index: int) -> Color:
	return _colors[index].color

## The colors of area [param index]'s rock and open space, for a Screens area.
func set_area_passage_colors(index: int, rock: Color, back: Color) -> void:
	if index < _rocks.size():
		_rocks[index].color = rock
		_backs[index].color = back
		_changed()

## {rock, back}: area [param index]'s passage colors.
func get_area_passage_colors(index: int) -> Dictionary:
	return {"rock": _rocks[index].color, "back": _backs[index].color}

## Whether area [param index] shows its rock and open-space colors (a Screens area).
func is_area_passage_colors_shown(index: int) -> bool:
	return _rocks[index].visible

## Area [param index]'s Tiles: {room_tileset, looks, accent, accent_share, frame} (see
## [MDSRoomLooks]); an empty looks list paints with the world's tiles.
func set_area_tiles(index: int, tiles: Dictionary) -> void:
	if index < _tiles.size():
		_tiles[index] = tiles.duplicate(true)
		_tile_buttons[index].tooltip_text = "This area's tiles: %s. Click to pick the tileset, the looks its rooms are painted in, an accent and a frame" % MDSRoomLooks.summary(_tiles[index])
		_tile_buttons[index].text = "Tiles" if (tiles.get("looks", []) as Array).is_empty() else "Tiles (%d)" % (tiles.looks as Array).size()
		_changed()

func get_area_tiles(index: int) -> Dictionary:
	return _tiles[index].duplicate(true) if index < _tiles.size() else {}

## Opens the Tiles of area [param index] (also for tests: the dialog is [method get_tiles_dialog]).
func edit_area_tiles(index: int) -> void:
	_tiles_index = index
	if is_inside_tree():
		_tiles_dialog.edit(world, _tiles[index])
	else:
		_tiles_dialog.setup(world, _tiles[index])

func get_tiles_dialog() -> MDSAreaTilesDialog:
	return _tiles_dialog

func get_area_style(index: int) -> String:
	return MDSDungeonGenerateDialog.STYLES[maxi(0, _styles[index].selected)][0]

func set_area_name(index: int, text: String) -> void:
	if index < _names.size():
		_names[index].text = text

## Ticks the abilities handed out (in [constant MDSTraversal.GENERATOR_ABILITIES] order) and those already had.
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
	for a: String in MDSTraversal.GENERATOR_ABILITIES:
		if _found[a].button_pressed:
			found.append(a)
		elif _held[a].button_pressed:
			held.append(a)
	gen.abilities = found
	gen.held = held
	var styles: Array = []
	var names := PackedStringArray()
	var colors: Array = []
	var rocks: Array = []
	var backs: Array = []
	for i in gen.area_count:
		styles.append(get_area_style(i))
		names.append(_names[i].text.strip_edges())
		colors.append(_colors[i].color)
		rocks.append(_rocks[i].color)
		backs.append(_backs[i].color)
	gen.styles = styles
	gen.names = names
	gen.colors = colors
	gen.rock_colors = rocks
	gen.back_colors = backs
	var tiles: Array = []
	for i in gen.area_count:
		tiles.append(_tiles[i].duplicate(true))
	gen.tiles = tiles
	gen.seed_value = int(_seed.value)
	gen.room_count = int(_rooms.value)
	gen.layer = layer
	gen.set_start = _start.button_pressed
	gen.move_start = _start.button_pressed
	return gen

func _changed() -> void:
	if _syncing:
		return
	if _styles.size() != get_area_count():
		_rebuild_rows()
	for i in _styles.size():
		var screens := get_area_style(i) == "screens"
		_rocks[i].visible = screens
		_backs[i].visible = screens
	_refresh()
	_queue_preview()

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
		style.tooltip_text = "Flowing: a few large rooms and one route. Interlocked: many small rooms, loops, keys and levers. Screens: rooms of whole screens, walled and filled edge to edge. Hybrid: whole screens of blocks and shafts, painted in the area's tiles"
		style.item_selected.connect(func(_k: int) -> void: _changed())
		row.add_child(style)
		var tiles_button := MDSUi.button("Tiles", "This area's tiles: the world's. Click to pick the tileset, the looks its rooms are painted in, an accent and a frame")
		tiles_button.pressed.connect(func() -> void: edit_area_tiles(i))
		row.add_child(tiles_button)
		var color := _picker("The area's color on the map. It starts on a color far from your other areas")
		color.color = _free_color(i)
		row.add_child(color)
		var rock := _picker("The color of the area's rock: the solid mass around its passages")
		rock.color = MDSScreenRooms.ROCK_COLOR
		row.add_child(rock)
		var back := _picker("The color of the area's open space: behind the passages the player moves through")
		back.color = MDSScreenRooms.BACK_COLOR
		row.add_child(back)
		var name := LineEdit.new()
		name.placeholder_text = "Random name"
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.tooltip_text = "The area's name. Its keys and levers are named after it"
		name.text_changed.connect(func(_t: String) -> void: _queue_preview())
		row.add_child(name)
		_area_rows.add_child(row)
		_styles.append(style)
		_names.append(name)
		_colors.append(color)
		_rocks.append(rock)
		_backs.append(back)
		_tiles.append({})
		_tile_buttons.append(tiles_button)
	while _styles.size() > count:
		_area_rows.get_child(_area_rows.get_child_count() - 1).free()
		_styles.pop_back()
		_names.pop_back()
		_colors.pop_back()
		_rocks.pop_back()
		_backs.pop_back()
		_tiles.pop_back()
		_tile_buttons.pop_back()

func _picker(tip: String) -> ColorPickerButton:
	var b := ColorPickerButton.new()
	b.edit_alpha = false
	b.custom_minimum_size = Vector2(48, 24) * MDSUi.editor_scale()
	b.tooltip_text = tip
	b.color_changed.connect(func(_c: Color) -> void: _changed())
	return b

## A map color for area [param index] far from the world's areas and the areas before it here.
func _free_color(index: int) -> Color:
	var taken := MDSWorld.new()
	if world:
		taken.data = world.data.duplicate(true)
	for i in mini(index, _colors.size()):
		taken.add_area("_area_%d" % i, _colors[i].color)
	return MDSAreaGenerator.free_color(taken, (world.get_areas().size() if world else 0) + index)

func _refresh() -> void:
	if not world:
		return
	var lines: PackedStringArray = []
	var plan := make_generator().make_plan()
	for place in plan.size():
		var e: Dictionary = plan[place]
		var what := ", ".join(Array(e.found).map(func(a: String) -> String: return a.capitalize())) if not e.found.is_empty() else "keys and levers only"
		var kind := "Starter area (%s)" % str(e.style).capitalize() if e.get("starter", false) else str(e.style).capitalize()
		var line := "%d. %s, hands out %s" % [place + 1, kind, what]
		if place > 0:
			line += "; opens off area %d" % (e.parent + 1)
			if not e.requires.is_empty():
				line += " behind a door that needs %s" % str(e.requires[0]).capitalize()
		lines.append(line + ".")
	var note := MDSDungeonGenerateDialog.start_note(world, plan[0].held if not plan.is_empty() else PackedStringArray(), _start.button_pressed, "first area")
	if not note.is_empty():
		lines.append(note)
	_plan_text = "\n".join(lines)
	_info.text = _plan_text

# --- Preview ---------------------------------------------------------------------------------------

func _queue_preview() -> void:
	if not world:
		return
	if is_inside_tree():
		_info.text = _plan_text + "\nLaying out the preview..."
		_preview_timer.start()
	else:
		refresh_preview()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		_generate_when_laid = false # closed while the layout was being made: nothing is written
	if what == NOTIFICATION_PREDELETE:
		for task in _preview_tasks:
			WorkerThreadPool.wait_for_task_completion(task)

# A world of several areas takes a few seconds to lay out, so the dialog does it on a worker
# thread, in a copy of the world, and keeps answering meanwhile.
func _start_preview_task() -> void:
	if not world:
		return
	_preview_job += 1
	var job := _preview_job
	var gen := make_generator()
	var p_world := world
	var p_at := at
	var me := weakref(self)
	_info.text = _plan_text + "\nLaying out the preview..."
	var task := WorkerThreadPool.add_task(func() -> void:
		var result := gen.preview(p_world, p_at)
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
		_shown_job = job
		if _generate_when_laid and _preview_timer.is_stopped():
			_generate_when_laid = false
			generate_now()

## Whether a preview is still being laid out.
func is_preview_pending() -> bool:
	return not _preview_tasks.is_empty() or not _preview_timer.is_stopped()

## Lays the world out as Generate would, in a copy of the world, and redraws the preview, now
## (the dialog does this on a worker thread a moment after a setting changes).
func refresh_preview() -> void:
	_preview_timer.stop()
	_preview_job += 1
	if not world:
		return
	_show_preview(make_generator().preview(world, at))
	_shown_job = _preview_job

## Whether the preview shown is the layout of the settings as they are now, of the world as it is
## now: Generate then writes it as it is, without laying the world out again.
func is_preview_current() -> bool:
	return world != null and _shown_job == _preview_job and _preview_timer.is_stopped() and int(_preview.get("revision", -1)) == world.revision

# Generate, pressed: the layout shown is written at once; while it is still being made (or the
# settings or the world changed since), it is finished on the worker thread first, so the editor
# never waits on it.
func _on_generate_pressed() -> void:
	if not world:
		return
	if is_preview_current():
		generate_now()
		return
	_generate_when_laid = true
	get_ok_button().disabled = true
	if not _preview_timer.is_stopped() or _preview_tasks.is_empty() or int(_preview.get("revision", -1)) != world.revision:
		_preview_timer.stop()
		_start_preview_task()
	_info.text = _plan_text + "\nLaying out the world; it is written as soon as it is ready..."

func _show_preview(result: Dictionary) -> void:
	var keep_focus := _focus
	_preview = result
	_view = result if result.get("ok", false) else {}
	_selected = -1
	_show.clear()
	_show.add_item("Whole world", 0)
	for a: Dictionary in result.get("areas", []):
		_show.add_item("Area %d: %s" % [_show.item_count, a.name], _show.item_count)
	_focus = keep_focus if keep_focus < _show.item_count - 1 else -1
	_show.select(_focus + 1)
	if not result.get("ok", false):
		_info.text = _plan_text + "\nNo world fits these settings: %s Try another seed, fewer areas or fewer rooms." % " ".join(result.get("issues", []))
		get_ok_button().disabled = true
	else:
		var locked := 0
		for d: Dictionary in result.doors:
			if not (d.requires as Array).is_empty():
				locked += 1
		_info.text = _plan_text + "\nLaid out: %d rooms in %d areas, %d doors (%d locked)." % [result.rooms.size(), result.areas.size(), result.doors.size(), locked]
		get_ok_button().disabled = false
	_update_selected_text()
	_preview_box.queue_redraw()
	_graph_box.queue_redraw()

## The last preview: what [method MDSWorldGenerator.preview] returned ({} before the first).
func get_preview() -> Dictionary:
	return _preview

## Shows the room preview (0) or the plan graph (1).
func show_view(index: int) -> void:
	_views.current_tab = index

## Shows area [param index] alone (-1: the whole world): the preview fitted to its rooms and the
## others faded, the graph its own plan.
func show_area(index: int) -> void:
	var count: int = (_preview.get("areas", []) as Array).size()
	_focus = index if index >= 0 and index < count else -1
	if _show.item_count > _focus + 1:
		_show.select(_focus + 1)
	if _selected >= 0 and _focus >= 0 and int(_view.rooms[_selected].area) != _focus:
		_selected = -1
		_update_selected_text()
	_preview_box.queue_redraw()
	_graph_box.queue_redraw()

## The area shown alone (-1: the whole world).
func get_shown_area() -> int:
	return _focus

## Selects room [param index] of the preview (-1: none): outlined in the preview, ringed in the
## graph, described under them.
func select_room(index: int) -> void:
	var rooms: Array = _view.get("rooms", [])
	_selected = index if index >= 0 and index < rooms.size() else -1
	if _selected >= 0 and _focus >= 0 and int(rooms[_selected].area) != _focus:
		show_area(int(rooms[_selected].area))
	_update_selected_text()
	_preview_box.queue_redraw()
	_graph_box.queue_redraw()

## The selected room (an index into the preview's rooms; -1: none).
func get_selected_room() -> int:
	return _selected

## The line describing the selected room.
func get_selected_text() -> String:
	return _selected_label.text

## The plan the graph shows: the shown area's plan, or the whole world's ({} before a preview).
func get_shown_plan() -> MDSProgressionGraph:
	if not _preview.get("ok", false):
		return null
	if _focus >= 0:
		return _preview.areas[_focus].plan
	return _preview.plan

# The graph's id of a room: its node, with its area in front for the whole world's graph.
func _graph_id(room: int) -> String:
	if room < 0:
		return ""
	var r: Dictionary = _view.rooms[room]
	return str(r.node) if _focus >= 0 else "%d:%s" % [r.area, r.node]

func _room_of_graph_id(id: String) -> int:
	if id.is_empty():
		return -1
	var rooms: Array = _view.get("rooms", [])
	for i in rooms.size():
		if _graph_id(i) == id and (_focus < 0 or int(rooms[i].area) == _focus):
			return i
	return -1

func _draw_graph() -> void:
	var plan := get_shown_plan()
	var color_of: Dictionary = {}
	var color := Color.TRANSPARENT
	if plan and _focus < 0:
		for id: String in plan.get_node_ids():
			color_of[id] = _view.area_colors[int(id.get_slice(":", 0))]
	elif plan:
		color = _view.area_colors[_focus]
	MDSPlanViews.draw_graph(_graph_box, plan, color, color_of, _graph_id(_selected))

## Selects the room under [param point] of the room preview (what a click does).
func click_preview(point: Vector2) -> void:
	select_room(MDSPlanViews.room_at(_view, _preview_box.size, point, _focus))

## Selects the room of the place under [param point] of the plan graph (what a click does).
func click_graph(point: Vector2) -> void:
	select_room(_room_of_graph_id(MDSPlanViews.node_at(get_shown_plan(), _graph_box.size, point)))

func _on_preview_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		click_preview(mb.position)
		if mb.double_click and _selected >= 0:
			show_area(int(_view.rooms[_selected].area))

func _on_graph_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		click_graph(mb.position)

func _update_selected_text() -> void:
	if _selected < 0:
		_selected_label.text = "Click a room in the preview, or a place in the graph, to see what it is."
		return
	var r: Dictionary = _view.rooms[_selected]
	var area: Dictionary = _preview.areas[int(r.area)]
	var what := {"start": "the area's start", "save": "a save room", "boss": "the boss room", "hub": "a hub",
		"item": "a reward room", "reward": "a reward room", "secret": "a secret room", "loop": "a loop"}.get(str(r.kind), "a room on the way")
	var parts: PackedStringArray = ["%s (area %d, %s): %s" % [r.id, int(r.area) + 1, area.name, what]]
	if not (r.grants as Array).is_empty():
		parts.append("hands out %s" % ", ".join(Array(r.grants).map(func(g: Variant) -> String: return MDSDungeonGenerator.requirement_label(str(g)))))
	var doors := 0
	var locks: PackedStringArray = []
	for d: Dictionary in _view.doors:
		if int(d.a) != _selected and int(d.b) != _selected:
			continue
		doors += 1
		var other: Dictionary = _view.rooms[int(d.b) if int(d.a) == _selected else int(d.a)]
		if int(other.area) != int(r.area):
			locks.append("a door to area %d (%s)%s" % [int(other.area) + 1, _preview.areas[int(other.area)].name,
				" that needs " + MDSDungeonGenerator.requirement_label(str(d.requires[0])) if not (d.requires as Array).is_empty() else ""])
		elif not (d.requires as Array).is_empty():
			locks.append("a door that needs " + MDSDungeonGenerator.requirement_label(str(d.requires[0])))
		elif d.one_way:
			locks.append("a one-way door")
	parts.append("%d door(s)" % doors)
	if not locks.is_empty():
		parts.append(", ".join(locks))
	if r.get("optional", false):
		parts.append("optional")
	_selected_label.text = "; ".join(parts) + "."

## Generates the world now: the layout shown when it is current ([method is_preview_current]),
## written without laying it out again, else laid out here.
func generate_now() -> Dictionary:
	if not world:
		return {}
	var report: Dictionary = {}
	if is_preview_current():
		report = MDSWorldGenerator.apply_preview(world, _preview) if _preview.get("ok", false) else (_preview.get("report", {}) as Dictionary)
	if report.is_empty():
		report = make_generator().generate(world, at)
	if not report.ok:
		_info.text = "Could not make the world: %s Try another seed, fewer areas or fewer rooms." % " ".join(report.issues)
		return report
	report["make_scenes"] = _scenes.button_pressed
	hide()
	generated.emit(report)
	return report
