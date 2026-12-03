@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_animation_clip.svg")
class_name MDSAnimationClip
extends Resource
## One animation of an [MDSCharacterAnimations]: what it is for ([member key]) and its frames, from
## a spritesheet or from an animation of [member MDSCharacterAnimations.frames].

enum Timing { OWN_FPS, FIT }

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
## Fit: it plays once over the whole move, attack or death, however long that is. Where the length
## isn't known (a run, a leap) it plays at its own fps.
@export var timing: Timing = Timing.OWN_FPS:
	set(v):
		timing = v
		emit_changed()

static func make(p_key: StringName, p_sheet: MDSSpriteSheet, p_frames: PackedInt32Array, p_fps := 12.0, p_loop := true, p_timing := Timing.OWN_FPS) -> MDSAnimationClip:
	var c := MDSAnimationClip.new()
	c.key = p_key
	c.sheet = p_sheet
	c.frames = p_frames
	c.fps = p_fps
	c.loop = p_loop
	c.timing = p_timing
	return c
