@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_animation_clip.svg")
class_name MDSAnimationFrame
extends Resource
## One frame of an [MDSAnimationClip] picked by itself ([member MDSAnimationClip.custom_frames]):
## a cell of a spritesheet, a picture of its own, or part of one (an Aseprite export), with how long
## it shows and where it is drawn.

## Its spritesheet, and which of its cells.
@export var sheet: MDSSpriteSheet:
	set(v):
		if sheet and sheet.changed.is_connected(emit_changed):
			sheet.changed.disconnect(emit_changed)
		sheet = v
		if sheet:
			sheet.changed.connect(emit_changed)
		emit_changed()
@export var index := 0:
	set(v):
		index = v
		emit_changed()
## Without a sheet: the picture.
@export var texture: Texture2D:
	set(v):
		texture = v
		emit_changed()
## The part of [member texture] that is the frame (empty: all of it).
@export var region := Rect2i():
	set(v):
		region = v
		emit_changed()
## Empty space around the part, as a trimmed export leaves it: where the part sits
## ([code]position[/code]) and how much the frame is bigger than it ([code]size[/code]).
@export var trim := Rect2i():
	set(v):
		trim = v
		emit_changed()
## How long it shows, in frames of the clip's fps (2: twice as long).
@export_range(0.05, 64.0, 0.05, "or_greater") var duration := 1.0:
	set(v):
		duration = maxf(0.01, v)
		emit_changed()
## Moves this frame alone (px, facing right).
@export var offset := Vector2i.ZERO:
	set(v):
		offset = v
		emit_changed()

static func of_sheet(p_sheet: MDSSpriteSheet, p_index: int, p_duration := 1.0) -> MDSAnimationFrame:
	var f := MDSAnimationFrame.new()
	f.sheet = p_sheet
	f.index = p_index
	f.duration = p_duration
	return f

static func of_texture(p_texture: Texture2D, p_region := Rect2i(), p_duration := 1.0) -> MDSAnimationFrame:
	var f := MDSAnimationFrame.new()
	f.texture = p_texture
	f.region = p_region
	f.duration = p_duration
	return f

## The picture it comes from.
func source() -> Texture2D:
	return sheet.texture if sheet else texture

## Whether there is a picture to show.
func is_valid() -> bool:
	if sheet:
		return sheet.texture != null and sheet.has_frame(index)
	return texture != null

## The part of [method source] it shows.
func get_region() -> Rect2i:
	if sheet:
		return sheet.region(index)
	if not texture:
		return Rect2i()
	return region if region.has_area() else Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))

## The picture of the frame, with its trim and offset (null: none).
func make_texture() -> Texture2D:
	if not is_valid():
		return null
	var a := AtlasTexture.new()
	a.atlas = source()
	a.region = Rect2(get_region())
	a.filter_clip = true
	# The sprite is centred on the texture: padding twice the offset on one side moves it by the offset.
	var pad := Rect2(trim)
	if offset.x > 0:
		pad.position.x += offset.x * 2
		pad.size.x += offset.x * 2
	else:
		pad.size.x -= offset.x * 2
	if offset.y > 0:
		pad.position.y += offset.y * 2
		pad.size.y += offset.y * 2
	else:
		pad.size.y -= offset.y * 2
	a.margin = pad
	return a

## In words, for lists.
func describe() -> String:
	if sheet:
		var p := sheet.texture.resource_path.get_file() if sheet.texture else "?"
		return "%s #%d" % [p, index]
	if texture:
		var name := texture.resource_path.get_file() if not texture.resource_path.is_empty() else "image"
		return name if not region.has_area() else "%s (%d,%d)" % [name, region.position.x, region.position.y]
	return "-"
