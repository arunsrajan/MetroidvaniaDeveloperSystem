@tool
class_name MDSWorldCanvas
extends Control
## Free-form world map editor for non-linear mode.
##
## Rooms are drawn and placed anywhere in world pixels (any size, any shape made of
## rectangles), grouped into colored areas and connected by named gates, like a
## Hollow Knight map. Room scenes can be dragged in from the FileSystem dock.
##
## Tools: V select/move/resize, R draw room, E extend room (add a rectangle), G gate,
## P pin, B paint, X erase, A area (select and drag a whole area: it stops against the areas
## it meets and connects to them), N generate an area in a box, M paint an area (a stroke
## becomes rooms with doors). Drag from one gate to another to connect them (Shift+drag
## moves a gate).
## Wheel zooms, middle/right drag or left drag on empty space pans, double-click opens the
## scene, Shift+click routes, Delete removes, Ctrl+Z / Ctrl+Y undo/redo, Ctrl+D
## duplicates, arrows nudge by one grid step.
## Several rooms: Ctrl+click adds a room to the selection (or takes it out), Ctrl+drag on empty
## space selects the rooms in a box. Drag one of them to move them all; the Room view, Merge
## and Delete act on all of them. Map images (PNG...) dropped here are imported as rooms.
## Explored in the last playtest ([member show] "explored"): the rooms the game's exploration file
## says were visited get a check mark and the others are dimmed, with the benches found, the pins
## put on the map and a pin where the player last was (see [method MDSWorldGame.read_exploration]).

signal room_selected(room_id: String)
signal room_activated(room_id: String)
signal gate_selected(room_id: String, gate_name: String)
signal context_requested(room_id: String, world_pos: Vector2, local_pos: Vector2)
signal hovered_changed(room_id: String, world_pos: Vector2)
signal view_changed
signal route_requested(from_id: String, to_id: String)
signal pin_requested(world_pos: Vector2)
signal scenes_dropped(files: PackedStringArray, world_pos: Vector2)
## A map image (PNG, JPG...) was dropped on the map, to import as rooms.
signal image_dropped(path: String, world_pos: Vector2)
## The rooms selected together changed (Ctrl+click, Ctrl+drag a box): see [method get_selected_rooms].
signal selection_changed(ids: Array[String])
signal tool_changed(new_tool: int)
signal status_message(text: String)
signal brush_size_changed(size: int)
## An area (or a room in none, "#id") was selected with the Area tool; "" when none is.
signal area_selected(area: String)
## An area was double-clicked with the Area tool (to rename it).
signal area_activated(area: String)
## A box (paint cells) was dragged with the Generate tool.
signal generate_requested(box: Rect2i)
## Merge (Ctrl+M) asks for rooms [param ids] to be merged into [param keep] (see [method merge_selection]).
signal merge_requested(ids: Array[String], keep: String)

enum Tool { SELECT, ROOM, RECT, GATE, PIN, PAINT, ERASE, AREA, GENERATE, AREA_PAINT }
# l10n: text
const TOOL_NAMES: PackedStringArray = ["Select (V)", "Draw room (R)", "Extend room (E)", "Gate (G)", "Pin (P)", "Paint (B)", "Erase (X)", "Area (A)", "Generate area (N)", "Paint area (M)"]
# l10n: text
const TOOL_HINTS: PackedStringArray = [
	"Click to select, drag to move, drag handles to resize, drag from a gate to another gate to connect. Several rooms: Ctrl+click adds one (or takes it out), Ctrl+drag on empty space selects a box of them; drag one to move them all. A whole area: click or drag its name, or Alt+drag any of its rooms (once selected, drag any of its rooms; click one to pick just that room). Alt+drag a name moves only the name. Drop .tscn files here to place scenes, or a map image to import it.",
	"Drag to draw a new room.",
	"Drag to add a rectangle to the selected room (irregular shapes). With several rooms selected, the box is shared out: each extends with the part of it nearest to it.",
	"Click a room edge to add a gate. Drag from a gate to another gate to connect.",
	"Click to place a pin.",
	"Paint the map: drag on empty space for a new room, start inside a room to grow it (Shift: always a new room). [ ] change the brush size.",
	"Erase painted cells from any room. [ ] change the brush size.",
	"Click a room to select its whole area, drag to move the area: it stops against the areas it meets and connects to them (a door where they touch, taken out again when they part). Double-click renames it, arrows nudge it, Delete removes its rooms.",
	"Drag a box: an area is generated in it (rectangle or square, irregular, freeform or hybrid, with curved and slanted sides), split into rooms with doors between them.",
	"Paint an area: the stroke becomes rooms with doors between them. Start inside an area to grow it, on empty space for a new area. [ ] change the brush size.",
]
enum Drag { NONE, PAN, MOVE_ROOM, RESIZE, RUBBER, CONNECT, MOVE_GATE, MOVE_LABEL, PAINT, MOVE_AREA, STROKE, BOX_SELECT, ERASE_BOX }
## How the tools draw rooms. MDS: free-form, on the world grid and paint cells (any size, any
## shape). METSYS: on map cells a screen each, like MetSys' own editor: the Room tool draws a box of
## cells with the left button and erases cells with the right one, Paint and Erase go a cell at a
## time, the Gate tool puts a passage on the border a click is near (a click again takes it out),
## rooms move and resize by whole cells. Switching changes only how the tools draw: the rooms
## already on the map stay as they are, whichever mode drew them.
enum DrawMode { MDS, METSYS }
# l10n: text
const DRAW_MODE_NAMES: PackedStringArray = ["MDS (free-form)", "MetSys (map cells)"]
# l10n: text
const DRAW_MODE_HINTS: PackedStringArray = [
	"Drawing free-form: rooms on the world grid and paint cells, any size and shape.",
	"Drawing like MetSys, on map cells a screen each: Room (R) left-drag draws cells, right-drag erases them; Gate (G) click a cell's border for a passage, again to take it out; rooms move by whole cells. The rooms already drawn stay as they are.",
]

const COLOR_BACKGROUND := Color(0.14, 0.12, 0.12)
const COLOR_GRID := Color(1, 1, 1, 0.04)
const COLOR_SELECT := Color(1.0, 0.92, 0.35)
const COLOR_ROUTE := Color(0.3, 0.95, 1.0)
const COLOR_NO_AREA := Color(0.55, 0.55, 0.6)
const COLOR_EXPLORED := Color(0.62, 0.95, 0.55)
## Playtest colours: no time recorded, little time, the most time.
const COLOR_PLAYTEST_NONE := Color(0.2, 0.2, 0.22)
const COLOR_PLAYTEST_COOL := Color(0.22, 0.42, 0.72)
const COLOR_PLAYTEST_HOT := Color(0.92, 0.26, 0.18)
const MIN_ZOOM := 0.003
const MAX_ZOOM := 2.0

var world: MDSWorld
var analysis: MDSAnalysis
var scene_db: Dictionary = {}
var layer := 0
var color_mode: int = MDSMapCanvas.ColorMode.AREA
var tool: int = Tool.SELECT
## How the tools draw (see [enum DrawMode], [method set_draw_mode]).
var draw_mode: int = DrawMode.MDS
var show := {
	"labels": true, "area_labels": true, "terrain": true, "previews": false, "gates": true,
	"markers": true, "pins": true, "issues": true, "grid": true, "legend": true, "explored": false,
}
## What the last playtest explored (see [method refresh_explored]); empty: nothing found.
var explored: Dictionary = {}
## Where the game writes its exploration files (its user://).
var exploration_dir := "user://"
var marker_filters: Dictionary = {}
var issue_rooms: Dictionary = {} ## id -> highest severity
var selected_room := ""
var selected_gate := ""
var hovered_room := ""
var route: Array[String] = []
var highlight_rooms: Dictionary = {}
## Area given to rooms drawn with the Room tool.
var new_room_area := ""

var zoom := 0.06 ## Screen pixels per world pixel.
var pan := Vector2(40, 40)

var _overlay: Control
var _rooms_layer: Node2D
var _marks_layer: Node2D
## The pan and zoom the rooms and marks layers were drawn at (they move with the pan since).
var _rooms_pan := Vector2.ZERO
var _marks_pan := Vector2.ZERO
var _layers_zoom := -1.0
var _preview_root: Node2D
var _preview_layer := -9999
var _preview_nodes: Dictionary = {} ## room id -> preview instance
var _preview_sig := 0 ## see [method _preview_signature]
var _silhouettes: Dictionary = {}
var _area_label_rects: Dictionary = {}
var _drag := Drag.NONE
var _drag_button := 0
var _drag_start := Vector2.ZERO ## screen
var _drag_moved := false
var _drag_room := ""
var _drag_gate := ""
var _drag_rect_index := -1
var _drag_handle := -1
var _drag_orig_pan := Vector2.ZERO
var _drag_orig_origin := Vector2.ZERO
var _drag_orig_rect := Rect2()
var _drag_orig_bounds := Rect2()
var _drag_area := ""
var _drag_checkpointed := false
var _mouse := Vector2.ZERO
## Brush width/height in paint cells.
var brush_size := 1
var _paint_room := ""
var _paint_last := Vector2i.ZERO
var _cells_cache: Dictionary = {} ## room id -> [signature, cells]
var _frame_cells_cache: Dictionary = {} ## room id -> [signature, [cells, corner, cell size]] (see [method get_frame_cells])
## The area selected with the Area tool: its name, or "#id" for a room in no area.
var selected_area := ""
## Paint tool: a room painted onto an area gets a door to each room of it that it touches.
var auto_doors := true
## Settings of the areas the Generate and Paint area tools make.
var generator := MDSAreaGenerator.new()
var _area_ids: Array[String] = []
var _area_origins: Dictionary = {}
var _area_labels: Dictionary = {}
var _area_own: Dictionary = {}
var _area_taken: Dictionary = {}
var _area_delta := Vector2i.ZERO
var _stroke: Dictionary = {}
var _stroke_area := ""
## Select tool: the room pressed in the selected area; a click without a drag selects it.
var _area_drill := ""
## Rooms selected together (Ctrl+click, Ctrl+drag a box): id -> true, in the order picked, the
## primary [member selected_room] among them. Empty when one room or none is selected.
var selected_rooms: Dictionary = {}
## What a group move moves: "" an area ([member selected_area]), else the selected rooms.
var _moving_group := ""

func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = " "
	# The rooms, under the scene previews, and the gates, names and marks over them: drawn when
	# the map or the zoom changes, only moved when the view pans (a map of hundreds of rooms pans
	# smoothly).
	_rooms_layer = Node2D.new()
	_rooms_layer.draw.connect(_draw_rooms)
	add_child(_rooms_layer, false, Node.INTERNAL_MODE_FRONT)
	_preview_root = Node2D.new()
	add_child(_preview_root, false, Node.INTERNAL_MODE_FRONT)
	_marks_layer = Node2D.new()
	_marks_layer.draw.connect(_draw_marks)
	add_child(_marks_layer, false, Node.INTERNAL_MODE_FRONT)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay, false, Node.INTERNAL_MODE_BACK)

# --- Public API ------------------------------------------------------------------------

func set_data(p_world: MDSWorld, p_analysis: MDSAnalysis, p_scene_db: Dictionary) -> void:
	if not is_same(p_scene_db, scene_db) or p_world != world:
		_silhouettes.clear()
		_preview_layer = -9999
	var other := p_world != world
	world = p_world
	if other and wants_explored():
		refresh_explored()
	analysis = p_analysis
	scene_db = p_scene_db
	if not world or not world.has_room(selected_room):
		selected_room = ""
		selected_gate = ""
	if not world or MDSAreaTools.group_rooms(world, selected_area, layer).is_empty():
		selected_area = ""
	_prune_selection()
	_update_previews()
	redraw()

func set_layer(p_layer: int) -> void:
	if layer != p_layer:
		layer = p_layer
		hovered_room = ""
		if not selected_rooms.is_empty():
			selected_rooms.clear()
			selection_changed.emit(get_selected_rooms())
		_update_previews()
		redraw()

## The rooms selected: the ones selected together (Ctrl+click, Ctrl+drag), else the selected
## room, else none.
func get_selected_rooms() -> Array[String]:
	var out: Array[String] = []
	if not world:
		return out
	if selected_rooms.size() >= 2:
		for id: String in selected_rooms:
			if world.has_room(id) and world.get_room_layer(id) == layer:
				out.append(id)
		return out
	if world.has_room(selected_room):
		out.append(selected_room)
	return out

## Selects [param ids] together ([param primary] the one the Inspector shows: the first by
## default). One room or none selects it alone.
func select_rooms(ids: Array, primary := "") -> void:
	selected_rooms.clear()
	for id in ids:
		if world and world.has_room(str(id)) and world.get_room_layer(str(id)) == layer:
			selected_rooms[str(id)] = true
	var keys: Array = selected_rooms.keys()
	if primary.is_empty() or not selected_rooms.has(primary):
		primary = str(keys[0]) if not keys.is_empty() else ""
	if selected_rooms.size() < 2:
		selected_rooms.clear()
	if not selected_area.is_empty():
		selected_area = ""
		area_selected.emit("")
	selected_room = primary
	selected_gate = ""
	room_selected.emit(primary)
	selection_changed.emit(get_selected_rooms())
	redraw()

## Takes the rooms selected together out of the selection (the primary room stays selected).
func clear_room_selection() -> void:
	if selected_rooms.is_empty():
		return
	selected_rooms.clear()
	selection_changed.emit(get_selected_rooms())
	redraw()

## Drops rooms gone (undo, delete) or on another layer from the selection.
func _prune_selection() -> void:
	if selected_rooms.is_empty():
		return
	var before := selected_rooms.size()
	for id: String in selected_rooms.keys():
		if not world or not world.has_room(id) or world.get_room_layer(id) != layer:
			selected_rooms.erase(id)
	if selected_rooms.size() < 2:
		selected_rooms.clear()
	if selected_rooms.size() != before:
		selection_changed.emit(get_selected_rooms())

