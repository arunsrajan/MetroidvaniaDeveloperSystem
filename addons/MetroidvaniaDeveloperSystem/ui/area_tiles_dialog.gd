@tool
class_name MDSAreaTilesDialog
extends ConfirmationDialog
## An area's Tiles for the Generate world and Generate dungeon dialogs: the tileset its rooms
## paint with, the looks a room is picked from (terrains of that tileset, each with how often it is
## picked), the accent painted on a share of each room's blocks and the frame of its walls,
## ceiling and floor (see [MDSRoomLooks], [member MDSStyleProfile.looks]). OK hands them back by
## [signal tiles_chosen] as {room_tileset, looks, accent, accent_share, frame, solid}. Solid on
## gives the tiles painted for the rock a full collision shape where the tileset gives them none.

signal tiles_chosen(tiles: Dictionary)

## Folders not searched for tilesets.
const SKIP_DIRS: PackedStringArray = [".godot", ".git", "addons", "tests", ".import"]
const MAX_TILESETS := 200

var world: MDSWorld
var _path: LineEdit
var _found: OptionButton
var _found_paths: PackedStringArray = []
var _rows: GridContainer
var _uses: Array[CheckBox] = []
var _weights: Array[SpinBox] = []
var _terrains: Array = [] ## [[set, terrain, name]] of the tileset shown
var _accent: OptionButton
var _share: SpinBox
var _frame: OptionButton
var _solid: CheckBox
var _note: Label
var _start: Dictionary = {}

func _init() -> void:
	title = "Area tiles"
	ok_button_text = "Use these tiles"
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(440, 0) * MDSUi.editor_scale()
	box.add_child(MDSUi.hint("The tiles this area's rooms are painted with. Each room gets one of the looks ticked, picked by how often each comes up; rooms joined by a door get different looks. The accent goes on some of each room's blocks, the frame on its walls, ceiling and floor, the same in every room."))
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	grid.add_child(MDSUi.label("Tileset"))
	var path_row := HBoxContainer.new()
	_path = LineEdit.new()
	_path.placeholder_text = "The world's Room tileset"
	_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path.tooltip_text = "The tileset new room scenes of this area paint with (res:// path). Empty: the world's Room tileset"
	_path.text_submitted.connect(func(_t: String) -> void: _load_terrains())
	_path.focus_exited.connect(_load_terrains)
	path_row.add_child(_path)
	_found = OptionButton.new()
	_found.tooltip_text = "Tilesets in the project"
	_found.item_selected.connect(func(i: int) -> void:
		if i > 0 and i - 1 < _found_paths.size():
			_path.text = _found_paths[i - 1]
		elif i == 0:
			_path.text = ""
		_load_terrains())
	path_row.add_child(_found)
	grid.add_child(path_row)
	box.add_child(MDSUi.label("Room looks"))
	_rows = GridContainer.new()
	_rows.columns = 3
	box.add_child(_rows)
	var extra := GridContainer.new()
	extra.columns = 2
	box.add_child(extra)
	extra.add_child(MDSUi.label("Accent"))
	var accent_row := HBoxContainer.new()
	_accent = OptionButton.new()
	_accent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_accent.tooltip_text = "A terrain painted on some of each room's blocks, so the rock isn't all one look. Not used in a room whose look is the same terrain"
	accent_row.add_child(_accent)
	_share = SpinBox.new()
	_share.min_value = 5
	_share.max_value = 60
	_share.step = 5
	_share.value = 25
	_share.suffix = "%"
	_share.tooltip_text = "The share of each room's blocks the accent goes on"
	accent_row.add_child(_share)
	extra.add_child(accent_row)
	extra.add_child(MDSUi.label("Frame"))
	_frame = OptionButton.new()
	_frame.tooltip_text = "The terrain of every room's walls, ceiling and floor, so the rooms of the area belong together"
	extra.add_child(_frame)
	extra.add_child(MDSUi.label("Collision"))
	_solid = CheckBox.new()
	_solid.text = "Solid"
	_solid.button_pressed = true
	_solid.tooltip_text = "On: the tiles of the looks, the accent and the frame are solid. Any of them the tileset gives no collision shape gets a full-tile one when room scenes are made (the tileset is saved). Off: the tiles collide as the tileset says"
	extra.add_child(_solid)
	_note = MDSUi.hint("")
	box.add_child(_note)
	add_child(box)
	confirmed.connect(func() -> void: tiles_chosen.emit(get_tiles()))

## Opens the dialog for [param p_world] with [param tiles] ({room_tileset, looks, accent,
## accent_share, frame}) chosen.
func edit(p_world: MDSWorld, tiles: Dictionary) -> void:
	setup(p_world, tiles)
	MDSUi.popup_fitted(self, 520)

## What [method edit] does but showing it (also for tests).
func setup(p_world: MDSWorld, tiles: Dictionary) -> void:
	world = p_world
	_start = tiles.duplicate(true)
	_found_paths = find_tilesets()
	_found.clear()
	_found.add_item("World's", 0)
	for p in _found_paths:
		_found.add_item(p.get_file().get_basename(), _found.item_count)
	_path.text = str(tiles.get("room_tileset", ""))
	var at := _found_paths.find(_path.text)
	_found.select(at + 1 if at >= 0 or _path.text.is_empty() else 0)
	_share.value = roundf(float(tiles.get("accent_share", 0.25)) * 100.0)
	_solid.button_pressed = bool(tiles.get("solid", true))
	_load_terrains()

