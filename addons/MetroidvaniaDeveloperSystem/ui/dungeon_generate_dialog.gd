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
const STYLES := [["flowing", "Flowing: few large rooms, one route, an escape run"], ["interlocked", "Interlocked: many small rooms, loops, keys and levers"]]
## Preview colors by plan node kind (room fills).
const KIND_COLORS := {
	"start": Color(0.25, 0.62, 0.32), "save": Color(0.22, 0.42, 0.85), "boss": Color(0.8, 0.18, 0.2),
	"hub": Color(0.2, 0.55, 0.6), "item": Color(0.85, 0.7, 0.2), "reward": Color(0.85, 0.7, 0.2),
	"secret": Color(0.6, 0.4, 0.75), "": Color(0.36, 0.38, 0.45),
}
## Preview colors of doors: open, locked, one way.
const DOOR_OPEN := Color(0.85, 0.85, 0.9)
const DOOR_LOCKED := Color(1.0, 0.62, 0.15)
const DOOR_ONE_WAY := Color(0.95, 0.4, 0.85)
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
	_style.tooltip_text = "Flowing: 8 to 12 rooms of 2 to 3 screens, one main route for fast movement, a lock per segment, a boss and a one-way escape run. Interlocked: 20 to 40 rooms of 1 to 2 screens, three routes, 4 to 8 loops, shortcuts, keys and levers as well as abilities, saves every few rooms"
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
	_preview_box.tooltip_text = "The rooms Generate would lay out with these settings, beside the map"
	_preview_box.draw.connect(_draw_preview)
	_preview_box.resized.connect(func() -> void: _preview_box.queue_redraw())
	_views.add_child(_preview_box)
	_graph_box = Control.new()
	_graph_box.name = "Plan graph"
	_graph_box.custom_minimum_size = Vector2(400, 400) * MDSUi.editor_scale()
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

## Ticks the abilities found here (in [constant MDSTraversal.ABILITIES] order) and those already had.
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
	gen.area_color = _color.color
	return gen