## Ctrl+click on [param room]: into the selection, or out of it.
func _toggle_room(room: String) -> void:
	if selected_rooms.is_empty():
		# Start from what is selected: a room, or an area's rooms.
		if not selected_area.is_empty():
			for id in MDSAreaTools.group_rooms(world, selected_area, layer):
				selected_rooms[id] = true
		elif world.has_room(selected_room):
			selected_rooms[selected_room] = true
	if selected_rooms.has(room):
		selected_rooms.erase(room)
		if selected_room == room:
			var keys: Array = selected_rooms.keys()
			selected_room = str(keys.back()) if not keys.is_empty() else ""
	else:
		selected_rooms[room] = true
		selected_room = room
	if selected_rooms.size() < 2:
		selected_rooms.clear()
	if not selected_area.is_empty():
		selected_area = ""
		area_selected.emit("")
	selected_gate = ""
	room_selected.emit(selected_room)
	selection_changed.emit(get_selected_rooms())
	var n := get_selected_rooms().size()
	status_message.emit("%d rooms selected: drag one to move them all; right-click for the Room view or Merge. Ctrl+click adds or takes out a room." % n if n >= 2 else "%s selected." % selected_room)
	redraw()

func set_tool(p_tool: int) -> void:
	tool = p_tool
	_drag = Drag.NONE
	_stroke.clear()
	tool_changed.emit(tool)
	status_message.emit(TOOL_HINTS[tool])
	redraw()

## Switches how the tools draw (see [enum DrawMode]). The rooms on the map are left as they are.
func set_draw_mode(mode: int) -> void:
	draw_mode = clampi(mode, 0, DRAW_MODE_NAMES.size() - 1)
	_drag = Drag.NONE
	_stroke.clear()
	status_message.emit(DRAW_MODE_HINTS[draw_mode])
	redraw()

## Whether the tools draw on MetSys-style map cells (see [enum DrawMode]).
func is_metsys() -> bool:
	return draw_mode == DrawMode.METSYS and world != null

## A map cell of the MetSys mode (world px): a screen, the world's default room size.
func map_cell() -> Vector2:
	return world.get_default_room_size()

## The map cell [param world_pos] is in.
func map_cell_at(world_pos: Vector2) -> Vector2i:
	return Vector2i((world_pos / map_cell()).floor())

## Map cell [param c]'s rectangle (world px).
func map_cell_rect(c: Vector2i) -> Rect2:
	return Rect2(Vector2(c) * map_cell(), map_cell())

## [param v] on the map cells' corners in the MetSys mode, else on the world grid.
func snap_point(v: Vector2) -> Vector2:
	if is_metsys():
		var m := map_cell()
		return (v / m).round() * m
	return world.snap(v)

## The map cells from the one at [param a] to the one at [param b] (world px), both in: a box.
func map_box(a: Vector2, b: Vector2) -> Rect2:
	var c0 := map_cell_at(a)
	var c1 := map_cell_at(b)
	return Rect2(Vector2(c0.min(c1)) * map_cell(), Vector2((c0 - c1).abs() + Vector2i.ONE) * map_cell())

## The paint cells whose middles are in [param box] (world px).
func paint_cells_in(box: Rect2) -> Array:
	var out: Array = []
	var s := world.get_paint_cell()
	var c0 := Vector2i((box.position / s - Vector2(0.5, 0.5)).ceil())
	var c1 := Vector2i((box.end / s - Vector2(0.5, 0.5)).ceil()) - Vector2i.ONE
	for y in range(c0.y, c1.y + 1):
		for x in range(c0.x, c1.x + 1):
			out.append(Vector2i(x, y))
	return out

## MetSys mode, Room tool: the map cells in [param box] (world px) become a room, but for those
## another room has (MetSys rooms don't overlap). Returns the room made, or "".
func draw_cells_room(box: Rect2) -> String:
	var cells := paint_cells_in(box)
	if cells.is_empty():
		return ""
	if not cells.any(func(c: Vector2i) -> bool: return world.room_at_cell(c, layer).is_empty()):
		status_message.emit("Those cells are taken: rooms don't overlap. Right-drag erases cells.")
		return ""
	world.checkpoint()
	var id := world.add_room_from_cells(cells, layer, new_room_area)
	if id.is_empty():
		return ""
	selected_room = id
	selected_gate = ""
	room_selected.emit(id)
	var n := box.size / map_cell()
	status_message.emit("Drew %s (%d x %d cells). Right-drag erases cells; the Gate tool puts passages on the borders." % [id, roundi(n.x), roundi(n.y)])
	return id

## MetSys mode: the map cells in [param box] (world px) are taken out of every room on the layer
## (rooms left with none are removed). Returns the rooms that changed.
func erase_cells_box(box: Rect2) -> Array[String]:
	var changed: Array[String] = []
	var cells := paint_cells_in(box)
	if not cells.any(func(c: Vector2i) -> bool: return not world.room_at_cell(c, layer).is_empty()):
		return changed
	world.checkpoint()
	changed = world.erase_cells(cells, layer)
	if not world.has_room(selected_room):
		selected_room = ""
		selected_gate = ""
		room_selected.emit("")
	status_message.emit("Erased cells from %s." % ", ".join(changed))
	return changed

## MetSys mode, Gate tool: a click at [param world_pos] near the border of a map cell puts a
## passage there, like MetSys: a door on each side, connected, between two rooms; a door to
## nowhere on a room's outer wall. A click on a passage there takes it out. Returns whether the
## map changed.
func toggle_passage(world_pos: Vector2) -> bool:
	var edge := passage_edge(world_pos)
	if edge.is_empty():
		return false
	var p: Vector2 = edge.point
	var n: Vector2 = edge.normal
	var depth := minf(map_cell().x, map_cell().y) * 0.25
	var a := world.room_at(p - n * depth, layer, true)
	var b := world.room_at(p + n * depth, layer, true)
	if a.is_empty() and b.is_empty():
		status_message.emit("No room there: passages go on a room's border.")
		return false
	if a == b:
		status_message.emit("Both sides are %s: a passage goes between cells of two rooms, or on a room's outer wall." % a)
		return false
	var near := minf(map_cell().x, map_cell().y) / 3.0
	var found: Array = []
	for id in [a, b]:
		if id.is_empty():
			continue
		for g in world.get_gates(id):
			if world.get_gate_world_pos(id, g).distance_to(p) <= near:
				found.append([id, g])
	world.checkpoint()
	if not found.is_empty():
		for f: Array in found:
			world.remove_gate(f[0], f[1])
		selected_gate = ""
		status_message.emit("Passage taken out.")
		return true
	var made: Array[String] = []
	for id in [a, b]:
		if not id.is_empty():
			made.append("%s.%s" % [id, world.add_gate(id, p)])
	if made.size() == 2:
		world.connect_gates(a, made[0].get_slice(".", 1), b, made[1].get_slice(".", 1))
		status_message.emit("Passage %s <-> %s. Click it again to take it out." % [made[0], made[1]])
	else:
		status_message.emit("Passage %s to nowhere (no room beyond yet). Click it again to take it out." % made[0])
	return true

## The border of a map cell nearest [param world_pos], when it is within a third of a cell:
## {point: its middle, normal: out of the cell it is in}. Empty when none is that near.
func passage_edge(world_pos: Vector2) -> Dictionary:
	var r := map_cell_rect(map_cell_at(world_pos))
	var d := {
		Vector2.LEFT: world_pos.x - r.position.x, Vector2.RIGHT: r.end.x - world_pos.x,
		Vector2.UP: world_pos.y - r.position.y, Vector2.DOWN: r.end.y - world_pos.y,
	}
	var best := Vector2.ZERO
	var best_d := INF
	for k: Vector2 in d:
		# Measured in cell sizes: a screen-shaped cell has nearer top and bottom borders.
		var rel: float = d[k] / (r.size.x if k.x != 0 else r.size.y)
		if rel < best_d:
			best_d = rel
			best = k
	if best_d > 0.34:
		return {}
	var mid := r.get_center() + best * r.size / 2.0
	return {"point": mid, "normal": best}

func set_show(key: String, value: bool) -> void:
	show[key] = value
	if key == "previews":
		_preview_layer = -9999
		_update_previews()
	if key == "explored" and value:
		refresh_explored()
	redraw()

## Reads again what the last playtest explored ([method MDSWorldGame.read_exploration]). Done
## when Explored is turned on, another world opens, and the editor gets the focus back (after a
## playtest).
func refresh_explored() -> void:
	explored = MDSWorldGame.read_exploration(world, exploration_dir) if world else {}
	redraw()

## Whether something on the map shows the last playtest (Explored, or the Playtest colours).
func wants_explored() -> bool:
	return bool(show.explored) or color_mode == MDSMapCanvas.ColorMode.PLAYTEST

## Sets how rooms are coloured ([enum MDSMapCanvas.ColorMode]); the Playtest colours read the
## last playtest first.
func set_color_mode(mode: int) -> void:
	color_mode = mode
	if mode == MDSMapCanvas.ColorMode.PLAYTEST:
		refresh_explored()
	redraw()

## Seconds the last playtest spent in room [param id] (0: none recorded).
func playtest_seconds(id: String) -> float:
	var t: Variant = explored.get("seconds", {})
	return float(t.get(id, 0.0)) if t is Dictionary and typeof(t.get(id)) in [TYPE_INT, TYPE_FLOAT] else 0.0

## How many times the player died in room [param id] in the last playtest.
func playtest_deaths(id: String) -> int:
	var d: Variant = explored.get("deaths", {})
	return int(d.get(id, 0)) if d is Dictionary and typeof(d.get(id)) in [TYPE_INT, TYPE_FLOAT] else 0

## The most seconds the last playtest spent in one room of the world (0: none recorded).
func playtest_most_seconds() -> float:
	var most := 0.0
	var t: Variant = explored.get("seconds", {})
	if t is Dictionary:
		for id: String in t:
			if world and world.has_room(id):
				most = maxf(most, playtest_seconds(id))
	return most

## Room [param id]'s Playtest colour: from cool (little time) to hot (the most time of any
## room), dark when no time was recorded there.
func playtest_color(id: String) -> Color:
	var secs := playtest_seconds(id)
	var most := playtest_most_seconds()
	if secs <= 0.0 or most <= 0.0:
		return COLOR_PLAYTEST_NONE
	return COLOR_PLAYTEST_COOL.lerp(COLOR_PLAYTEST_HOT, clampf(secs / most, 0.0, 1.0))

## [param seconds] in words: "45s", "2m 05s", "1h 03m".
static func duration_text(seconds: float) -> String:
	var s := int(round(seconds))
	if s < 60:
		return "%ds" % s
	if s < 3600:
		return "%dm %02ds" % [s / 60, s % 60]
	return "%dh %02dm" % [s / 3600, (s % 3600) / 60]

## The last playtest's times and deaths, in words (for the status bar).
func playtest_summary() -> String:
	if not world or (explored.get("seconds", {}) as Dictionary if explored.get("seconds", {}) is Dictionary else {}).is_empty():
		return "No playtest times yet: play the game (F5 or Play from here), then come back to the editor."
	var long_id := ""
	var death_id := ""
	var deaths := 0
	for id in world.get_room_ids():
		if long_id.is_empty() or playtest_seconds(id) > playtest_seconds(long_id):
			long_id = id
		var d := playtest_deaths(id)
		deaths += d
		if d > 0 and (death_id.is_empty() or d > playtest_deaths(death_id)):
			death_id = id
	var text := "Last playtest: most time in %s (%s)" % [long_id, duration_text(playtest_seconds(long_id))]
	if death_id.is_empty():
		return text + ", no deaths."
	return text + ", most deaths in %s (%d); %d death%s in all." % [death_id, playtest_deaths(death_id), deaths, "" if deaths == 1 else "s"]

## What [member explored] holds, in words (for the status bar).
func explored_summary() -> String:
	if explored.is_empty():
		return "Nothing explored yet: play the game (F5 or Play from here), then come back to the editor."
	var on_layer := 0
	var seen := 0
	for id in world.get_room_ids():
		if world.get_room_layer(id) == layer:
			on_layer += 1
			if id in explored.get("visited", []):
				seen += 1
	var last: Dictionary = explored.get("last", {})
	var where := ", last in %s" % last.room if world.has_room(str(last.get("room", ""))) else ""
	return "Explored in the last playtest: %d of the layer's %d rooms%s (%s, %s)." % [seen, on_layer, where, str(explored.file).get_file(), Time.get_datetime_string_from_unix_time(int(explored.time) + int(Time.get_time_zone_from_system().bias) * 60, true)]

## Call after the scene files behind rooms changed (e.g. rescans).
func refresh_previews() -> void:
	_preview_layer = -9999
	_silhouettes.clear()
	_update_previews()
	redraw()

func redraw() -> void:
	queue_redraw()
	_overlay.queue_redraw()
	_rooms_layer.queue_redraw()
	_marks_layer.queue_redraw()

func world_to_screen(p: Vector2) -> Vector2:
	return pan + p * zoom

func screen_to_world(p: Vector2) -> Vector2:
	return (p - pan) / zoom

func world_rect_to_screen(r: Rect2) -> Rect2:
	return Rect2(world_to_screen(r.position), r.size * zoom)

func set_zoom(value: float, anchor := Vector2(-1, -1)) -> void:
	if anchor.x < 0:
		anchor = size / 2.0
	var w := screen_to_world(anchor)
	zoom = clampf(value, MIN_ZOOM, MAX_ZOOM)
	pan = anchor - w * zoom
	_after_view_change()

func fit_to_layer() -> void:
	if not world:
		return
	var b := world.get_layer_bounds(layer)
	if not b.has_area() or size.x <= 0 or size.y <= 0:
		return
	var margin := 70.0
	# Room for area names beside the map, but never more than a fifth of the width each side.
	var side := minf(200.0, size.x * 0.2) if show.area_labels and not world.get_areas().is_empty() else margin
	side = maxf(side, minf(margin, size.x * 0.1))
	zoom = clampf(minf((size.x - side * 2) / b.size.x, (size.y - margin * 2) / b.size.y), MIN_ZOOM, MAX_ZOOM)
	pan = size / 2.0 - b.get_center() * zoom
	_after_view_change()

func center_on(world_pos: Vector2) -> void:
	pan = size / 2.0 - world_pos * zoom
	_after_view_change()

func center_on_room(id: String) -> void:
	if world and world.has_room(id):
		center_on(world.get_room_bounds(id).get_center())

