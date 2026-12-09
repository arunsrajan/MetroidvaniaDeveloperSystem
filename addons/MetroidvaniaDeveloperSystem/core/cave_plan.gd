@tool
class_name MDSCavePlan
extends RefCounted
## A cave Generate cave would make, made on a copy of the room ([method MDSRoomPainter.plan_cave])
## so it can be looked at before anything is painted: its tile layers, the stamps and hazards it
## places, where its doorways are. [method MDSRoomPainter.apply_plan] puts it in the room as it is.

## Whether a cave was made (no: [member message] says why).
var ok := false
var message := ""
## Layer name -> its tiles ([member TileMapLayer.tile_map_data]).
var layers: Dictionary = {}
## Layer name -> the traced cells it keeps (missing: none, see [constant MDSRoomPainter.TRACED_CELLS]).
var traced: Dictionary = {}
## The item groups a plan carries what it puts in from: stamps, shapes (a picture's round
## platforms) and effects (its fog, lights and parallax).
const ITEM_GROUPS: PackedStringArray = ["StampsBack", "StampsFront", "StampsForeground", "Freeform", "FreeformFront", "Effects", "Pictures"]
## What it puts in the item groups: [{group, data (see [method MDSRoomPainter._item_data])}];
## whether its stamps replace the ones an earlier generation scattered; whether it was made from
## a picture (what an earlier picture put in goes), and whether it replaces the room's stamps
## and effects altogether.
var items: Array = []
var stamps_replaced := false
var picture := false
var items_replaced := false
## The hazards it places ([method MDSRoomHazards.place]: [{kind, cells}]) and their boxes.
var hazards: Array = []
var hazard_rects: Array = []
## Gate name -> its doorway's box (scene-local), and whether every gate reaches the others.
var gate_openings: Dictionary = {}
var paths_joined := true
## Solid color tiles were added to the tileset for it.
var tile_set_dirty := false
## The room's box (cells) and its open cells, as the plan has them: for its numbers.
var lo := Vector2i.ZERO
var size := Vector2i.ZERO
var air := PackedByteArray()
var area := 0
## Its cave's numbers ([method MDSCaveStats.measure]).
var stats: Dictionary = {}
## The fills and the seed it was made with.
var fills: Dictionary = {}
var seed_value := 0

## How many of its items are of [param kind] ("stamp", "freeform", "effect": see
## [method MDSRoomPainter._item_data]); [param script_class] narrows effects to one class.
func count(kind: String, script_class := "") -> int:
	var n := 0
	for it: Dictionary in items:
		var d: Dictionary = it.data
		if str(d.get("kind", "")) != kind:
			continue
		if not script_class.is_empty():
			var sc: Script = d.get("script")
			if not sc or sc.get_global_name() != script_class:
				continue
		n += 1
	return n

## A layer holding the plan's tiles of [param layer_name] (with [param tile_set]), to read or show.
func layer_node(layer_name: String, tile_set: TileSet) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.tile_set = tile_set
	l.tile_map_data = layers.get(layer_name, PackedByteArray())
	return l

## The cells of [param layer_name] that have a tile.
func cells(layer_name: String, tile_set: TileSet) -> Array[Vector2i]:
	var l := layer_node(layer_name, tile_set)
	var out := l.get_used_cells()
	l.free()
	return out

## The plan's room drawn a pixel a cell, each cell in its tile's color, layers over each other
## (the foreground partly see-through), empty cells dark.
func preview_image(tile_set: TileSet) -> Image:
	var img := Image.create(maxi(size.x, 1), maxi(size.y, 1), false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.06, 0.07))
	for layer_name in MDSRoomPainter.LAYER_ORDER:
		var l := layer_node(layer_name, tile_set)
		var alpha := 0.6 if layer_name == "Foreground" else 1.0
		for c in l.get_used_cells():
			var p := c - lo
			if p.x < 0 or p.y < 0 or p.x >= size.x or p.y >= size.y:
				continue
			var col := MDSCaveFillMatcher.tile_color(tile_set, l.get_cell_source_id(c), l.get_cell_atlas_coords(c), l.get_cell_alternative_tile(c))
			if col.a <= 0.0:
				continue
			img.set_pixelv(p, img.get_pixelv(p).lerp(Color(col, 1.0), alpha * col.a))
		l.free()
	return img
