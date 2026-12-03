@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_character_animations.svg")
class_name MDSCharacterAnimations
extends Resource
## The art of a player, an enemy or a boss: spritesheets and an animation for each state and move.
## Give it to [member MDSPlayer.animations] or [member MDSEnemy.animations]; a character without one
## (or whose animations have no frames) keeps its built-in drawing. A state or move without an
## animation plays the nearest one ([method resolve]). "Set up animations..." in the inspector edits
## it; it can be shared between characters.

## The pictures the frames come from.
@export var sheets: Array[MDSSpriteSheet] = []
@export var clips: Array[MDSAnimationClip] = []:
	set(v):
		for c in clips:
			if c and c.changed.is_connected(emit_changed):
				c.changed.disconnect(emit_changed)
		clips = v
		for c in clips:
			if c and not c.changed.is_connected(emit_changed):
				c.changed.connect(emit_changed)
		emit_changed()
## Animations made in Godot's own SpriteFrames editor. Those named like a state or move are used
## as they are; a clip can use any of them ([member MDSAnimationClip.animation]).
@export var frames: SpriteFrames:
	set(v):
		if frames and frames.changed.is_connected(emit_changed):
			frames.changed.disconnect(emit_changed)
		frames = v
		if frames:
			frames.changed.connect(emit_changed)
		emit_changed()
@export_group("Look")
@export var scale := Vector2.ONE:
	set(v):
		scale = v
		emit_changed()
## Moves the art on the body (px, facing right).
@export var offset := Vector2.ZERO:
	set(v):
		offset = v
		emit_changed()
## Off: the art is drawn facing left.
@export var art_faces_right := true:
	set(v):
		art_faces_right = v
		emit_changed()
## Sharp pixels, not smoothed.
@export var pixel_art := true:
	set(v):
		pixel_art = v
		emit_changed()
@export_group("Missing animations")
## What plays instead of a missing animation, where the usual one won't do: key to key.
@export var fallbacks: Dictionary = {}:
	set(v):
		fallbacks = v
		emit_changed()

var _built: SpriteFrames
var _by_key: Dictionary = {}

func _init() -> void:
	changed.connect(_forget)

func _forget() -> void:
	_built = null

## The clip for [param key], whether or not it has frames.
func get_clip(key: StringName) -> MDSAnimationClip:
	for c in clips:
		if c and c.key == key:
			return c
	return null

## Every animation, by its key.
func get_frames() -> SpriteFrames:
	if _built:
		return _built
	var out := SpriteFrames.new()
	out.remove_animation(&"default")
	_by_key.clear()
	for c in clips:
		if c and c.key != &"" and not _by_key.has(c.key) and _add_clip(out, c):
			_by_key[c.key] = c
	if frames:
		for n in frames.get_animation_names():
			if not out.has_animation(n) and frames.get_frame_count(n) > 0:
				_copy(out, StringName(n), StringName(n), frames.get_animation_speed(n), frames.get_animation_loop(n))
	_built = out
	return out

func _add_clip(out: SpriteFrames, c: MDSAnimationClip) -> bool:
	if c.animation != &"" and frames and frames.has_animation(c.animation) and frames.get_frame_count(c.animation) > 0:
		_copy(out, c.key, c.animation, c.fps, c.loop)
		return true
	if not c.sheet or not c.sheet.texture:
		return false
	var good: Array[Texture2D] = []
	for f in c.frames:
		if c.sheet.has_frame(f):
			var a := AtlasTexture.new()
			a.atlas = c.sheet.texture
			a.region = Rect2(c.sheet.region(f))
			a.filter_clip = true
			good.append(a)
	if good.is_empty():
		return false
	out.add_animation(c.key)
	out.set_animation_speed(c.key, c.fps)
	out.set_animation_loop(c.key, c.loop)
	for a in good:
		out.add_frame(c.key, a)
	return true

func _copy(out: SpriteFrames, to: StringName, from: StringName, fps: float, loop: bool) -> void:
	out.add_animation(to)
	out.set_animation_speed(to, fps)
	out.set_animation_loop(to, loop)
	for i in frames.get_frame_count(from):
		out.add_frame(to, frames.get_frame_texture(from, i), frames.get_frame_duration(from, i))

## Whether it has anything to show.
func is_usable() -> bool:
	return not get_frames().get_animation_names().is_empty()

## Whether it has an animation of its own for [param key].
func has_key(key: StringName) -> bool:
	return key != &"" and get_frames().has_animation(key)

## The animation played for [param key]: its own, else the nearest it has (empty: none).
func resolve(key: StringName, fallback := true) -> StringName:
	if has_key(key):
		return key
	if not fallback:
		return &""
	var seen := {}
	var at := key
	while at != &"" and not seen.has(at):
		if has_key(at):
			return at
		seen[at] = true
		at = _next(at)
	if has_key(&"idle"):
		return &"idle"
	var names := get_frames().get_animation_names()
	return StringName(names[0]) if not names.is_empty() else &""

func _next(key: StringName) -> StringName:
	for k: Variant in fallbacks:
		if StringName(str(k)) == key:
			return StringName(str(fallbacks[k]))
	return MDSAnimationKeys.next_of(key)

## Seconds animation [param key] takes at its own fps.
func get_length(key: StringName) -> float:
	var f := get_frames()
	if not f.has_animation(key):
		return 0.0
	var total := 0.0
	for i in f.get_frame_count(key):
		total += f.get_frame_duration(key, i)
	return total / maxf(0.01, f.get_animation_speed(key))

## Whether animation [param key] is stretched to what it shows.
func fits(key: StringName) -> bool:
	get_frames()
	return _by_key.has(key) and (_by_key[key] as MDSAnimationClip).timing == MDSAnimationClip.Timing.FIT