func _after_view_change() -> void:
	_preview_root.position = pan
	_preview_root.scale = Vector2(zoom, zoom)
	# Only panned, within what was drawn round the view: the rooms and marks drawn move with it.
	if zoom == _layers_zoom and _drawn_view().encloses(Rect2(_rooms_pan - pan, size)) and _drawn_view().encloses(Rect2(_marks_pan - pan, size)):
		_rooms_layer.position = pan - _rooms_pan
		_marks_layer.position = pan - _marks_pan
		queue_redraw()
		_overlay.queue_redraw()
	else:
		redraw()
	view_changed.emit()

# --- Colors ------------------------------------------------------------------------------

func get_room_color(id: String) -> Color:
	var info: Dictionary = analysis.get_info(id) if analysis else {}
	match color_mode:
		MDSMapCanvas.ColorMode.AREA, MDSMapCanvas.ColorMode.METSYS:
			var area := world.get_room_area(id)
			return world.get_area_color(area) if not area.is_empty() else COLOR_NO_AREA
		MDSMapCanvas.ColorMode.ROOM_TYPE:
			return MDSMapCanvas.TYPE_COLORS.get(info.get("type", ""), MDSMapCanvas.TYPE_COLORS[""])
		MDSMapCanvas.ColorMode.PROGRESSION:
			if analysis and analysis.sphere_of.has(id):
				return MDSMapCanvas.sphere_color(analysis.sphere_of[id], analysis.spheres.size())
			return MDSMapCanvas.COLOR_LOCKED if analysis and id in analysis.locked else MDSMapCanvas.COLOR_DISCONNECTED
		MDSMapCanvas.ColorMode.SAVE_DISTANCE:
			return _save_distance_color(analysis.save_distance.get(id, -1) if analysis else -1)
		MDSMapCanvas.ColorMode.STATUS:
			return MDSMapCanvas.STATUS_COLORS.get(info.get("status", ""), MDSMapCanvas.STATUS_COLORS[""])
		MDSMapCanvas.ColorMode.PLAYTEST:
			return playtest_color(id)
	return COLOR_NO_AREA

func _save_distance_color(d: int) -> Color:
	if d < 0:
		return MDSMapCanvas.COLOR_DISCONNECTED
	if d == 0:
		return MDSMapCanvas.TYPE_COLORS.save
	var warn: int = int(world.get_setting("save_distance_warn", 4))
	return Color(0.25, 0.7, 0.35).lerp(Color(0.85, 0.2, 0.2), clampf(float(d - 1) / maxf(1.0, float(warn)), 0.0, 1.0))

func get_legend() -> Array:
	var items: Array = []
	match color_mode:
		MDSMapCanvas.ColorMode.AREA, MDSMapCanvas.ColorMode.METSYS:
			for a in world.get_areas():
				items.append([a, world.get_area_color(a)])
		MDSMapCanvas.ColorMode.ROOM_TYPE:
			var seen := {}
			for id in world.get_room_ids():
				if analysis:
					seen[analysis.get_info(id).get("type", "")] = true
			for t in MDSMapCanvas.TYPE_COLORS:
				if seen.has(t) and not (t == "" and seen.has("normal")):
					items.append([t.capitalize() if not t.is_empty() else "Normal", MDSMapCanvas.TYPE_COLORS[t]])
		MDSMapCanvas.ColorMode.PROGRESSION:
			if analysis:
				for s in analysis.spheres:
					var text := "Start" if s.index == 0 else "After %s" % ", ".join(analysis.spheres[s.index - 1].gained)
					items.append(["Sphere %d: %s" % [s.index, text], MDSMapCanvas.sphere_color(s.index, analysis.spheres.size())])
			items.append(["Locked", MDSMapCanvas.COLOR_LOCKED])
			items.append(["Not connected", MDSMapCanvas.COLOR_DISCONNECTED])
		MDSMapCanvas.ColorMode.SAVE_DISTANCE:
			var warn: int = int(world.get_setting("save_distance_warn", 4))
			items.append(["Save room", _save_distance_color(0)])
			items.append(["1 room away", _save_distance_color(1)])
			items.append(["%d+ rooms" % (warn + 1), _save_distance_color(warn + 1)])
			items.append(["No save reachable", MDSMapCanvas.COLOR_DISCONNECTED])
		MDSMapCanvas.ColorMode.STATUS:
			for s in MDSMapCanvas.STATUS_COLORS:
				items.append([s.capitalize() if not s.is_empty() else "No status", MDSMapCanvas.STATUS_COLORS[s]])
		MDSMapCanvas.ColorMode.PLAYTEST:
			var most := playtest_most_seconds()
			items.append(["No time recorded", COLOR_PLAYTEST_NONE])
			if most > 0.0:
				items.append(["A moment", COLOR_PLAYTEST_COOL])
				items.append(["Most time (%s)" % duration_text(most), COLOR_PLAYTEST_HOT])
			items.append(["Deaths: the number in the corner", COLOR_PLAYTEST_HOT.lightened(0.3)])
	if show.explored and not explored.is_empty():
		items.append(["Explored in the last playtest", COLOR_EXPLORED])
	return items

func _border_px() -> float:
	return clampf(zoom * 40.0, 1.5, 5.0)

func _gate_px() -> float:
	return clampf(zoom * 70.0, 5.0, 12.0)

# --- Drawing: rooms ------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BACKGROUND)
	if not world:
		return
	if is_metsys():
		_draw_map_cells()
	elif tool in [Tool.PAINT, Tool.ERASE, Tool.AREA_PAINT, Tool.GENERATE]:
		_draw_paint_grid()
	elif show.grid:
		_draw_grid()

## What the rooms and marks layers draw (screen px when drawn): the view and half of it again
## round it, so a pan that far needs no drawing.
func _drawn_view() -> Rect2:
	return Rect2(-size * 0.5, size * 2.0)

## Whether room [param id] is in what the layers draw (see [method _drawn_view]).
func _in_drawn_view(id: String, view: Rect2) -> bool:
	return world_rect_to_screen(world.get_room_bounds(id)).intersects(view)

## The rooms, on [member _rooms_layer] (see [method _after_view_change]).
func _draw_rooms() -> void:
	_rooms_pan = pan
	_layers_zoom = zoom
	_rooms_layer.position = Vector2.ZERO
	if not world:
		return
	var ci: CanvasItem = _rooms_layer
	var style := get_style()
	var b := _border_px()
	var dim := not highlight_rooms.is_empty()
	var glow := style.kind == MDSMapStyle.Kind.GLOW
	if glow:
		_draw_glow_areas(ci, dim)
	var xf := Transform2D(0.0, Vector2(zoom, zoom), 0.0, pan)
	var view := _drawn_view()
	for id in world.get_room_ids():
		if world.get_room_layer(id) != layer or not _in_drawn_view(id, view):
			continue
		var color := get_room_color(id)
		if dim and not highlight_rooms.has(id):
			color = color.darkened(0.65)
		var rects := world.get_world_rects(id)
		# Rooms without a scene keep their full color (a freshly painted map is all of them);
		# their label says "(no scene)".
		var fill := color
		if style.kind == MDSMapStyle.Kind.ATLAS:
			fill = color.lightened(0.2)
		if glow:
			pass
		elif world.has_room_shape(id):
			# Curved and slanted sides: drawn by its outline.
			var band := Color.TRANSPARENT if style.kind == MDSMapStyle.Kind.FLAT else (fill if style.kind == MDSMapStyle.Kind.ATLAS else _style_border_color(style, color))
			MDSMapStyle.draw_outlined_xf(ci, MDSMapStyle.room_polygons(world, id), xf, style.outline_fill(fill), color.darkened(0.5), band, b * 1.6)
		elif style.kind != MDSMapStyle.Kind.FLAT:
			# Its cells counted from its own corner and drawn there: the shape keeps its size and
			# stays on the room, to the pixel, wherever the room is (a room off the paint cells, as
			# a drag by the grid leaves it, was drawn a cell bigger or smaller, and shifted).
			var fc := get_frame_cells(id)
			var corner: Vector2 = fc[1]
			style.draw_room(ci, fc[0], fc[2], func(p: Vector2) -> Vector2: return world_to_screen(p + corner), zoom, fill, _style_border_color(style, color), _passages(id, corner, fc[2]))
		else:
			# Border first, fill on top: rects of one room merge into a single shape.
			for r in rects:
				ci.draw_rect(world_rect_to_screen(r).grow(b), color.darkened(0.5))
			for r in rects:
				ci.draw_rect(world_rect_to_screen(r), fill)
		if show.terrain and not show.previews:
			var path := world.get_scene_path(id)
			var tex := _get_silhouette(path)
			if tex:
				var sr: Rect2 = scene_db[path].silhouette_rect
				ci.draw_texture_rect(tex, world_rect_to_screen(Rect2(world.get_origin(id) + sr.position, sr.size)), false, color.darkened(0.5))

## The glowing style draws each area as one shape: its rooms translucent, a rim around it.
func _draw_glow_areas(ci: CanvasItem, dim: bool) -> void:
	var groups: Dictionary = {} # group -> {cell: room}
	var members: Dictionary = {} # group -> its rooms
	var shaped: Dictionary = {} # groups with a room drawn by its outline
	var fills: Dictionary = {}
	var lit: Dictionary = {}
	for id in world.get_room_ids():
		if world.get_room_layer(id) != layer:
			continue
		var g := MDSAreaTools.group_of(world, id)
		if not groups.has(g):
			groups[g] = {}
			var list: Array[String] = []
			members[g] = list
		members[g].append(id)
		if world.has_room_shape(id):
			shaped[g] = true
		var owner: Dictionary = groups[g]
		# Its own cells (the size it is), on the paint cells nearest where it is: an area is drawn
		# on one grid of cells.
		var fc := get_frame_cells(id)
		var at := Vector2i(((fc[1] as Vector2) / world.get_paint_cell()).round())
		for c: Vector2i in fc[0]:
			owner[c + at] = id
		var color := get_room_color(id)
		if dim and not highlight_rooms.has(id):
			color = color.darkened(0.65)
		else:
			lit[g] = true
		fills[id] = color
	for g: String in groups:
		var rim: Color = fills[g.substr(1)] if g.begins_with("#") else world.get_area_color(g)
		if dim and not lit.has(g):
			rim = rim.darkened(0.65)
		if shaped.has(g):
			var rooms: Dictionary = {}
			for id: String in members[g]:
				rooms[id] = MDSMapStyle.room_polygons(world, id)
			MDSMapStyle.draw_glow_polygons(ci, rooms, world_to_screen, zoom, fills, rim, MDSMapStyle.area_outline(world, members[g]))
		else:
			MDSMapStyle.draw_glow(ci, groups[g], world.get_paint_cell(), world_to_screen, zoom, fills, rim)

func set_brush_size(value: int) -> void:
	brush_size = clampi(value, 1, 8)
	brush_size_changed.emit(brush_size)
	status_message.emit("Brush %dx%d cells" % [brush_size, brush_size])
	_overlay.queue_redraw()

func get_style() -> MDSMapStyle:
	return MDSMapStyle.get_style(str(world.get_setting("map_style", "handdrawn")))

func _style_border_color(style: MDSMapStyle, color: Color) -> Color:
	if style.kind == MDSMapStyle.Kind.METSYS and style.theme.get("default_border_color") is Color:
		return style.theme.default_border_color
	return color.lightened(0.3)

## Paint cells of a room, cached until its shape changes.
func get_cells(id: String) -> Dictionary:
	var room: Dictionary = world.data.rooms.get(id, {})
	var sig := str(room.get("rects", [])) + str(room.get("origin", [])) + str(world.get_paint_cell())
	var cached: Array = _cells_cache.get(id, [])
	if cached.is_empty() or cached[0] != sig:
		cached = [sig, world.get_room_cells(id)]
		_cells_cache[id] = cached
	return cached[1]

## Room [param id]'s cells as the map draws them, [cells, corner, cell size] (see
## [method MDSWorld.get_room_frame_cells]), cached until its shape changes.
func get_frame_cells(id: String) -> Array:
	var room: Dictionary = world.data.rooms.get(id, {})
	var sig := str(room.get("rects", [])) + str(room.get("origin", [])) + str(world.get_paint_cell())
	var cached: Array = _frame_cells_cache.get(id, [])
	if cached.is_empty() or cached[0] != sig:
		var got := world.get_room_frame_cells(id)
		cached = [sig, got]
		_frame_cells_cache[id] = cached
	return cached[1]

## "x,y:side" keys of cell edges that carry a gate (MetSys themes draw passages there), the cells
## of [param cell_size] counted from [param corner] (see [method get_frame_cells]).
func _passages(id: String, corner := Vector2.ZERO, cell_size := Vector2.ZERO) -> Dictionary:
	if cell_size == Vector2.ZERO:
		cell_size = world.get_paint_cell()
	var out: Dictionary = {}
	var inward := {"left": Vector2.RIGHT, "right": Vector2.LEFT, "top": Vector2.DOWN, "bot": Vector2.UP}
	for g in world.get_gates(id):
		var side := world.get_gate_side(id, g)
		if not inward.has(side):
			continue
		var c := Vector2i(((world.get_gate_world_pos(id, g) + inward[side] - corner) / cell_size).floor())
		out["%d,%d:%s" % [c.x, c.y, side]] = true
	return out

## MetSys mode: the map cells, a screen each (and their paint cells, faint, zoomed in).
func _draw_map_cells() -> void:
	var m := map_cell()
	if m.x * zoom < 6.0:
		return
	var lines := PackedVector2Array()
	var fine := PackedVector2Array()
	var s := world.get_paint_cell()
	var show_fine := s.x * zoom >= 10.0 and tool in [Tool.PAINT, Tool.ERASE, Tool.AREA_PAINT, Tool.GENERATE]
	var w0 := screen_to_world(Vector2.ZERO)
	var w1 := screen_to_world(size)
	var x := floorf(w0.x / (s.x if show_fine else m.x)) * (s.x if show_fine else m.x)
	while x <= w1.x:
		var sx := world_to_screen(Vector2(x, 0)).x
		if is_zero_approx(fposmod(x, m.x)):
			lines.append_array([Vector2(sx, 0), Vector2(sx, size.y)])
		else:
			fine.append_array([Vector2(sx, 0), Vector2(sx, size.y)])
		x += s.x if show_fine else m.x
	var y := floorf(w0.y / (s.y if show_fine else m.y)) * (s.y if show_fine else m.y)
	while y <= w1.y:
		var sy := world_to_screen(Vector2(0, y)).y
		if is_zero_approx(fposmod(y, m.y)):
			lines.append_array([Vector2(0, sy), Vector2(size.x, sy)])
		else:
			fine.append_array([Vector2(0, sy), Vector2(size.x, sy)])
		y += s.y if show_fine else m.y
	if not fine.is_empty():
		draw_multiline(fine, Color(1, 1, 1, 0.04))
	if not lines.is_empty():
		draw_multiline(lines, Color(1, 1, 1, 0.12))

