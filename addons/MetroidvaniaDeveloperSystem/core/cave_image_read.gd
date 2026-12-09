@tool
class_name MDSCaveImageRead
extends RefCounted
## A picture of a cave laid over a room's box (see [method MDSCaveImageReader.read]): which cells
## are rock and which open, what each cell shows ([enum MDSCaveImageReader.Class]), the colors
## of its parts, and the numbers of its cave ([MDSCaveStats]), from which a profile makes new
## caves with the same feel ([method profile]).

## The box's top-left cell, and its size in cells.
var lo := Vector2i.ZERO
var w := 0
var h := 0
## Per cell, row by row: its class ([enum MDSCaveImageReader.Class]).
var cls := PackedByteArray()
## Per cell, row by row: 1 open (inside the room), 0 rock.
var air := PackedByteArray()
## The rock: every cell of the box that isn't open (cells outside the room's shape too).
var solid: Dictionary = {}
## How many of the box's cells are in the room's shape.
var area := 0
## The picture's mean color of each class: class -> Color (classes it doesn't show are missing).
var colors: Dictionary = {}
## How much of the picture each class covers: class -> 0..1.
var shares: Dictionary = {}
## Its cave's numbers ([method MDSCaveStats.measure]).
var stats: Dictionary = {}
## How the picture was read: [enum MDSCaveImageReader.Kind] SKETCH or PAINTED.
var kind := 0
## Per cell, row by row: 1 where the picture shows spikes (open cells only).
var spikes := PackedByteArray()
## How much of the room's open space shows spikes (0..1).
var spike_share := 0.0
## Per cell, row by row: the picture's open-space color there (its rock painted over, smoothed:
## [member MDSCaveImageReader.field]).
var cell_colors := PackedColorArray()
## Platforms standing free in the open: an array of cells for each.
var platforms: Array = []
## Fog it shows ({share, color, density}) and floating lights ({count, color, density}); empty
## when none.
var fog: Dictionary = {}
var motes: Dictionary = {}
## The open space's color near the picture's top and near its bottom.
var sky_top := Color(0.1, 0.12, 0.14)
var sky_bottom := Color(0.1, 0.12, 0.14)
## The picture under the cells, a pixel at a time: its classes and whether each pixel is solid
## ([member MDSCaveImageReader.pixels], [member MDSCaveImageReader.solid_px]), [member px_w]
## by [member px_h], laid over the box as [member px_scale] (picture pixels per cell) from
## [member px_origin] (the cell, from [member lo], where the picture starts). See
## [method solid_at].
var px_class := PackedByteArray()
var px_solid := PackedByteArray()
var px_w := 0
var px_h := 0
var px_scale := Vector2.ONE
var px_origin := Vector2.ZERO
## Whether its rock is drawn with straight sides and square corners (a blocky sketch): then the
## room's rock stays tiles (see [MDSCaveRockShapes]).
var square := false

## Statistics a profile's targets keep, and the least range each gets around the picture's value.
const TARGETS := {"air_frac": 0.03, "floor_per_100u2": 0.5, "ledges_per_100u2": 0.15, "thickness_p50": 1.0, "thickness_spread": 0.25}
## How far around the picture's values a profile's targets reach (a share of the value).
const TOLERANCE := 0.15

func index(c: Vector2i) -> int:
	return (c.y - lo.y) * w + (c.x - lo.x)

func has_cell(c: Vector2i) -> bool:
	return c.x >= lo.x and c.y >= lo.y and c.x < lo.x + w and c.y < lo.y + h

## The class of cell [param c], or -1 outside the box.
func class_at(c: Vector2i) -> int:
	return cls[index(c)] if has_cell(c) else -1

## The rock, as [method MDSRoomPainter.generate_cave]'s generators return it (a copy).
func to_solid() -> Dictionary:
	return solid.duplicate()

## The picture's open-space color at cell [param c] ([member cell_colors]); [param fallback]
## outside the box.
func color_at(c: Vector2i, fallback := Color(0.1, 0.12, 0.14)) -> Color:
	return cell_colors[index(c)] if has_cell(c) and not cell_colors.is_empty() else fallback

## The picture's pixel at [param p], a point in cells (cell (0, 0) the box's corner, [member lo]):
## its class, or -1 off the picture.
func pixel_at(p: Vector2) -> int:
	var x := int(floor((p.x - px_origin.x) * px_scale.x))
	var y := int(floor((p.y - px_origin.y) * px_scale.y))
	if x < 0 or y < 0 or x >= px_w or y >= px_h or px_class.is_empty():
		return -1
	return px_class[y * px_w + x]

## Whether the picture is solid at [param p] (see [method pixel_at]); off the picture it is rock.
func solid_at(p: Vector2) -> bool:
	var x := int(floor((p.x - px_origin.x) * px_scale.x))
	var y := int(floor((p.y - px_origin.y) * px_scale.y))
	if x < 0 or y < 0 or x >= px_w or y >= px_h or px_solid.is_empty():
		return true
	return px_solid[y * px_w + x] == 1

## Whether the picture shows spikes at cell [param c].
func spiked(c: Vector2i) -> bool:
	return has_cell(c) and not spikes.is_empty() and spikes[index(c)] == 1

## A cave profile ([MDSCaveProfile], format 1) of the picture's cave: its numbers, each with a
## range around it, and its passages' widths. [MDSCaveSkeleton] makes caves that fit it.
func profile() -> Dictionary:
	var targets: Dictionary = {}
	for key: String in TARGETS:
		var v := float(stats.get(key, 0.0))
		var tol := maxf(absf(v) * TOLERANCE, float(TARGETS[key]))
		targets[key] = {"min": maxf(0.0, v - tol), "p50": v, "max": v + tol}
	var p10 := maxf(float(stats.get("thickness_p10", 4.0)), 2.0)
	var p50 := maxf(float(stats.get("thickness_p50", 7.0)), p10 + 0.5)
	var p90 := maxf(float(stats.get("thickness_p90", 12.0)), p50 + 0.5)
	return {"format": MDSCaveProfile.FORMAT, "name": "picture", "units": "tiles", "targets": targets,
		"passage": {"width": {"p10": p10, "p50": p50, "p90": p90}}}

## The read cells in their classes' colors (rock outside the room dark): a cell a pixel.
func class_image() -> Image:
	var img := Image.create(maxi(w, 1), maxi(h, 1), false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var k := cls[y * w + x]
			var c: Color = MDSCaveImageReader.CLASS_COLORS.get(k, Color.BLACK)
			if air[y * w + x] == 0 and k == MDSCaveImageReader.Class.OPEN:
				c = Color(0.12, 0.12, 0.14)
			img.set_pixel(x, y, c)
	return img