## The tiles as picked: {room_tileset, looks, accent, accent_share, frame, solid}.
func get_tiles() -> Dictionary:
	var looks: Array = []
	for i in _terrains.size():
		if _uses[i].button_pressed:
			looks.append({"set": _terrains[i][0], "terrain": _terrains[i][1], "weight": int(_weights[i].value), "name": _terrains[i][2]})
	return {"room_tileset": _path.text.strip_edges(), "looks": looks, "accent": _entry(_accent), "accent_share": _share.value / 100.0, "frame": _entry(_frame), "solid": _solid.button_pressed}

## Turns Solid on or off (for tests).
func set_solid(on: bool) -> void:
	_solid.button_pressed = on

## Ticks the look of terrain [param terrain] of set [param terrain_set] (for tests).
func set_look(terrain_set: int, terrain: int, on: bool, weight := 1) -> void:
	for i in _terrains.size():
		if int(_terrains[i][0]) == terrain_set and int(_terrains[i][1]) == terrain:
			_uses[i].button_pressed = on
			_weights[i].value = weight

## Picks the accent ([param index] into the tileset's terrains; -1 none) (for tests).
func set_accent(index: int) -> void:
	_accent.select(index + 1)

func set_frame(index: int) -> void:
	_frame.select(index + 1)

## The tileset's terrains shown: [[set, terrain, name]].
func get_terrains() -> Array:
	return _terrains

## The TileSet resources (.tres) in the project, outside the plugin, its tests and hidden folders.
static func find_tilesets(dir := "res://") -> PackedStringArray:
	var out := PackedStringArray()
	_scan(dir, out, 0)
	out.sort()
	return out

static func _scan(dir: String, out: PackedStringArray, depth: int) -> void:
	if depth > 6 or out.size() >= MAX_TILESETS:
		return
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			var path := dir.path_join(f)
			var file := FileAccess.open(path, FileAccess.READ)
			if file and file.get_line().contains("type=\"TileSet\""):
				out.append(path)
	for d in DirAccess.get_directories_at(dir):
		if not d in SKIP_DIRS and not d.begins_with("."):
			_scan(dir.path_join(d), out, depth + 1)

func _tileset() -> TileSet:
	var p := _path.text.strip_edges()
	if p.is_empty() and world:
		p = str(world.get_setting("room_tileset", ""))
	if p.is_empty():
		p = MDSTilesetFactory.DEFAULT_PATH
	if not ResourceLoader.exists(p):
		return null
	return load(p) as TileSet

func _load_terrains() -> void:
	var keep := get_tiles() if not _terrains.is_empty() else _start
	_terrains.clear()
	for c in _rows.get_children():
		c.free()
	_uses.clear()
	_weights.clear()
	var ts := _tileset()
	if ts:
		for s in ts.get_terrain_sets_count():
			for t in ts.get_terrains_count(s):
				_terrains.append([s, t, ts.get_terrain_name(s, t)])
	_note.text = "" if ts else "No tileset at that path."
	if ts and _terrains.is_empty():
		_note.text = "This tileset has no terrains to paint rooms with."
	var looks: Array = keep.get("looks", [])
	for i in _terrains.size():
		var entry: Array = _terrains[i]
		var use := CheckBox.new()
		use.tooltip_text = "Rooms of the area can be painted in this terrain"
		var weight := SpinBox.new()
		weight.min_value = 1
		weight.max_value = 5
		weight.value = 1
		weight.prefix = "x"
		weight.tooltip_text = "How often this look is picked, against the others"
		for l: Dictionary in looks:
			if int(l.get("set", -1)) == int(entry[0]) and int(l.get("terrain", -1)) == int(entry[1]):
				use.button_pressed = true
				weight.value = int(l.get("weight", 1))
		_rows.add_child(use)
		_rows.add_child(MDSUi.label("%s (set %d)" % [entry[2], entry[0]]))
		_rows.add_child(weight)
		_uses.append(use)
		_weights.append(weight)
	_fill_pick(_accent, "None", keep.get("accent", {}))
	_fill_pick(_frame, "The room's own look", keep.get("frame", {}))

func _fill_pick(pick: OptionButton, none: String, chosen: Dictionary) -> void:
	pick.clear()
	pick.add_item(none, 0)
	var sel := 0
	for i in _terrains.size():
		pick.add_item(str(_terrains[i][2]), i + 1)
		if not chosen.is_empty() and int(chosen.get("set", -1)) == int(_terrains[i][0]) and int(chosen.get("terrain", -1)) == int(_terrains[i][1]):
			sel = i + 1
	pick.select(sel)

func _entry(pick: OptionButton) -> Dictionary:
	var i := pick.selected - 1
	if i < 0 or i >= _terrains.size():
		return {}
	return {"set": _terrains[i][0], "terrain": _terrains[i][1], "name": _terrains[i][2]}
