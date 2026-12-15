@tool
class_name MDSRoomCanvas
extends Control
## The Room view's painting surface: shows a room scene at its real size and paints its
## tile layers (see [MDSRoomPainter]).
##
## Left drag paints with the current brush, middle/right drag pans, the wheel zooms.
## Erase removes the top tile under the brush (stamp, foreground, decoration, terrain, then
## background), or one layer's tiles, or all of them ([member erase_mode]; Shift:
## background only). With a shape (rectangle, irregular blob, curved side), left drag
## spans the shape's box and releasing paints it; Esc cancels. Ctrl+Z / Ctrl+Y undo, redo.
##
## Freeform tool: Draw clicks points (or drags freehand) and closes the shape on its first
## point, a double-click or Enter; with a shape picked, the dragged shape becomes a smooth
## freeform. Edit drags points, Alt+click removes one, double-click on an edge adds one,
## dragging inside moves the shape and Delete removes it.
## Stamps tool: click or drag to place clumps, Shift to remove them.
## Effects tool: drag an effect from the palette onto the room (or pick one and click), click
## one to select it (it shows in the Inspector), drag it to move it, drag the handles on its
## sides and corners to resize it (Shift keeps its shape), Delete removes it. An image file
## dropped on the view opens Trace drawing.
## Place tool: click to place the tiles picked in the tile palette anywhere, at the angle and
## mirror picked there (R / Shift+R turn them), off the grid: a free tile piece (see
## [method MDSRoomPainter.add_tile_piece]) that draws and collides like its layer's tiles.
## Shift+click removes a free tile piece.
## Select tool: click tiles, free tiles, stamps, pictures and freeform shapes to select them
## (Shift or Ctrl adds or removes), or drag a box around them; drag the selection to move it by
## pixels ([member snap_to_grid]: by whole tiles). Tiles moved off the grid become free tiles;
## moved by whole tiles, they stay on the grid. R / Shift+R turn the selection, the arrows
## nudge it a pixel (Shift: a tile), Delete removes it, Esc clears it.
## Resizing: what the Select tool selected, what the Place and Stamps tools placed last and the
## Freeform tool's shape have handles on their sides and corners (as effects do). Dragging one
## resizes it, the opposite side staying (Shift: a corner keeps the shape; [member snap_to_grid]:
## the sides go to the tile grid). Stamps, pictures and free tiles scale; freeform shapes scale
## their points; grid tiles become free tiles.
##
## Full view ([member full]): every room of [member full_layer] shows where it is on the map, at
## its real size, with no room edited until a press in one; [member full_tools] draws rooms and
## moves them (see [MDSFullViewTools]), and scenes dropped on it are placed as rooms.

signal painted
signal status_message(text: String)
## The selected freeform shape changed (null: none).
signal selection_changed(shape: MDSFreeform)
## The selected effect changed (null: none).
signal effect_selected(effect: MDSEnvironmentEffect)
## The effect a click places changed by itself (after placing one): "" for none.
signal effect_pick_changed(effect_id: String)
## An image file was dropped on the view (to trace it).
signal image_dropped(path: String)
## What the Select tool has selected changed (see [member selection], [member selected_cells]).
signal picked_changed
## R / Shift+R under the Place tool: turn the palette's tiles by [param degrees].
signal turn_requested(degrees: float)
## Rooms shown together ([member session]): a press in room [param id], another than the one
## edited. The Room view makes it the one edited (see [method MDSRoomView.activate_room]), and
## the press goes on there.
signal room_pressed(id: String)
## Full view: scene files dropped at [param world_pos] (world px).
signal scenes_dropped(files: PackedStringArray, world_pos: Vector2)

enum Tool { TERRAIN, BACKGROUND, DECOR, ERASE, FOREGROUND, FREEFORM, STAMP, EFFECT, PLACE, SELECT, ANIMATED }
## What the Select tool's clicks and boxes pick: everything, the tiles of one layer (on the grid
## and free), or only items (free tiles, stamps, pictures, freeform shapes).
enum PickLayer { ALL, TERRAIN, BACKGROUND, DECOR, FOREGROUND, ITEMS }
# l10n: text
const PICK_LAYER_NAMES: PackedStringArray = ["Everything", "Terrain tiles", "Background tiles", "Decor tiles", "Foreground tiles", "Items only (free tiles, stamps, pictures, shapes)"]
const PICK_LAYERS := {PickLayer.ALL: ["Foreground", "Decor", "Terrain", "Background"], PickLayer.TERRAIN: ["Terrain"], PickLayer.BACKGROUND: ["Background"],
	PickLayer.DECOR: ["Decor"], PickLayer.FOREGROUND: ["Foreground"], PickLayer.ITEMS: []}
## Collision role of new (and the selected) freeform shapes: the style's, or an override.
enum RoleChoice { STYLE, TERRAIN, PLATFORM_ONE_WAY, PLATFORM, DECOR }
## Freeform tool shapes from MDSShapeGenerators have ids from here on (Column = 100...).
const GENERATOR_BASE := 100
# l10n: text
const ROLE_CHOICE_NAMES: PackedStringArray = ["Style's role", "Terrain", "Platform, one-way", "Platform, two-way", "Decoration (no collision)"]
enum EraseMode { TOP, DECOR, TERRAIN, BACKGROUND, ALL, FOREGROUND }
# l10n: text
const ERASE_MODE_NAMES: PackedStringArray = ["Top tile (stamp, free tiles, foreground, decor, terrain, then background)", "Decor only", "Terrain only", "Background only", "All layers", "Foreground only"]
const TOOL_COLORS: Array[Color] = [Color(0.5, 1, 0.4), Color(0.3, 0.8, 1), Color(1, 0.8, 0.3), Color(1, 0.35, 0.35), Color(0.75, 0.6, 1), Color(0.4, 1, 0.85), Color(1, 0.6, 0.85), Color(0.55, 0.85, 1), Color(1, 0.9, 0.45), Color(0.95, 0.95, 1), Color(0.6, 1, 0.6)]
## Image files Trace drawing reads (dropped on the view).
const IMAGE_EXTENSIONS: PackedStringArray = ["png", "jpg", "jpeg", "webp", "bmp", "tga", "svg"]
## Drag data of an effect from the palette: {"type": DRAG_EFFECT, "effect": id}.
const DRAG_EFFECT := "mds_effect"
## The eight resize handles of a box, as fractions of it: its corners and the middles of its
## sides, clockwise from the top-left (as on the map).
const HANDLES: Array[Vector2] = [Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(1, 1), Vector2(0.5, 1), Vector2(0, 1), Vector2(0, 0.5)]
## The mouse cursor over each handle.
const HANDLE_CURSORS: Array[int] = [Control.CURSOR_FDIAGSIZE, Control.CURSOR_VSIZE, Control.CURSOR_BDIAGSIZE, Control.CURSOR_HSIZE, Control.CURSOR_FDIAGSIZE, Control.CURSOR_VSIZE, Control.CURSOR_BDIAGSIZE, Control.CURSOR_HSIZE]
## How near (screen px) the mouse must be to grab a handle.
const HANDLE_GRAB := 7.0
## How far (screen px) the handles of a selection stand out from its outline (clear of a shape's
## points).
const HANDLE_GAP := 6.0
## Shown with other rooms, a room whose rectangles leave notches in its box goes this far down, under
## the tile layers (-10 to 21) of the others, and its tile layers draw only inside its rectangles.
const NOTCHED_Z := -64
const ROOM_MASK := preload("res://addons/MetroidvaniaDeveloperSystem/ui/room_mask.gdshader")
const MASK_RECTS := 16
## The Full view shows rooms' scenes (every node, as edited) only zoomed in at least this far, or
## further than their pictures are sharp (see [method full_live_zoom]); further out, their
## pictures (see [MDSRoomPictures]), and their outlines until those are drawn.
const FULL_LIVE_ZOOM := 0.2
## At most this many rooms' scenes in the Full view at once (the nearest the view's middle).
const FULL_MAX_LIVE := 40
## Microseconds a frame of the Full view spends bringing in scenes and pictures; the rest comes
## the next frames.
const FULL_FRAME_BUDGET := 8000
## Rooms the Full view draws pictures of at once.
const FULL_BAKES := 2
enum FreeformMode { DRAW, EDIT }

var painter: MDSRoomPainter
var world: MDSWorld
var room_id := ""
## The rooms shown together (see [method MDSRoomView.open_rooms]): [member room_id], edited, and
## the others around it where they are on the map, dimmed. Empty: one room.
var session: Array[String] = []
## The painters of the rooms shown together opened so far (id -> MDSRoomPainter): those rooms
## show their tiles and items with their changes not saved yet; the others their scenes.
var session_painters: Dictionary = {}
var _context: Dictionary = {} ## id -> Node2D holding another room of [member session], where it is
var _context_painter: Dictionary = {} ## id -> the painter whose layers that Node2D holds
## Full view (see [method MDSRoomView.open_full]): every room of [member full_layer] is in
## [member session], shown at its real size; none needs to be edited.
var full := false
var full_layer := 0
## The Full view's own tools (drawing rooms, moving them).
var full_tools: MDSFullViewTools
## Where on the map the view's (0, 0) is while no room is edited (see [method frame_origin]).
var _frame := Vector2.ZERO
## The Full view brings in what it shows a little each frame (see [method _full_step]).
var _full_busy := false
var _full_reads: Dictionary = {} ## scene path -> [task id, Image]: its picture read off the main thread
var _full_bakes: Dictionary = {} ## scene path -> true: its picture being drawn
var _full_to_draw: Dictionary = {} ## scene path -> room id: no picture of it yet, to be drawn
var _full_tex: Dictionary = {} ## scene path -> its picture (null: none comes), as looked for
var _full_skip: Dictionary = {} ## scene path -> true: it doesn't load
var _bounds_cache: Dictionary = {} ## room id -> bounds (see [method _room_bounds])
var _bounds_world: MDSWorld
var _bounds_revision := -1
var tool: int = Tool.TERRAIN
## Fill painted by each tool (see [method MDSRoomPainter.paint_fill]).
var fills: Dictionary = {
	Tool.TERRAIN: {"type": "terrain", "set": 0, "terrain": 0},
	Tool.BACKGROUND: {"type": "kind", "kind": "foliage"},
	Tool.DECOR: {"type": "kind", "kind": "grass"},
	Tool.FOREGROUND: {"type": "color", "color": Color("#03070a")},
}
var brush_size := 2
var erase_mode: int = EraseMode.TOP
var shape: int = MDSTerrainShapes.Shape.BRUSH
var curve: int = MDSTerrainShapes.CurveType.CONVEX
var roughness := 0.0 ## 0..1, "Irregular"
var mirror := false
var curve_count := 3 ## waves, steps or spikes
var zoom := 0.5
var pan := Vector2(20, 20)
## Freeform tool.
var freeform_mode: int = FreeformMode.DRAW
var freeform_style: MDSFreeformStyle
var freeform_group := "Freeform" ## "FreeformBack", "Freeform" or "FreeformFront"
var freeform_solid := true
var freeform_role: int = RoleChoice.STYLE
var selected: MDSFreeform:
	set(v):
		if v != selected:
			selected = v
			selection_changed.emit(v)
## Stamps tool.
var stamp_set: MDSStampSet
var stamp_category := ""
var stamp_group := "StampsFront"
var stamp_scale := 1.0
## Random on: each stamp is any sprite of the category, 80% to 120% of [member stamp_scale],
## flipped half the time and tilted a little. Off: always [member stamp_pick], exactly at
## [member stamp_scale], upright and not flipped.
var stamp_random := true
## Path mode: a drag draws a stroke, and on release the set's pieces are laid along it, turned
## with it (see [MDSPathStamps]). Off: a click places one stamp, a drag a trail of them.
var stamp_path := false
## [MDSPathStamps] options of Path mode (category, scale and random come from the Stamps settings).
var stamp_path_options := {"align": 1.0, "by_slope": false, "stand": "on"}
## What the stamps placed now collide as: "none", "solid" or "platform" (see [MDSStampCollision]).
var stamp_collision := "none"
## The Animated tool: the animated object a click places ([code]*.animated.tres[/code]), its
## layer ([constant MDSRoomPainter.ANIMATED_GROUPS]), size and whether it is mirrored.
var animated: MDSCharacterAnimations
var animated_group := "AnimatedBack"
var animated_scale := 1.0
var animated_flip := false
## How the objects placed play ([enum MDSAnimatedProp.Mode]) and who passing through them sets
## them off ([member MDSAnimatedProp.pass_groups]).
var animated_mode: int = MDSAnimatedProp.Mode.MIXED
var animated_groups: PackedStringArray = MDSAnimatedProp.PASS_GROUPS
## The sprite Random off places: a region index of [member stamp_set] in [member stamp_category]
## (the category's first one while it is not in it).
var stamp_pick := -1
## Effects tool: the effect a click places ("" = none, only selecting).
var effect_id := ""
var selected_effect: MDSEnvironmentEffect:
	set(v):
		# A selection that undo took out (and freed) is replaced too.
		if v != selected_effect or not is_instance_valid(selected_effect):
			selected_effect = v
			if not _quiet_select:
				effect_selected.emit(v)
## Selecting again what was selected (the room opened anew): the Inspector is left as it is.
var _quiet_select := false
## Show the room's weather (its own, else its area's) over the view, as in the game.
var weather_preview := true
## Called before an effect dropped from the palette is placed (the Room view switches to the
## Effects tool).
var before_effect_drop: Callable
var _weather: Node2D
var _weather_spec := ""
## Parts of the room's rects outside its outline on the map (shaded), and what they were made for.
var _shape_shade: Array[PackedVector2Array] = []
var _shape_shade_key := 0
## Show the room's backgrounds behind it: its parallax and its animated background (its own,
## else its area's...).
var parallax_preview := true
var _parallax: Node2D
var _parallax_value := ""
var _background: Node2D
var _background_value := ""
## The layers shown ([MDSRoomLayers] id -> bool; a missing id is shown). See [method set_layers].
var layer_visible: Dictionary = {}
## Effects drawn only in the cave's open air (see [MDSCaveMask]), in the view as in the game.
var clip_effects := true
## The depth of new effects ([enum MDSEnvironmentEffect.Depth]).
var effect_depth: int = MDSEnvironmentEffect.Depth.AUTO
## The edited room's open air, made again as its Terrain is painted.
var cave_mask: MDSCaveMask
var _cave_pending := false
var _effect_drag := 0 ## 0 none, 1 move, 2 resize
var _effect_from := Vector2.ZERO
var _effect_orig := Rect2()
var _effect_moved := false ## the press has moved or resized the effect
var _effect_checkpointed := false ## the press already took an undo step
var _effect_cycle := false ## a click without dragging picks the next effect under it
var _effect_handle := -1 ## the handle a resize drags (see [constant HANDLES])
var _effect_rect0 := Rect2() ## the effect's area when the press started (its own coordinates)
var _effect_offset0 := Vector2.ZERO ## a parallax background's drag_offset when the press started
var _effect_terrain0 := {} ## the shapes made from its layers -> where they were then
var _route_point := -1 ## the point of a moving platform's route (or an elevator's stop) a press drags
var _route_orig := Vector2.ZERO ## that point when the press started
## Last Check room result: {issues, surfaces} (see MDSRoomCheck), drawn over the room until
## the next edit.
var check_result: Dictionary = {}
## Draw the floors of the last check: green where the player gets, red where not.
var show_reachability := true
## Show the room as MDSDepth25D will draw it in the game.
var depth_preview := false
var _depth: MDSDepth25D
## Place and Select: move by whole tiles (on the grid) instead of by pixels.
var snap_to_grid := false
## Place: the tiles to place (a palette fill: {source, region, random, rotation, flip}) and the
## tile layer whose depth they go to.
var place_fill: Dictionary = {}
var place_layer := "Terrain"
## Place and Select: how far R / Shift+R turn (degrees).
var turn_step := 15.0
## Select: what clicks and boxes pick (see [enum PickLayer]).
var pick_layer: int = PickLayer.ALL
## Select: the selected items (free tile pieces, stamps, pictures, freeform shapes)...
var selection: Array[Node2D] = []
## ...and grid tiles: layer name -> {cell: true}.
var selected_cells: Dictionary = {}
var _sel_drag := 0 ## 0 none, 1 box, 2 move
var _sel_from := Vector2.ZERO
var _sel_to := Vector2.ZERO
var _sel_add := false
var _sel_moved := false
var _sel_pick: Dictionary = {} ## what the press picked when it was selected already
var _sel_orig: Dictionary = {} ## node -> position when the move started
var _scale_handle := -1 ## the handle a resize drags (Select, Place, Stamps, Freeform), -1: none
var _scale_from := Vector2.ZERO
var _scale_box := Rect2() ## what is resized: its bounds when the resize started (scene-local)
var _scale_orig: Dictionary = {} ## node -> its transform then (a freeform shape: its points)
var _scale_started := false
var _lifted: Array[TileMapLayer] = [] ## grid tiles taken off the grid for this move
var _place_drag: TileMapLayer ## the piece just placed, following the mouse until release
var _place_from := Vector2.ZERO
var _place_orig := Vector2.ZERO
var _place_pick := Vector2i(-1, -1) ## Random: the tile the next click places

var _view: Node2D
## The room edited: its scene, tile layers and items. Shown with other rooms, a room whose
## rectangles leave notches in its box is drawn under them (see [method _order_room]).
var _room_node: Node2D
## Room id -> the mask its tile layers draw with while shown with others (see [method _order_room]).
var _masks: Dictionary = {}
var _display_scene: Node
var _overlay: Control
var _painting := false
var _panning := 0
var _pan_start := Vector2.ZERO
var _pan_orig := Vector2.ZERO
var _last_cell := Vector2i.ZERO
var _mouse := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _shape_from := Vector2i.ZERO
var _shape_to := Vector2i.ZERO
var _shaping := false
var _shape_seed := 1
var _stroke_erased: Dictionary = {} ## cells already erased in this stroke (one layer each)
var _draft := PackedVector2Array() ## freeform points being drawn (scene-local)
var _draft_press := Vector2.INF ## screen position of the current press while drawing
var _draft_freehand := false
var _drag_vertex := -1
var _drag_move := Vector2.INF ## scene-local point where a shape move started
var _drag_checkpointed := false
var _last_stamp := Vector2.INF
## The stamp the next click places, rolled once so the preview at the mouse shows it (see
## [method next_stamp]), and the settings it was rolled for.
var _stamp_next := {}
var _stamp_key: Array = []
var _stamp_placed_at := Vector2.INF ## where the last stamp went (screen): no preview on top of it until the mouse moves on
var _stamp_stroke := PackedVector2Array() ## Path mode: the stroke being drawn (scene-local)
var _effect_areas := {} ## effect id -> the area a new one covers (see [method _effect_area])
var _hover := false ## the mouse is over the view: the previews at it show
var _hover_shift := false ## ...and Shift is held (a click removes instead of placing)