func _draw_paint_grid() -> void:
	var s := world.get_paint_cell()
	if s.x * zoom < 6.0:
		return
	var w0 := (screen_to_world(Vector2.ZERO) / s).floor() * s
	var w1 := screen_to_world(size)
	var x := w0.x
	while x <= w1.x:
		var sx := world_to_screen(Vector2(x, 0)).x
		draw_line(Vector2(sx, 0), Vector2(sx, size.y), Color(1, 1, 1, 0.07))
		x += s.x
	var y := w0.y
	while y <= w1.y:
		var sy := world_to_screen(Vector2(0, y)).y
		draw_line(Vector2(0, sy), Vector2(size.x, sy), Color(1, 1, 1, 0.07))
		y += s.y

func _brush_cells(center: Vector2i) -> Array:
	if is_metsys():
		# Whole map cells: the one the paint cell is in, and the brush's others round it.
		var c := map_cell_at(world.cell_to_world_rect(center).get_center())
		var lo_m := -(brush_size - 1) / 2
		var box := Rect2(Vector2(c + Vector2i(lo_m, lo_m)) * map_cell(), Vector2(brush_size, brush_size) * map_cell())
		return paint_cells_in(box)
	var out: Array = []
	var lo := -(brush_size - 1) / 2
	for y in range(lo, lo + brush_size):
		for x in range(lo, lo + brush_size):
			out.append(center + Vector2i(x, y))
	return out

## Cells along the segment from [param a] to [param b], so fast strokes leave no gaps.
func _line_cells(a: Vector2i, b: Vector2i) -> Array:
	var out: Array = []
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in n + 1:
		var t := float(i) / maxf(1.0, float(n))
		var c := Vector2i(Vector2(a).lerp(Vector2(b), t).round())
		if out.is_empty() or out.back() != c:
			out.append(c)
	return out

func _paint_along(from_cell: Vector2i, to_cell: Vector2i) -> void:
	var cells: Dictionary = {}
	for c in _line_cells(from_cell, to_cell):
		for bc in _brush_cells(c):
			cells[bc] = true
	var list: Array = cells.keys()
	if tool == Tool.ERASE:
		var changed := world.erase_cells(list, layer)
		if not world.has_room(selected_room):
			selected_room = ""
			selected_gate = ""
		if not changed.is_empty():
			status_message.emit("Erased from %s" % ", ".join(changed))
		return
	if _paint_room.is_empty() or not world.has_room(_paint_room):
		_paint_room = world.add_room_from_cells(list, layer, new_room_area)
		if not _paint_room.is_empty():
			selected_room = _paint_room
			selected_gate = ""
			room_selected.emit(_paint_room)
	else:
		world.paint_cells(_paint_room, list)

func _draw_grid() -> void:
	var g := world.get_grid()
	var room := world.get_default_room_size()
	var step := Vector2(g, g)
	if g * zoom < 8.0:
		step = room
		if room.x * zoom < 12.0:
			return
	var w0 := (screen_to_world(Vector2.ZERO) / step).floor() * step
	var w1 := screen_to_world(size)
	var x := w0.x
	while x <= w1.x:
		var sx := world_to_screen(Vector2(x, 0)).x
		draw_line(Vector2(sx, 0), Vector2(sx, size.y), COLOR_GRID)
		x += step.x
	var y := w0.y
	while y <= w1.y:
		var sy := world_to_screen(Vector2(0, y)).y
		draw_line(Vector2(0, sy), Vector2(size.x, sy), COLOR_GRID)
		y += step.y

func _get_silhouette(scene_path: String) -> Texture2D:
	if scene_path.is_empty():
		return null
	if not _silhouettes.has(scene_path):
		var img = scene_db.get(scene_path, {}).get("silhouette")
		_silhouettes[scene_path] = ImageTexture.create_from_image(img) if img is Image else null
	return _silhouettes[scene_path]

# --- Drawing: overlay ------------------------------------------------------------------------

func _draw_overlay() -> void:
	var ci := _overlay
	if not world:
		_draw_message("No world open. Use the world picker: New world... or Import from MetSys map.")
		return
	var ids: Array[String] = []
	for id in world.get_room_ids():
		if world.get_room_layer(id) == layer:
			ids.append(id)
	if ids.is_empty():
		_draw_message("Empty layer. Press R and drag to draw a room, or drop .tscn scenes here.")
	if not hovered_room.is_empty() and world.has_room(hovered_room):
		if world.has_room_shape(hovered_room):
			for poly in MDSMapStyle.room_polygons(world, hovered_room):
				ci.draw_colored_polygon(_poly_on_screen(poly), Color(1, 1, 1, 0.1))
		else:
			for r in world.get_world_rects(hovered_room):
				ci.draw_rect(world_rect_to_screen(r), Color(1, 1, 1, 0.1))
	if selected_rooms.size() >= 2:
		_draw_rooms_selection(ci)
	if world.has_room(selected_room) and world.get_room_layer(selected_room) == layer:
		_draw_selection(ci)
	if not selected_area.is_empty():
		_draw_area_selection(ci)
	_draw_drag_feedback(ci)
	_draw_title(ci)
	if show.legend:
		_draw_legend(ci)

## Doors, gates, names, marks and pins, on [member _marks_layer] (see [method _after_view_change]).
func _draw_marks() -> void:
	_marks_pan = pan
	_layers_zoom = zoom
	_marks_layer.position = Vector2.ZERO
	if not world:
		return
	var ci: CanvasItem = _marks_layer
	# The rooms in what is drawn (the area names are placed from all of their rooms).
	var all_ids: Array[String] = []
	var ids: Array[String] = []
	var view := _drawn_view()
	for id in world.get_room_ids():
		if world.get_room_layer(id) == layer:
			all_ids.append(id)
			if _in_drawn_view(id, view):
				ids.append(id)
	_draw_links(ci)
	if show.gates:
		_draw_connections(ci, ids)
	_draw_route(ci)
	if show.explored:
		_draw_explored(ci, ids)
	if show.markers:
		for id in ids:
			_draw_markers(ci, id)
	if show.gates:
		for id in ids:
			_draw_gates(ci, id)
	if show.labels:
		for id in ids:
			_draw_room_label(ci, id)
	if show.area_labels:
		_draw_area_labels(ci, all_ids)
	if show.issues:
		_draw_issue_badges(ci, ids)
	if color_mode == MDSMapCanvas.ColorMode.PLAYTEST:
		_draw_playtest_deaths(ci, ids)
	if show.pins:
		_draw_pins(ci)

func _draw_message(text: String) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_overlay.draw_string(font, Vector2((size.x - w) / 2.0, size.y / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.6))

func _draw_connections(ci: CanvasItem, ids: Array[String]) -> void:
	var b := _border_px()
	for id in ids:
		var gates := world.get_gates(id)
		for gate_name in gates:
			var gate: Dictionary = gates[gate_name]
			var to: String = gate.get("to", "")
			if not world.has_gate(to, gate.get("to_gate", "")) or world.get_room_layer(to) != layer:
				continue
			var back := world.get_gate(to, gate.to_gate)
			var two_way: bool = back.get("to", "") == id and back.get("to_gate", "") == gate_name
			if two_way and to < id:
				continue # drawn from the other side
			var p1 := world_to_screen(world.get_gate_world_pos(id, gate_name))
			var p2 := world_to_screen(world.get_gate_world_pos(to, gate.to_gate))
			var reqs: PackedStringArray = analysis.get_door_requires(MDSWorld.edge_key(id, gate_name, to, gate.to_gate)) if analysis else PackedStringArray()
			var color := get_room_color(id).lightened(0.15)
			var near := p1.distance_to(p2) < maxf(world.get_grid() * 4.0 * zoom, 18.0)
			if near:
				# Short corridor between touching rooms, as on a hand-drawn map.
				ci.draw_line(p1, p2, color.darkened(0.5), b * 3.0 + 2.0)
				ci.draw_line(p1, p2, color, b * 3.0)
			else:
				ci.draw_dashed_line(p1, p2, Color(color, 0.8), 2.0, 8.0)
			var mid := (p1 + p2) / 2.0
			if not reqs.is_empty():
				_draw_lock(ci, mid, 6.0, MDSMapCanvas.ability_color(reqs[0]))
			if not two_way or gate.get("one_way", false):
				var dir := (p2 - p1).normalized() if p1.distance_to(p2) > 1 else Vector2.RIGHT
				var tip := mid + dir * 7.0
				var side := Vector2(-dir.y, dir.x) * 5.0
				ci.draw_colored_polygon(PackedVector2Array([tip, mid - dir * 3.0 + side, mid - dir * 3.0 - side]), Color(1, 0.85, 0.2))

func _draw_links(ci: CanvasItem) -> void:
	for link in world.get_links():
		if not world.has_room(link.a) or not world.has_room(link.b):
			continue
		if world.get_room_layer(link.a) != layer or world.get_room_layer(link.b) != layer:
			continue
		var p1 := world_to_screen(world.get_room_label_pos(link.a))
		var p2 := world_to_screen(world.get_room_label_pos(link.b))
		ci.draw_dashed_line(p1, p2, Color(0.8, 0.6, 1.0, 0.9), 2.0, 5.0)

func _draw_gates(ci: CanvasItem, id: String) -> void:
	var s := _gate_px()
	var font := get_theme_default_font()
	var gates := world.get_gates(id)
	for gate_name in gates:
		var gate: Dictionary = gates[gate_name]
		var p := world_to_screen(world.get_gate_world_pos(id, gate_name))
		var connected := world.has_gate(gate.get("to", ""), gate.get("to_gate", ""))
		var color := Color.WHITE if connected else Color(1, 0.3, 0.3)
		if gate.get("one_way", false):
			color = Color(1, 0.85, 0.2)
		var reqs: Array = gate.get("requires", [])
		if not reqs.is_empty():
			color = MDSMapCanvas.ability_color(reqs[0])
		var r := Rect2(p - Vector2(s, s) / 2.0, Vector2(s, s))
		if gate.get("side", "") == "door":
			ci.draw_circle(p, s * 0.6, color)
			ci.draw_circle(p, s * 0.6, Color.BLACK, false, 1.0)
		else:
			ci.draw_rect(r, color)
			ci.draw_rect(r, Color.BLACK, false, 1.0)
		if id == selected_room and gate_name == selected_gate:
			ci.draw_rect(r.grow(3), COLOR_SELECT, false, 2.0)
		if zoom >= 0.12:
			ci.draw_string_outline(font, p + Vector2(s * 0.7, -s * 0.7), gate_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
			ci.draw_string(font, p + Vector2(s * 0.7, -s * 0.7), gate_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.85))

func _draw_lock(ci: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	ci.draw_arc(center - Vector2(0, r * 0.35), r * 0.5, PI, TAU, 10, color, maxf(1.5, r * 0.25))
	ci.draw_rect(Rect2(center - Vector2(r * 0.75, r * 0.3), Vector2(r * 1.5, r * 1.1)), color)
	ci.draw_rect(Rect2(center - Vector2(r * 0.75, r * 0.3), Vector2(r * 1.5, r * 1.1)), Color.BLACK, false, 1.0)

func _draw_room_label(ci: CanvasItem, id: String) -> void:
	var bounds := world_rect_to_screen(world.get_room_bounds(id))
	if bounds.size.x < 90 or bounds.size.y < 26:
		return
	var info: Dictionary = analysis.get_info(id) if analysis else {}
	var font := get_theme_default_font()
	var fs := int(clampf(bounds.size.y * 0.18, 9, 16))
	var center := world_to_screen(world.get_room_label_pos(id))
	var lines: Array = [[info.get("name", id), Color.WHITE]]
	if info.get("is_boss", false):
		var names: PackedStringArray = info.get("boss_names", PackedStringArray())
		lines.append([", ".join(names) if not names.is_empty() else "Boss", Color(1, 0.6, 0.55)])
	if not world.has_scene_reference(id) and bounds.size.y >= 48:
		lines.append(["(no scene)", Color(1, 1, 1, 0.55)])
	var y := center.y - fs * 1.2 * lines.size() / 2.0 + fs
	for line in lines:
		var text: String = line[0]
		var w := minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, bounds.size.x - 4)
		var pos := Vector2(center.x - w / 2.0, y)
		ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 4, fs, 4, Color(0, 0, 0, 0.85))
		ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, bounds.size.x - 4, fs, line[1])
		y += fs * 1.2

## Big area names beside their rooms, like a hand-made metroidvania map.
func _draw_area_labels(ci: CanvasItem, ids: Array[String]) -> void:
	_area_label_rects.clear()
	var bounds: Dictionary = {}
	var biggest: Dictionary = {} # area -> its biggest room's bounds
	for id in ids:
		var a := world.get_room_area(id)
		if a.is_empty():
			continue
		var rb := world.get_room_bounds(id)
		bounds[a] = rb if not bounds.has(a) else bounds[a].merge(rb)
		if not biggest.has(a) or rb.get_area() > biggest[a].get_area():
			biggest[a] = rb
	var inside := get_style().kind == MDSMapStyle.Kind.GLOW
	var font := get_theme_default_font()
	var fs := int(clampf(14.0 + zoom * 60.0, 14.0, 30.0))
	var layer_center := world_rect_to_screen(world.get_layer_bounds(layer)).get_center()
	for a in bounds:
		var text: String = a.to_upper()
		var tsize := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var custom := world.get_area_label_pos(a)
		var pos: Vector2
		if custom != Vector2.INF:
			pos = world_to_screen(custom)
		elif inside:
			# The glowing atlas look: the name on the area, on its biggest room.
			pos = world_to_screen(biggest[a].get_center()) + Vector2(-tsize.x / 2.0, fs * 0.35)
		else:
			# Outside the map: areas right of the map's center get their name on the right.
			var sb := world_rect_to_screen(bounds[a])
			if sb.get_center().x >= layer_center.x:
				pos = Vector2(sb.end.x + 14.0, sb.get_center().y + fs * 0.35)
			else:
				pos = Vector2(sb.position.x - tsize.x - 14.0, sb.get_center().y + fs * 0.35)
		var color := world.get_area_color(a).lightened(0.25)
		ci.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.05, 0.04, 0.04))
		ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
		_area_label_rects[a] = Rect2(pos - Vector2(0, fs), tsize)

