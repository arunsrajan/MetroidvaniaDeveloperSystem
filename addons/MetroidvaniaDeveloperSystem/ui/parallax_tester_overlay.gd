@tool
class_name MDSParallaxTesterOverlay
extends Node2D
## What the Parallax tester draws over its preview: the room's and the game screen's outlines, and
## the collision drawn on the layers.

const ROOM_COLOR := Color(0.55, 0.85, 1.0, 0.6)
const SCREEN_COLOR := Color(1.0, 1.0, 1.0, 0.35)
const SHAPE_COLOR := Color(0.4, 1.0, 0.6)
const ONE_WAY_COLOR := Color(1.0, 0.6, 0.25)
const OFF_COLOR := Color(0.7, 0.7, 0.7)
const DRAW_COLOR := Color(1.0, 0.8, 0.25)

var room := Rect2()
var screen := Rect2()
## [code]{points, layer, index, copy, mode}[/code], see [method MDSParallaxTester.collision_outlines].
var outlines: Array = []
var selected := Vector2i(-1, -1) ## (layer, shape)
var drawing: PackedVector2Array = []
var mouse := Vector2.ZERO
var zoom := 1.0
var handles := false ## drawing collision: the points are shown

func _draw() -> void:
	var px := 1.0 / maxf(zoom, 0.001)
	draw_rect(room, ROOM_COLOR, false, px)
	draw_rect(screen, SCREEN_COLOR, false, px)
	for o: Dictionary in outlines:
		var pts: PackedVector2Array = o.points
		if pts.size() < 3:
			continue
		var on: bool = not o.copy and selected == Vector2i(o.layer, o.index)
		var c: Color = [SHAPE_COLOR, ONE_WAY_COLOR, OFF_COLOR][o.mode]
		if on:
			c = DRAW_COLOR
		c.a = 0.35 if o.copy else 1.0
		if MDSGeometry.is_simple(pts):
			# The inside says how it collides, selected or not; off has none.
			if o.mode != MDSParallaxLayer.Collide.OFF:
				draw_colored_polygon(pts, Color([SHAPE_COLOR, ONE_WAY_COLOR][o.mode], 0.08 if o.copy else 0.22))
		if o.mode == MDSParallaxLayer.Collide.OFF:
			for k in pts.size():
				draw_dashed_line(pts[k], pts[(k + 1) % pts.size()], c, 2.0 * px, 8.0 * px)
		else:
			draw_polyline(pts + PackedVector2Array([pts[0]]), c, 2.0 * px)
		if handles and not o.copy:
			for p in pts:
				draw_circle(p, 4.0 * px, c)
	if not drawing.is_empty():
		draw_polyline(drawing + PackedVector2Array([mouse]), DRAW_COLOR, 2.0 * px)
		for p in drawing:
			draw_circle(p, 4.0 * px, DRAW_COLOR)