var _room_vp: SubViewport

## Shows only the CanvasItems on render (visibility) layers [param mask] (see MDSRenderLayers):
## what glows, what bends the picture. 0xFFFFF: everything.
func set_render_mask(mask: int) -> void:
	if not _room_vp:
		return
	if mask & MDSRenderLayers.MASKS and mask != 0xFFFFF:
		# Godot draws an item only if its parents share the layer too (as MDSPipeline arranges in
		# the game).
		for n in _room_node.find_children("*", "CanvasItem", true, false):
			if (n as CanvasItem).visibility_layer & MDSRenderLayers.MASKS:
				MDSRenderLayers.carry_to_parents(n as CanvasItem)
	_room_vp.canvas_cull_mask = mask

func get_render_mask() -> int:
	return _room_vp.canvas_cull_mask if _room_vp else 0xFFFFF

func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	# The room renders in its own SubViewport: layers with their own z_index (Background,
	# Decor) would otherwise escape this control's clipping and draw over other editor panels.
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container, false, Node.INTERNAL_MODE_FRONT)
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	container.add_child(vp)
	_room_vp = vp
	var backdrop := ColorRect.new()
	backdrop.visibility_layer = 0xFFFFF # seen whatever render layer is shown
	backdrop.color = Color(0.06, 0.07, 0.08)
	backdrop.z_index = RenderingServer.CANVAS_ITEM_Z_MIN
	backdrop.position = Vector2(-100000, -100000)
	backdrop.size = Vector2(200000, 200000)
	vp.add_child(backdrop)
	_view = Node2D.new()
	vp.add_child(_view)
	_room_node = Node2D.new()
	_room_node.name = "Room"
	_view.add_child(_room_node)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay, false, Node.INTERNAL_MODE_BACK)
	painted.connect(refresh_layers)
	# The Terrain may have changed: the cave's open air is made again.
	painted.connect(refresh_cave_mask)

## Shows [param p_painter]'s room: the whole scene for context (as the painter opened it: from
## its file, or from the editor), its tile layers editable. With [param keep_view] the view
## stays where it is (the same room opened anew), else it fits the room.
func open(p_world: MDSWorld, id: String, p_painter: MDSRoomPainter, keep_view := false) -> void:
	close()
	world = p_world
	room_id = id
	painter = p_painter
	var packed := painter.packed_scene if painter.packed_scene else load(painter.scene_path) as PackedScene
	if packed:
		_display_scene = packed.instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
		_display_scene.set_meta(&"fake_map", true)
		_display_scene.process_mode = Node.PROCESS_MODE_DISABLED
		for l in _display_scene.find_children("*", "", true, false):
			# The painter's copies are shown instead.
			if l is TileMapLayer or MDSRoomPainter.is_item(l, _display_scene):
				l.visible = false
		_room_node.add_child(_display_scene)
	for n in MDSRoomPainter.LAYER_ORDER:
		var l: TileMapLayer = painter.layers[n]
		if l.get_parent():
			l.get_parent().remove_child(l)
		_room_node.add_child(l)
	# The same room opened anew may go on with the items it showed: they stay in the tree, drawn
	# over the layers.
	if painter.items_root.get_parent() != _room_node:
		if painter.items_root.get_parent():
			painter.items_root.get_parent().remove_child(painter.items_root)
		_room_node.add_child(painter.items_root)
	_room_node.move_child(painter.items_root, -1)
	_order_room(_room_node, room_id)
	# Backgrounds dropped on the room cover it as it is now (it may have been resized since).
	if MDSEnvironment.fit_placed(painter.items_root, room_bounds(), painter.items_root):
		painter.dirty = true
	if not session.is_empty():
		refresh_context()
	selected = null
	selected_effect = null
	set_selection([])
	_draft.clear()
	set_depth_preview(depth_preview)
	cave_mask = null
	refresh_weather()
	_rebuild_cave_mask()
	if keep_view:
		_apply_view()
	else:
		fit()

## What is selected, by name: to select it again in the room opened anew (see [method select_names]).
func selection_names() -> Dictionary:
	return {"items": selection.filter(func(n: Node) -> bool: return is_instance_valid(n)).map(_item_key),
		"cells": selected_cells.duplicate(true),
		"effect": _item_key(selected_effect) if _is_room_effect(selected_effect) else "",
		"shape": _item_key(selected) if is_instance_valid(selected) and selected.get_parent() else ""}

## Selects again what [method selection_names] named, as far as the room still has it. With
## [param quiet] the Inspector is left alone (it may show something else the user is editing).
func select_names(names: Dictionary, quiet := false) -> void:
	var by: Dictionary = {}
	for g in MDSRoomPainter.ITEM_GROUPS:
		for n in painter.items(g):
			by[_item_key(n)] = n
	var nodes: Array = []
	for k in names.get("items", []):
		if by.has(k):
			nodes.append(by[k])
	var cells: Dictionary = {}
	for layer_name in names.get("cells", {}):
		if painter.layers.has(layer_name):
			cells[layer_name] = (names.cells[layer_name] as Dictionary).keys().filter(func(c: Vector2i) -> bool: return painter.layers[layer_name].get_cell_source_id(c) != -1)
	set_selection(nodes, cells)
	_quiet_select = quiet
	selected_effect = by.get(names.get("effect", ""))
	_quiet_select = false
	selected = by.get(names.get("shape", "")) as MDSFreeform

static func _item_key(n: Node) -> String:
	return "%s/%s" % [n.get_parent().name, n.name]

## Whether a stroke, drag or shape is under way (the room is not to be opened anew then).
func is_busy() -> bool:
	return (_painting or _shaping or _sel_drag != 0 or _effect_drag != 0 or _scale_handle >= 0 or _drag_vertex >= 0
		or _drag_move != Vector2.INF or is_instance_valid(_place_drag) or not _draft.is_empty() or _last_stamp != Vector2.INF or not _stamp_stroke.is_empty())

func close() -> void:
	if is_instance_valid(_depth):
		_depth.queue_free()
	_depth = null
	if is_instance_valid(_weather):
		_weather.queue_free()
	_weather = null
	_weather_spec = ""
	if is_instance_valid(_parallax):
		_parallax.queue_free()
	_parallax = null
	_parallax_value = ""
	if is_instance_valid(_background):
		_background.queue_free()
	_background = null
	_background_value = ""
	selected_effect = null
	selection.clear()
	selected_cells.clear()
	_lifted.clear()
	_place_drag = null
	_sel_drag = 0
	if painter:
		for l in painter.layers.values():
			if l.get_parent() == _room_node:
				_room_node.remove_child(l)
		if painter.items_root.get_parent() == _room_node:
			_room_node.remove_child(painter.items_root)
	if is_instance_valid(_display_scene):
		_display_scene.queue_free()
	_display_scene = null
	# The view's (0, 0) stays where the room was on the map (the Full view goes on without it).
	if world:
		_frame = frame_origin()
	painter = null

## Fits the room in the view (with [param all], and rooms shown together: all of them; the Full
## view: every room and outline drawn, or the room edited without [param all]).
func fit(all := true) -> void:
	if not world or size.x <= 0:
		return
	if not world.has_room(room_id) and not full:
		return
	var b := Rect2()
	var first := true
	var rects: Array[Rect2] = []
	if world.has_room(room_id) and painter:
		rects = world.get_local_rects(room_id)
	if all or rects.is_empty():
		rects.append_array(session_rects())
	if full and (all or rects.is_empty()) and full_tools:
		for r in full_tools.outline_bounds():
			rects.append(Rect2(r.position - frame_origin(), r.size))
	if rects.is_empty() and full:
		# Nothing on the layer yet: a few rooms' worth of space around the frame.
		var room := world.get_default_room_size()
		rects.append(Rect2(-room, room * 3.0))
	for r in rects:
		b = r if first else b.merge(r)
		first = false
	if not b.has_area():
		return
	zoom = minf((size.x - 40.0) / b.size.x, (size.y - 40.0) / b.size.y)
	pan = size / 2.0 - b.get_center() * zoom
	_apply_view()

func set_zoom(value: float, anchor := Vector2(-1, -1)) -> void:
	if anchor.x < 0:
		anchor = size / 2.0
	var local := (anchor - pan) / zoom
	# The Full view shows a whole world: further out.
	zoom = clampf(value, 0.004 if full else 0.05, 8.0)
	pan = anchor - local * zoom
	_apply_view()

## Turns the 2.5D preview on or off: the room's terrain extruded toward the middle of the view,
## lit like in the game (see MDSDepth25D). In the Full view, every room's shown.
func set_depth_preview(on: bool) -> void:
	depth_preview = on
	if on and not is_instance_valid(_depth) and (painter or full):
		_depth = MDSDepth25D.new()
		_depth.name = "DepthPreview"
		_depth.preview_in_editor = true
		_depth.sources = _depth_sources()
		_view.add_child(_depth)
		_update_depth_view()
	elif on and is_instance_valid(_depth):
		_sync_depth_sources()
	elif not on and is_instance_valid(_depth):
		_depth.queue_free()
		_depth = null

## What the 2.5D preview extrudes: the room edited's layers and items, and in the Full view the
## rooms shown around it (their scenes come in as the view reaches them).
func _depth_sources() -> Array[Node]:
	var srcs: Array[Node] = []
	if painter:
		srcs.append(painter.items_root)
		for l in painter.layers.values():
			srcs.append(l)
		if is_instance_valid(_display_scene):
			srcs.append(_display_scene)
	if full:
		for box: Node2D in _context.values():
			srcs.append(box)
	return srcs

func _sync_depth_sources() -> void:
	var srcs := _depth_sources()
	if srcs != _depth.sources:
		_depth.sources = srcs
		_depth.rescan()

func _update_depth_view() -> void:
	if is_instance_valid(_depth) and zoom > 0.0:
		_depth.view_override = Rect2(screen_to_local(Vector2.ZERO), size / zoom)

func _apply_view() -> void:
	_view.position = pan
	_view.scale = Vector2(zoom, zoom)
	_update_depth_view()
	_update_masks()
	queue_redraw()
	_overlay.queue_redraw()
	if full:
		_full_schedule()

func screen_to_local(p: Vector2) -> Vector2:
	return (p - pan) / zoom

func local_to_screen(p: Vector2) -> Vector2:
	return pan + p * zoom

# --- Rooms shown together -------------------------------------------------------------------

## Where on the map the view's (0, 0) is: the edited room's origin (its scene's (0, 0)), else (the
## Full view with no room edited) where it was last.
func frame_origin() -> Vector2:
	if world and painter and world.has_room(room_id):
		return world.get_origin(room_id)
	return _frame

## [param world_pos] (world px) in the view's frame (the edited room's scene-local).
func world_to_local(world_pos: Vector2) -> Vector2:
	return world_pos - frame_origin()

func local_to_world(local: Vector2) -> Vector2:
	return local + frame_origin()

## Whether other rooms show around the one edited (rooms shown together, or the Full view).
func _together() -> bool:
	return full or session.size() >= 2

## Whether a room is being edited (the Full view may have none).
func is_editing() -> bool:
	return painter != null and world != null and world.has_room(room_id)

## The rectangles of the other rooms shown together, in the edited room's frame (scene-local).
func session_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not _together() or not world or (not full and not world.has_room(room_id)):
		return out
	var here := frame_origin()
	for id in session:
		if id != room_id and world.has_room(id):
			for r in world.get_world_rects(id):
				out.append(Rect2(r.position - here, r.size))
	return out

## The other room shown together whose rectangles hold [param local] (in the edited room's
## frame) when the edited room's don't, else "".
func other_room_at(local: Vector2) -> String:
	if not _together() or not world or (not full and not world.has_room(room_id)):
		return ""
	if is_editing():
		for r in world.get_local_rects(room_id):
			if r.has_point(local):
				return ""
	var here := frame_origin()
	# The last on top, as the map draws them.
	for i in range(session.size() - 1, -1, -1):
		var id := session[i]
		if (id != room_id or not is_editing()) and world.has_room(id):
			for r in world.get_world_rects(id):
				if r.has_point(local + here):
					return id
	return ""

## Shows the other rooms shown together around the edited one, dimmed, where they are on the
## map: the tiles and items of the ones with a painter open (their changes not saved yet too),
## the scenes of the others. The Full view brings the scenes in as the view reaches them, and
## pictures of the rooms zoomed out (see [method _full_step]).
func refresh_context() -> void:
	_order_room(_room_node, room_id, false)
	# Scenes made or mended since are tried again, pictures looked for again.
	_full_skip.clear()
	_full_tex.clear()
	_full_to_draw.clear()
	var shown: Dictionary = {}
	for id in session:
		shown[id] = true
	for id: String in _context.keys():
		if not world or not shown.has(id) or (id == room_id and is_editing()) or not world.has_room(id) or _context_painter.get(id) != session_painters.get(id) or _context[id].get_meta(&"mds_scene", "") != world.get_scene_path(id):
			_drop_context(id)
	if not _together() or not world or (not full and not world.has_room(room_id)):
		# Leaving the Full view: the pictures being read are taken in still.
		if not full and not _full_reads.is_empty():
			_full_schedule()
		return
	var here := frame_origin()
	for id in session:
		if (id == room_id and is_editing()) or not world.has_room(id):
			continue
		var box: Node2D = _context.get(id)
		if not box:
			box = Node2D.new()
			box.name = "Room_" + id.validate_node_name()
			# The Full view shows the rooms as they are, a little dimmer than the one edited.
			box.modulate = Color(0.92, 0.92, 0.96, 0.9) if full else Color(0.8, 0.8, 0.85, 0.7)
			box.set_meta(&"mds_scene", world.get_scene_path(id))
			_view.add_child(box)
			_view.move_child(box, 0)
			_context[id] = box
		box.position = world.get_origin(id) - here
		_order_room(box, id, false)
		# Rooms with a painter show its tiles (their changes not saved yet); the Full view brings
		# the others in a little at a time.
		if not box.has_meta(&"mds_live") and (session_painters.has(id) or not full):
			_show_live(box, id)
	# A room moved: an L, T or U room's mask goes with it (else its tiles stay cut where it was,
	# only its outline moving).
	_update_masks()
	if full:
		_full_schedule()
	# The 2.5D preview takes in the rooms shown now.
	if depth_preview:
		set_depth_preview(true)

## Rooms [param ids] moved on the map (a drag): their contents go with them, where they are now,
## to the pixel with their outlines, and their masks too; the other rooms are left as they are
## (see [method refresh_context] for any other change).
func move_context(ids: Array[String]) -> void:
	if not world:
		return
	var here := frame_origin()
	var moved := false
	for id in ids:
		var box: Node2D = _context.get(id)
		if is_instance_valid(box) and world.has_room(id):
			box.position = world.get_origin(id) - here
			moved = true
	if moved:
		_update_masks()
		_overlay.queue_redraw()
		if full:
			_full_schedule()

## Shows room [param id]'s scene in [param box] ([param packed]: already loaded), and over it the
## tiles and items of its painter if it has one open.
func _show_live(box: Node2D, id: String, packed: PackedScene = null) -> void:
	_clear_box(box)
	var p: MDSRoomPainter = session_painters.get(id)
	if not packed and p and p.packed_scene:
		packed = p.packed_scene
	if not packed:
		var path := world.get_scene_path(id)
		packed = load(path) as PackedScene if not path.is_empty() and ResourceLoader.exists(path) else null
	if packed:
		var shown := packed.instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
		shown.set_meta(&"fake_map", true)
		shown.process_mode = Node.PROCESS_MODE_DISABLED
		if shown is Node2D:
			(shown as Node2D).transform = Transform2D.IDENTITY
		if p:
			for l in shown.find_children("*", "", true, false):
				if l is TileMapLayer or MDSRoomPainter.is_item(l, shown):
					l.visible = false
		box.add_child(shown)
	if p:
		for n in MDSRoomPainter.LAYER_ORDER:
			var l: TileMapLayer = p.layers[n]
			if l.get_parent():
				l.get_parent().remove_child(l)
			box.add_child(l)
		if p.items_root.get_parent():
			p.items_root.get_parent().remove_child(p.items_root)
		box.add_child(p.items_root)
		_context_painter[id] = p
	box.set_meta(&"mds_live", true)
	# Its layers just came in.
	_order_room(box, id)

## Shows picture [param tex] of room [param id] in [param box], where the room is (a sprite named
## Picture), in place of its scene.
func _show_picture(box: Node2D, id: String, tex: Texture2D) -> void:
	_clear_box(box)
	var r := MDSRoomPictures.room_rect(world, id)
	var s := Sprite2D.new()
	s.name = "Picture"
	s.texture = tex
	s.centered = false
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.position = r.position
	s.scale = r.size / Vector2(tex.get_size()).maxf(1.0)
	box.add_child(s)
	_order_room(box, id)

## Empties [param box] (a room without a painter): its outline alone shows.
func _clear_box(box: Node2D) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.remove_meta(&"mds_live")

## The picture shown in room [param id]'s box, if any.
func shown_picture(id: String) -> Sprite2D:
	var box: Node2D = _context.get(id)
	return box.get_node_or_null(^"Picture") as Sprite2D if box else null

## Whether room [param id]'s scene shows in the view (not only its picture or outline).
func is_room_live(id: String) -> bool:
	var box: Node2D = _context.get(id)
	return box != null and box.has_meta(&"mds_live")

## Whether the Full view is still bringing in scenes or pictures for the view as it is.
func is_full_loading() -> bool:
	return full and _full_busy

# --- The Full view's loading ---------------------------------------------------------------------

## The Full view brings in what it shows from the end of this frame on, a little each frame.
func _full_schedule() -> void:
	if not _full_busy and is_inside_tree():
		_full_busy = true
		_full_run.call_deferred()

func _full_run() -> void:
	while is_inside_tree() and _full_step():
		await get_tree().process_frame
	_full_busy = false

