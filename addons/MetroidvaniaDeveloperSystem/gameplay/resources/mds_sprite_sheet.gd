@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sprite_sheet.svg")
class_name MDSSpriteSheet
extends Resource
## A picture of animation frames in a grid, and how it is cut. Frames are numbered from 0, left to
## right, then down. A cell the picture ends in the middle of is no frame.

@export var texture: Texture2D:
	set(v):
		texture = v
		emit_changed()
## The size of one frame (px).
@export var cell := Vector2i(32, 32):
	set(v):
		cell = v.max(Vector2i.ONE)
		emit_changed()
## Empty pixels before the first frame.
@export var margin := Vector2i.ZERO:
	set(v):
		margin = v.max(Vector2i.ZERO)
		emit_changed()
## Empty pixels between frames.
@export var separation := Vector2i.ZERO:
	set(v):
		separation = v.max(Vector2i.ZERO)
		emit_changed()

## How many frames across and down.
func grid() -> Vector2i:
	if not texture:
		return Vector2i.ZERO
	var room := Vector2i(texture.get_size()) - margin + separation
	var step := cell + separation
	return (room / step).max(Vector2i.ZERO)

func frame_count() -> int:
	var g := grid()
	return g.x * g.y

func has_frame(index: int) -> bool:
	return index >= 0 and index < frame_count()

## The part of the picture that is frame [param index] (empty: there is none).
func region(index: int) -> Rect2i:
	if not has_frame(index):
		return Rect2i()
	var columns := grid().x
	return Rect2i(margin + Vector2i(index % columns, int(float(index) / columns)) * (cell + separation), cell)

## The frame at [param at] in the picture (-1: none).
func frame_at(at: Vector2) -> int:
	for i in frame_count():
		if Rect2(region(i)).has_point(at):
			return i
	return -1

## Cuts the picture in [param columns] by [param rows], keeping the margin and separation.
func set_grid(columns: int, rows: int) -> void:
	if not texture:
		return
	var n := Vector2i(maxi(1, columns), maxi(1, rows))
	cell = (Vector2i(texture.get_size()) - margin - separation * (n - Vector2i.ONE)) / n

## The frames of row [param row].
func row_frames(row: int) -> PackedInt32Array:
	var g := grid()
	var out := PackedInt32Array()
	if row >= 0 and row < g.y:
		for x in g.x:
			out.append(row * g.x + x)
	return out

static func make(p_texture: Texture2D, p_cell: Vector2i, p_margin := Vector2i.ZERO, p_separation := Vector2i.ZERO) -> MDSSpriteSheet:
	var s := MDSSpriteSheet.new()
	s.texture = p_texture
	s.cell = p_cell
	s.margin = p_margin
	s.separation = p_separation
	return s