func _draw_markers(ci: CanvasItem, id: String) -> void:
	var meta: Dictionary = scene_db.get(world.get_scene_path(id), {})
	if meta.is_empty():
		return
	var origin := world.get_origin(id)
	var icon := clampf(zoom * 250.0, 8.0, 26.0)
	var groups := [
		["Save Points", "save_points", MDSMapCanvas.SAVEPOINT_TEXTURE],
		["Collectibles", "collectibles", MDSMapCanvas.COLLECTIBLE_TEXTURE],
		["Teleporters", "teleporters", MDSMapCanvas.TELEPORTER_TEXTURE],
		["Shops", "shops", null],
		["Enemies", "enemies", null],
	]
	for g in groups:
		if not marker_filters.get(g[0], false):
			continue
		for entry in meta.get(g[1], []):
			var p := world_to_screen(origin + entry.position)
			if g[2]:
				ci.draw_texture_rect(g[2], Rect2(p - Vector2(icon / 2.0, icon), Vector2(icon, icon)), false)
			elif g[1] == "shops":
				ci.draw_circle(p, icon * 0.4, Color(1, 0.8, 0.2))
			else:
				ci.draw_circle(p, maxf(2.0, icon * 0.15), Color(1, 0.3, 0.3))
	if marker_filters.get("Bosses", false):
		for entry in meta.get("bosses", []):
			_draw_crown(ci, world_to_screen(origin + entry.position), icon * 0.4, Color(1, 0.35, 0.3))