## One frame of the Full view's loading; returns whether there is more to do. The rooms nearest
## the view's middle come first: zoomed in (at least [method full_live_zoom]), the scenes of the
## rooms in view and a quarter of a screen around it, a few a frame (within
## [constant FULL_FRAME_BUDGET], one at least); around them, and zoomed out, the rooms' pictures,
## read from the cache off the main thread, else drawn ([constant FULL_BAKES] at a time). Rooms
## three quarters of a screen out of view let go of their scenes for their pictures (or
## outlines); zoomed out, a scene stays until its room's picture is there. Rooms with a painter
## always show its tiles.
func _full_step() -> bool:
	var more := _full_collect()
	if not full or not world or zoom <= 0.0 or size.x <= 0.0:
		return more
	var t0 := Time.get_ticks_usec()
	var here := frame_origin()
	var view := Rect2(screen_to_local(Vector2.ZERO), size / zoom)
	var reach := maxf(view.size.x, view.size.y)
	var near := view.grow(reach * 0.25)
	var keep := view.grow(reach * 0.75)
	var live := zoom >= full_live_zoom()
	var center := view.get_center()
	var order: Array = []
	for id: String in _context:
		var box: Node2D = _context[id]
		var path: String = box.get_meta(&"mds_scene", "")
		if path.is_empty() or session_painters.has(id) or _full_skip.has(path) or not world.has_room(id):
			continue
		var b := _room_bounds(id)
		b.position -= here
		order.append([(center.clamp(b.position, b.end) - center).length_squared(), id, b, box, path])
	order.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var lives := 0
	var loaded := false
	for e: Array in order:
		# The frame's time spent: only what costs nothing goes on.
		var spent := Time.get_ticks_usec() - t0 > FULL_FRAME_BUDGET
		var id: String = e[1]
		var b: Rect2 = e[2]
		var box: Node2D = e[3]
		var path: String = e[4]
		var is_live := box.has_meta(&"mds_live")
		if live and lives < FULL_MAX_LIVE and b.intersects(keep if is_live else near):
			lives += 1
			if is_live:
				continue
			if spent and loaded:
				more = true
				continue
			var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
			if packed:
				_show_live(box, id, packed)
			else:
				_full_skip[path] = true
			loaded = true
			continue
		var tex: Texture2D = _full_tex.get(path)
		if not b.intersects(keep):
			if is_live:
				if not _full_tex.has(path):
					_full_find_picture(id, path)
					tex = _full_tex.get(path)
				if tex:
					_show_picture(box, id, tex)
				else:
					_clear_box(box)
			continue
		if box.has_node(^"Picture"):
			continue
		if not _full_tex.has(path) and not spent:
			_full_find_picture(id, path)
			tex = _full_tex.get(path)
		if tex:
			if spent:
				more = true
			else:
				_show_picture(box, id, tex)
			continue
		var coming := not _full_tex.has(path)
		if coming:
			more = true
			if _full_to_draw.has(path) and not spent and _full_bakes.size() < FULL_BAKES:
				_full_to_draw.erase(path)
				_full_bake(id, path)
		if is_live:
			# Zoomed out (or past the most scenes): its scene stays until its picture is there.
			if coming and lives < FULL_MAX_LIVE:
				lives += 1
			else:
				_clear_box(box)
	if not _full_bakes.is_empty():
		# The pictures being drawn are drawn only as the editor draws.
		queue_redraw()
	return more

## The zoom from which the Full view shows rooms' scenes rather than their pictures: where the
## pictures get blurry ([member MDSRoomPictures.bake_scale]), [constant FULL_LIVE_ZOOM] at least.
## Below it, a picture looks the same as the scene and costs a sprite (dozens of whole scenes
## drawn made panning slow).
static func full_live_zoom() -> float:
	return maxf(FULL_LIVE_ZOOM, MDSRoomPictures.bake_scale)

## Room [param id]'s bounds (world px), kept until the world changes.
func _room_bounds(id: String) -> Rect2:
	if world != _bounds_world or world.revision != _bounds_revision:
		_bounds_cache.clear()
		_bounds_world = world
		_bounds_revision = world.revision
	var b: Variant = _bounds_cache.get(id)
	if b == null:
		b = world.get_room_bounds(id)
		_bounds_cache[id] = b
	return b

## Looks for room [param id]'s picture: in memory, else on disk (read off the main thread), else
## it is to be drawn. Known at once ([member _full_tex]) when in memory, or when none can be drawn
## (no renderer: headless runs).
func _full_find_picture(id: String, path: String) -> void:
	if _full_reads.has(path) or _full_bakes.has(path) or _full_to_draw.has(path):
		return
	var key := MDSRoomPictures.cache_key(path)
	var tex := MDSRoomPictures.picture(path, key)
	if tex:
		_full_tex[path] = tex
		return
	var file := MDSRoomPictures.cache_file(path, key)
	if FileAccess.file_exists(file):
		# A method of the engine's own (no script function) runs on the other thread.
		var img := Image.new()
		_full_reads[path] = [WorkerThreadPool.add_task(img.load.bind(ProjectSettings.globalize_path(file))), img]
	elif DisplayServer.get_name() == "headless":
		_full_tex[path] = null
	else:
		_full_to_draw[path] = id

func _full_bake(id: String, path: String) -> void:
	_full_bakes[path] = true
	var tex: Texture2D = await MDSRoomPictures.bake(self, path, MDSRoomPictures.room_rect(world, id))
	_full_bakes.erase(path)
	_full_tex[path] = tex

## Takes in the pictures read off the main thread. Returns whether more are on their way (read
## or drawn).
func _full_collect() -> bool:
	for path: String in _full_reads.keys():
		var task: int = _full_reads[path][0]
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		var img: Image = _full_reads[path][1]
		_full_reads.erase(path)
		_full_tex[path] = MDSRoomPictures.store(path, img, false) if not img.is_empty() else null
	return not _full_reads.is_empty() or not _full_bakes.is_empty()

## Draws [param node] (room [param id]'s display) under the other rooms shown when its rectangles
## leave notches in its box, and its tile layers (and picture) only inside its rectangles: Generate
## cave fills a room's whole box with rock, and in its notches are other rooms. Its layers keep
## their own depths (-10 to 21) within it. The mask is the layers' material while it lasts (a
## painter saves their tiles only); a material of their own comes back after. Without
## [param again], nothing is done when its rectangles are as they were the last time.
func _order_room(node: Node2D, id: String, again := true) -> void:
	var on := _together() and world != null and world.has_room(id) and has_notches(world, id)
	var rects: Array[Rect2] = []
	if on:
		rects = world.get_local_rects(id)
	var key := hash([on, id, rects])
	if not again and node.get_meta(&"mds_order", 0) == key:
		return
	node.set_meta(&"mds_order", key)
	node.z_index = NOTCHED_Z if on else 0
	var mask: ShaderMaterial = null
	if on and rects.size() <= MASK_RECTS:
		mask = _masks.get(id)
		if not mask:
			mask = ShaderMaterial.new()
			mask.shader = ROOM_MASK
			_masks[id] = mask
		var list := PackedVector4Array()
		for r in rects:
			list.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		mask.set_shader_parameter("rects", list)
		mask.set_shader_parameter("rect_count", rects.size())
		node.set_meta(&"mds_mask", id)
		_update_mask(node, mask)
	elif node.has_meta(&"mds_mask"):
		node.remove_meta(&"mds_mask")
	var masked := node.find_children("*", "TileMapLayer", true, false)
	if node.has_node(^"Picture"):
		masked.append(node.get_node(^"Picture"))
	for l: Node in masked:
		var layer := l as CanvasItem
		if mask:
			if not layer.has_meta(&"mds_own_material"):
				layer.set_meta(&"mds_own_material", layer.material)
			layer.material = mask
		elif layer.has_meta(&"mds_own_material"):
			layer.material = layer.get_meta(&"mds_own_material")
			layer.remove_meta(&"mds_own_material")

## The masks follow the view: where each room's (0, 0) is on the canvas, and the zoom.
func _update_masks() -> void:
	for node: Node2D in [_room_node] + _context.values():
		if is_instance_valid(node) and node.has_meta(&"mds_mask") and _masks.has(node.get_meta(&"mds_mask")):
			_update_mask(node, _masks[node.get_meta(&"mds_mask")])

func _update_mask(node: Node2D, mask: ShaderMaterial) -> void:
	mask.set_shader_parameter("origin", pan + node.position * zoom)
	mask.set_shader_parameter("zoom", zoom)

## Whether room [param id]'s rectangles leave parts of their box out (an L, T or U shape).
static func has_notches(p_world: MDSWorld, id: String) -> bool:
	var rects := p_world.get_local_rects(id)
	if rects.size() < 2:
		return false
	var b := rects[0]
	var area := 0.0
	for r in rects:
		b = b.merge(r)
		area += r.get_area()
	return area < b.get_area() - 1.0

## Takes room [param id]'s painter out of its place around the edited room (its layers leave the
## tree, so it can be freed or edited).
func release_painter(id: String) -> void:
	_drop_context(id)

func _drop_context(id: String) -> void:
	var box: Node2D = _context.get(id)
	_context.erase(id)
	var p: MDSRoomPainter = _context_painter.get(id)
	_context_painter.erase(id)
	if not is_instance_valid(box):
		return
	if p:
		for l in p.layers.values():
			if is_instance_valid(l) and l.get_parent() == box:
				box.remove_child(l)
		if is_instance_valid(p.items_root) and p.items_root.get_parent() == box:
			box.remove_child(p.items_root)
	box.get_parent().remove_child(box)
	box.queue_free()

## The other rooms shown together: their outlines, names and gates, dimmer than the edited one's.
func _draw_session_rooms(ci: CanvasItem, font: Font) -> void:
	if session.size() < 2 or full:
		return
	var here := frame_origin()
	for id in session:
		if id == room_id or not world.has_room(id):
			continue
		var top := Vector2.INF
		for r in world.get_world_rects(id):
			var sr := Rect2(local_to_screen(r.position - here), r.size * zoom)
			ci.draw_rect(sr, Color(1, 1, 1, 0.35), false, 1.5)
			if top == Vector2.INF or sr.position.y < top.y or (sr.position.y == top.y and sr.position.x < top.x):
				top = sr.position
		for g in world.get_gates(id):
			var gp := local_to_screen(world.get_gate_world_pos(id, g) - here)
			ci.draw_rect(Rect2(gp - Vector2(4, 4), Vector2(8, 8)), Color(1, 0.9, 0.3, 0.5))
		if top != Vector2.INF:
			var p: MDSRoomPainter = session_painters.get(id)
			var text := "%s%s (click to edit)" % [id, " *unsaved" if p and p.dirty else ""]
			ci.draw_string_outline(font, top + Vector2(8, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
			ci.draw_string(font, top + Vector2(8, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.75))

## Shows the Room view's changes to the scene's other nodes (hidden, removed, moved) on the
## displayed copy of the scene, and undoes the ones undone.
func refresh_scene_edits() -> void:
	if not painter or not is_instance_valid(_display_scene):
		return
	var originals := painter.scene_originals()
	for p in originals:
		var n := _display_scene.get_node_or_null(NodePath(p))
		if not n:
			continue
		var o: Dictionary = originals[p]
		var e: Dictionary = painter.scene_edits.get(p, {})
		if n is CanvasItem:
			n.visible = o.visible and not e.get("hidden", false) and not e.get("removed", false)
		if n is Node2D:
			n.position = e.get("position", o.position)

func _draw_overlay() -> void:
	var ci := _overlay
	if full and world and full_tools:
		full_tools.draw_under(ci, get_theme_default_font())
	if not painter or not world or not world.has_room(room_id):
		if full and world and full_tools:
			full_tools.draw_over(ci, get_theme_default_font())
			_draw_title(ci, full_tools.title())
		return
	refresh_scene_edits()
	var rects := world.get_local_rects(room_id)
	# Shade what lies outside the room's shape on the map.
	var b := rects[0]
	for r in rects:
		b = b.merge(r)
	# Rooms shown together: the others aren't shaded (they are drawn dimmed).
	var shown: Array[Rect2] = rects.duplicate()
	shown.append_array(session_rects())
	var all := b
	for r in shown:
		all = all.merge(r)
	var outer := all.grow(maxf(all.size.x, all.size.y))
	var shade := Color(0, 0, 0, 0.55)
	# The Full view leaves the space between rooms clear: rooms are drawn there.
	if not full:
		_shade_outside(ci, shown, outer, shade)
	_draw_session_rooms(ci, get_theme_default_font())
	var guides := is_layer_visible("guides")
	for r in rects:
		if guides:
			ci.draw_rect(Rect2(local_to_screen(r.position), r.size * zoom), Color(1, 1, 1, 0.8), false, 2.0)
	# A curved or slanted outline on the map: what lies outside it lightly shaded, the outline drawn.
	var map_shape := world.get_local_shape(room_id)
	if not map_shape.is_empty():
		var key := hash([rects, map_shape.map(func(p: PackedVector2Array) -> String: return var_to_str(p))])
		if _shape_shade_key != key:
			_shape_shade_key = key
			_shape_shade.clear()
			for r: Rect2 in rects:
				var parts: Array[PackedVector2Array] = [MDSGeometry.rect_polygon(r)]
				for poly in map_shape:
					var next: Array[PackedVector2Array] = []
					for part in parts:
						next.append_array(MDSGeometry.without_holes(Geometry2D.clip_polygons(part, poly), 1.0))
					parts = next
				_shape_shade.append_array(MDSMapStyle.drawable(parts))
		for part in _shape_shade:
			var pts := PackedVector2Array()
			for q in part:
				pts.append(local_to_screen(q))
			ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.3))
		for poly in map_shape:
			if not guides:
				break
			var line := PackedVector2Array()
			for q in poly:
				line.append(local_to_screen(q))
			line.append(line[0])
			ci.draw_polyline(line, Color(0.3, 0.9, 1.0, 0.9), 2.0)
	# Tile grid when zoomed in.
	var ts := painter.tile_size() * zoom
	if ts.x >= 10.0 and guides:
		var x := b.position.x
		while x <= b.end.x:
			ci.draw_line(local_to_screen(Vector2(x, b.position.y)), local_to_screen(Vector2(x, b.end.y)), Color(1, 1, 1, 0.06))
			x += painter.tile_size().x
		var y := b.position.y
		while y <= b.end.y:
			ci.draw_line(local_to_screen(Vector2(b.position.x, y)), local_to_screen(Vector2(b.end.x, y)), Color(1, 1, 1, 0.06))
			y += painter.tile_size().y
	# Gates: the gate nodes' collision boxes (where the player goes through), and the map's gates.
	var font := get_theme_default_font()
	var boxes: Dictionary = painter.gate_boxes() if guides else {}
	for g in boxes:
		var r: Rect2 = boxes[g]
		ci.draw_rect(Rect2(local_to_screen(r.position), r.size * zoom), Color(1, 0.9, 0.3, 0.14))
		ci.draw_rect(Rect2(local_to_screen(r.position), r.size * zoom), Color(1, 0.9, 0.3, 0.8), false, 1.5)
	for g in (world.get_gates(room_id) if guides else []):
		var p := local_to_screen(world.get_gate_local_pos(room_id, g))
		ci.draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), Color(1, 0.9, 0.3))
		ci.draw_string_outline(font, p + Vector2(9, -8), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color.BLACK)
		ci.draw_string(font, p + Vector2(9, -8), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.3))
	if guides:
		_draw_check(ci, font)
	_draw_effects(ci, font)
	# Brush / shape preview.
	var color: Color = TOOL_COLORS[tool]
	if tool == Tool.FREEFORM:
		_draw_freeform_overlay(ci, color)
	if tool == Tool.SELECT or tool == Tool.PLACE or tool == Tool.STAMP or tool == Tool.ANIMATED:
		_draw_select_overlay(ci, color)
	if tool == Tool.PLACE:
		_draw_place_overlay(ci, color)
	if tool == Tool.STAMP and _stamp_stroke.size() >= 2:
		_draw_stamp_stroke(ci, color)
	elif tool == Tool.STAMP and stamp_path and _hover and get_rect().has_point(_mouse) and not _hover_shift:
		ci.draw_circle(_mouse, 4.0, color)
	elif tool == Tool.STAMP and _hover and get_rect().has_point(_mouse):
		_draw_stamp_ghost(ci, color)
		ci.draw_arc(_mouse, 48.0 * stamp_scale * zoom, 0, TAU, 32, color, 1.5)
	if tool == Tool.ANIMATED and _hover and get_rect().has_point(_mouse):
		_draw_animated_ghost(ci, color)
	if _shaping and shape >= GENERATOR_BASE:
		var d := _generated(_shape_seed)
		var pts := PackedVector2Array()
		for q in MDSFreeform.outline_of(d.points, d.smooth):
			pts.append(local_to_screen(q))
		if pts.size() >= 2:
			pts.append(pts[0])
			ci.draw_polyline(pts, color, 2.0, true)
	elif _shaping:
		_draw_cells(ci, shape_cells(), color)
		var a := painter.cell_rect("Terrain", Vector2i(mini(_shape_from.x, _shape_to.x), mini(_shape_from.y, _shape_to.y)))
		var bb := painter.cell_rect("Terrain", Vector2i(maxi(_shape_from.x, _shape_to.x), maxi(_shape_from.y, _shape_to.y)))
		ci.draw_rect(Rect2(local_to_screen(a.position), (bb.end - a.position) * zoom), color, false, 1.0)
	elif _hover and get_rect().has_point(_mouse) and not tool in [Tool.STAMP, Tool.EFFECT, Tool.PLACE, Tool.SELECT, Tool.ANIMATED] and not (tool == Tool.FREEFORM and (shape == MDSTerrainShapes.Shape.BRUSH or freeform_mode == FreeformMode.EDIT)):
		if shape == MDSTerrainShapes.Shape.BRUSH:
			for c in _brush_cells(painter.cell_at("Terrain", screen_to_local(_mouse))):
				var r := painter.cell_rect("Terrain", c)
				ci.draw_rect(Rect2(local_to_screen(r.position), r.size * zoom), Color(color, 0.18))
				ci.draw_rect(Rect2(local_to_screen(r.position), r.size * zoom), color, false, 1.0)
		else:
			var r := painter.cell_rect("Terrain", painter.cell_at("Terrain", screen_to_local(_mouse)))
			var p := local_to_screen(r.get_center())
			ci.draw_line(p - Vector2(8, 0), p + Vector2(8, 0), color, 1.0)
			ci.draw_line(p - Vector2(0, 8), p + Vector2(0, 8), color, 1.0)
	var title := "%s  (actual view)%s" % [room_id, "  *unsaved" if painter.dirty else ""]
	if full and full_tools:
		full_tools.draw_over(ci, font)
		title = full_tools.title()
	elif session.size() >= 2:
		title = "%s  (%d rooms shown: click another one to edit it)%s" % [room_id, session.size(), "  *unsaved" if painter.dirty else ""]
	_draw_title(ci, title)

