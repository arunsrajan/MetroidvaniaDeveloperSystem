@tool
class_name MDSDungeonGenerateDialog
extends ConfirmationDialog
## The settings of a dungeon generated in a box of the world map (the map's context menu,
## Generate dungeon here), with a preview: name, biome, rooms, abilities, keys, secrets, shops,
## saves, branching, loops, shortcuts, the boss, interiors and contents, and the seed.
## The preview draws the layout's rooms coloured by sphere (how many abilities and keys in the
## player needs to reach them), the doors, a lock on each locked door, and marks on the rooms
## that hold an ability (A), a key (K), a save (S), a shop ($), the boss (B) and the goal (G).
## Generate makes it ([MDSDungeonGenerator]) as one step of the map's undo.

## After Generate: the generator's report.
signal generated(result: Dictionary)

## Sphere colours, from the start (cool) to the end (warm).
const SPHERE_COLORS := [Color(0.3, 0.55, 0.85), Color(0.3, 0.7, 0.6), Color(0.55, 0.75, 0.35), Color(0.85, 0.75, 0.3), Color(0.9, 0.5, 0.3), Color(0.85, 0.3, 0.35)]
const MARKS := {"entrance": "E", "save": "S", "shop": "$", "boss": "B", "goal": "G", "secret": "?"}

var world: MDSWorld
var box := Rect2i()
var layer := 0
var generator := MDSDungeonGenerator.new()

var _name: LineEdit
var _biome: OptionButton
var _rooms: SpinBox
var _abilities: LineEdit
var _keys: SpinBox
var _secrets: SpinBox
var _shops: SpinBox
var _saves: SpinBox
var _branching: SpinBox
var _loops: SpinBox
var _shortcuts: SpinBox
var _boss: LineEdit
var _seed: SpinBox
var _interiors: CheckBox
var _populate: CheckBox
var _info: Label
var _preview_box: Control
var _plan: Dictionary = {}
var _taken: Dictionary = {}
var _syncing := false


func _init() -> void:
	title = "Generate dungeon"
	ok_button_text = "Generate"
	var content := VBoxContainer.new()
	content.add_child(MDSUi.hint("A dungeon in the box you dragged: rooms on a critical path with abilities and keys that open the way on, branches, loops, secrets, saves and a boss. Cells other rooms cover are left out."))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", int(12 * MDSUi.editor_scale()))
	content.add_child(columns)
	var settings := VBoxContainer.new()
	settings.custom_minimum_size.x = 380 * MDSUi.editor_scale()
	columns.add_child(settings)
	var grid := GridContainer.new()
	grid.columns = 2
	settings.add_child(grid)
	grid.add_child(MDSUi.label("Name"))
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.tooltip_text = "The area's name (empty: one is made up). Generating again with the name of an area the generator made remakes it, leaving the rooms you took over."
	grid.add_child(_name)
	grid.add_child(MDSUi.label("Biome"))
	_biome = OptionButton.new()
	for id in MDSDungeonBiome.ids():
		_biome.add_item(str(MDSDungeonBiome.find(id).data.get("name", id.capitalize())))
		_biome.set_item_metadata(_biome.item_count - 1, id)
	_biome.tooltip_text = "Its rock, background, parallax, stamps and darkness (biomes/*.json, and res://mds_biomes)"
	_biome.item_selected.connect(func(_i: int) -> void: _changed())
	grid.add_child(_biome)
	_rooms = _count(grid, "Rooms", 6, 60, "Mission rooms; corridors between them come on top")
	grid.add_child(MDSUi.label("Abilities"))
	_abilities = LineEdit.new()
	_abilities.tooltip_text = "Found in it, in this order, each opening the way on (ids: dash, double_jump, wall_jump...)"
	_abilities.text_changed.connect(func(_t: String) -> void: _changed())
	grid.add_child(_abilities)
	_keys = _count(grid, "Keys", 0, 6, "Keys found in it, each opening a locked door")
	_secrets = _count(grid, "Secrets", 0, 6, "Hidden rooms behind a breakable wall")
	_shops = _count(grid, "Shops", 0, 4, "")
	_saves = _count(grid, "Save every", 2, 12, "A save room at most this many rooms from the last")
	_branching = _percent(grid, "Branching", "Side branches off the critical path")
	_loops = _percent(grid, "Loops", "Doors that close loops: more ways around")
	_shortcuts = _percent(grid, "Shortcuts", "One-way shortcuts back to earlier rooms")
	grid.add_child(MDSUi.label("Boss"))
	_boss = LineEdit.new()
	_boss.tooltip_text = "The boss's name, before the goal (empty: no boss)"
	_boss.text_changed.connect(func(_t: String) -> void: _changed())
	grid.add_child(_boss)
	grid.add_child(MDSUi.label("Seed"))
	var seed_row := HBoxContainer.new()
	_seed = _spin(0, 999999)
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(_seed)
	var dice := MDSUi.button("New", "Another dungeon")
	dice.pressed.connect(func() -> void: _seed.value = randi() % 1000000)
	seed_row.add_child(dice)
	grid.add_child(seed_row)
	_interiors = CheckBox.new()
	_interiors.text = "Make the rooms' scenes (caves in the biome's style)"
	_interiors.tooltip_text = "Each room's scene, room-checked so the player gets through it. Slower: a few seconds a room"
	_interiors.button_pressed = true
	_interiors.toggled.connect(func(on: bool) -> void: _populate.disabled = not on)
	settings.add_child(_interiors)
	_populate = CheckBox.new()
	_populate.text = "Put in their contents (pickups, barriers, benches, the boss, enemies)"
	_populate.button_pressed = true
	settings.add_child(_populate)
	_preview_box = Control.new()
	_preview_box.custom_minimum_size = Vector2(420, 300) * MDSUi.editor_scale()
	_preview_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_box.tooltip_text = "Rooms coloured by sphere (blue: from the start; red: the end). Red squares: locked doors. A ability, K key, E entrance, S save, $ shop, B boss, G goal, ? secret"
	_preview_box.draw.connect(_draw_preview)
	_preview_box.resized.connect(func() -> void: _preview_box.queue_redraw())
	columns.add_child(_preview_box)
	_info = MDSUi.hint("")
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