func _draw_crown(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([
		c + Vector2(-r, r * 0.6), c + Vector2(-r, -r * 0.4), c + Vector2(-r * 0.5, r * 0.1),
		c + Vector2(0, -r * 0.7), c + Vector2(r * 0.5, r * 0.1), c + Vector2(r, -r * 0.4), c + Vector2(r, r * 0.6),
	])
	ci.draw_colored_polygon(pts, color)

func _draw_issue_badges(ci: CanvasItem, ids: Array[String]) -> void:
	var font := get_theme_default_font()
	for id in ids:
		if not issue_rooms.has(id):
			continue
		var b := world_rect_to_screen(world.get_room_bounds(id))
		var color: Color = [Color(0.5, 0.75, 1.0), Color(1.0, 0.75, 0.2), Color(1.0, 0.3, 0.3)][issue_rooms[id]]
		var c := Vector2(b.end.x - 8, b.position.y + 8)
		ci.draw_circle(c, 6.0, color)
		ci.draw_string(font, c + Vector2(-2, 4), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.BLACK)

## Playtest colours: each room's deaths, as a number in a dark badge at its bottom left.
func _draw_playtest_deaths(ci: CanvasItem, ids: Array[String]) -> void:
	var font := get_theme_default_font()
	for id in ids:
		var d := playtest_deaths(id)
		if d <= 0:
			continue
		var b := world_rect_to_screen(world.get_room_bounds(id))
		var text := "x%d" % d
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 8.0
		var r := Rect2(Vector2(b.position.x + 4, b.end.y - 20), Vector2(w, 16))
		ci.draw_rect(r, Color(0, 0, 0, 0.75))
		ci.draw_string(font, r.position + Vector2(4, 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COLOR_PLAYTEST_HOT.lightened(0.3))

func _draw_pins(ci: CanvasItem) -> void:
	var font := get_theme_default_font()
	for pin in world.get_pins():
		if int(pin.layer) != layer:
			continue
		var p := world_to_screen(Vector2(float(pin.x), float(pin.y)))
		var color: Color = MDSMapCanvas.PIN_COLORS.get(pin.get("kind", "note"), Color.WHITE)
		ci.draw_line(p, p - Vector2(0, 14), Color.BLACK, 2.0)
		ci.draw_circle(p - Vector2(0, 16), 5.0, color)
		ci.draw_string_outline(font, p + Vector2(8, -12), pin.text, HORIZONTAL_ALIGNMENT_LEFT, 200, 12, 3, Color.BLACK)
		ci.draw_string(font, p + Vector2(8, -12), pin.text, HORIZONTAL_ALIGNMENT_LEFT, 200, 12, color)

func _draw_route(ci: CanvasItem) -> void:
	if route.size() < 2:
		return
	var pts := PackedVector2Array()
	for i in route.size():
		if not world.has_room(route[i]):
			continue
		if world.get_room_layer(route[i]) == layer:
			pts.append(world_to_screen(world.get_room_label_pos(route[i])))
		if i + 1 < route.size():
			var gate := _gate_towards(route[i], route[i + 1])
			if not gate.is_empty() and world.get_room_layer(route[i]) == layer:
				pts.append(world_to_screen(world.get_gate_world_pos(route[i], gate)))
	if pts.size() >= 2:
		ci.draw_polyline(pts, Color(0, 0, 0, 0.6), 6.0, true)
		ci.draw_polyline(pts, COLOR_ROUTE, 3.0, true)
		ci.draw_circle(pts[0], 6.0, COLOR_ROUTE)
		ci.draw_circle(pts[pts.size() - 1], 6.0, Color(1, 0.4, 0.8))

## Explored in the last playtest: rooms not visited dimmed, a check mark on those visited, the
## benches found (the one last rested on brighter), the pins put on the map (with their labels)
## and a pin where the player last was.
func _draw_explored(ci: CanvasItem, ids: Array[String]) -> void:
	if explored.is_empty():
		return
	var visited: Dictionary = {}
	for id in explored.get("visited", []):
		visited[str(id)] = true
	for id in ids:
		if visited.has(id):
			continue
		if world.has_room_shape(id):
			for poly in MDSMapStyle.room_polygons(world, id):
				ci.draw_colored_polygon(_poly_on_screen(poly), Color(0, 0, 0, 0.45))
		else:
			for r in world.get_world_rects(id):
				ci.draw_rect(world_rect_to_screen(r), Color(0, 0, 0, 0.45))
	for id in ids:
		if not visited.has(id):
			continue
		var b := world_rect_to_screen(world.get_room_bounds(id))
		if minf(b.size.x, b.size.y) >= MDSWorldMapView.EXPLORED_MARK_MIN:
			MDSWorldMapView.draw_explored_mark(ci, b.position + Vector2(10, 10), COLOR_EXPLORED)
	var respawn: Dictionary = explored.get("map", {}).get("respawn", {})
	var points: Variant = explored.get("save_points", {})
	if points is Dictionary:
		for id: String in points:
			if not world.has_room(id) or world.get_room_layer(id) != layer:
				continue
			for p in points[id]:
				if not p is Array or p.size() != 2:
					continue
				var lp := Vector2(float(p[0]), float(p[1]))
				var rested := str(respawn.get("room", "")) == id and (respawn.get("position", []) as Array).size() == 2 and lp.distance_to(Vector2(float(respawn.position[0]), float(respawn.position[1]))) < 48.0
				MDSWorldMapView.draw_bench_mark(ci, world_to_screen(world.get_origin(id) + lp), Color(1.0, 0.86, 0.55) if rested else Color(1.0, 0.86, 0.55).darkened(0.25), 1.25 if rested else 1.0)
	var pins: Variant = explored.get("pins", {})
	if pins is Dictionary:
		var font := get_theme_default_font()
		for id: String in pins:
			var pin: Dictionary = pins[id] if pins[id] is Dictionary else {}
			var wp := MDSWorldMapView.pin_position(pin)
			if wp == Vector2.INF or int(pin.get("layer", 0)) != layer:
				continue
			var st := MDSWorldMapView.marker_style(pin)
			var at := world_to_screen(wp)
			MDSWorldMapView.draw_marker(ci, at, st.icon, st.color, 1.2)
			MDSWorldMapView.draw_marker_label(ci, font, at, str(pin.get("label", "")), st.color)
	var last: Dictionary = explored.get("last", {})
	var room := str(last.get("room", ""))
	if world.has_room(room) and world.get_room_layer(room) == layer and (last.get("position", []) as Array).size() == 2:
		var at := world.get_origin(room) + Vector2(float(last.position[0]), float(last.position[1]))
		MDSWorldMapView.draw_player_mark(ci, world_to_screen(at), Color(1.0, 0.42, 0.32), 1.2)

func _gate_towards(a: String, b: String) -> String:
	var gates := world.get_gates(a)
	for gate_name in gates:
		if gates[gate_name].get("to", "") == b:
			return gate_name
	for gate_name in world.get_gates(b):
		var g: Dictionary = world.get_gates(b)[gate_name]
		if g.get("to", "") == a and world.has_gate(a, g.get("to_gate", "")):
			return g.to_gate
	return ""

func _draw_selection(ci: CanvasItem) -> void:
	var rects := world.get_world_rects(selected_room)
	if world.has_room_shape(selected_room):
		for poly in MDSMapStyle.room_polygons(world, selected_room):
			ci.draw_polyline(_poly_on_screen(poly, true), COLOR_SELECT, 2.0)
		# Its rectangles (what the game uses), faintly.
		for r in rects:
			ci.draw_rect(world_rect_to_screen(r), Color(COLOR_SELECT, 0.35), false, 1.0)
	else:
		for r in rects:
			ci.draw_rect(world_rect_to_screen(r).grow(_border_px() + 1.0), COLOR_SELECT, false, 2.0)
	if tool == Tool.SELECT:
		for r in rects:
			if not _has_handles(world_rect_to_screen(r)):
				continue
			for h in _handles(world_rect_to_screen(r)):
				ci.draw_rect(Rect2(h - Vector2(4, 4), Vector2(8, 8)), COLOR_SELECT)
				ci.draw_rect(Rect2(h - Vector2(4, 4), Vector2(8, 8)), Color.BLACK, false, 1.0)

## The selected area's outline and name.
func _draw_area_selection(ci: CanvasItem) -> void:
	var ids := MDSAreaTools.group_rooms(world, selected_area, layer)
	if ids.is_empty():
		return
	if ids.any(func(id: String) -> bool: return world.has_room_shape(id)):
		for poly in MDSMapStyle.area_outline(world, ids):
			var pts := _poly_on_screen(poly, true)
			ci.draw_polyline(pts, Color(COLOR_SELECT, 0.3), 7.0)
			ci.draw_polyline(pts, COLOR_SELECT, 2.0)
	else:
		_draw_cells_outline(ci, MDSAreaTools.cells_of(world, ids), COLOR_SELECT)
	var b := world_rect_to_screen(MDSAreaTools.bounds_of(world, ids))
	var text := "%s  (%d room%s)" % [MDSAreaTools.group_name(selected_area), ids.size(), "" if ids.size() == 1 else "s"]
	var font := get_theme_default_font()
	ci.draw_string_outline(font, b.position + Vector2(0, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.85))
	ci.draw_string(font, b.position + Vector2(0, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COLOR_SELECT)

## The rooms selected together: each one's outline, and how many.
func _draw_rooms_selection(ci: CanvasItem) -> void:
	var ids := get_selected_rooms()
	if ids.size() < 2:
		return
	for id in ids:
		if world.has_room_shape(id):
			for poly in MDSMapStyle.room_polygons(world, id):
				var pts := _poly_on_screen(poly, true)
				ci.draw_polyline(pts, Color(COLOR_SELECT, 0.3), 6.0)
				ci.draw_polyline(pts, COLOR_SELECT, 1.5)
		else:
			for r in world.get_world_rects(id):
				ci.draw_rect(world_rect_to_screen(r).grow(_border_px() + 1.0), Color(COLOR_SELECT, 0.3), false, 6.0)
				ci.draw_rect(world_rect_to_screen(r).grow(_border_px() + 1.0), COLOR_SELECT, false, 1.5)
	var b := world_rect_to_screen(MDSAreaTools.bounds_of(world, ids))
	var text := "%d rooms selected" % ids.size()
	var font := get_theme_default_font()
	ci.draw_string_outline(font, b.position + Vector2(0, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.85))
	ci.draw_string(font, b.position + Vector2(0, -8), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COLOR_SELECT)

func _poly_on_screen(poly: PackedVector2Array, closed := false) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(world_to_screen(p))
	if closed and not poly.is_empty():
		out.append(out[0])
	return out

func _draw_cells_outline(ci: CanvasItem, cells: Dictionary, color: Color) -> void:
	var edges := MDSAreaTools.outline(cells, world.get_paint_cell())
	if edges.is_empty():
		return
	for i in edges.size():
		edges[i] = world_to_screen(edges[i])
	ci.draw_multiline(edges, Color(color, 0.3), 7.0)
	ci.draw_multiline(edges, color, 2.0)

## Rects smaller than this on screen get no resize handles, so clicking a small room
## always moves it (zoom in to resize).
const MIN_HANDLE_RECT := 36.0

func _has_handles(screen_rect: Rect2) -> bool:
	return screen_rect.size.x >= MIN_HANDLE_RECT and screen_rect.size.y >= MIN_HANDLE_RECT

## Corner and edge-middle handle positions: TL, T, TR, R, BR, B, BL, L.
func _handles(r: Rect2) -> Array[Vector2]:
	var c := r.get_center()
	return [r.position, Vector2(c.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, c.y),
		r.end, Vector2(c.x, r.end.y), Vector2(r.position.x, r.end.y), Vector2(r.position.x, c.y)]

func _draw_drag_feedback(ci: CanvasItem) -> void:
	if tool in [Tool.PAINT, Tool.ERASE, Tool.AREA_PAINT] and get_rect().has_point(_mouse):
		var color := Color(1, 0.35, 0.35) if tool == Tool.ERASE else COLOR_SELECT
		if is_metsys():
			# Whole map cells.
			var c := map_cell_at(screen_to_world(_mouse))
			var lo := -(brush_size - 1) / 2
			var box := world_rect_to_screen(Rect2(Vector2(c + Vector2i(lo, lo)) * map_cell(), Vector2(brush_size, brush_size) * map_cell()))
			ci.draw_rect(box, Color(color, 0.25))
			ci.draw_rect(box, color, false, 1.5)
		else:
			for c in _brush_cells(world.world_to_cell(screen_to_world(_mouse))):
				ci.draw_rect(world_rect_to_screen(world.cell_to_world_rect(c)), Color(color, 0.25))
				ci.draw_rect(world_rect_to_screen(world.cell_to_world_rect(c)), color, false, 1.5)
	# MetSys mode, Room tool: the cell under the mouse, where a click draws a room of one cell.
	if is_metsys() and tool == Tool.ROOM and _drag == Drag.NONE and get_rect().has_point(_mouse):
		ci.draw_rect(world_rect_to_screen(map_cell_rect(map_cell_at(screen_to_world(_mouse)))), Color(COLOR_SELECT, 0.6), false, 1.5)
	# MetSys mode, Gate tool: the border a click puts a passage on.
	if is_metsys() and tool == Tool.GATE and _drag == Drag.NONE and get_rect().has_point(_mouse):
		var edge := passage_edge(screen_to_world(_mouse))
		if not edge.is_empty():
			var n: Vector2 = edge.normal
			var along := Vector2(-n.y, n.x) * map_cell() * 0.2
			ci.draw_line(world_to_screen(edge.point - along), world_to_screen(edge.point + along), COLOR_SELECT, 4.0)
	match _drag:
		Drag.PAINT:
			if tool == Tool.PAINT and world.has_room(_paint_room):
				status_message.emit("Painted %s (%d cells). Drop a scene on it, or keep painting; Scenes > Add doors between touching rooms connects neighbors." % [_paint_room, world.get_room_cells(_paint_room).size()])
		Drag.STROKE:
			for c in _stroke:
				ci.draw_rect(world_rect_to_screen(world.cell_to_world_rect(c)), Color(COLOR_SELECT, 0.22))
			_draw_cells_outline(ci, _stroke, COLOR_SELECT)
		Drag.RUBBER when tool == Tool.GENERATE:
			var box := _rubber_cell_box()
			var r := Rect2(Vector2(box.position) * world.get_paint_cell(), Vector2(box.size) * world.get_paint_cell())
			ci.draw_rect(world_rect_to_screen(r), Color(COLOR_SELECT, 0.15))
			ci.draw_rect(world_rect_to_screen(r), COLOR_SELECT, false, 2.0)
			var font := get_theme_default_font()
			ci.draw_string(font, world_to_screen(r.end) + Vector2(6, 14), "%d x %d cells" % [box.size.x, box.size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COLOR_SELECT)
		Drag.ERASE_BOX:
			var r := map_box(screen_to_world(_drag_start), screen_to_world(_mouse))
			ci.draw_rect(world_rect_to_screen(r), Color(1, 0.35, 0.35, 0.22))
			ci.draw_rect(world_rect_to_screen(r), Color(1, 0.35, 0.35), false, 2.0)
			var n := r.size / map_cell()
			ci.draw_string(get_theme_default_font(), world_to_screen(r.end) + Vector2(6, 14), "erase %d x %d cells" % [roundi(n.x), roundi(n.y)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.5, 0.5))
		Drag.RUBBER when is_metsys():
			var r := _rubber_world_rect()
			ci.draw_rect(world_rect_to_screen(r), Color(COLOR_SELECT, 0.2))
			ci.draw_rect(world_rect_to_screen(r), COLOR_SELECT, false, 2.0)
			var n := r.size / map_cell()
			ci.draw_string(get_theme_default_font(), world_to_screen(r.end) + Vector2(6, 14), "%d x %d cells" % [roundi(n.x), roundi(n.y)], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COLOR_SELECT)
		Drag.RUBBER:
			var r := _rubber_world_rect()
			ci.draw_rect(world_rect_to_screen(r), Color(COLOR_SELECT, 0.2))
			ci.draw_rect(world_rect_to_screen(r), COLOR_SELECT, false, 2.0)
			# Extending several rooms: the part each one gets, and its name.
			if tool == Tool.RECT and selected_rooms.size() >= 2:
				var parts := MDSAreaTools.split_extension(world, get_selected_rooms(), r)
				var font_s := get_theme_default_font()
				for id: String in parts:
					var col := get_room_color(id)
					for piece: Rect2 in parts[id]:
						ci.draw_rect(world_rect_to_screen(piece), Color(col, 0.35))
						ci.draw_rect(world_rect_to_screen(piece), Color(col.lightened(0.4), 0.9), false, 1.5)
					var b: Rect2 = parts[id][0]
					ci.draw_string(font_s, world_to_screen(b.position) + Vector2(4, 14), id, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))
			var font := get_theme_default_font()
			ci.draw_string(font, world_to_screen(r.end) + Vector2(6, 14), "%d x %d" % [r.size.x, r.size.y], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COLOR_SELECT)
		Drag.CONNECT when not _drag_moved and is_metsys() and tool == Tool.GATE:
			# A click on a passage takes it out (both of its doors).
			toggle_passage(world.get_gate_world_pos(_drag_room, _drag_gate))
		Drag.CONNECT:
			if _drag_moved:
				ci.draw_line(world_to_screen(world.get_gate_world_pos(_drag_room, _drag_gate)), _mouse, COLOR_SELECT, 2.0)
		Drag.BOX_SELECT:
			var r := Rect2(_drag_start, _mouse - _drag_start).abs()
			ci.draw_rect(r, Color(COLOR_SELECT, 0.1))
			ci.draw_rect(r, COLOR_SELECT, false, 1.5)

func _draw_title(ci: CanvasItem) -> void:
	var font := get_theme_default_font()
	var text := "%s: %s  (layer %d)   Tool: %s" % [world.get_world_name(), world.get_layer_name(layer), layer, TOOL_NAMES[tool]]
	ci.draw_rect(Rect2(Vector2(6, 6), font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14) + Vector2(12, 8)), Color(0, 0, 0, 0.55))
	ci.draw_string(font, Vector2(12, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

func _draw_legend(ci: CanvasItem) -> void:
	var items := get_legend()
	if items.is_empty():
		return
	var font := get_theme_default_font()
	var line_h := 17.0
	var w := 0.0
	for item in items:
		w = maxf(w, font.get_string_size(item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
	var box := Rect2(Vector2(6, size.y - 12 - line_h * items.size()), Vector2(w + 34, line_h * items.size() + 6))
	ci.draw_rect(box, Color(0, 0, 0, 0.6))
	for i in items.size():
		var y := box.position.y + 4 + i * line_h
		ci.draw_rect(Rect2(Vector2(box.position.x + 6, y + 2), Vector2(14, 12)), items[i][1])
		ci.draw_string(font, Vector2(box.position.x + 26, y + 12), items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

# --- Previews ----------------------------------------------------------------------------------

func _update_previews() -> void:
	if not show.previews or not world:
		for child in _preview_root.get_children():
			child.queue_free()
		_preview_nodes.clear()
		_preview_layer = -9999
		return
	# The same rooms and scenes: they only go where their rooms are now (an undo, a nudge, a move
	# made in the Full view), so their contents stay lined up with their outlines.
	var sig := _preview_signature()
	if _preview_layer == layer and sig == _preview_sig:
		for id: String in _preview_nodes:
			_sync_preview_position(id)
		return
	_preview_layer = layer
	_preview_sig = sig
	_preview_nodes.clear()
	for child in _preview_root.get_children():
		child.queue_free()
	for id in world.get_room_ids():
		var path := world.get_scene_path(id)
		if world.get_room_layer(id) != layer or path.is_empty():
			continue
		# A picture made while the game was played (MDSRoomPictures) is much cheaper than the
		# live scene, and is only used while the scene is unchanged since.
		var tex := MDSRoomPictures.load_cached(path)
		if tex:
			var pic := Sprite2D.new()
			pic.centered = false
			pic.texture = tex
			var r := MDSRoomPictures.room_rect(world, id)
			pic.position = world.get_origin(id) + r.position
			pic.scale = r.size / Vector2(tex.get_size())
			pic.set_meta(&"mds_offset", r.position)
			_preview_root.add_child(pic)
			_preview_nodes[id] = pic
			continue
		var packed := load(path) as PackedScene
		if not packed:
			continue
		var instance := packed.instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
		instance.set_meta(&"fake_map", true)
		instance.process_mode = Node.PROCESS_MODE_DISABLED
		if instance is Node2D:
			instance.position = world.get_origin(id)
		_preview_root.add_child(instance)
		_preview_nodes[id] = instance
	_after_view_change()

## Keeps a moved room's live preview in place without reloading every scene.
func _sync_preview_position(id: String) -> void:
	var node = _preview_nodes.get(id)
	if node is Node2D and is_instance_valid(node) and world.has_room(id):
		node.position = world.get_origin(id) + node.get_meta(&"mds_offset", Vector2.ZERO)

## The rooms of the layer with a scene, and their scenes and shapes: the previews are made again
## when it changes, else only moved.
func _preview_signature() -> int:
	var parts: Array = []
	for id in world.get_room_ids():
		if world.get_room_layer(id) == layer:
			var room: Dictionary = world.data.rooms[id]
			parts.append([id, room.get("scene", ""), room.get("scene_path", ""), room.get("rects", [])])
	return hash(parts)

# --- Hit testing -------------------------------------------------------------------------------

func gate_at(screen_pos: Vector2) -> Array:
	var s := _gate_px() * 0.8 + 3.0
	var ids := world.get_room_ids()
	for i in range(ids.size() - 1, -1, -1):
		var id := ids[i]
		if world.get_room_layer(id) != layer:
			continue
		for gate_name in world.get_gates(id):
			if world_to_screen(world.get_gate_world_pos(id, gate_name)).distance_to(screen_pos) <= s:
				return [id, gate_name]
	return []

func _handle_at(screen_pos: Vector2) -> Array:
	if not world.has_room(selected_room) or world.get_room_layer(selected_room) != layer:
		return []
	var rects := world.get_world_rects(selected_room)
	for i in rects.size():
		if not _has_handles(world_rect_to_screen(rects[i])):
			continue
		var hs := _handles(world_rect_to_screen(rects[i]))
		for h in hs.size():
			if hs[h].distance_to(screen_pos) <= 7.0:
				return [i, h]
	return []

func _area_label_at(screen_pos: Vector2) -> String:
	# The names were drawn where the view was then: it may have panned since.
	var at := screen_pos - _marks_layer.position
	for a in _area_label_rects:
		if _area_label_rects[a].grow(4).has_point(at):
			return a
	return ""

func _rubber_world_rect() -> Rect2:
	if is_metsys():
		return map_box(screen_to_world(_drag_start), screen_to_world(_mouse))
	var a := world.snap(screen_to_world(_drag_start))
	var b := world.snap(screen_to_world(_mouse))
	return Rect2(a, b - a).abs()

## The paint cells the Generate tool's box covers.
func _rubber_cell_box() -> Rect2i:
	var a := world.world_to_cell(screen_to_world(_drag_start))
	var b := world.world_to_cell(screen_to_world(_mouse))
	return Rect2i(a.min(b), (a - b).abs() + Vector2i.ONE)

# --- Input ---------------------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if not world:
		return
	if event is InputEventMouseButton:
		_on_mouse_button(event)
	elif event is InputEventMouseMotion:
		_on_mouse_motion(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_on_key(event)

func _on_mouse_button(mb: InputEventMouseButton) -> void:
	_mouse = mb.position
	if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var factor := 1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15
		set_zoom(zoom * pow(factor, maxf(mb.factor, 1.0)), mb.position)
		accept_event()
		return
	# MetSys mode: the right button erases cells with the Room, Paint and Erase tools (a click
	# without a drag still opens the menu, but with Erase, where it erases the cell).
	if mb.button_index == MOUSE_BUTTON_RIGHT and is_metsys() and tool in [Tool.ROOM, Tool.PAINT, Tool.ERASE]:
		if mb.pressed:
			_begin_drag(Drag.ERASE_BOX, mb)
		elif _drag == Drag.ERASE_BOX:
			_drag = Drag.NONE
			if _drag_moved or tool == Tool.ERASE:
				erase_cells_box(map_box(screen_to_world(_drag_start), screen_to_world(mb.position)))
			else:
				var w := screen_to_world(mb.position)
				context_requested.emit(world.room_at(w, layer, true), w, mb.position)
			redraw()
		accept_event()
		return
	if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			_begin_drag(Drag.PAN, mb)
		elif _drag == Drag.PAN and mb.button_index == _drag_button:
			_drag = Drag.NONE
			if mb.button_index == MOUSE_BUTTON_RIGHT and not _drag_moved:
				var w := screen_to_world(mb.position)
				context_requested.emit(world.room_at(w, layer, true), w, mb.position)
		accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if mb.pressed:
		grab_focus()
		_on_left_press(mb)
	else:
		_on_left_release(mb)

func _begin_drag(kind: int, mb: InputEventMouseButton) -> void:
	_drag = kind
	_drag_button = mb.button_index
	_drag_start = mb.position
	_drag_moved = false
	_drag_orig_pan = pan
	_drag_checkpointed = false

func _checkpoint_once() -> void:
	if not _drag_checkpointed:
		world.checkpoint()
		_drag_checkpointed = true

func _on_left_press(mb: InputEventMouseButton) -> void:
	var w := screen_to_world(mb.position)
	var room := world.room_at(w, layer, true)
	match tool:
		Tool.PAINT, Tool.ERASE:
			world.checkpoint()
			_begin_drag(Drag.PAINT, mb)
			var cell := world.world_to_cell(w)
			_paint_last = cell
			_paint_room = ""
			if tool == Tool.PAINT and not mb.shift_pressed:
				_paint_room = world.room_at_cell(cell, layer)
				if not _paint_room.is_empty():
					selected_room = _paint_room
					room_selected.emit(_paint_room)
			_paint_along(cell, cell)
			redraw()
			return
		Tool.ROOM:
			_begin_drag(Drag.RUBBER, mb)
			return
		Tool.RECT:
			# Ctrl+click picks the rooms to extend together.
			if (mb.ctrl_pressed or mb.meta_pressed) and not room.is_empty():
				_toggle_room(room)
				return
			if selected_room.is_empty():
				status_message.emit("Select a room first (Ctrl+click more to extend them together), then drag to add a rectangle to it.")
				return
			_begin_drag(Drag.RUBBER, mb)
			return
		Tool.PIN:
			pin_requested.emit(w)
			return
		Tool.AREA:
			if room.is_empty():
				select_area("")
				_begin_drag(Drag.PAN, mb)
				return
			var group := MDSAreaTools.group_of(world, room)
			select_area(group)
			if mb.double_click:
				if not group.begins_with("#"):
					area_activated.emit(group)
				return
			_begin_area_move(mb)
			return
		Tool.GENERATE:
			_begin_drag(Drag.RUBBER, mb)
			return
		Tool.AREA_PAINT:
			_begin_drag(Drag.STROKE, mb)
			_stroke.clear()
			var cell := world.world_to_cell(w)
			_paint_last = cell
			_stroke_area = world.get_room_area(room) if not room.is_empty() else ""
			_stroke_along(cell, cell)
			redraw()
			return
		Tool.GATE:
			var hit := gate_at(mb.position)
			if not hit.is_empty():
				_select_gate(hit[0], hit[1])
				_begin_drag(Drag.CONNECT, mb)
				_drag_room = hit[0]
				_drag_gate = hit[1]
				return
			if is_metsys():
				# Like MetSys: a click on a cell's border puts a passage there.
				toggle_passage(w)
				redraw()
				return
			if not room.is_empty():
				world.checkpoint()
				var g := world.add_gate(room, w)
				_select_gate(room, g)
				status_message.emit("Added gate %s.%s. Drag from it to another gate to connect." % [room, g])
			return
	# Select tool.
	var label := _area_label_at(mb.position)
	if mb.double_click and not room.is_empty() and label.is_empty():
		room_activated.emit(room)
		return
	# Gates before resize handles: a gate often sits on an edge's middle handle.
	var hit := gate_at(mb.position)
	if not hit.is_empty():
		_select_gate(hit[0], hit[1])
		_begin_drag(Drag.MOVE_GATE if mb.shift_pressed else Drag.CONNECT, mb)
		_drag_room = hit[0]
		_drag_gate = hit[1]
		return
	var handle := _handle_at(mb.position)
	if not handle.is_empty():
		_begin_drag(Drag.RESIZE, mb)
		_drag_room = selected_room
		_drag_rect_index = handle[0]
		_drag_handle = handle[1]
		_drag_orig_rect = world.get_world_rects(selected_room)[handle[0]]
		return
	# An area's name: the whole area (double-click renames it; Alt+drag moves only the name).
	if not label.is_empty():
		if mb.alt_pressed:
			_begin_drag(Drag.MOVE_LABEL, mb)
			_drag_area = label
			return
		select_area(label)
		if mb.double_click:
			area_activated.emit(label)
			return
		_begin_area_move(mb)
		status_message.emit("%s selected: drag to move the whole area (it stops against its neighbours and connects to them). Click one of its rooms to pick just that room." % label)
		return
	var ctrl := mb.ctrl_pressed or mb.meta_pressed
	if room.is_empty():
		if ctrl:
			# Ctrl+drag on empty space: the rooms in a box join the selection.
			_begin_drag(Drag.BOX_SELECT, mb)
			return
		selected_room = ""
		selected_gate = ""
		room_selected.emit("")
		clear_room_selection()
		if not selected_area.is_empty():
			select_area("")
		_begin_drag(Drag.PAN, mb)
		redraw()
		return
	if ctrl:
		_toggle_room(room)
		return
	# A room of the rooms selected together: they all move (a click without a drag picks it alone).
	if selected_rooms.size() >= 2 and selected_rooms.has(room):
		_begin_group_move(mb, get_selected_rooms(), "selection")
		_area_drill = room
		return
	if mb.shift_pressed and not selected_room.is_empty() and selected_room != room:
		route_requested.emit(selected_room, room)
		return
	# Alt+drag a room, or drag a room of the selected area: the whole area.
	var group := MDSAreaTools.group_of(world, room)
	if mb.alt_pressed or (not selected_area.is_empty() and group == selected_area):
		var drill := room if not mb.alt_pressed else ""
		select_area(group)
		_begin_area_move(mb)
		_area_drill = drill
		return
	if not selected_area.is_empty():
		selected_area = ""
		area_selected.emit("")
	clear_room_selection()
	selected_room = room
	selected_gate = ""
	room_selected.emit(room)
	_begin_drag(Drag.MOVE_ROOM, mb)
	_drag_room = room
	_drag_orig_origin = world.get_origin(room)
	_drag_orig_bounds = world.get_room_bounds(room)
	redraw()

func _on_left_release(mb: InputEventMouseButton) -> void:
	var w := screen_to_world(mb.position)
	match _drag:
		Drag.PAINT:
			if tool == Tool.PAINT and auto_doors and world.has_room(_paint_room):
				var n := MDSAreaTools.link_neighbors(world, _paint_room, layer)
				if n > 0:
					status_message.emit("%s: %d door(s) to the rooms of its area it touches (turn Auto doors off to place them yourself)." % [_paint_room, n])
		Drag.MOVE_AREA:
			if _drag_moved and _area_delta != Vector2i.ZERO:
				_settle_area(_area_ids)
			elif not _drag_moved and world.has_room(_area_drill):
				# A click on a room of the selected area (or of the rooms selected together): just that room.
				selected_area = ""
				area_selected.emit("")
				clear_room_selection()
				selected_room = _area_drill
				selected_gate = ""
				room_selected.emit(_area_drill)
			_area_drill = ""
			_moving_group = ""
		Drag.BOX_SELECT:
			if _drag_moved:
				var box := Rect2(screen_to_world(_drag_start), (mb.position - _drag_start) / zoom).abs()
				var ids: Array = get_selected_rooms()
				for id in world.get_room_ids():
					if world.get_room_layer(id) == layer and not ids.has(id) and world.get_room_bounds(id).intersects(box):
						ids.append(id)
				select_rooms(ids, selected_room)
				var n := get_selected_rooms().size()
				status_message.emit("%d rooms selected: drag one to move them all; right-click for the Room view or Merge." % n if n >= 2 else ("%s selected." % selected_room if not selected_room.is_empty() else "No rooms in the box."))
		Drag.STROKE:
			_finish_stroke()
		Drag.RUBBER when tool == Tool.GENERATE:
			var box := _rubber_cell_box()
			if _drag_moved and box.size.x >= 2 and box.size.y >= 2:
				generate_requested.emit(box)
			elif _drag_moved:
				status_message.emit("Drag a bigger box: at least 2 x 2 cells.")
		Drag.RUBBER when is_metsys() and tool == Tool.ROOM:
			# A click draws a room of one cell, a drag one of the box's cells.
			draw_cells_room(_rubber_world_rect())
		Drag.RUBBER when is_metsys() and tool == Tool.RECT:
			if world.has_room(selected_room):
				var free := paint_cells_in(_rubber_world_rect()).filter(func(c: Vector2i) -> bool: return world.room_at_cell(c, layer).is_empty())
				if free.is_empty():
					status_message.emit("Those cells are taken: rooms don't overlap.")
				else:
					world.checkpoint()
					world.paint_cells(selected_room, free)
		Drag.RUBBER:
			var r := _rubber_world_rect()
			if r.size.x >= world.get_grid() and r.size.y >= world.get_grid():
				world.checkpoint()
				if tool == Tool.ROOM:
					var id := world.add_room("Room_01", r, layer, new_room_area)
					selected_room = id
					selected_gate = ""
					room_selected.emit(id)
					status_message.emit("Created %s. Assign a scene in Inspect, or right-click > Create scene." % id)
				elif selected_rooms.size() >= 2:
					extend_rooms(get_selected_rooms(), r)
				elif world.has_room(selected_room):
					world.add_rect(selected_room, r)
		Drag.CONNECT:
			if _drag_moved:
				var target := gate_at(mb.position)
				if target.is_empty():
					var room := world.room_at(w, layer, true)
					if not room.is_empty() and room != _drag_room:
						world.checkpoint()
						var g := world.add_gate(room, w)
						world.connect_gates(_drag_room, _drag_gate, room, g)
						status_message.emit("Connected %s.%s <-> %s.%s" % [_drag_room, _drag_gate, room, g])
				elif target[0] != _drag_room:
					world.checkpoint()
					world.connect_gates(_drag_room, _drag_gate, target[0], target[1])
					status_message.emit("Connected %s.%s <-> %s.%s" % [_drag_room, _drag_gate, target[0], target[1]])
	_drag = Drag.NONE
	redraw()

func _on_mouse_motion(mm: InputEventMouseMotion) -> void:
	_mouse = mm.position
	if _drag == Drag.STROKE:
		var cell := world.world_to_cell(screen_to_world(mm.position))
		if cell != _paint_last:
			_stroke_along(_paint_last, cell)
			_paint_last = cell
		_overlay.queue_redraw()
		accept_event()
		return
	if _drag == Drag.PAINT:
		var cell := world.world_to_cell(screen_to_world(mm.position))
		if cell != _paint_last:
			_paint_along(_paint_last, cell)
			_paint_last = cell
		redraw()
		accept_event()
		return
	if tool in [Tool.PAINT, Tool.ERASE, Tool.AREA_PAINT] or (is_metsys() and tool in [Tool.ROOM, Tool.GATE]):
		_overlay.queue_redraw()
	if _drag != Drag.NONE:
		if mm.position.distance_to(_drag_start) > 3.0:
			_drag_moved = true
		if _drag_moved:
			_apply_drag(mm.position)
		accept_event()
		return
	var w := screen_to_world(mm.position)
	var room := world.room_at(w, layer, true)
	if room != hovered_room:
		hovered_room = room
		_overlay.queue_redraw()
	hovered_changed.emit(room, w)
	# Cursor feedback.
	if tool == Tool.SELECT:
		var handle := _handle_at(mm.position)
		if not gate_at(mm.position).is_empty():
			mouse_default_cursor_shape = CURSOR_CROSS
		elif not handle.is_empty():
			mouse_default_cursor_shape = [CURSOR_FDIAGSIZE, CURSOR_VSIZE, CURSOR_BDIAGSIZE, CURSOR_HSIZE][handle[1] % 4]
		elif not room.is_empty():
			mouse_default_cursor_shape = CURSOR_MOVE
		else:
			mouse_default_cursor_shape = CURSOR_ARROW
	elif tool == Tool.AREA:
		mouse_default_cursor_shape = CURSOR_MOVE if not room.is_empty() else CURSOR_ARROW
	else:
		mouse_default_cursor_shape = CURSOR_CROSS

func _apply_drag(pos: Vector2) -> void:
	var delta_world := (pos - _drag_start) / zoom
	match _drag:
		Drag.PAN:
			pan = _drag_orig_pan + (pos - _drag_start)
			_after_view_change()
			return
		Drag.MOVE_ROOM:
			_checkpoint_once()
			# Snap the room's top-left corner, not its origin, so it lines up with neighbors.
			var snapped := snap_point(_drag_orig_bounds.position + delta_world)
			world.set_origin(_drag_room, _drag_orig_origin + snapped - _drag_orig_bounds.position)
			_sync_preview_position(_drag_room)
		Drag.RESIZE:
			_checkpoint_once()
			var r := _drag_orig_rect
			var p := snap_point(screen_to_world(pos))
			var step := map_cell() if is_metsys() else Vector2.ONE * world.get_grid()
			var left := r.position.x
			var top := r.position.y
			var right := r.end.x
			var bottom := r.end.y
			if _drag_handle in [0, 6, 7]:
				left = minf(p.x, right - step.x)
			if _drag_handle in [2, 3, 4]:
				right = maxf(p.x, left + step.x)
			if _drag_handle in [0, 1, 2]:
				top = minf(p.y, bottom - step.y)
			if _drag_handle in [4, 5, 6]:
				bottom = maxf(p.y, top + step.y)
			var nr := Rect2(left, top, right - left, bottom - top)
			world.set_local_rect(_drag_room, _drag_rect_index, Rect2(nr.position - world.get_origin(_drag_room), nr.size))
		Drag.MOVE_GATE:
			_checkpoint_once()
			world.set_gate_world_pos(_drag_room, _drag_gate, screen_to_world(pos))
		Drag.MOVE_LABEL:
			_checkpoint_once()
			var p := screen_to_world(pos)
			world.set_area_value(_drag_area, "label_pos", [p.x, p.y])
		Drag.MOVE_AREA:
			var s := world.get_paint_cell()
			var want := Vector2i((delta_world / s).round())
			var got := MDSAreaTools.slide(_area_own, _area_taken, _area_delta, want)
			if got != _area_delta:
				_checkpoint_once()
				_area_delta = got
				MDSAreaTools.place(world, _area_ids, _area_origins, Vector2(got) * s, _area_labels)
				for id in _area_ids:
					_sync_preview_position(id)
			if got != want:
				status_message.emit("%s stops against its neighbour. Let go to connect them." % _group_title())
	redraw()

func _on_key(key: InputEventKey) -> void:
	var handled := true
	var ctrl := key.ctrl_pressed or key.meta_pressed
	match key.keycode:
		KEY_Z when ctrl and key.shift_pressed:
			_redo()
		KEY_Z when ctrl:
			if world.undo():
				status_message.emit("Undo")
		KEY_Y when ctrl:
			_redo()
		KEY_D when ctrl:
			if world.has_room(selected_room):
				world.checkpoint()
				selected_room = world.duplicate_room(selected_room)
				room_selected.emit(selected_room)
		KEY_V:
			set_tool(Tool.SELECT)
		KEY_R:
			set_tool(Tool.ROOM)
		KEY_E:
			set_tool(Tool.RECT)
		KEY_G:
			set_tool(Tool.GATE)
		KEY_P:
			set_tool(Tool.PIN)
		KEY_B:
			set_tool(Tool.PAINT)
		KEY_X:
			set_tool(Tool.ERASE)
		KEY_A when ctrl:
			var all: Array = []
			for id in world.get_room_ids():
				if world.get_room_layer(id) == layer:
					all.append(id)
			select_rooms(all, selected_room)
		KEY_A when not ctrl:
			set_tool(Tool.AREA)
		KEY_N when not ctrl:
			set_tool(Tool.GENERATE)
		KEY_M when ctrl:
			merge_selection()
		KEY_M when not ctrl:
			set_tool(Tool.AREA_PAINT)
		KEY_BRACKETLEFT:
			set_brush_size(brush_size - 1)
		KEY_BRACKETRIGHT:
			set_brush_size(brush_size + 1)
		KEY_F:
			fit_to_layer()
		KEY_ESCAPE:
			if tool != Tool.SELECT:
				set_tool(Tool.SELECT)
			elif not selected_rooms.is_empty():
				clear_room_selection()
			else:
				route.clear()
				highlight_rooms.clear()
				redraw()
		KEY_DELETE, KEY_BACKSPACE:
			delete_selection()
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			if selected_rooms.size() >= 2 and tool == Tool.SELECT:
				var d: Vector2i = {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}[key.keycode]
				_nudge_group(get_selected_rooms(), d, "")
			elif not selected_area.is_empty() and (tool == Tool.AREA or not world.has_room(selected_room)):
				var d: Vector2i = {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}[key.keycode]
				nudge_area(d)
			elif world.has_room(selected_room):
				var d: Vector2 = {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}[key.keycode]
				world.checkpoint()
				world.set_origin(selected_room, world.get_origin(selected_room) + d * (map_cell() if is_metsys() else Vector2.ONE * world.get_grid()))
				_sync_preview_position(selected_room)
			else:
				handled = false
		KEY_EQUAL, KEY_KP_ADD:
			set_zoom(zoom * 1.25)
		KEY_MINUS, KEY_KP_SUBTRACT:
			set_zoom(zoom / 1.25)
		_:
			handled = false
	if handled:
		accept_event()
		redraw()

func _redo() -> void:
	if world.redo():
		status_message.emit("Redo")

## Extends rooms [param ids] at once with rectangle [param box] (world px): each gets the part
## of it nearest to it (see [method MDSAreaTools.split_extension]). One undo step. Returns how
## many rooms grew.
func extend_rooms(ids: Array[String], box: Rect2) -> int:
	var parts := MDSAreaTools.split_extension(world, ids, box)
	if parts.is_empty():
		status_message.emit("Rooms cover all of that box already.")
		return 0
	world.checkpoint()
	for id: String in parts:
		for piece: Rect2 in parts[id]:
			world.add_rect(id, piece)
	status_message.emit("Extended %d room(s): %s, each with the part of the box nearest it. Ctrl+Z to undo." % [parts.size(), ", ".join(parts.keys())])
	redraw()
	return parts.size()

## The rooms a merge takes: the rooms selected; one room alone with the rooms it touches (of its
## area, when it has one and touches any of it). Asks for them with [signal merge_requested].
func merge_selection() -> void:
	var ids := get_selected_rooms()
	if ids.size() == 1:
		var id := ids[0]
		var around := MDSAreaTools.touching(world, id, layer)
		var area := world.get_room_area(id)
		var same := around.filter(func(o: String) -> bool: return world.get_room_area(o) == area)
		if not area.is_empty() and not same.is_empty():
			around.assign(same)
		if around.is_empty():
			status_message.emit("%s touches no room to merge with: select rooms side by side (Ctrl+click), then Merge (Ctrl+M)." % id)
			return
		ids.append_array(around)
	if ids.size() < 2:
		status_message.emit("Select the rooms to merge (Ctrl+click, Ctrl+drag a box), or one room to merge with the rooms it touches, then Merge (Ctrl+M).")
		return
	merge_requested.emit(ids, selected_room if ids.has(selected_room) else ids[0])

## Deletes the selected gate, else the selected room; the selected area's rooms when an area
## is selected (Area tool, or its name clicked).
func delete_selection() -> void:
	if selected_rooms.size() >= 2 and tool == Tool.SELECT and selected_gate.is_empty():
		var picked := get_selected_rooms()
		world.checkpoint()
		for id in picked:
			world.remove_room(id)
		selected_rooms.clear()
		selected_room = ""
		room_selected.emit("")
		selection_changed.emit(get_selected_rooms())
		status_message.emit("Deleted %d rooms. Ctrl+Z to undo." % picked.size())
		redraw()
		return
	if not selected_area.is_empty() and (tool == Tool.AREA or not world.has_room(selected_room)):
		var ids := MDSAreaTools.group_rooms(world, selected_area, layer)
		if ids.is_empty():
			return
		world.checkpoint()
		for id in ids:
			world.remove_room(id)
		status_message.emit("Deleted the %d room(s) of %s. Ctrl+Z to undo." % [ids.size(), MDSAreaTools.group_name(selected_area)])
		select_area("")
		redraw()
		return
	if not world.has_room(selected_room):
		return
	world.checkpoint()
	if world.has_gate(selected_room, selected_gate):
		world.remove_gate(selected_room, selected_gate)
		status_message.emit("Deleted gate %s. Ctrl+Z to undo." % selected_gate)
		selected_gate = ""
	else:
		var id := selected_room
		world.remove_room(id)
		selected_room = ""
		room_selected.emit("")
		status_message.emit("Deleted room %s. Ctrl+Z to undo." % id)
	redraw()

# --- Areas ------------------------------------------------------------------------------------

## Selects [param group] (an area's name, or "#id" for a room in none; "" for none).
func select_area(group: String) -> void:
	selected_area = group
	if not group.is_empty():
		selected_room = ""
		selected_gate = ""
		clear_room_selection()
	area_selected.emit(group)
	redraw()

func _begin_area_move(mb: InputEventMouseButton) -> void:
	_begin_group_move(mb, MDSAreaTools.group_rooms(world, selected_area, layer), "")

## Starts moving [param ids] together: an area ([param group] ""), or the rooms selected
## together ("selection"). They move in paint cells and stop against the others.
func _begin_group_move(mb: InputEventMouseButton, ids: Array[String], group: String) -> void:
	_begin_drag(Drag.MOVE_AREA, mb)
	_area_drill = ""
	_moving_group = group
	_area_ids = ids
	_area_origins.clear()
	for id in _area_ids:
		_area_origins[id] = world.get_origin(id)
	_area_labels.clear()
	if group.is_empty() and not selected_area.begins_with("#"):
		_area_labels[selected_area] = world.get_area_label_pos(selected_area)
	_area_own = MDSAreaTools.cells_of(world, _area_ids)
	_area_taken = MDSAreaTools.occupied(world, layer, _area_ids)
	_area_delta = Vector2i.ZERO

## What is being moved, for messages: the area's name, or the number of rooms selected.
func _group_title() -> String:
	if _moving_group == "selection":
		return "The %d rooms" % _area_ids.size()
	return MDSAreaTools.group_name(selected_area)

## Moves the selected area [param d] cells unless that lands it on another, then connects it
## to what it touches.
func nudge_area(d: Vector2i) -> void:
	_nudge_group(MDSAreaTools.group_rooms(world, selected_area, layer), d, selected_area)

## Moves [param ids] [param d] cells unless that lands them on other rooms, then connects them
## to what they touch ([param area]: the area moved, whose name label moves along).
func _nudge_group(ids: Array[String], d: Vector2i, area: String) -> void:
	if ids.is_empty():
		return
	_moving_group = "" if not area.is_empty() else "selection"
	_area_ids = ids
	if not MDSAreaTools.fits(MDSAreaTools.cells_of(world, ids), d, MDSAreaTools.occupied(world, layer, ids)):
		status_message.emit("%s is against its neighbour there." % _group_title())
		return
	world.checkpoint()
	var origins: Dictionary = {}
	for id in ids:
		origins[id] = world.get_origin(id)
	var labels: Dictionary = {}
	if not area.is_empty() and not area.begins_with("#"):
		labels[area] = world.get_area_label_pos(area)
	MDSAreaTools.place(world, ids, origins, Vector2(d) * world.get_paint_cell(), labels)
	for id in ids:
		_sync_preview_position(id)
	_settle_area(ids)
	_moving_group = ""

## After an area moved: doors to the areas it left go, doors to the ones it touches now come.
func _settle_area(ids: Array[String]) -> void:
	var gone := MDSAreaTools.unlink_apart(world, ids)
	var made := MDSAreaTools.link_touching(world, ids, layer)
	var text := "Moved %s." % _group_title()
	if not made.is_empty():
		var parts: PackedStringArray = []
		for m in made:
			parts.append("%s.%s <-> %s.%s" % m)
		text += " Connected: " + ", ".join(parts) + "."
	if gone > 0:
		text += " %d door(s) to areas it left taken out." % gone
	status_message.emit(text)

func _stroke_along(from_cell: Vector2i, to_cell: Vector2i) -> void:
	for c in _line_cells(from_cell, to_cell):
		for bc in _brush_cells(c):
			_stroke[bc] = true

## The Paint area stroke becomes rooms: in the area it started in, else in the area for new
## rooms, else in a new area.
func _finish_stroke() -> void:
	var cells := _stroke.duplicate()
	_stroke.clear()
	var taken := MDSAreaTools.occupied(world, layer)
	if cells.keys().all(func(c: Vector2i) -> bool: return taken.has(c)):
		status_message.emit("Every cell of the stroke is a room already.")
		return
	world.checkpoint()
	var area := _stroke_area
	if area.is_empty() and world.has_area(new_room_area):
		area = new_room_area
	var made_area := area.is_empty()
	if made_area:
		area = generator.random_name(world)
		world.add_area(area, MDSAreaGenerator.free_color(world, world.get_areas().size()))
	var ids := generator.fill(world, cells, layer, area)
	var doors := generator.last_doors
	var links := MDSAreaTools.link_touching(world, MDSAreaTools.group_rooms(world, area, layer), layer)
	select_area(area)
	status_message.emit("%s %s: %d room(s), %d door(s)%s. Double-click it with the Area tool (A) to rename it." % ["New area" if made_area else "Painted onto", area, ids.size(), doors,
		", connected to %d other area(s)" % links.size() if not links.is_empty() else ""])

func _select_gate(room: String, gate_name: String) -> void:
	selected_room = room
	selected_gate = gate_name
	room_selected.emit(room)
	gate_selected.emit(room, gate_name)
	redraw()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_EXIT:
			if not hovered_room.is_empty():
				hovered_room = ""
				_overlay.queue_redraw()
		NOTIFICATION_RESIZED:
			redraw()
		NOTIFICATION_APPLICATION_FOCUS_IN:
			# Back from a playtest: what it explored.
			if wants_explored() and world:
				refresh_explored()
		NOTIFICATION_ENTER_TREE:
			if not get_window().files_dropped.is_connected(_on_files_dropped):
				get_window().files_dropped.connect(_on_files_dropped)
		NOTIFICATION_EXIT_TREE:
			var w := get_window()
			if w and w.files_dropped.is_connected(_on_files_dropped):
				w.files_dropped.disconnect(_on_files_dropped)

# --- Drag and drop from the FileSystem dock --------------------------------------------------

static func _is_image(path: String) -> bool:
	return path.get_extension().to_lower() in MDSRoomCanvas.IMAGE_EXTENSIONS

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not world or not data is Dictionary or data.get("type", "") != "files":
		return false
	for f in data.get("files", []):
		if str(f).ends_with(".tscn") or str(f).ends_with(".scn") or _is_image(str(f)):
			return true
	return false

func _drop_data(at_position: Vector2, data: Variant) -> void:
	var files: PackedStringArray = []
	for f in data.get("files", []):
		if str(f).ends_with(".tscn") or str(f).ends_with(".scn"):
			files.append(f)
		elif _is_image(str(f)):
			image_dropped.emit(str(f), screen_to_world(at_position))
			return
	if not files.is_empty():
		scenes_dropped.emit(files, screen_to_world(at_position))

## A map image dragged in from outside Godot, dropped on the map.
func _on_files_dropped(files: PackedStringArray) -> void:
	if not world or not is_visible_in_tree() or not get_global_rect().has_point(get_global_mouse_position()):
		return
	for f in files:
		if _is_image(f):
			image_dropped.emit(f, screen_to_world(get_local_mouse_position()))
			return

func _get_tooltip(at_position: Vector2) -> String:
	if not world:
		return ""
	var hit := gate_at(at_position)
	if not hit.is_empty():
		var gate := world.get_gate(hit[0], hit[1])
		var text := "Gate %s.%s (%s)" % [hit[0], hit[1], world.get_gate_side(hit[0], hit[1])]
		if gate.has("to"):
			text += "\n-> %s.%s" % [gate.to, gate.get("to_gate", "?")]
		else:
			text += "\nNot connected: drag from it to another gate."
		if not gate.get("requires", []).is_empty():
			text += "\nRequires: " + ", ".join(gate.requires)
		return text
	var id := world.room_at(screen_to_world(at_position), layer, true)
	if id.is_empty():
		return ""
	var info: Dictionary = analysis.get_info(id) if analysis else {}
	var lines: PackedStringArray = [info.get("name", id)]
	var tags: PackedStringArray = []
	for key in ["type", "area", "status"]:
		if not str(info.get(key, "")).is_empty():
			tags.append(str(info[key]).capitalize() if key != "area" else info[key])
	if not tags.is_empty():
		lines.append(" | ".join(tags))
	if info.get("is_boss", false) and not info.boss_names.is_empty():
		lines.append("Boss: " + ", ".join(info.boss_names))
	if not info.get("grants", PackedStringArray()).is_empty():
		lines.append("Grants: " + ", ".join(info.grants))
	if analysis:
		lines.append("Sphere %s, nearest save: %s" % [analysis.sphere_of.get(id, "-"), analysis.save_distance.get(id, "none")])
	var b := world.get_room_bounds(id)
	lines.append("%d x %d px, %d gate(s)" % [b.size.x, b.size.y, world.get_gates(id).size()])
	var path := world.get_scene_path(id)
	lines.append(path if not path.is_empty() else "No scene assigned")
	return "\n".join(lines)