func _draw_title(ci: CanvasItem, title: String) -> void:
	var font := get_theme_default_font()
	ci.draw_rect(Rect2(Vector2(6, 6), font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14) + Vector2(12, 8)), Color(0, 0, 0, 0.6))
	ci.draw_string(font, Vector2(12, 23), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

## The last Check room: reachable (green) and unreachable (red) floors, and issue markers.
func _draw_check(ci: CanvasItem, font: Font) -> void:
	if check_result.is_empty():
		return
	if show_reachability:
		for s in check_result.get("surfaces", []):
			var pts := PackedVector2Array()
			for q in s.points:
				pts.append(local_to_screen(q))
			var c := Color(0.35, 1.0, 0.45, 0.9) if s.reachable else Color(1.0, 0.3, 0.3, 0.9)
			if pts.size() >= 2:
				ci.draw_polyline(pts, c, 4.0)
			elif pts.size() == 1:
				ci.draw_circle(pts[0], 3.0, c)
	for i in check_result.get("issues", []):
		var p := local_to_screen(i.pos)
		ci.draw_circle(p, 9.0, Color(1, 0.25, 0.2, 0.85))
		ci.draw_arc(p, 12.0, 0, TAU, 24, Color.WHITE, 1.5)
		var label: String = MDSRoomCheck.KINDS.get(i.kind, i.kind)
		ci.draw_string_outline(font, p + Vector2(15, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color.BLACK)
		ci.draw_string(font, p + Vector2(15, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.7, 0.6))

## Darkens [param outer] except the room rectangles (row by row over the rect edges).
func _shade_outside(ci: CanvasItem, rects: Array[Rect2], outer: Rect2, color: Color) -> void:
	var ys: Array = [outer.position.y, outer.end.y]
	for r in rects:
		ys.append(r.position.y)
		ys.append(r.end.y)
	ys.sort()
	for i in ys.size() - 1:
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		if y1 <= y0:
			continue
		var spans: Array = []
		for r in rects:
			if r.position.y <= y0 and r.end.y >= y1:
				spans.append([r.position.x, r.end.x])
		spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var x := outer.position.x
		for s in spans:
			if s[0] > x:
				ci.draw_rect(Rect2(local_to_screen(Vector2(x, y0)), Vector2(s[0] - x, y1 - y0) * zoom), color)
			x = maxf(x, s[1])
		if x < outer.end.x:
			ci.draw_rect(Rect2(local_to_screen(Vector2(x, y0)), Vector2(outer.end.x - x, y1 - y0) * zoom), color)

func _draw_freeform_overlay(ci: CanvasItem, color: Color) -> void:
	if freeform_mode == FreeformMode.EDIT:
		# One-way shapes: their tops (where bodies land) dashed.
		for f in MDSFreeform.shapes_in(painter.items_root):
			if not f.is_collider() or not f.is_one_way() or f.points.size() < 3:
				continue
			var outline := f.get_outline()
			for run in MDSFreeform.edge_runs(outline, MDSFreeform.outward_normals(outline), Vector2.UP, 60.0):
				for i in range(1, run.size()):
					ci.draw_dashed_line(local_to_screen(run[i - 1] + f.position) + Vector2(0, -3), local_to_screen(run[i] + f.position) + Vector2(0, -3), Color(0.45, 0.9, 1.0), 2.0, 7.0)
	if _draft.size() > 0:
		var pts := PackedVector2Array()
		for q in _draft:
			pts.append(local_to_screen(q))
		if get_rect().has_point(_mouse) and not _draft_freehand:
			pts.append(_mouse)
		if pts.size() >= 2:
			ci.draw_polyline(pts, color, 2.0, true)
		for q in _draft:
			ci.draw_rect(Rect2(local_to_screen(q) - Vector2(3, 3), Vector2(6, 6)), color)
		if _draft.size() >= 3:
			ci.draw_arc(local_to_screen(_draft[0]), 9.0, 0, TAU, 20, Color.WHITE, 1.5)
	elif _hover and freeform_mode == FreeformMode.DRAW and shape == MDSTerrainShapes.Shape.BRUSH and not _panning:
		# Where a click puts the first point (not on a handle: that resizes the shape picked).
		var hb0 := _resize_screen_box()
		if not (hb0.has_area() and handle_at(hb0, _mouse) >= 0):
			ci.draw_rect(Rect2(_mouse - Vector2(3, 3), Vector2(6, 6)), color)
	if is_instance_valid(selected) and selected.is_inside_tree():
		var outline := selected.get_outline()
		var pts := PackedVector2Array()
		for q in outline:
			pts.append(local_to_screen(q + selected.position))
		if pts.size() >= 2:
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(color, 0.9), 1.5, true)
		if freeform_mode == FreeformMode.EDIT:
			for q in selected.points:
				var sp := local_to_screen(q + selected.position)
				ci.draw_rect(Rect2(sp - Vector2(4, 4), Vector2(8, 8)), Color.BLACK)
				ci.draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), color)
		var hb := _resize_screen_box()
		if hb.has_area():
			_draw_handles(ci, hb, color)

func _brush_cells(center: Vector2i) -> Array:
	var out: Array = []
	var n := 1 if tool == Tool.DECOR else brush_size
	var lo := -(n - 1) / 2
	for y in range(lo, lo + n):
		for x in range(lo, lo + n):
			out.append(center + Vector2i(x, y))
	return out

## Cells as merged row spans (cheap to draw even for big shapes).
func _draw_cells(ci: CanvasItem, cells: Array, color: Color) -> void:
	var rows: Dictionary = {}
	for c: Vector2i in cells:
		if not rows.has(c.y):
			rows[c.y] = []
		rows[c.y].append(c.x)
	for y in rows:
		var xs: Array = rows[y]
		xs.sort()
		var start: int = xs[0]
		var prev: int = xs[0]
		for i in range(1, xs.size() + 1):
			if i < xs.size() and xs[i] == prev + 1:
				prev = xs[i]
				continue
			var a := painter.cell_rect("Terrain", Vector2i(start, y))
			var b := painter.cell_rect("Terrain", Vector2i(prev, y))
			ci.draw_rect(Rect2(local_to_screen(a.position), (b.end - a.position) * zoom), Color(color, 0.35))
			if i < xs.size():
				start = xs[i]
				prev = xs[i]

## Cells of the shape being dragged.
func shape_cells() -> Array[Vector2i]:
	if shape >= GENERATOR_BASE:
		var none: Array[Vector2i] = []
		return none
	return MDSTerrainShapes.cells(shape, _shape_from, _shape_to, curve, roughness, mirror, _shape_seed, curve_count)

## Name of a Shape list entry (brushes, shapes and scenery generators).
static func shape_name(id: int) -> String:
	if id >= GENERATOR_BASE:
		return MDSShapeGenerators.NAMES[id - GENERATOR_BASE]
	return MDSTerrainShapes.SHAPE_NAMES[id]

## The box being dragged, in scene space (whole cells).
func _shape_box() -> Rect2:
	var a := painter.cell_rect("Terrain", Vector2i(mini(_shape_from.x, _shape_to.x), mini(_shape_from.y, _shape_to.y)))
	var b := painter.cell_rect("Terrain", Vector2i(maxi(_shape_from.x, _shape_to.x), maxi(_shape_from.y, _shape_to.y)))
	return Rect2(a.position, b.end - a.position)

## The generator's outline in the dragged box: {points, smooth}.
func _generated(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return MDSShapeGenerators.make(shape - GENERATOR_BASE, _shape_box(), rng)

## Paints a shape spanning cells [param a] to [param b] with the current tool (also used
## by tests).
func paint_shape(a: Vector2i, b: Vector2i, shift := false) -> void:
	_shape_from = a
	_shape_to = b
	_stroke_erased.clear()
	painter.checkpoint()
	if shape >= GENERATOR_BASE and tool == Tool.FREEFORM:
		var d := _generated(_shape_seed)
		var f := add_freeform(d.points)
		if f:
			f.smooth = d.smooth
			f.name = shape_name(shape).get_slice(" ", 0) + str(f.get_index() + 1)
	else:
		_apply(shape_cells(), shift)
	_shape_seed += 1

func _paint_line(a: Vector2i, b: Vector2i, shift: bool) -> void:
	var cells: Dictionary = {}
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var c := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / maxf(1.0, float(steps))).round())
		for bc in _brush_cells(c):
			cells[bc] = true
	_apply(cells.keys(), shift)

func _apply(list: Array, shift: bool) -> void:
	# Rooms shown together: the edited room's painting stops where another room is.
	if _together():
		list = list.filter(func(c: Vector2i) -> bool: return other_room_at(painter.cell_rect("Terrain", c).get_center()).is_empty())
	match tool:
		Tool.TERRAIN:
			painter.paint_fill("Terrain", list, fills[Tool.TERRAIN], _rng)
		Tool.BACKGROUND:
			painter.paint_fill("Background", list, fills[Tool.BACKGROUND], _rng)
		Tool.DECOR:
			painter.paint_fill("Decor", list, fills[Tool.DECOR], _rng)
		Tool.FOREGROUND:
			painter.paint_fill("Foreground", list, fills[Tool.FOREGROUND], _rng)
		Tool.FREEFORM:
			add_freeform_from_cells(list)
		Tool.ERASE:
			erase_cells(list, EraseMode.BACKGROUND if shift else erase_mode)
	painted.emit()

## Erases [param cells] as [param mode] says. In one stroke a cell is erased once, so
## dragging back and forth doesn't dig through every layer.
func erase_cells(cells: Array, mode: int) -> void:
	var by_layer := {"Foreground": [], "Decor": [], "Terrain": [], "Background": []}
	for c: Vector2i in cells:
		if _stroke_erased.has(c):
			continue
		_stroke_erased[c] = true
		if mode == EraseMode.TOP or mode == EraseMode.ALL:
			# Stamps first: a stamp anchored in the cell goes before the tiles under it.
			var r := painter.cell_rect("Terrain", c)
			var hit := false
			for st in painter.stamps_near(r.get_center(), r.size.x * 0.75):
				painter.remove_item(st)
				hit = true
			if hit and mode == EraseMode.TOP:
				continue
			# Then free tiles: the tile of a piece under the cell's center.
			for piece in painter.tile_pieces():
				var pc: Vector2i = piece.local_to_map(piece.transform.affine_inverse() * r.get_center())
				if piece.get_cell_source_id(pc) != -1:
					piece.erase_cell(pc)
					hit = true
					if piece.get_used_cells().is_empty():
						painter.remove_item(piece)
					if mode == EraseMode.TOP:
						break
			if hit and mode == EraseMode.TOP:
				continue
		match mode:
			EraseMode.TOP:
				for n in ["Foreground", "Decor", "Terrain", "Background"]:
					if painter.layers[n].get_cell_source_id(c) != -1:
						by_layer[n].append(c)
						break
			EraseMode.FOREGROUND:
				by_layer.Foreground.append(c)
			EraseMode.DECOR:
				by_layer.Decor.append(c)
			EraseMode.TERRAIN:
				by_layer.Terrain.append(c)
			EraseMode.BACKGROUND:
				by_layer.Background.append(c)
			EraseMode.ALL:
				for n in by_layer:
					by_layer[n].append(c)
	for n in by_layer:
		if not by_layer[n].is_empty():
			painter.erase(n, by_layer[n])
	painter.dirty = true

# --- Freeform shapes ---------------------------------------------------------------------------

## Adds a freeform shape through [param points] (scene-local) with the current style and
## layer, and selects it.
func add_freeform(points: PackedVector2Array) -> MDSFreeform:
	if points.size() < 3:
		return null
	var st := freeform_style if freeform_style else MDSFreeform._default_style()
	var f := painter.add_freeform(points, st, freeform_group, freeform_solid)
	apply_role_choice(f, freeform_role)
	selected = f
	painted.emit()
	status_message.emit("Freeform shape added (%d points). Edit mode drags its points; Delete removes it." % points.size())
	return selected

## The outline of a set of cells (e.g. a curved or irregular shape) as a freeform shape:
## the contour is traced, simplified and then rounded by the shape itself.
func add_freeform_from_cells(cells: Array) -> MDSFreeform:
	var pts := cells_outline(cells)
	return add_freeform(pts) if pts.size() >= 3 else null

func cells_outline(cells: Array) -> PackedVector2Array:
	if cells.is_empty():
		return PackedVector2Array()
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	for c: Vector2i in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var bm := BitMap.new()
	bm.create(hi - lo + Vector2i(3, 3))
	for c: Vector2i in cells:
		bm.set_bitv(c - lo + Vector2i.ONE, true)
	var polys := bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, bm.get_size()), 1.2)
	var best := PackedVector2Array()
	var best_area := 0.0
	for poly: PackedVector2Array in polys:
		var a := absf(MDSFreeform.signed_area(poly))
		if a > best_area:
			best_area = a
			best = poly
	var ts := painter.tile_size()
	var origin := painter.cell_rect("Terrain", lo - Vector2i.ONE).position
	var out := PackedVector2Array()
	for q in best:
		out.append(origin + q * ts)
	return out

## Ramer-Douglas-Peucker simplification of an open polyline.
static func simplify(pts: PackedVector2Array, eps: float) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var keep := PackedByteArray()
	keep.resize(pts.size())
	keep[0] = 1
	keep[pts.size() - 1] = 1
	var stack: Array = [[0, pts.size() - 1]]
	while not stack.is_empty():
		var seg: Array = stack.pop_back()
		var a: int = seg[0]
		var b: int = seg[1]
		var best := -1
		var best_d := eps
		for i in range(a + 1, b):
			var d := Geometry2D.get_closest_point_to_segment(pts[i], pts[a], pts[b]).distance_to(pts[i])
			if d > best_d:
				best_d = d
				best = i
		if best >= 0:
			keep[best] = 1
			stack.append([a, best])
			stack.append([best, b])
	var out := PackedVector2Array()
	for i in pts.size():
		if keep[i]:
			out.append(pts[i])
	return out

func _finish_draft() -> void:
	var pts := _draft
	if _draft_freehand:
		pts = simplify(_draft, 6.0)
	_draft = PackedVector2Array()
	_draft_freehand = false
	if pts.size() >= 3:
		painter.checkpoint()
		add_freeform(pts)
	_overlay.queue_redraw()

func _freeform_input(mb: InputEventMouseButton) -> void:
	var p := screen_to_local(mb.position)
	var grab := 10.0 / zoom
	if _resize_input(mb):
		return
	if freeform_mode == FreeformMode.DRAW:
		if mb.pressed:
			if mb.double_click and _draft.size() >= 3:
				_finish_draft()
				return
			if _draft.size() >= 3 and p.distance_to(_draft[0]) <= grab:
				_finish_draft()
				return
			_draft.append(p)
			_draft_press = mb.position
			_draft_freehand = false
		else:
			_draft_press = Vector2.INF
			if _draft_freehand:
				_finish_draft()
		return
	# Edit.
	if mb.pressed:
		_drag_checkpointed = false
		if is_instance_valid(selected):
			var local := p - selected.position
			for i in selected.points.size():
				if selected.points[i].distance_to(local) <= grab:
					if mb.alt_pressed:
						if selected.points.size() > 3:
							painter.checkpoint()
							var pts := selected.points
							pts.remove_at(i)
							selected.points = pts
							painter.dirty = true
							painted.emit()
						return
					_drag_vertex = i
					return
			if mb.double_click:
				var pts := selected.points
				for i in pts.size():
					var a := pts[i]
					var b := pts[(i + 1) % pts.size()]
					if Geometry2D.get_closest_point_to_segment(local, a, b).distance_to(local) <= grab:
						painter.checkpoint()
						pts.insert(i + 1, local)
						selected.points = pts
						painter.dirty = true
						painted.emit()
						return
		selected = painter.freeform_at(p)
		if selected:
			_drag_move = p
			status_message.emit("%s selected: drag to move, drag its points to reshape, Delete removes it." % selected.name)
	else:
		_drag_vertex = -1
		_drag_move = Vector2.INF

func _freeform_motion(mm: InputEventMouseMotion) -> void:
	var p := screen_to_local(mm.position)
	if _scale_handle >= 0:
		_resize_motion(mm)
		return
	if freeform_mode == FreeformMode.DRAW:
		if _draft_press != Vector2.INF and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
			if mm.position.distance_to(_draft_press) > 6.0:
				_draft_freehand = true
			if _draft_freehand and p.distance_to(_draft[_draft.size() - 1]) >= 10.0:
				_draft.append(p)
		return
	if not is_instance_valid(selected) or not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	if (_drag_vertex >= 0 or _drag_move != Vector2.INF) and not _drag_checkpointed:
		painter.checkpoint()
		_drag_checkpointed = true
	if _drag_vertex >= 0:
		var pts := selected.points
		pts[_drag_vertex] = p - selected.position
		selected.points = pts
		painter.dirty = true
	elif _drag_move != Vector2.INF:
		selected.position += p - _drag_move
		_drag_move = p
		painter.dirty = true

## Gives [param f] the collision role picked in the Role list (see [enum RoleChoice]).
static func apply_role_choice(f: MDSFreeform, choice: int) -> void:
	match choice:
		RoleChoice.TERRAIN:
			f.set_collision_override(MDSFreeformStyle.Role.TERRAIN, false)
		RoleChoice.PLATFORM_ONE_WAY:
			f.set_collision_override(MDSFreeformStyle.Role.PLATFORM, true)
		RoleChoice.PLATFORM:
			f.set_collision_override(MDSFreeformStyle.Role.PLATFORM, false)
		RoleChoice.DECOR:
			f.set_collision_override(MDSFreeformStyle.Role.DECOR, false)
		_:
			f.override_collision = false

## The Role list entry matching [param f]'s settings.
static func role_choice_of(f: MDSFreeform) -> int:
	if not f.override_collision:
		return RoleChoice.STYLE
	match f.role:
		MDSFreeformStyle.Role.PLATFORM:
			return RoleChoice.PLATFORM_ONE_WAY if f.one_way else RoleChoice.PLATFORM
		MDSFreeformStyle.Role.DECOR:
			return RoleChoice.DECOR
	return RoleChoice.TERRAIN

func delete_selected() -> void:
	if is_instance_valid(selected):
		painter.checkpoint()
		painter.remove_item(selected)
		selected = null
		painted.emit()
		status_message.emit("Freeform shape removed.")

# --- Place: tiles off the grid -------------------------------------------------------------------