func _changed() -> void:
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
	var area := Rect2(Vector2.ZERO, _preview_box.size)
	_preview_box.draw_rect(area, Color(0.07, 0.07, 0.09))
	if _preview.is_empty():
		return
	var rooms: Array = _preview.rooms
	var plan: MDSProgressionGraph = _preview.plan
	var assign: Dictionary = _preview.assign
	var room_node: Dictionary = {} ## room index -> plan node id
	for id: String in assign:
		room_node[assign[id]] = id
	var lo := Vector2i(2147483647, 2147483647)
	var hi := -lo
	var room_at: Dictionary = {} ## cell -> room index
	for i: int in room_node:
		for c: Vector2i in rooms[i]:
			room_at[c] = i
			lo = lo.min(c)
			hi = hi.max(c)
	if room_at.is_empty():
		return
	var span := Vector2(hi - lo + Vector2i.ONE)
	var k := minf((area.size.x - 16.0) / span.x, (area.size.y - 16.0) / span.y)
	var offset := (area.size - span * k) / 2.0
	var to_screen := func(c: Vector2) -> Vector2: return offset + (c - Vector2(lo)) * k
	# Rooms: a fill per cell, colored by what the room is in the plan.
	for c: Vector2i in room_at:
		var node := plan.get_node(room_node[room_at[c]])
		var fill := _kind_color(node)
		_preview_box.draw_rect(Rect2(to_screen.call(Vector2(c)), Vector2(k, k)), fill)
	# Room walls: where a cell's neighbour is another room or empty.
	var wall := Color(0.05, 0.05, 0.07)
	var width := maxf(1.0, k * 0.12)
	for c: Vector2i in room_at:
		var p: Vector2 = to_screen.call(Vector2(c))
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if room_at.get(c + d, -1) == room_at[c]:
				continue
			var a := p
			var b := p
			if d == Vector2i.LEFT:
				b = p + Vector2(0, k)
			elif d == Vector2i.RIGHT:
				a = p + Vector2(k, 0)
				b = p + Vector2(k, k)
			elif d == Vector2i.UP:
				b = p + Vector2(k, 0)
			else:
				a = p + Vector2(0, k)
				b = p + Vector2(k, k)
			_preview_box.draw_line(a, b, wall, width)
	# Doors: a mark on the wall the two rooms share.
	for e: Dictionary in plan.edges:
		if not assign.has(e.a) or not assign.has(e.b):
			continue
		var ra: int = assign[e.a]
		var rb: int = assign[e.b]
		var spot := Vector2.INF
		var best := INF
		var ca := _room_center(rooms[ra])
		var cb := _room_center(rooms[rb])
		var mid := (ca + cb) / 2.0
		for c: Vector2i in rooms[ra]:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if room_at.get(c + d, -1) == rb:
					var here := Vector2(c) + Vector2(0.5, 0.5) + Vector2(d) * 0.5
					var dist := here.distance_squared_to(mid)
					if dist < best:
						best = dist
						spot = here
		if spot == Vector2.INF:
			continue
		var color := DOOR_ONE_WAY if e.one_way else (DOOR_LOCKED if not e.requires.is_empty() else DOOR_OPEN)
		var r := maxf(2.0, k * (0.4 if not e.requires.is_empty() or e.one_way else 0.28))
		_preview_box.draw_circle(to_screen.call(spot), r, color)
	# Labels: the boss, and what each reward room grants.
	var font := get_theme_default_font()
	var font_size := int(clampf(k * 1.1, 9.0, 13.0) * MDSUi.editor_scale())
	for i: int in room_node:
		var node := plan.get_node(room_node[i])
		var text := ""
		if node.kind == "boss":
			text = "Boss"
		elif node.kind == "start":
			text = "Start"
		elif not node.grants.is_empty():
			text = MDSDungeonGenerator.requirement_label(str(node.grants[0]))
		if text.is_empty():
			continue
		var at_p: Vector2 = to_screen.call(_room_center(rooms[i]))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		# Kept inside the preview, so a label on an edge room isn't cut off.
		var pos := Vector2(clampf(at_p.x - w / 2.0, 3.0, maxf(3.0, area.size.x - w - 3.0)), at_p.y + font_size * 0.35)
		_preview_box.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.85))
		_preview_box.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

# A room's or a plan place's color: by what it is, and the area's color for plain ones.
func _kind_color(node: Dictionary) -> Color:
	var kind := str(node.kind)
	if not node.grants.is_empty() and kind not in ["start", "save", "boss"]:
		return KIND_COLORS.item
	if KIND_COLORS.has(kind) and kind != "":
		return KIND_COLORS[kind]
	return _color.color.darkened(0.25) if _color else KIND_COLORS[""]

# Columns by hops from the start, left to right; in each column the places are sorted by where
# their neighbours in the column before sit, so fewer links cross.
func _graph_positions(plan: MDSProgressionGraph, area: Rect2) -> Dictionary:
	var dist := plan.distances([plan.start])
	var columns: Dictionary = {}
	var deepest := 0
	for id in plan.get_node_ids():
		var d: int = dist.get(id, 0)
		deepest = maxi(deepest, d)
		if not columns.has(d):
			columns[d] = []
		columns[d].append(id)
	var row: Dictionary = {} ## id -> 0..1 down its column
	var pos: Dictionary = {}
	var margin := Vector2(22, 18) * MDSUi.editor_scale()
	var inner := area.grow_individual(-margin.x, -margin.y, -margin.x, -margin.y)
	for d in deepest + 1:
		var ids: Array = columns.get(d, [])
		var key: Dictionary = {}
		for id: String in ids:
			var sum := 0.0
			var n := 0
			for nb: Dictionary in plan.neighbors(id):
				if row.has(nb.to) and dist.get(nb.to, 0) < d:
					sum += row[nb.to]
					n += 1
			key[id] = sum / n if n > 0 else 0.5
		ids.sort_custom(func(a: String, b: String) -> bool: return key[a] < key[b] if key[a] != key[b] else a < b)
		for i in ids.size():
			row[ids[i]] = (i + 0.5) / ids.size()
			var x := inner.position.x + (inner.size.x * d / maxf(1.0, deepest))
			pos[ids[i]] = Vector2(x, inner.position.y + inner.size.y * row[ids[i]])
	return pos