func _count(grid: GridContainer, text: String, lo: float, hi: float, tooltip: String) -> SpinBox:
	grid.add_child(MDSUi.label(text))
	var s := _spin(lo, hi)
	s.tooltip_text = tooltip
	grid.add_child(s)
	return s


func _percent(grid: GridContainer, text: String, tooltip: String) -> SpinBox:
	var s := _count(grid, text, 0, 100, tooltip)
	s.suffix = "%"
	return s


## Opens the dialog for a dungeon in [param p_box] (paint cells) on [param p_layer].
func open(p_world: MDSWorld, p_box: Rect2i, p_layer: int) -> void:
	world = p_world
	box = p_box
	layer = p_layer
	_taken.clear()
	for c: Vector2i in MDSAreaTools.occupied(world, layer):
		if box.has_point(c):
			_taken[c] = true
	_syncing = true
	var g := generator
	_name.text = ""
	for i in _biome.item_count:
		if _biome.get_item_metadata(i) == g.biome:
			_biome.select(i)
	_rooms.value = g.rooms
	_abilities.text = ", ".join(g.abilities if not g.abilities.is_empty() else PackedStringArray(["dash", "double_jump"]))
	_keys.value = g.keys
	_secrets.value = g.secrets
	_shops.value = g.shops
	_saves.value = g.saves_every
	_branching.value = roundf(g.branching * 100.0)
	_loops.value = roundf(g.loops * 100.0)
	_shortcuts.value = roundf(g.shortcuts * 100.0)
	_boss.text = g.boss
	_seed.value = g.seed_value
	_interiors.button_pressed = true
	_populate.button_pressed = g.populate
	_syncing = false
	_read()
	_refresh()
	MDSUi.popup_fitted(self, 900)


## What Generate will make: the generator's plan ({ok, mission, layout, laid_out, issues}).
func get_plan() -> Dictionary:
	return _plan


func _changed() -> void:
	if _syncing:
		return
	_read()
	_refresh()


func _read() -> void:
	var g := generator
	g.biome = str(_biome.get_item_metadata(_biome.selected)) if _biome.selected >= 0 else MDSDungeonBiome.DEFAULT
	g.rooms = int(_rooms.value)
	g.abilities = MDSAnnotations.parse_list(_abilities.text)
	g.keys = int(_keys.value)
	g.secrets = int(_secrets.value)
	g.shops = int(_shops.value)
	g.saves_every = int(_saves.value)
	g.branching = _branching.value / 100.0
	g.loops = _loops.value / 100.0
	g.shortcuts = _shortcuts.value / 100.0
	g.boss = _boss.text.strip_edges()
	g.seed_value = int(_seed.value)
	g.interiors = _interiors.button_pressed
	g.populate = _populate.button_pressed
	g.areas = []