## [param p] (scene-local) on the nearest corner of the tile grid.
func snap_point(p: Vector2) -> Vector2:
	var o: Vector2 = painter.layers["Terrain"].transform.origin
	var ts := painter.tile_size()
	return o + ((p - o) / ts).round() * ts

## Size (px) of what the Place tool places.
func _place_size() -> Vector2:
	var region: Rect2i = place_fill.get("region", Rect2i(0, 0, 1, 1))
	return painter.tile_size() * (Vector2.ONE if bool(place_fill.get("random", false)) else Vector2(region.size))

## Where a piece of the Place tool's tiles centred on [param at] (scene-local) goes: turned and
## mirrored as picked in the palette; with [member snap_to_grid], its corner on the grid (so tiles
## turned in right angles line up with the grid's).
func place_transform(at: Vector2) -> Transform2D:
	var mirror := Transform2D.FLIP_X if bool(place_fill.get("flip", false)) else Transform2D.IDENTITY
	var xf := Transform2D(0.0, at) * Transform2D(deg_to_rad(float(place_fill.get("rotation", 0.0))), Vector2.ZERO) * mirror * Transform2D(0.0, -_place_size() / 2.0)
	if snap_to_grid:
		xf.origin = snap_point(xf.origin)
	return xf

## The tiles a Place click puts down: cell of the piece -> [source id, atlas coords, 0] (with
## Random, one tile of the picked ones).
func place_tiles() -> Dictionary:
	var out: Dictionary = {}
	var sid := int(place_fill.get("source", -1))
	if not painter or sid < 0 or not painter.tile_set.has_source(sid):
		return out
	var region: Rect2i = place_fill.get("region", Rect2i())
	var tiles := painter.tiles_in(sid, region)
	if tiles.is_empty():
		return out
	if bool(place_fill.get("random", false)):
		if not _place_pick in tiles:
			_place_pick = tiles[_rng.randi_range(0, tiles.size() - 1)]
		out[Vector2i.ZERO] = [sid, _place_pick, 0]
		return out
	for t in tiles:
		out[t - region.position] = [sid, t, 0]
	return out

## Places the tiles picked in the palette as a free tile piece centred on [param at]
## (scene-local), at [member place_layer]'s depth, and selects it. Returns it (null when no
## tiles are picked).
func place_tiles_at(at: Vector2) -> TileMapLayer:
	var tiles := place_tiles()
	if tiles.is_empty():
		status_message.emit("Pick tiles in the tile palette first (drag over them): the Place tool puts them anywhere in the room, at any angle.")
		return null
	painter.checkpoint()
	var piece := painter.add_tile_piece(place_layer, tiles, place_transform(at))
	_place_pick = Vector2i(-1, -1)
	set_selection([piece])
	painted.emit()
	return piece

func _place_input(mb: InputEventMouseButton) -> void:
	var p := screen_to_local(mb.position)
	if not mb.shift_pressed and _resize_input(mb):
		return
	if not mb.pressed:
		if is_instance_valid(_place_drag):
			status_message.emit("%s placed at (%d, %d), turned %d°. The Select tool moves, turns and deletes it; R / Shift+R turn the next tiles." % [_place_drag.name, _place_drag.position.x, _place_drag.position.y, roundi(rad_to_deg(_place_drag.rotation))])
		_place_drag = null
		return
	if mb.shift_pressed:
		# Shift+click removes the free tiles under the mouse.
		var hit := painter.item_at(p)
		if hit and MDSRoomPainter.is_tile_piece(hit):
			painter.checkpoint()
			var n := hit.name
			painter.remove_item(hit)
			_clean_selection()
			painted.emit()
			status_message.emit("%s removed." % n)
		return
	var piece := place_tiles_at(p)
	if piece:
		_place_drag = piece
		_place_from = p
		_place_orig = piece.position

func _place_motion(mm: InputEventMouseMotion) -> void:
	if _scale_handle >= 0:
		_resize_motion(mm)
		return
	if not is_instance_valid(_place_drag) or not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	# Dragging right after the click moves the new piece (the click's undo step covers it).
	_place_drag.position = _place_orig + _drag_delta(screen_to_local(mm.position) - _place_from)
	painter.dirty = true

## A move of [param d] px: whole pixels, or whole tiles with [member snap_to_grid].
func _drag_delta(d: Vector2) -> Vector2:
	if snap_to_grid:
		var ts := painter.tile_size()
		return (d / ts).round() * ts
	return d.round()

func _draw_place_overlay(ci: CanvasItem, color: Color) -> void:
	if not _hover or not get_rect().has_point(_mouse) or is_instance_valid(_place_drag) or _panning:
		return
	var tiles := place_tiles()
	if tiles.is_empty():
		return
	var src := painter.tile_set.get_source(int(place_fill.source)) as TileSetAtlasSource
	var ts := painter.tile_size()
	ci.draw_set_transform_matrix(Transform2D(Vector2(zoom, 0), Vector2(0, zoom), pan) * place_transform(screen_to_local(_mouse)))
	for c: Vector2i in tiles:
		ci.draw_texture_rect_region(src.texture, Rect2(Vector2(c) * ts, ts), src.get_tile_texture_region(tiles[c][1]), Color(1, 1, 1, 0.7))
	ci.draw_rect(Rect2(Vector2.ZERO, _place_size()), color, false, 1.5 / zoom)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

# --- Select: picking and moving tiles and items ---------------------------------------------------

## Selects [param nodes] (items) and [param cells] (layer name -> Array of cells), replacing the
## selection.
func set_selection(nodes: Array, cells: Dictionary = {}) -> void:
	selection.clear()
	for n in nodes:
		if is_instance_valid(n) and not n in selection:
			selection.append(n)
	selected_cells.clear()
	for layer_name in cells:
		var d: Dictionary = {}
		for c in cells[layer_name]:
			d[c] = true
		if not d.is_empty():
			selected_cells[layer_name] = d
	picked_changed.emit()
	_overlay.queue_redraw()

## How many items and grid tiles are selected.
func selection_counts() -> Vector2i:
	var cells := 0
	for layer_name in selected_cells:
		cells += selected_cells[layer_name].size()
	return Vector2i(selection.size(), cells)

func has_selection() -> bool:
	_clean_selection()
	return not selection.is_empty() or not selected_cells.is_empty()

## Drops from the selection what undo or a delete took out of the room.
func _clean_selection() -> void:
	if not painter:
		selection.clear()
		selected_cells.clear()
		return
	var before := selection_counts()
	selection.assign(selection.filter(func(n: Variant) -> bool: return is_instance_valid(n) and painter.items_root.is_ancestor_of(n)))
	for layer_name in selected_cells.keys():
		var l: TileMapLayer = painter.layers[layer_name]
		for c in selected_cells[layer_name].keys():
			if l.get_cell_source_id(c) == -1:
				selected_cells[layer_name].erase(c)
		if selected_cells[layer_name].is_empty():
			selected_cells.erase(layer_name)
	if selection_counts() != before:
		picked_changed.emit()

func _pickable(node: Node) -> bool:
	if pick_layer == PickLayer.ALL or pick_layer == PickLayer.ITEMS:
		return true
	return MDSRoomPainter.is_tile_piece(node) and MDSRoomPainter.piece_layer(node) in PICK_LAYERS[pick_layer]

## What a click at [param p] (scene-local) picks: {item} or {layer, cell} ({} for nothing): the
## top-most of the items and the grid tiles of the layers [member pick_layer] picks.
func pick_at(p: Vector2) -> Dictionary:
	var best := {}
	var best_z := 0
	for node in painter.pickable_items():
		if _pickable(node) and MDSRoomPainter.item_contains(node, p):
			var z: int = (node.get_parent() as Node2D).z_index + node.z_index
			if best.is_empty() or z >= best_z:
				best = {"item": node}
				best_z = z
	for layer_name in PICK_LAYERS[pick_layer]:
		var l: TileMapLayer = painter.layers[layer_name]
		if not l.visible:
			continue
		var c := painter.cell_at(layer_name, p)
		if l.get_cell_source_id(c) != -1 and (best.is_empty() or l.z_index > best_z):
			best = {"layer": layer_name, "cell": c}
			best_z = l.z_index
	return best

func _is_picked(pick: Dictionary) -> bool:
	if pick.has("item"):
		return pick.item in selection
	return selected_cells.get(pick.layer, {}).has(pick.cell)

## Adds [param pick] (from [method pick_at]) to the selection, or takes it out.
func _toggle_pick(pick: Dictionary, on: bool) -> void:
	if pick.has("item"):
		if on and not pick.item in selection:
			selection.append(pick.item)
		elif not on:
			selection.erase(pick.item)
	else:
		if on:
			if not selected_cells.has(pick.layer):
				selected_cells[pick.layer] = {}
			selected_cells[pick.layer][pick.cell] = true
		elif selected_cells.has(pick.layer):
			selected_cells[pick.layer].erase(pick.cell)
			if selected_cells[pick.layer].is_empty():
				selected_cells.erase(pick.layer)
	picked_changed.emit()

## Selects what lies in [param box] (scene-local): items whose middle is in it, and grid tiles
## whose cell's middle is. With [param add], the selection keeps what it had.
func select_box(box: Rect2, add := false) -> void:
	box = box.abs()
	var nodes: Array = selection.duplicate() if add else []
	var cells: Dictionary = {}
	if add:
		for layer_name in selected_cells:
			cells[layer_name] = selected_cells[layer_name].keys()
	for node in painter.pickable_items():
		if _pickable(node) and not node in nodes and box.has_point(MDSGeometry.bounds(MDSRoomPainter.item_outline(node)).get_center()):
			nodes.append(node)
	for layer_name in PICK_LAYERS[pick_layer]:
		var l: TileMapLayer = painter.layers[layer_name]
		if not l.visible:
			continue
		var lo := painter.cell_at(layer_name, box.position)
		var hi := painter.cell_at(layer_name, box.end)
		var list: Array = cells.get(layer_name, [])
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var c := Vector2i(x, y)
				if l.get_cell_source_id(c) != -1 and box.has_point(painter.cell_rect(layer_name, c).get_center()) and not c in list:
					list.append(c)
		if not list.is_empty():
			cells[layer_name] = list
	set_selection(nodes, cells)
	_report_selection()

func _report_selection() -> void:
	var n := selection_counts()
	if n == Vector2i.ZERO:
		status_message.emit("Nothing selected. Click tiles, free tiles, stamps, pictures or shapes (Shift adds), or drag a box around them.")
		return
	var parts: PackedStringArray = []
	if n.y > 0:
		parts.append("%d tile(s)" % n.y)
	if n.x > 0:
		parts.append("%d item(s)" % n.x)
	status_message.emit("%s selected: drag to move %s (%s), drag the handles on the sides and corners to resize, R / Shift+R turn, the arrows nudge, Delete removes." % [" and ".join(parts), "them" if n.x + n.y > 1 else "it", "by whole tiles" if snap_to_grid else "by pixels"])

## The selection's bounds (scene-local).
func selection_bounds() -> Rect2:
	var b := Rect2()
	var first := true
	for node in selection:
		var r := MDSGeometry.bounds(MDSRoomPainter.item_outline(node))
		b = r if first else b.merge(r)
		first = false
	for layer_name in selected_cells:
		for c in selected_cells[layer_name]:
			var r := painter.cell_rect(layer_name, c)
			b = r if first else b.merge(r)
			first = false
	return b

## Takes the selected grid tiles off the grid, into free tile pieces (one per layer) that join the
## selection, so they can move by pixels and turn. Call [method MDSRoomPainter.checkpoint] first.
func _lift_selected_cells() -> void:
	for layer_name in selected_cells:
		var piece := painter.lift_cells(layer_name, selected_cells[layer_name].keys())
		if piece:
			selection.append(piece)
			_lifted.append(piece)
	selected_cells.clear()

## Puts the tiles lifted for a move or turn back on the grid where they line up with it again.
## Returns how many of them stay off the grid.
func _settle_lifted() -> int:
	var off := 0
	var cells: Dictionary = {}
	for piece in _lifted:
		if not is_instance_valid(piece):
			continue
		if painter.is_piece_on_grid(piece):
			var layer_name := MDSRoomPainter.piece_layer(piece)
			if not cells.has(layer_name):
				cells[layer_name] = []
			cells[layer_name].append_array(painter.merge_piece(piece))
			selection.erase(piece)
		else:
			off += piece.get_used_cells().size()
	_lifted.clear()
	for layer_name in cells:
		if not selected_cells.has(layer_name):
			selected_cells[layer_name] = {}
		for c in cells[layer_name]:
			selected_cells[layer_name][c] = true
	picked_changed.emit()
	return off

func _begin_move() -> void:
	painter.checkpoint()
	_lift_selected_cells()
	_sel_orig.clear()
	for node in selection:
		_sel_orig[node] = node.position
	_sel_moved = true

func _move_to(d: Vector2) -> void:
	var step := _drag_delta(d)
	for node in selection:
		if _sel_orig.has(node):
			node.position = _sel_orig[node] + step
	painter.dirty = true

func _finish_move() -> void:
	var d := Vector2.ZERO
	if not selection.is_empty() and _sel_orig.has(selection[0]):
		d = selection[0].position - _sel_orig[selection[0]]
	var off := _settle_lifted()
	_sel_orig.clear()
	_sel_moved = false
	painted.emit()
	status_message.emit("Moved the selection by (%d, %d) px.%s Ctrl+Z undoes it." % [d.x, d.y, " %d tile(s) left the grid: they are free tiles now (Select > To grid puts them back)." % off if off > 0 else ""])

## Moves the selection by [param d] px (whole tiles with [member snap_to_grid]), as one undo step.
func move_selection(d: Vector2) -> void:
	if not has_selection():
		return
	_begin_move()
	_move_to(d)
	_finish_move()

## Turns the selection [param degrees] clockwise around its middle (with [member snap_to_grid],
## around the nearest grid corner, so tiles turned in right angles stay on the grid). Grid tiles
## turned off the grid become free tiles; freeform shapes turn their points.
func rotate_selection(degrees: float) -> void:
	if not has_selection():
		return
	painter.checkpoint()
	_lift_selected_cells()
	var pivot := selection_bounds().get_center()
	if snap_to_grid:
		pivot = snap_point(pivot)
	var xf := Transform2D(0.0, pivot) * Transform2D(deg_to_rad(degrees), Vector2.ZERO) * Transform2D(0.0, -pivot)
	for node in selection:
		if node is MDSFreeform:
			var f := node as MDSFreeform
			var pts := PackedVector2Array()
			for q in f.points:
				pts.append(xf * (q + f.position) - f.position)
			f.points = pts
		else:
			node.transform = xf * node.transform
	var off := _settle_lifted()
	painter.dirty = true
	painted.emit()
	status_message.emit("Turned the selection %d°.%s Ctrl+Z undoes it." % [roundi(degrees), " %d tile(s) left the grid: they are free tiles now." % off if off > 0 else ""])

## Removes the selected tiles and items.
func delete_selection() -> void:
	if not has_selection():
		return
	painter.checkpoint()
	var n := selection_counts()
	for layer_name in selected_cells:
		painter.erase(layer_name, selected_cells[layer_name].keys())
	for node in selection:
		painter.remove_item(node)
	set_selection([])
	painted.emit()
	status_message.emit("Removed %d tile(s) and %d item(s). Ctrl+Z undoes it." % [n.y, n.x])

## Places an [MDSSecretCover] over the selection's bounds, so the foreground tiles and shapes
## selected there fade away when the player walks in. Returns the cover (null: nothing selected).
func make_secret_cover() -> MDSSecretCover:
	if not painter or not painter.root or not has_selection():
		return null
	var b := selection_bounds()
	var cover := MDSSecretCover.new()
	cover.size = b.size.round()
	cover.position = b.get_center().round()
	painter.root.add_child(cover, true)
	cover.name = "SecretCover"
	cover.owner = painter.root
	painter.dirty = true
	set_selection([])
	painted.emit()
	_overlay.queue_redraw()
	status_message.emit("Secret cover placed over the selection: its foreground fades when the player walks in. Drag its handles to fit it (Effect tool).")
	return cover

## Puts the selected free tiles back on their layer's grid (turned to the nearest right angle).
## Returns how many tiles went back.
func merge_selection_to_grid() -> int:
	_clean_selection()
	var pieces := selection.filter(func(node: Node2D) -> bool: return MDSRoomPainter.is_tile_piece(node))
	if pieces.is_empty():
		status_message.emit("Select free tiles first (tiles placed with Place, or moved off the grid).")
		return 0
	painter.checkpoint()
	var cells: Dictionary = {}
	for layer_name in selected_cells:
		cells[layer_name] = selected_cells[layer_name].keys()
	var n := 0
	for piece in pieces:
		var layer_name := MDSRoomPainter.piece_layer(piece)
		var written := painter.merge_piece(piece)
		n += written.size()
		if not cells.has(layer_name):
			cells[layer_name] = []
		cells[layer_name].append_array(written)
	set_selection(selection.filter(func(node: Node2D) -> bool: return not node in pieces), cells)
	painted.emit()
	status_message.emit("Put %d free tile(s) back on the grid. Ctrl+Z undoes it." % n)
	return n

func _select_input(mb: InputEventMouseButton) -> void:
	var p := screen_to_local(mb.position)
	if _resize_input(mb):
		return
	if mb.pressed:
		_clean_selection()
		_sel_from = p
		_sel_to = p
		_sel_moved = false
		_sel_add = mb.shift_pressed or mb.ctrl_pressed or mb.meta_pressed
		var pick := pick_at(p)
		if pick.is_empty():
			if not _sel_add:
				set_selection([])
			_sel_drag = 1
			return
		if _sel_add and _is_picked(pick):
			_toggle_pick(pick, false)
			_sel_drag = 0
			_report_selection()
			return
		_sel_pick = {}
		if not _is_picked(pick):
			if _sel_add:
				_toggle_pick(pick, true)
			elif pick.has("item"):
				set_selection([pick.item])
			else:
				set_selection([], {pick.layer: [pick.cell]})
		elif not _sel_add:
			_sel_pick = pick
		_sel_drag = 2
		_report_selection()
		return
	if _sel_drag == 1:
		select_box(Rect2(_sel_from, _sel_to - _sel_from), _sel_add)
	elif _sel_drag == 2 and _sel_moved:
		_finish_move()
	elif _sel_drag == 2 and not _sel_pick.is_empty() and selection_counts().x + selection_counts().y > 1:
		# A click (no drag) on one of several selected things selects only it.
		if _sel_pick.has("item"):
			set_selection([_sel_pick.item])
		else:
			set_selection([], {_sel_pick.layer: [_sel_pick.cell]})
		_report_selection()
	_sel_pick = {}
	_sel_drag = 0