func _draw_graph() -> void:
	var area := Rect2(Vector2.ZERO, _graph_box.size)
	_graph_box.draw_rect(area, Color(0.07, 0.07, 0.09))
	if not _plan or _plan.nodes.is_empty():
		return
	var pos := _graph_positions(_plan, area)
	var font := get_theme_default_font()
	var font_size := int(10 * MDSUi.editor_scale())
	var r := clampf(minf(area.size.x, area.size.y) / (3.0 * sqrt(float(_plan.nodes.size()))), 4.0, 11.0) * MDSUi.editor_scale()
	# Labels: the places' names claim their spot first; a lock's name goes on its link only
	# where it overlaps nothing already named, so the graph stays readable.
	var taken: Array[Rect2] = []
	var labels: Array = [] ## [position, text, color]
	var place := func(p: Vector2, text: String, color: Color, must: bool) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var at_p := Vector2(clampf(p.x - w / 2.0, 2.0, maxf(2.0, area.size.x - w - 2.0)), p.y)
		var box := Rect2(at_p + Vector2(-1, -font_size), Vector2(w + 2, font_size + 3))
		for t in taken:
			if t.intersects(box) and not must:
				return
		taken.append(box)
		labels.append([at_p, text, color])
	for id: String in pos:
		taken.append(Rect2(pos[id] - Vector2(r, r), Vector2(r, r) * 2.0))
	for id: String in pos:
		var node := _plan.get_node(id)
		var text := ""
		if node.kind == "start":
			text = "Start"
		elif node.kind == "boss":
			text = "Boss"
		elif not node.grants.is_empty():
			text = MDSDungeonGenerator.requirement_label(str(node.grants[0]))
		if not text.is_empty():
			place.call(pos[id] + Vector2(0, r + font_size), text, Color.WHITE, true)
	# Links first, under the places.
	for e: Dictionary in _plan.edges:
		var a: Vector2 = pos[e.a]
		var b: Vector2 = pos[e.b]
		var locked: bool = not e.requires.is_empty()
		var color := DOOR_ONE_WAY if e.one_way else (DOOR_LOCKED if locked else Color(0.6, 0.62, 0.68))
		_graph_box.draw_line(a, b, color, 2.0 if locked or e.one_way else 1.2, true)
		if e.one_way and a.distance_to(b) > r * 2.5:
			var dir := (b - a).normalized()
			var tip := b - dir * r
			var side := dir.orthogonal() * r * 0.6
			_graph_box.draw_colored_polygon(PackedVector2Array([tip, tip - dir * r * 1.2 + side, tip - dir * r * 1.2 - side]), color)
		if locked:
			place.call((a + b) / 2.0 + Vector2(0, -3), MDSDungeonGenerator.requirement_label(str(e.requires[0])), DOOR_LOCKED.lightened(0.3), false)
	# Places: a dot each, colored by what it is; optional ones hollow.
	for id: String in pos:
		var node := _plan.get_node(id)
		_graph_box.draw_circle(pos[id], r, _kind_color(node))
		_graph_box.draw_arc(pos[id], r, 0.0, TAU, 24, Color(0.02, 0.02, 0.03), 1.5, true)
		if node.get("optional", false):
			_graph_box.draw_circle(pos[id], r * 0.45, Color(0.07, 0.07, 0.09))
	for l: Array in labels:
		_graph_box.draw_string_outline(font, l[0], l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color(0, 0, 0, 0.9))
		_graph_box.draw_string(font, l[0], l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, l[2])

static func _room_center(cells: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for c: Vector2i in cells:
		sum += Vector2(c) + Vector2(0.5, 0.5)
	return sum / maxf(1.0, cells.size())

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
