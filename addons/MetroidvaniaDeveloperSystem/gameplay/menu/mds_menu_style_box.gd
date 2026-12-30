@tool
class_name MDSMenuStyleBox
extends StyleBox
## The frame around a menu theme's panel, tab, button or item ([MDSMenuTheme] makes them): one of
## [enum MDSMenuArt.Frame], filled, with a border, a line inside it, a shadow or a glow, sides that
## give it depth, and an ornament.

@export var frame := MDSMenuArt.Frame.ROUND
@export var corner := 8.0
@export var fill := Color(0.1, 0.1, 0.12)
## The fill goes over to this color at its bottom ([member gradient]).
@export var fill_to := Color(0.1, 0.1, 0.12)
@export var gradient := false
@export var border := Color.WHITE
@export var border_width := 2.0
## A thinner line this far inside the border (0: none).
@export var inner_gap := 0.0
@export var inner := Color(1, 1, 1, 0.3)
## How far (px) its sides show below its face.
@export var depth := 0.0
@export var side := Color(0, 0, 0, 0.6)
## A soft shadow under it, or with no offset a glow around it.
@export var shadow := Color(0, 0, 0, 0.0)
@export var shadow_size := 0.0
@export var shadow_offset := Vector2.ZERO
## Light on its upper edges and shade on its lower ones, as a raised face has.
@export var bevel := 0.0
@export var ornament := MDSMenuArt.Ornament.NONE
@export var ornament_color := Color.WHITE
@export var ornament_size := 14.0
## Lifts its face off its sides by this many px (what has the focus).
@export var lift := 0.0

func _draw(rid: RID, rect: Rect2) -> void:
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var p := MDSMenuArt.frame_points(frame, Rect2(rect.position + Vector2(0, -lift), rect.size), corner)
	if shadow_size > 0.0:
		MDSMenuArt.soft(rid, p, shadow, shadow_size, shadow_offset + Vector2(0, depth + lift))
	if depth + lift > 0.0:
		MDSMenuArt.sides(rid, p, depth + lift, side)
		if border_width > 0.0:
			MDSMenuArt.line(rid, MDSMenuArt.moved(p, Vector2(0, depth + lift)), Color(side.darkened(0.5), side.a * 0.6), 1.0)
	MDSMenuArt.fill(rid, p, fill, fill_to, gradient)
	if bevel > 0.0:
		MDSMenuArt.bevel(rid, p, Color(1, 1, 1, 0.38), Color(0, 0, 0, 0.38), bevel)
	if border_width > 0.0:
		MDSMenuArt.line(rid, p, border, border_width)
	elif fill.a > 0.0:
		MDSMenuArt.line(rid, p, fill, 1.0)
	if inner_gap > 0.0:
		MDSMenuArt.line(rid, MDSMenuArt.grown(p, -inner_gap), inner, 1.2)
	MDSMenuArt.ornament(rid, ornament, rect, ornament_color, ornament_size)