func _select_motion(mm: InputEventMouseMotion) -> void:
	if _scale_handle >= 0:
		_resize_motion(mm)
		return
	if _sel_drag == 0 or not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	var p := screen_to_local(mm.position)
	_sel_to = p
	if _sel_drag == 2:
		if not _sel_moved:
			if (p - _sel_from).length() * zoom < 3.0:
				return
			_begin_move()
		_move_to(p - _sel_from)

func _draw_select_overlay(ci: CanvasItem, color: Color) -> void:
	_clean_selection()
	for node in selection:
		var pts := PackedVector2Array()
		for q in MDSRoomPainter.item_outline(node):
			pts.append(local_to_screen(q))
		if pts.size() >= 2:
			pts.append(pts[0])
			ci.draw_polyline(pts, Color.BLACK, 3.5, true)
			ci.draw_polyline(pts, color, 1.5, true)
	for layer_name in selected_cells:
		_draw_cells(ci, selected_cells[layer_name].keys(), Color(color, 0.8))
	if _sel_drag == 1:
		var r := Rect2(local_to_screen(_sel_from), (_sel_to - _sel_from) * zoom).abs()
		ci.draw_rect(r, Color(color, 0.08))
		ci.draw_rect(r, color, false, 1.0)
	elif _sel_drag == 0 and tool == Tool.SELECT and get_rect().has_point(_mouse) and not _panning:
		# What a click would pick.
		var pick := pick_at(screen_to_local(_mouse))
		if pick.has("item") and not pick.item in selection:
			var pts := PackedVector2Array()
			for q in MDSRoomPainter.item_outline(pick.item):
				pts.append(local_to_screen(q))
			if pts.size() >= 2:
				pts.append(pts[0])
				ci.draw_polyline(pts, Color(color, 0.45), 1.0, true)
		elif pick.has("cell"):
			var r := painter.cell_rect(pick.layer, pick.cell)
			ci.draw_rect(Rect2(local_to_screen(r.position), r.size * zoom), Color(color, 0.45), false, 1.0)
	if _sel_drag != 1 and not is_instance_valid(_place_drag):
		var hb := _resize_screen_box()
		if hb.has_area():
			_draw_handles(ci, hb, color)

# --- Resize handles ---------------------------------------------------------------------------

## Where handle [param h] (see [constant HANDLES]) of [param box] is.
static func handle_point(box: Rect2, h: int) -> Vector2:
	return box.position + box.size * HANDLES[h]

## The handle of [param box] (screen) under [param at]: the nearest within [constant HANDLE_GRAB]
## px, or -1.
static func handle_at(box: Rect2, at: Vector2) -> int:
	var best := -1
	var best_d := HANDLE_GRAB
	for h in HANDLES.size():
		var d := handle_point(box, h).distance_to(at)
		if d <= best_d:
			best = h
			best_d = d
	return best

## [param box] with handle [param h] dragged by [param d]: the sides it holds follow, the others
## stay, never nearer each other than [param least]. With [param keep_shape] a corner keeps the
## box's proportions, the opposite corner staying where it is.
static func resized_box(box: Rect2, h: int, d: Vector2, keep_shape := false, least := Vector2(4, 4)) -> Rect2:
	var f := HANDLES[h]
	var lo := box.position
	var hi := box.end
	if f.x == 0.0:
		lo.x = minf(lo.x + d.x, hi.x - least.x)
	elif f.x == 1.0:
		hi.x = maxf(hi.x + d.x, lo.x + least.x)
	if f.y == 0.0:
		lo.y = minf(lo.y + d.y, hi.y - least.y)
	elif f.y == 1.0:
		hi.y = maxf(hi.y + d.y, lo.y + least.y)
	var r := Rect2(lo, hi - lo)
	if keep_shape and f.x != 0.5 and f.y != 0.5 and box.has_area():
		var size := box.size * maxf(r.size.x / box.size.x, r.size.y / box.size.y)
		var anchor := box.position + box.size * (Vector2.ONE - f)
		r = Rect2(anchor - size * (Vector2.ONE - f), size)
	return r

## [param box] with the sides handle [param h] moves on the tile grid (at least a tile apart).
func _snapped_box(box: Rect2, h: int) -> Rect2:
	var f := HANDLES[h]
	var ts := painter.tile_size()
	var lo := box.position
	var hi := box.end
	if f.x == 0.0:
		lo.x = minf(snap_point(lo).x, hi.x - ts.x)
	elif f.x == 1.0:
		hi.x = maxf(snap_point(hi).x, lo.x + ts.x)
	if f.y == 0.0:
		lo.y = minf(snap_point(lo).y, hi.y - ts.y)
	elif f.y == 1.0:
		hi.y = maxf(snap_point(hi).y, lo.y + ts.y)
	return Rect2(lo, hi - lo)

func _draw_handles(ci: CanvasItem, box: Rect2, color: Color) -> void:
	for h in HANDLES.size():
		var at := handle_point(box, h)
		ci.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color.BLACK)
		ci.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), color)

## What the current tool's handles resize: the Freeform tool's shape (not while one is being
## drawn), else the selection (Select's, or what Place and Stamps placed last).
func _resize_targets() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if tool == Tool.FREEFORM:
		if is_instance_valid(selected) and selected.is_inside_tree() and _draft.is_empty():
			out.append(selected)
	elif tool in [Tool.SELECT, Tool.PLACE, Tool.STAMP, Tool.ANIMATED]:
		_clean_selection()
		out.assign(selection)
	return out

## The bounds of what the handles resize (scene-local; no area: nothing).
func _resize_box() -> Rect2:
	if tool == Tool.FREEFORM:
		var t := _resize_targets()
		return MDSGeometry.bounds(MDSRoomPainter.item_outline(t[0])) if not t.is_empty() else Rect2()
	if tool in [Tool.SELECT, Tool.PLACE, Tool.STAMP, Tool.ANIMATED] and has_selection():
		return selection_bounds()
	return Rect2()

## Where the handles are: around [method _resize_box] on screen, standing out a little.
func _resize_screen_box() -> Rect2:
	var b := _resize_box()
	if not b.has_area():
		return Rect2()
	return Rect2(local_to_screen(b.position), b.size * zoom).grow(HANDLE_GAP)

## A press on a handle starts a resize, its release ends it. Returns whether [param mb] was one.
func _resize_input(mb: InputEventMouseButton) -> bool:
	if not mb.pressed:
		if _scale_handle < 0:
			return false
		_finish_resize()
		return true
	var box := _resize_screen_box()
	var h := handle_at(box, mb.position) if box.has_area() else -1
	if h < 0:
		return false
	_scale_handle = h
	_scale_from = screen_to_local(mb.position)
	_scale_box = _resize_box()
	_scale_started = false
	return true

func _resize_motion(mm: InputEventMouseMotion) -> void:
	if not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	var p := screen_to_local(mm.position)
	if not _scale_started:
		if (p - _scale_from).length() * zoom < 3.0:
			return
		painter.checkpoint()
		if tool != Tool.FREEFORM:
			_lift_selected_cells()
		_hold_for_resize(_resize_targets())
		_scale_started = true
	var to := resized_box(_scale_box, _scale_handle, p - _scale_from, mm.shift_pressed)
	if snap_to_grid:
		to = _snapped_box(to, _scale_handle)
	_scale_items(_scale_box, to)

func _finish_resize() -> void:
	var started := _scale_started
	_scale_handle = -1
	_scale_started = false
	if not started:
		return
	var off := _settle_lifted() if tool != Tool.FREEFORM else 0
	_scale_orig.clear()
	painted.emit()
	var b := _resize_box()
	status_message.emit("Resized to %d x %d px.%s Ctrl+Z undoes it." % [b.size.x, b.size.y, " %d tile(s) left the grid: they are free tiles now (Select > To grid puts them back)." % off if off > 0 else ""])

## Remembers how [param nodes] are before a resize.
func _hold_for_resize(nodes: Array) -> void:
	_scale_orig.clear()
	for node in nodes:
		_scale_orig[node] = (node as MDSFreeform).points.duplicate() if node is MDSFreeform else (node as Node2D).transform

## Scales what [method _hold_for_resize] held from the box [param from] to [param to] (both
## scene-local), from how it was then.
func _scale_items(from: Rect2, to: Rect2) -> void:
	var k := to.size / Vector2(maxf(from.size.x, 0.001), maxf(from.size.y, 0.001))
	var xf := Transform2D(Vector2(k.x, 0.0), Vector2(0.0, k.y), to.position - from.position * k)
	for node in _scale_orig:
		if not is_instance_valid(node):
			continue
		if node is MDSFreeform:
			var f := node as MDSFreeform
			var pts := PackedVector2Array()
			for q: Vector2 in _scale_orig[node]:
				pts.append(xf * (q + f.position) - f.position)
			f.points = pts
		else:
			(node as Node2D).transform = xf * (_scale_orig[node] as Transform2D)
	painter.dirty = true

## Resizes the selection (Select's items and tiles) to fill [param box] (scene-local), as one
## undo step, as dragging its handles does: stamps, pictures and free tiles scale, freeform
## shapes scale their points, grid tiles become free tiles unless they still fit the grid.
func resize_selection(box: Rect2) -> void:
	if not has_selection() or not box.has_area():
		return
	var from := selection_bounds()
	painter.checkpoint()
	_lift_selected_cells()
	_hold_for_resize(selection)
	_scale_items(from, box)
	_settle_lifted()
	_scale_orig.clear()
	painted.emit()

## The cursor over a handle shows the way it resizes.
func _update_cursor(at: Vector2) -> void:
	var h := -1
	if _effect_drag == 2:
		h = _effect_handle
	elif _scale_handle >= 0:
		h = _scale_handle
	elif tool == Tool.EFFECT and _is_room_effect(selected_effect):
		h = handle_at(_effect_screen_rect(selected_effect), at)
	else:
		var box := _resize_screen_box()
		h = handle_at(box, at) if box.has_area() else -1
	mouse_default_cursor_shape = HANDLE_CURSORS[h] as CursorShape if h >= 0 else CURSOR_ARROW

# --- Effects ----------------------------------------------------------------------------------

## Whether [param e] is still one of the room's effects. Undo remakes them and frees the ones it
## takes out, so [param e] may be a freed one (the selection): it is checked before its type.
func _is_room_effect(e: Variant) -> bool:
	if not is_instance_valid(e) or not painter:
		return false
	if e is MDSEnvironmentEffect and (e as Node).get_parent() == painter.items_root.get_node(MDSRoomPainter.EFFECTS_GROUP):
		return true
	if e is Node and (e as Node).is_in_group(&"mds_gameplay_placed"):
		return true
	return false

## Places an effect of [param id] centred on [param p] (scene-local), selects it and returns it.
func place_effect(id: String, p: Vector2) -> Node2D:
	if not painter or id.is_empty():
		return null
	if id.begins_with("gameplay:"):
		return place_gameplay_object(id.trim_prefix("gameplay:"), p)
	painter.checkpoint()
	var scene := id.begins_with(MDSParallaxImport.SCENE_PREFIX)
	var e: MDSEnvironmentEffect = painter.add_parallax_scene(id.trim_prefix(MDSParallaxImport.SCENE_PREFIX), room_bounds(), p) if scene else painter.add_effect(id, p)
	if not e:
		return null
	if effect_depth != MDSEnvironmentEffect.Depth.AUTO and not scene:
		e.depth = effect_depth as MDSEnvironmentEffect.Depth
	selected_effect = e
	painted.emit()
	_overlay.queue_redraw()
	if scene and not painter.parallax_terrain(e).is_empty():
		status_message.emit("%s added, covering the room, with the collision of its layers as terrain (shapes: Freeform > Edit). Delete removes both." % MDSParallaxImport.display_name(id.trim_prefix(MDSParallaxImport.SCENE_PREFIX)))
	elif scene:
		status_message.emit("%s added, covering the room. Its layers are in the Inspector; Test parallax... previews it with a moving camera. Delete removes it." % MDSParallaxImport.display_name(id.trim_prefix(MDSParallaxImport.SCENE_PREFIX)))
	else:
		status_message.emit("%s added. Drag it to move it, drag the handles on its sides and corners to resize it (Shift keeps its shape); its settings are in the Inspector. Delete removes it. To place another, pick it again (or Ctrl+click to keep it picked)." % MDSEnvironment.display_name(id))
	return e

## The room's rectangle (scene-local): all its cells' rectangles together. Empty without a room.
func room_bounds() -> Rect2:
	var b := Rect2()
	if not world or not world.has_room(room_id):
		return b
	var first := true
	for r in world.get_local_rects(room_id):
		b = r if first else b.merge(r)
		first = false
	return b

func place_gameplay_object(gameplay_type: String, p: Vector2) -> Node2D:
	if not painter or not painter.root:
		return null
	painter.checkpoint()
	var label_name := gameplay_type.capitalize()
	var floor_y := p.y
	if world and world.has_room(room_id):
		var c := MDSRoomDressing.ground_check(self, painter.root, painter, world.get_local_rects(room_id))
		var hit_y := MDSRoomDressing.floor_under(c, p)
		c.free_proxy()
		if not is_nan(hit_y):
			floor_y = hit_y

	var node := MDSRoomObjects.gameplay_object(gameplay_type, p, floor_y)
	if not node:
		return null

	painter.root.add_child(node, true)
	node.owner = painter.root
	_own_all_nodes(node, painter.root)
	painter.dirty = true
	selected_effect = node
	painted.emit()
	_overlay.queue_redraw()
	status_message.emit("%s placed on the floor. Drag to move, handles to resize, Delete removes it." % label_name)
	return node

## A new enemy from the Gameplay Kit's template scene for [param kind] ("walker", "flyer",
## "turret", "charger", "ambusher"), named after it; a plain [MDSEnemy] when the scene is missing.
static func enemy_template(kind: String) -> Node2D:
	return MDSRoomObjects.enemy_template(kind)

func _own_all_nodes(node: Node, root_node: Node) -> void:
	for c in node.get_children():
		c.owner = root_node
		_own_all_nodes(c, root_node)

func delete_selected_effect() -> void:
	if _is_room_effect(selected_effect):
		painter.checkpoint()
		var n := selected_effect.name
		if selected_effect is MDSEnvironmentEffect:
			painter.remove_item(selected_effect)
		else:
			if selected_effect.get_parent():
				selected_effect.get_parent().remove_child(selected_effect)
			selected_effect.queue_free()
			painter.dirty = true
		selected_effect = null
		painted.emit()
		status_message.emit("Removed %s." % n)

# --- Routes of moving platforms and elevators -----------------------------------------------------

## The property holding [param e]'s route (a moving platform's points, an elevator's stops), or "".
static func route_property(e: Variant) -> StringName:
	if e is MDSMovingPlatform:
		return &"points"
	if e is MDSElevator:
		return &"stops"
	return &""

## [param e]'s route: offsets from where it is placed (empty when it has none).
static func route_of(e: Variant) -> PackedVector2Array:
	var prop := route_property(e)
	return (e.get(prop) as PackedVector2Array).duplicate() if prop != &"" else PackedVector2Array()

## The point of [param e]'s route under [param at] (screen), -1 when none.
func route_point_at(e: Variant, at: Vector2) -> int:
	if not e is Node2D:
		return -1
	var pts := route_of(e)
	for i in range(pts.size() - 1, -1, -1):
		if local_to_screen((e as Node2D).position + pts[i]).distance_to(at) <= HANDLE_GRAB:
			return i
	return -1

func _draw_route(ci: CanvasItem, e: Node2D) -> void:
	var pts := route_of(e)
	if pts.size() < 1:
		return
	var screen := PackedVector2Array()
	for q in pts:
		screen.append(local_to_screen(e.position + q))
	if screen.size() >= 2:
		ci.draw_polyline(screen, Color(1.0, 0.85, 0.4, 0.8), 1.5)
	for i in screen.size():
		ci.draw_circle(screen[i], 5.0, Color(1.0, 0.85, 0.4))
		ci.draw_circle(screen[i], 3.0, Color(0.15, 0.12, 0.08))

## An effect's area on screen.
func _effect_screen_rect(e: Node2D) -> Rect2:
	var r := MDSRoomPainter.node_effect_rect(e)
	return Rect2(local_to_screen(e.transform * r.position), r.size * zoom)

## Picks the effect a click places ("" for none: clicks select, move and resize).
func set_effect_pick(id: String) -> void:
	if id != effect_id:
		effect_id = id
		effect_pick_changed.emit(id)
	_overlay.queue_redraw()

func _begin_effect_drag(kind: int, p: Vector2, checkpointed: bool) -> void:
	_effect_drag = kind
	_effect_from = p
	var sz: Vector2 = selected_effect.size if "size" in selected_effect else Vector2(48, 48)
	_effect_orig = Rect2(selected_effect.position, sz)
	_effect_rect0 = MDSRoomPainter.node_effect_rect(selected_effect)
	_effect_offset0 = (selected_effect as MDSParallaxBackground).drag_offset if selected_effect is MDSParallaxBackground else Vector2.ZERO
	_effect_terrain0.clear()
	if selected_effect is MDSParallaxBackground:
		for f: Node2D in painter.parallax_terrain(selected_effect):
			_effect_terrain0[f] = f.position
	_effect_moved = false
	_effect_checkpointed = checkpointed

## Sizes and moves [param e] so its area is [param rect]: in its own coordinates, as it was at
## [param origin].
static func _fit_effect(e: MDSEnvironmentEffect, rect: Rect2, origin: Vector2) -> void:
	e.size = rect.size.round()
	var now := e.get_effect_rect()
	e.position = (origin + e.transform.basis_xform(rect.position - now.position)).round()

## Resizes [param e] so its area is [param rect] (scene-local), as one undo step, as dragging
## its handles does.
func resize_effect(e: Node2D, rect: Rect2) -> void:
	painter.checkpoint()
	if e is MDSEnvironmentEffect:
		var inv := e.transform.affine_inverse()
		_fit_effect(e as MDSEnvironmentEffect, Rect2(inv * rect.position, inv.basis_xform(rect.size)).abs(), e.position)
	elif "size" in e:
		e.size = rect.size.round().max(Vector2(8, 8))
	painter.dirty = true
	painted.emit()

## What moves with [param e] when its box is dragged [param moved] px from where the drag started:
## a parallax background's whole picture ([member MDSParallaxBackground.drag_offset], kept when the
## room fits it again) and the terrain made from its layers.
func move_with_effect(e: Node2D, moved: Vector2) -> void:
	if not e is MDSParallaxBackground:
		return
	(e as MDSParallaxBackground).drag_offset = _effect_offset0 + moved
	for f: Node2D in _effect_terrain0:
		if is_instance_valid(f):
			f.position = _effect_terrain0[f] + moved