func _refresh() -> void:
	_plan = generator.plan(box, _taken)
	var s := world.get_paint_cell()
	if _plan.ok:
		var rooms: int = _plan.layout.nodes.size()
		_info.text = "%d x %d cells (%d x %d px): %d rooms (%d corridors), %d doors, %d spheres.%s" % [box.size.x, box.size.y, box.size.x * s.x, box.size.y * s.y,
			rooms, rooms - _plan.mission.nodes.size(), _plan.layout.doors.size(), _last_sphere() + 1,
			" Making the scenes takes a few seconds a room." if generator.interiors else ""]
	else:
		_info.text = "It doesn't fit: %s. Try a bigger box, fewer rooms or another seed." % "; ".join(PackedStringArray(_plan.get("issues", [])))
	get_ok_button().disabled = not _plan.ok
	_preview_box.queue_redraw()


func _last_sphere() -> int:
	var last := 0
	for id in _plan.get("laid_out", {}).get("sphere_of", {}):
		last = maxi(last, int(_plan.laid_out.sphere_of[id]))
	return last


func _draw_preview() -> void:
	var area := Rect2(Vector2.ZERO, _preview_box.size)
	_preview_box.draw_rect(area, Color(0.07, 0.07, 0.09))
	if box.size.x <= 0 or box.size.y <= 0:
		return
	var k := minf((area.size.x - 16.0) / box.size.x, (area.size.y - 16.0) / box.size.y)
	var offset := (area.size - Vector2(box.size) * k) / 2.0
	var to_screen := func(c: Vector2) -> Vector2: return offset + (c - Vector2(box.position)) * k
	for c: Vector2i in _taken:
		_preview_box.draw_rect(Rect2(to_screen.call(Vector2(c)), Vector2(k, k)), Color(0.3, 0.3, 0.33))
	if not _plan.has("layout") or not _plan.layout.ok:
		return
	var font := ThemeDB.fallback_font
	var spheres: Dictionary = _plan.get("laid_out", {}).get("sphere_of", {})
	var last := maxi(1, _last_sphere())
	for n: Dictionary in _plan.layout.nodes:
		var r: Rect2i = _plan.layout.rooms[n.id]
		var rect := Rect2(to_screen.call(Vector2(r.position)), Vector2(r.size) * k).grow(-1.0)
		var sphere := int(spheres.get(n.id, 0))
		var col: Color = SPHERE_COLORS[clampi(roundi(float(sphere) / last * (SPHERE_COLORS.size() - 1)), 0, SPHERE_COLORS.size() - 1)]
		_preview_box.draw_rect(rect, col.darkened(0.25 if n.role == "corridor" else 0.0))
		_preview_box.draw_rect(rect, col.lightened(0.4), false, 1.0)
		var mark := str(MARKS.get(n.role, ""))
		for g: String in n.get("grants", []):
			mark = "K" if g.begins_with("item:") else ("B" if g.begins_with("boss:") else "A")
		if not mark.is_empty() and k >= 4.0:
			var fs := int(clampf(k * 1.2, 8.0, 16.0))
			_preview_box.draw_string(font, rect.get_center() + Vector2(-fs * 0.3, fs * 0.35), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	for d: Dictionary in _plan.layout.doors:
		var p: Vector2 = to_screen.call((Vector2(d.cell_a) + Vector2(d.cell_b)) * 0.5 + Vector2(0.5, 0.5))
		if (d.requires as Array).is_empty():
			_preview_box.draw_circle(p, clampf(k * 0.18, 2.0, 4.0), Color(1, 0.95, 0.7) if not d.one_way else Color(0.6, 0.9, 1.0))
		else:
			var h := clampf(k * 0.3, 3.0, 6.0)
			_preview_box.draw_rect(Rect2(p - Vector2(h, h), Vector2(h, h) * 2.0), Color(0.95, 0.35, 0.3))
			_preview_box.draw_rect(Rect2(p - Vector2(h, h), Vector2(h, h) * 2.0), Color.WHITE, false, 1.0)


## Makes the dungeon now (what Generate does).
func generate_now() -> void:
	if not world:
		return
	_read()
	var result := generator.generate(world, box, layer, _name.text.strip_edges())
	hide()
	generated.emit(result)
