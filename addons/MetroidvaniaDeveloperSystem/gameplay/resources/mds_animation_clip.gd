@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_animation_clip.svg")
class_name MDSAnimationClip
extends Resource
## One animation of an [MDSCharacterAnimations]: what it is for ([member key]) and its frames, from
## a spritesheet, frames picked one by one ([member custom_frames]: from any sheet or picture, each
## with its own length and offset) or an animation of [member MDSCharacterAnimations.frames].

enum Timing { OWN_FPS, FIT }
## The order the frames play in. Ping-pong goes to the end and back.
enum Direction { FORWARD, REVERSE, PING_PONG }

## The state or move it is for ("idle", "dash", "strike"; see [MDSAnimationKeys]), or any name a
## move's [member MDSMove.animation] gives.
@export var key: StringName = &"":
	set(v):
		key = v
		emit_changed()
## Where its frames are.
@export var sheet: MDSSpriteSheet:
	set(v):
		if sheet and sheet.changed.is_connected(emit_changed):
			sheet.changed.disconnect(emit_changed)
		sheet = v
		if sheet:
			sheet.changed.connect(emit_changed)
		emit_changed()
## The frames of the sheet, in order.
@export var frames := PackedInt32Array():
	set(v):
		frames = v
		emit_changed()
## Frames picked one by one: when there are any, they are used instead of [member sheet] and
## [member frames].
@export var custom_frames: Array[MDSAnimationFrame] = []:
	set(v):
		for f in custom_frames:
			if f and f.changed.is_connected(emit_changed):
				f.changed.disconnect(emit_changed)
		custom_frames = v
		for f in custom_frames:
			if f and not f.changed.is_connected(emit_changed):
				f.changed.connect(emit_changed)
		emit_changed()
@export var direction: Direction = Direction.FORWARD:
	set(v):
		direction = v
		emit_changed()
## Where it was imported from (an Aseprite file and its tag), to import it again.
@export var source := "":
	set(v):
		source = v
		emit_changed()
## Instead of a sheet: an animation of [member MDSCharacterAnimations.frames].
@export var animation: StringName = &"":
	set(v):
		animation = v
		emit_changed()
@export_range(0.1, 120.0, 0.1, "or_greater") var fps := 12.0:
	set(v):
		fps = maxf(0.1, v)
		emit_changed()
@export var loop := true:
	set(v):
		loop = v
		emit_changed()
## Sounds on its frames: the frame's number as it plays (from 0) -> the event [MDSSfx] plays
## when that frame shows, such as [code]{1: &"player_footstep", 5: &"player_footstep"}[/code] on a
## run. A run with step sounds here plays no stride steps.
@export var frame_sounds: Dictionary[int, StringName] = {}:
	set(v):
		frame_sounds = v
		emit_changed()
## Fit: it plays once over the whole move, attack or death, however long that is. Where the length
## isn't known (a run, a leap) it plays at its own fps.
@export var timing: Timing = Timing.OWN_FPS:
	set(v):
		timing = v
		emit_changed()

## Whether its frames are picked one by one.
func is_custom() -> bool:
	return not custom_frames.is_empty()

## Its frames, one by one, in the order they are stored: [member custom_frames], else the cells of
## [member sheet] (new frames, not kept).
func frame_list() -> Array[MDSAnimationFrame]:
	if is_custom():
		return custom_frames.duplicate()
	var out: Array[MDSAnimationFrame] = []
	if sheet:
		for i in frames:
			out.append(MDSAnimationFrame.of_sheet(sheet, i))
	return out

## The frames as they play ([member direction]): each [code][texture, duration][/code].
func played() -> Array:
	var out := []
	for f in frame_list():
		var t := f.make_texture() if f else null
		if t:
			out.append([t, f.duration])
	return order(out, direction)

## [param items] in the order of [param dir].
static func order(items: Array, dir: Direction) -> Array:
	var out := items.duplicate()
	if dir == Direction.REVERSE:
		out.reverse()
	elif dir == Direction.PING_PONG and items.size() > 2:
		for i in range(items.size() - 2, 0, -1):
			out.append(items[i])
	return out

static func make(p_key: StringName, p_sheet: MDSSpriteSheet, p_frames: PackedInt32Array, p_fps := 12.0, p_loop := true, p_timing := Timing.OWN_FPS) -> MDSAnimationClip:
	var c := MDSAnimationClip.new()
	c.key = p_key
	c.sheet = p_sheet
	c.frames = p_frames
	c.fps = p_fps
	c.loop = p_loop
	c.timing = p_timing
	return c