func _effect_input(mb: InputEventMouseButton) -> void:
	var p := screen_to_local(mb.position)
	if not mb.pressed:
		if _effect_drag != 0 and _is_room_effect(selected_effect):
			if not _effect_moved and _effect_cycle:
				# A click (no drag) on the selected effect: the next one under the mouse, for
				# effects stacked on each other (most cover the whole room).
				var hits := painter.effects_at(p)
				if hits.size() > 1:
					selected_effect = hits[(hits.find(selected_effect) + 1) % hits.size()]
					status_message.emit("%s selected (one of %d effects here: click again for the next)." % [selected_effect.name, hits.size()])
			elif _effect_moved:
				status_message.emit("%s: %d x %d px at (%d, %d)." % [selected_effect.name, selected_effect.size.x, selected_effect.size.y, selected_effect.position.x, selected_effect.position.y])
		_effect_drag = 0
		_effect_cycle = false
		return
	var rp := route_point_at(selected_effect, mb.position) if _is_room_effect(selected_effect) else -1
	if rp >= 0:
		_begin_effect_drag(3, p, false)
		_route_point = rp
		_route_orig = MDSRoomCanvas.route_of(selected_effect)[rp]
		return
	var h := handle_at(_effect_screen_rect(selected_effect), mb.position) if _is_room_effect(selected_effect) else -1
	if h >= 0:
		_begin_effect_drag(2, p, false)
		_effect_handle = h
		return
	# An effect picked in the list: a click places it (dragging right away moves it), then clicks
	# select and drag again, the new one too. Ctrl+click keeps the effect picked, to place several;
	# Shift+click selects instead of placing.
	if not effect_id.is_empty() and not mb.shift_pressed:
		var placed := place_effect(effect_id, p)
		if placed:
			_begin_effect_drag(1, p, true)
			if not (mb.ctrl_pressed or mb.meta_pressed):
				set_effect_pick("")
		return
	var hits := painter.effects_at(p)
	if hits.is_empty():
		selected_effect = null
		status_message.emit("Drag an effect from the list onto the room, or pick one and click.")
		return
	# The selected effect keeps the mouse when it is under it (to drag it); else the top-most.
	_effect_cycle = _is_room_effect(selected_effect) and hits.has(selected_effect)
	if _effect_cycle:
		# Shown in the Inspector again, if it shows something else now.
		effect_selected.emit(selected_effect)
	else:
		selected_effect = hits[0]
		status_message.emit("%s selected (its settings are in the Inspector): drag to move it, drag the handles on its sides and corners to resize it, Delete removes it.%s" % [selected_effect.name, " Click it again for the next of the %d effects here." % hits.size() if hits.size() > 1 else ""])
	_begin_effect_drag(1, p, false)

func _effect_motion(mm: InputEventMouseMotion) -> void:
	if _effect_drag == 0 or not _is_room_effect(selected_effect) or not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	var d := screen_to_local(mm.position) - _effect_from
	if not _effect_moved and d.length() * zoom < 3.0:
		return
	if not _effect_checkpointed:
		# The undo step is taken when it starts moving, so a click alone adds none.
		painter.checkpoint()
		_effect_checkpointed = true
	_effect_moved = true
	if _effect_drag == 1:
		selected_effect.position = (_effect_orig.position + d).round()
		move_with_effect(selected_effect, selected_effect.position - _effect_orig.position)
	elif _effect_drag == 3:
		var pts := MDSRoomCanvas.route_of(selected_effect)
		if _route_point < pts.size():
			pts[_route_point] = (_route_orig + d).round()
			selected_effect.set(MDSRoomCanvas.route_property(selected_effect), pts)
	else:
		# The handle's sides follow the mouse, the others stay (Shift: a corner keeps the shape).
		var along := selected_effect.transform.affine_inverse().basis_xform(d)
		if selected_effect is MDSEnvironmentEffect:
			_fit_effect(selected_effect as MDSEnvironmentEffect, resized_box(_effect_rect0, _effect_handle, along, mm.shift_pressed, Vector2(16, 16)), _effect_orig.position)
		elif "size" in selected_effect:
			var box := resized_box(_effect_rect0, _effect_handle, along, mm.shift_pressed, Vector2(16, 16))
			selected_effect.size = box.size.round().max(Vector2(8, 8))
	painter.dirty = true

func _draw_effects(ci: CanvasItem, font: Font) -> void:
	if not painter:
		return
	var active := tool == Tool.EFFECT
	for e in painter.shown_effects():
		var r := _effect_screen_rect(e)
		var sel: bool = e == selected_effect
		var c := Color(0.55, 0.85, 1.0, 0.9 if sel else (0.55 if active else 0.2))
		ci.draw_rect(r, c, false, 2.0 if sel else 1.0)
		if active or sel:
			ci.draw_string_outline(font, r.position + Vector2(4, 14), String(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
			ci.draw_string(font, r.position + Vector2(4, 14), String(e.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
		if sel:
			_draw_handles(ci, r, Color(0.55, 0.85, 1.0))
			_draw_route(ci, e)
	if active and _hover and get_rect().has_point(_mouse) and not effect_id.is_empty() and _effect_drag == 0:
		var icon: Texture2D = null
		if effect_id.begins_with("gameplay:"):
			var gp_name := effect_id.trim_prefix("gameplay:")
			var icon_file := "mds_%s.svg" % gp_name.replace("enemy_", "")
			var icon_path := "res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/" + icon_file
			if ResourceLoader.exists(icon_path):
				icon = load(icon_path)
		else:
			icon = MDSEnvironment.icon(effect_id)
		if icon:
			ci.draw_texture_rect(icon, Rect2(_mouse + Vector2(10, 10), Vector2(16, 16)), false)
		# Where a click would put it: the area it would cover.
		var ghost := effect_ghost()
		if ghost.has_area():
			var gr := Rect2(local_to_screen(ghost.position), ghost.size * zoom)
			ci.draw_rect(gr, Color(0.55, 0.85, 1.0, 0.12))
			ci.draw_rect(gr, Color(0.55, 0.85, 1.0, 0.85), false, 1.0)

## The area the effect picked in the list would cover if the mouse were clicked here (scene-local,
## as [method place_effect] puts it). No area when there is nothing to show: no effect picked, a
## gameplay object (it stands on the floor under the click), the mouse off the view, Shift held (a
## click selects), a drag going on, or the mouse on a handle of the selected effect.
func effect_ghost() -> Rect2:
	if tool != Tool.EFFECT or effect_id.is_empty() or effect_id.begins_with("gameplay:") or not painter or not _hover or _hover_shift or _effect_drag != 0:
		return Rect2()
	if _is_room_effect(selected_effect) and handle_at(_effect_screen_rect(selected_effect), _mouse) >= 0:
		return Rect2()
	var r := _effect_area(effect_id)
	if not r.has_area():
		return Rect2()
	# As MDSRoomPainter.add_effect centres it, unless it stands on its position.
	var at := screen_to_local(_mouse)
	var pos := at if r.position != Vector2.ZERO else at - r.size * 0.5
	return Rect2(pos + r.position, r.size)

## What area a new effect of [param id] covers, in its own coordinates (made once).
func _effect_area(id: String) -> Rect2:
	if not _effect_areas.has(id):
		var e := MDSEnvironment.create(id)
		_effect_areas[id] = e.get_effect_rect() if e else Rect2()
		if e:
			e.free()
	return _effect_areas[id]

## Shows the room's weather over the view (its own, else its area's, else the world's), as
## the game adds it. It is only a preview: nothing is saved into the scene.
func refresh_weather() -> void:
	_refresh_weather()
	_dress_previews()

func _refresh_weather() -> void:
	_refresh_parallax()
	_refresh_background()
	var spec := ""
	if weather_preview and world and painter and world.has_room(room_id) and not full:
		spec = MDSEnvironment.spec_for_room(world, room_id, true)
	if spec == _weather_spec and (spec.is_empty() or MDSEnvironment.is_none(spec) or is_instance_valid(_weather)):
		return
	_weather_spec = spec
	if is_instance_valid(_weather):
		_weather.queue_free()
	_weather = null
	if spec.is_empty() or MDSEnvironment.is_none(spec):
		return
	var b := Rect2()
	var first := true
	for r in world.get_local_rects(room_id):
		b = r if first else b.merge(r)
		first = false
	_weather = MDSEnvironment.build(spec, b)
	if _weather:
		_weather.name = "WeatherPreview"
		_view.add_child(_weather)

## Shows the room's parallax background behind it, as the game adds it (not saved).
func _refresh_parallax() -> void:
	var value := ""
	if parallax_preview and world and painter and world.has_room(room_id) and not full:
		value = MDSEnvironment.parallax_for_room(world, room_id, true)
	if value == _parallax_value and (value.is_empty() or MDSEnvironment.is_none(value) or is_instance_valid(_parallax)):
		return
	_parallax_value = value
	if is_instance_valid(_parallax):
		_parallax.queue_free()
	_parallax = null
	if value.is_empty() or MDSEnvironment.is_none(value):
		return
	var b := Rect2()
	var first := true
	for r in world.get_local_rects(room_id):
		b = r if first else b.merge(r)
		first = false
	_parallax = MDSEnvironment.build_parallax(value, b)
	if _parallax:
		_parallax.name = "ParallaxPreview"
		_view.add_child(_parallax)
		_view.move_child(_parallax, 0)

## Shows the room's animated background behind it, as the game adds it (not saved).
func _refresh_background() -> void:
	var value := ""
	if parallax_preview and world and painter and world.has_room(room_id) and not full:
		value = MDSEnvironment.background_for_room(world, room_id, true)
	if value == _background_value and (value.is_empty() or MDSEnvironment.is_none(value) or is_instance_valid(_background)):
		return
	_background_value = value
	if is_instance_valid(_background):
		_background.queue_free()
	_background = null
	if value.is_empty() or MDSEnvironment.is_none(value):
		return
	var b := Rect2()
	var first := true
	for r in world.get_local_rects(room_id):
		b = r if first else b.merge(r)
		first = false
	_background = MDSEnvironment.build_background(value, b)
	if _background:
		var area := world.get_room_area(room_id)
		if not area.is_empty():
			MDSEnvironment.apply_area_color(_background, world.get_area_color(area))
		_background.name = "BackgroundPreview"
		_view.add_child(_background)
		_view.move_child(_background, 0)

## The animated background preview (null when the room has none).
func get_background_preview() -> Node2D:
	return _background if is_instance_valid(_background) else null

## The parallax background preview (null when the room has none).
func get_parallax_preview() -> Node2D:
	return _parallax if is_instance_valid(_parallax) else null

func set_parallax_preview(on: bool) -> void:
	parallax_preview = on
	_refresh_parallax()
	_refresh_background()
	_dress_previews()

## The weather preview node (null when the room has none).
func get_weather_preview() -> Node2D:
	return _weather if is_instance_valid(_weather) else null

func set_weather_preview(on: bool) -> void:
	weather_preview = on
	refresh_weather()

# --- Layers and the cave's open air -------------------------------------------------------------

## Whether layer [param id] ([constant MDSRoomLayers.IDS]) is shown.
func is_layer_visible(id: String) -> bool:
	return bool(layer_visible.get(id, true))

## Shows or hides layer [param id]. Only the view changes: nothing is saved hidden.
func set_layer_visible(id: String, on: bool) -> void:
	layer_visible[id] = on
	refresh_layers()

## Shows the layers of [param layers] (id -> bool; a missing id is shown).
func set_layers(layers: Dictionary) -> void:
	layer_visible = layers.duplicate()
	refresh_layers()

## Shows and hides the room's nodes as the layers say (after an edit, an undo, a new preview).
## A new effect of the room gets the cave's open air too.
func refresh_layers() -> void:
	if painter:
		for n in MDSRoomPainter.LAYER_ORDER:
			var l: TileMapLayer = painter.layers[n]
			l.visible = is_layer_visible(MDSRoomLayers.of_tile_layer(n))
		for g in MDSRoomPainter.ITEM_GROUPS:
			var c := painter.items_root.get_node_or_null(NodePath(g)) as CanvasItem
			if not c:
				continue
			if MDSRoomLayers.GROUPS.has(g):
				c.visible = is_layer_visible(MDSRoomLayers.GROUPS[g])
				continue
			for item in c.get_children():
				if item is MDSParallaxBackground:
					# Dropped on the room: its layers behind it follow Parallax background, the
					# ones in front of it Parallax foreground.
					var back_on := is_layer_visible("parallax_back")
					var fore_on := is_layer_visible("parallax_fore")
					(item as MDSParallaxBackground).set_parts_visible(back_on, fore_on)
					_show_item(item, back_on or fore_on)
				elif item is CanvasItem:
					_show_item(item, is_layer_visible(MDSRoomLayers.of_item(item)))
		painter.objects_hidden = not is_layer_visible("objects")
		if cave_mask:
			for fx in MDSEnvironment.effects_in(painter.items_root.get_node(MDSRoomPainter.EFFECTS_GROUP)):
				if fx.clip_to_cave and not fx.is_clipped_to_cave():
					fx.set_cave_mask(cave_mask.texture, cave_mask.rect, _room_node)
	if is_instance_valid(_display_scene):
		_display_scene.visible = is_layer_visible("objects")
	if is_instance_valid(_weather):
		for fx in MDSEnvironment.effects_in(_weather):
			fx.visible = is_layer_visible(MDSRoomLayers.of_effect(fx))
	for node: Node2D in [_parallax, _background]:
		if not is_instance_valid(node):
			continue
		for fx in MDSEnvironment.effects_in(node):
			if fx is MDSParallaxBackground:
				(fx as MDSParallaxBackground).set_parts_visible(is_layer_visible("parallax_back"), is_layer_visible("parallax_fore"))
			else:
				fx.visible = is_layer_visible("parallax_back")
	_overlay.queue_redraw()

func _show_item(item: CanvasItem, on: bool) -> void:
	if on:
		if painter.view_hidden.has(item):
			painter.view_hidden.erase(item)
			item.visible = true
	elif item.visible:
		item.visible = false
		painter.view_hidden[item] = true

## Makes the edited room's open air again (see [MDSCaveMask]) and gives it to the effects shown.
func _rebuild_cave_mask() -> void:
	_cave_pending = false
	cave_mask = null
	if painter and world and world.has_room(room_id) and not full and clip_effects:
		cave_mask = painter.cave_mask(world, room_id)
	_dress_previews()

## Makes the cave's open air again at the end of the frame (after the Terrain changed).
func refresh_cave_mask() -> void:
	if _cave_pending:
		return
	_cave_pending = true
	_rebuild_cave_mask.call_deferred()

## Turns drawing the effects only in the cave's open air on or off.
func set_clip_effects(on: bool) -> void:
	clip_effects = on
	_rebuild_cave_mask()

## Gives the previews (weather, backgrounds) and the room's effects the cave's mask (or takes
## it away), and shows them as the layers say.
func _dress_previews() -> void:
	var roots: Array = []
	for node: Node2D in [_weather, _parallax, _background]:
		if is_instance_valid(node):
			roots.append([node, _view])
	if painter:
		roots.append([painter.items_root.get_node(MDSRoomPainter.EFFECTS_GROUP), _room_node])
	for pair: Array in roots:
		for fx in MDSEnvironment.effects_in(pair[0]):
			if cave_mask:
				fx.set_cave_mask(cave_mask.texture, cave_mask.rect, pair[1])
			else:
				fx.clear_cave_mask()
	refresh_layers()

# --- Dropping ----------------------------------------------------------------------------------

func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if full and world and data is Dictionary and data.get("type", "") == "files":
		var scenes := _scenes_in(data)
		if not scenes.is_empty():
			# Where they would go, shown while dragged (see MDSFullViewTools.drop_preview).
			if full_tools:
				full_tools.drop_preview(scenes, local_to_world(screen_to_local(at)))
			return true
	if not painter or not data is Dictionary:
		return false
	if data.get("type", "") == DRAG_EFFECT:
		return true
	if data.get("type", "") == "files":
		for f in data.get("files", []):
			if str(f).get_extension().to_lower() in IMAGE_EXTENSIONS:
				return true
	return false

## The background an image dropped at [param at] goes to (a parallax background, as a layer,
## or an animated one, as its picture): the selected one under the Effects tool, or the one
## under the mouse.
func _background_at(at: Vector2) -> MDSEnvironmentEffect:
	if tool != Tool.EFFECT:
		return null
	if _is_room_effect(selected_effect) and (selected_effect is MDSParallaxBackground or selected_effect is MDSAnimatedBackground):
		return selected_effect
	for hit in painter.effects_at(screen_to_local(at)):
		if hit is MDSParallaxBackground or hit is MDSAnimatedBackground:
			return hit
	return null

static func _scenes_in(data: Dictionary) -> PackedStringArray:
	var scenes := PackedStringArray()
	for f in data.get("files", []):
		if str(f).get_extension().to_lower() in ["tscn", "scn"]:
			scenes.append(str(f))
	return scenes

func _drop_data(at: Vector2, data: Variant) -> void:
	if not data is Dictionary:
		return
	# The Full view: scenes become rooms where they were shown while dragged.
	if full and world:
		var scenes := _scenes_in(data)
		if not scenes.is_empty():
			var p := local_to_world(screen_to_local(at))
			if full_tools:
				p = full_tools.drop_preview(scenes, p)
				full_tools.drop_end()
			scenes_dropped.emit(scenes, p)
			return
	if not painter:
		return
	if data.get("type", "") == DRAG_EFFECT:
		if before_effect_drop.is_valid():
			before_effect_drop.call()
		place_effect(str(data.effect), screen_to_local(at))
		return
	var target := _background_at(at)
	for f in data.get("files", []):
		if str(f).get_extension().to_lower() in IMAGE_EXTENSIONS:
			if target:
				var tex: Texture2D = load(str(f)) as Texture2D if ResourceLoader.exists(str(f)) else null
				if tex:
					painter.checkpoint()
					if target is MDSAnimatedBackground:
						var bg := target as MDSAnimatedBackground
						bg.style = MDSAnimatedBackground.Style.PICTURE
						bg.picture = tex
						status_message.emit("%s now shows %s, blurred (Blur, Size and the colors are in the Inspector)." % [target.name, str(f).get_file()])
					else:
						(target as MDSParallaxBackground).add_picture(tex)
						status_message.emit("%s added to %s as its nearest layer. Its settings are in the Inspector (layers)." % [str(f).get_file(), target.name])
					painter.dirty = true
					painted.emit()
				continue
			image_dropped.emit(str(f))
			return

## Image files dropped on the window from outside Godot, over this view.
func _on_files_dropped(files: PackedStringArray) -> void:
	if not painter or not is_visible_in_tree() or not get_global_rect().has_point(get_global_mouse_position()):
		return
	for f in files:
		if f.get_extension().to_lower() in IMAGE_EXTENSIONS:
			image_dropped.emit(f)
			return

# --- Stamps -----------------------------------------------------------------------------------

## The stamp the next click places: {index (a region of the set), scale (x is negative when
## flipped), rotation}. It is rolled once, so the preview at the mouse is the very stamp the click
## places, and again after a stamp is placed or when the Stamps settings change. Random on: any
## sprite of the category, 80% to 120% of the Size, flipped or not, tilted a little. Off: the one
## picked, exactly at the Size, upright. Empty with no stamp set or no sprite in the category.
func next_stamp() -> Dictionary:
	if not stamp_set:
		return {}
	var picks := stamp_set.indices(stamp_category)
	if picks.is_empty():
		return {}
	var key := [stamp_set, stamp_category, stamp_random, stamp_pick, stamp_scale]
	if _stamp_next.is_empty() or key != _stamp_key:
		_stamp_key = key
		if stamp_random:
			var k := stamp_scale * _rng.randf_range(0.8, 1.2)
			var index: int = picks[_rng.randi_range(0, picks.size() - 1)]
			var flip := -1.0 if _rng.randf() < 0.5 else 1.0
			_stamp_next = {"index": index, "scale": Vector2(k * flip, k), "rotation": _rng.randf_range(-0.12, 0.12)}
		else:
			_stamp_next = {"index": stamp_pick if stamp_pick in picks else picks[0], "scale": Vector2(stamp_scale, stamp_scale), "rotation": 0.0}
	return _stamp_next

## What the Stamps tool shows at the mouse: the stamp the next click places (see [method
## next_stamp]). Empty when nothing shows: the mouse is off the view, Shift is held (a click
## removes), a stroke or a pan or a resize is going on, the mouse is on a resize handle, or it has not
## moved since a stamp was placed there.
func stamp_ghost() -> Dictionary:
	if tool != Tool.STAMP or not painter or not _hover or _hover_shift or _panning or _scale_handle >= 0 or _last_stamp != Vector2.INF:
		return {}
	if _mouse.distance_to(_stamp_placed_at) < 4.0:
		return {}
	var box := _resize_screen_box()
	if box.has_area() and handle_at(box, _mouse) >= 0:
		return {}
	return next_stamp()

## Draws [method stamp_ghost] at the mouse, half see-through, with its box outlined.
func _draw_stamp_ghost(ci: CanvasItem, color: Color) -> void:
	var st := stamp_ghost()
	if st.is_empty():
		return
	var index: int = st.index
	var scale_value: Vector2 = st.scale
	var region := stamp_set.regions[index]
	var box := Rect2(-stamp_set.anchor(index) * region.size, region.size)
	ci.draw_set_transform_matrix(Transform2D(Vector2(zoom, 0), Vector2(0, zoom), pan) * Transform2D(float(st.rotation), scale_value, 0.0, screen_to_local(_mouse)))
	ci.draw_texture_rect_region(stamp_set.texture, box, region, Color(1, 1, 1, 0.65))
	ci.draw_rect(box, Color(color, 0.8), false, 1.5 / (zoom * absf(scale_value.y)))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

## Places a stamp of the current category at [param p] (scene-local): the one the preview shows
## (see [method next_stamp]).
func place_stamp(p: Vector2) -> Sprite2D:
	if not stamp_set:
		status_message.emit("No stamp set: add the Mossgrove pack (or any *.stamps.tres) to the project.")
		return null
	var st := next_stamp()
	if st.is_empty():
		return null
	var index: int = st.index
	var scale_value: Vector2 = st.scale
	var s := painter.add_stamp(stamp_set, index, p, scale_value, float(st.rotation), stamp_group)
	if stamp_collision != "none":
		MDSStampCollision.set_mode(s, stamp_collision)
	_stamp_next = {}
	_stamp_placed_at = local_to_screen(p)
	# Selected, so its handles resize it.
	set_selection([s])
	painted.emit()
	return s

## The options Path mode places with: [member stamp_path_options] and the Stamps settings.
func path_options() -> Dictionary:
	var o := stamp_path_options.duplicate()
	o.category = stamp_category
	o.scale = stamp_scale
	o.random = stamp_random
	if not stamp_random:
		# The sprite picked in the list, exactly at the Size and not flipped, as a click places.
		o.scale_jitter = 0.0
		o.flip = "none"
		o.pick = stamp_pick
	o.seed = _rng.randi()
	return o

## Path mode: lays the pieces of the current category along [param points] (scene-local), one
## undo step, and selects them. Returns them.
func place_stamps_along(points: PackedVector2Array) -> Array[Sprite2D]:
	var made: Array[Sprite2D] = []
	if not stamp_set:
		status_message.emit("No stamp set: add the Mossgrove pack (or any *.stamps.tres) to the project.")
		return made
	var o := path_options()
	if MDSPathStamps.place(points, stamp_set, o).is_empty():
		status_message.emit("The stroke is too short for a piece.")
		return made
	painter.checkpoint()
	made = painter.add_stamps_along(points, stamp_set, o, stamp_group, stamp_collision)
	set_selection(made)
	status_message.emit("Laid %d stamps along the path." % made.size())
	painted.emit()
	return made

## Draws the stroke Path mode is drawing.
func _draw_stamp_stroke(ci: CanvasItem, color: Color) -> void:
	var pts := PackedVector2Array()
	for p in (MDSPathStamps.smooth_open(_stamp_stroke) if _stamp_stroke.size() >= 3 else _stamp_stroke):
		pts.append(local_to_screen(p))
	ci.draw_polyline(pts, Color(0, 0, 0, 0.6), 5.0, true)
	ci.draw_polyline(pts, color, 2.5, true)

func _stamp_input(mb: InputEventMouseButton) -> void:
	if not mb.shift_pressed and _resize_input(mb):
		return
	if stamp_path and not mb.shift_pressed:
		if mb.pressed:
			_stamp_stroke = PackedVector2Array([screen_to_local(mb.position)])
		elif not _stamp_stroke.is_empty():
			var stroke := _stamp_stroke
			_stamp_stroke = PackedVector2Array()
			if stroke.size() >= 2:
				place_stamps_along(stroke)
		_overlay.queue_redraw()
		return
	if not mb.pressed:
		_last_stamp = Vector2.INF
		_stamp_stroke = PackedVector2Array()
		return
	painter.checkpoint()
	var p := screen_to_local(mb.position)
	_last_stamp = p
	if mb.shift_pressed:
		for st in painter.stamps_near(p, 48.0 * stamp_scale):
			painter.remove_item(st)
		painted.emit()
	else:
		place_stamp(p)

func _stamp_motion(mm: InputEventMouseMotion) -> void:
	if _scale_handle >= 0:
		_resize_motion(mm)
		return
	if not _stamp_stroke.is_empty():
		var q := screen_to_local(mm.position)
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT and q.distance_to(_stamp_stroke[_stamp_stroke.size() - 1]) * zoom >= 6.0:
			_stamp_stroke.append(q)
			_overlay.queue_redraw()
		return
	if _last_stamp == Vector2.INF or not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
		return
	var p := screen_to_local(mm.position)
	if mm.shift_pressed:
		for st in painter.stamps_near(p, 48.0 * stamp_scale):
			painter.remove_item(st)
		painted.emit()
	elif p.distance_to(_last_stamp) >= 70.0 * stamp_scale:
		place_stamp(p)
		_last_stamp = p

# --- Animated objects ---------------------------------------------------------------------------

## Places [member animated] standing on [param p] (scene-local) in [member animated_group], and
## selects it (its handles resize it). Null with no animated object picked.
func place_animated(p: Vector2) -> MDSAnimatedProp:
	if not animated:
		status_message.emit("No animated object: make one with New... (the spritesheets of a tree, a bush...), or save animations as *.animated.tres.")
		return null
	var a := painter.add_animated(animated, p, Vector2(animated_scale, animated_scale), animated_group)
	a.flip_h = animated_flip
	a.mode = animated_mode as MDSAnimatedProp.Mode
	a.pass_groups = animated_groups.duplicate()
	_stamp_placed_at = local_to_screen(p)
	set_selection([a])
	painted.emit()
	return a

func _animated_input(mb: InputEventMouseButton) -> void:
	if not mb.shift_pressed and _resize_input(mb):
		return
	if not mb.pressed:
		return
	var p := screen_to_local(mb.position)
	if mb.shift_pressed:
		var hit := painter.animated_at(p)
		if not hit.is_empty():
			painter.checkpoint()
			painter.remove_item(hit[0])
			set_selection([])
			painted.emit()
		return
	painter.checkpoint()
	place_animated(p)

func _animated_motion(mm: InputEventMouseMotion) -> void:
	if _scale_handle >= 0:
		_resize_motion(mm)

## What the Animated tool shows at the mouse: the first frame of [member animated]'s loop, as the
## next click places it, half see-through.
func _draw_animated_ghost(ci: CanvasItem, color: Color) -> void:
	if not animated or not animated.is_usable() or _hover_shift or _panning or _scale_handle >= 0 or _mouse.distance_to(_stamp_placed_at) < 4.0:
		return
	var box := _resize_screen_box()
	if box.has_area() and handle_at(box, _mouse) >= 0:
		return
	var key := animated.resolve(MDSAnimatedProp.IDLE)
	var frames := animated.get_frames()
	var t := frames.get_frame_texture(key, 0) if key != &"" and frames.get_frame_count(key) > 0 else null
	if not t:
		return
	var size := t.get_size() * animated.scale.abs()
	var r := Rect2(-Vector2(0.5, 1.0) * size + animated.offset, size)
	var flip := Vector2(-animated_scale if animated_flip else animated_scale, animated_scale)
	ci.draw_set_transform_matrix(Transform2D(Vector2(zoom, 0), Vector2(0, zoom), pan) * Transform2D(0.0, flip, 0.0, screen_to_local(_mouse)))
	ci.draw_texture_rect(t, r, false, Color(1, 1, 1, 0.65))
	ci.draw_rect(r, Color(color, 0.8), false, 1.5 / (zoom * animated_scale))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

func _gui_input(event: InputEvent) -> void:
	if full and world:
		if full_tools and full_tools.gui_input(event):
			accept_event()
			_overlay.queue_redraw()
			return
		if not painter:
			_full_idle_input(event)
			return
	if not painter:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_mouse = mb.position
		_hover = true
		_hover_shift = mb.shift_pressed
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			set_zoom(zoom * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning = mb.button_index if mb.pressed else 0
			_pan_start = mb.position
			_pan_orig = pan
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not is_busy() and not other_room_at(screen_to_local(mb.position)).is_empty():
			# A press in another room shown: it is edited now, and the press goes on there.
			grab_focus()
			var before := room_id
			room_pressed.emit(other_room_at(screen_to_local(mb.position)))
			if room_id != before and painter:
				_gui_input(event)
			accept_event()
			_overlay.queue_redraw()
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT and tool == Tool.STAMP:
			grab_focus()
			_stamp_input(mb)
		elif mb.button_index == MOUSE_BUTTON_LEFT and tool == Tool.ANIMATED:
			grab_focus()
			_animated_input(mb)
		elif mb.button_index == MOUSE_BUTTON_LEFT and tool == Tool.EFFECT:
			grab_focus()
			_effect_input(mb)
		elif mb.button_index == MOUSE_BUTTON_LEFT and tool == Tool.PLACE:
			grab_focus()
			_place_input(mb)
		elif mb.button_index == MOUSE_BUTTON_LEFT and tool == Tool.SELECT:
			grab_focus()
			_select_input(mb)
		elif mb.button_index == MOUSE_BUTTON_LEFT and tool == Tool.FREEFORM and (shape == MDSTerrainShapes.Shape.BRUSH or freeform_mode == FreeformMode.EDIT):
			grab_focus()
			_freeform_input(mb)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			var cell := painter.cell_at("Terrain", screen_to_local(mb.position))
			if mb.pressed:
				grab_focus()
				if shape != MDSTerrainShapes.Shape.BRUSH:
					_shaping = true
					_shape_from = cell
					_shape_to = cell
				else:
					painter.checkpoint()
					_stroke_erased.clear()
					_painting = true
					_last_cell = cell
					_paint_line(_last_cell, _last_cell, mb.shift_pressed)
			elif _shaping:
				_shaping = false
				_shape_to = cell
				paint_shape(_shape_from, _shape_to, mb.shift_pressed)
				status_message.emit("%s shape painted (%d x %d tiles). Ctrl+Z undoes it." % [shape_name(shape), absi(_shape_to.x - _shape_from.x) + 1, absi(_shape_to.y - _shape_from.y) + 1])
			elif _painting:
				_painting = false
				status_message.emit("Painted %s. Save writes it into the scene; the map silhouette updates after saving." % room_id)
		accept_event()
		_overlay.queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse = mm.position
		_hover = true
		_hover_shift = mm.shift_pressed
		if _mouse.distance_to(_stamp_placed_at) >= 4.0:
			_stamp_placed_at = Vector2.INF
		_update_cursor(mm.position)
		if _panning:
			pan = _pan_orig + (mm.position - _pan_start)
			_apply_view()
		elif tool == Tool.STAMP:
			_stamp_motion(mm)
		elif tool == Tool.ANIMATED:
			_animated_motion(mm)
		elif tool == Tool.EFFECT:
			_effect_motion(mm)
		elif tool == Tool.PLACE:
			_place_motion(mm)
		elif tool == Tool.SELECT:
			_select_motion(mm)
		elif tool == Tool.FREEFORM and not _shaping:
			_freeform_motion(mm)
		elif _shaping:
			_shape_to = painter.cell_at("Terrain", screen_to_local(mm.position))
		elif _painting:
			var cell := painter.cell_at("Terrain", screen_to_local(mm.position))
			if cell != _last_cell:
				_paint_line(_last_cell, cell, mm.shift_pressed)
				_last_cell = cell
		_overlay.queue_redraw()
		accept_event()
	elif event is InputEventKey and (event as InputEventKey).keycode == KEY_SHIFT:
		# Shift held: a click removes stamps, so there is no stamp to preview.
		_hover_shift = (event as InputEventKey).pressed
		_overlay.queue_redraw()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.ctrl_pressed and (key.keycode == KEY_Z or key.keycode == KEY_Y):
			var redo := key.keycode == KEY_Y or key.shift_pressed
			if painter.redo() if redo else painter.undo():
				painted.emit()
				status_message.emit("Redone." if redo else "Undone.")
			accept_event()
			return
		if (tool == Tool.SELECT or tool == Tool.PLACE) and _selection_key(key):
			accept_event()
			_overlay.queue_redraw()
			return
		match event.keycode:
			KEY_ESCAPE:
				_shaping = false
				_draft.clear()
				_draft_freehand = false
				if tool == Tool.EFFECT:
					set_effect_pick("")
			KEY_ENTER, KEY_KP_ENTER:
				if tool == Tool.FREEFORM and _draft.size() >= 3:
					_finish_draft()
			KEY_BACKSPACE:
				if tool == Tool.FREEFORM and not _draft.is_empty():
					_draft.remove_at(_draft.size() - 1)
			KEY_DELETE:
				if tool == Tool.FREEFORM:
					delete_selected()
				elif tool == Tool.EFFECT:
					delete_selected_effect()
			KEY_BRACKETLEFT:
				brush_size = maxi(1, brush_size - 1)
			KEY_BRACKETRIGHT:
				brush_size = mini(12, brush_size + 1)
			KEY_F:
				fit()
		_overlay.queue_redraw()

## The Full view with no room edited, under a painting tool: the wheel zooms, middle or right drag
## pans, and a press in a room edits it (the press goes on there).
func _full_idle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_mouse = mb.position
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			set_zoom(zoom * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_panning = mb.button_index if mb.pressed else 0
			_pan_start = mb.position
			_pan_orig = pan
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			grab_focus()
			var id := other_room_at(screen_to_local(mb.position))
			if id.is_empty():
				status_message.emit("Click in a room to paint it, or draw rooms with the Full view's Rectangle, Ellipse, Polygon or Curvy tool, then Generate map.")
			else:
				room_pressed.emit(id)
				if painter:
					_gui_input(event)
		accept_event()
		_overlay.queue_redraw()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse = mm.position
		if _panning:
			pan = _pan_orig + (mm.position - _pan_start)
			_apply_view()
		_overlay.queue_redraw()
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F:
		fit()
		accept_event()

## Keys of the Place and Select tools: R / Shift+R turn (the palette's tiles, or the selection),
## the arrows nudge the selection, Delete removes it, Esc clears it. Returns whether [param key]
## was one of them.
func _selection_key(key: InputEventKey) -> bool:
	if key.keycode == KEY_R and not key.ctrl_pressed and not key.alt_pressed:
		var deg := -turn_step if key.shift_pressed else turn_step
		if tool == Tool.PLACE:
			turn_requested.emit(deg)
		else:
			rotate_selection(deg)
		return true
	if tool != Tool.SELECT:
		return false
	var nudge := {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}
	if nudge.has(key.keycode):
		move_selection(nudge[key.keycode] * (painter.tile_size() if key.shift_pressed or snap_to_grid else Vector2.ONE))
		return true
	match key.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			delete_selection()
			return true
		KEY_ESCAPE:
			_sel_drag = 0
			set_selection([])
			return true
	return false

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover:
		# The previews at the mouse go with it.
		_hover = false
		if _overlay:
			_overlay.queue_redraw()
	if what == NOTIFICATION_RESIZED and _overlay:
		_overlay.queue_redraw()
		_update_depth_view()
	elif (what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT) and full_tools:
		full_tools.drop_end()
	elif what == NOTIFICATION_ENTER_TREE:
		if not get_window().files_dropped.is_connected(_on_files_dropped):
			get_window().files_dropped.connect(_on_files_dropped)
	elif what == NOTIFICATION_EXIT_TREE:
		var w := get_window()
		if w and w.files_dropped.is_connected(_on_files_dropped):
			w.files_dropped.disconnect(_on_files_dropped)
		# Work left on other threads is finished before the editor (or the game) quits.
		for path: String in _full_reads:
			WorkerThreadPool.wait_for_task_completion(_full_reads[path][0])
		_full_reads.clear()
		MDSRoomPictures.flush()
