@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_visual.svg")
class_name MDSCharacterSprite
extends AnimatedSprite2D
## Shows an [MDSCharacterAnimations]. The player and enemies make one themselves, named "Visual".
## It has two layers: what the state shows ([method set_base]) and, over it, what moves or an attack
## show ([method set_action]) until they let go ([method release]): the last one to start is seen.

var animations: MDSCharacterAnimations
## What it is showing (the animation after fallbacks).
var showing: StringName = &""

var _base: StringName = &"idle"
var _base_seconds := 0.0
var _actions: Array[Dictionary] = []
var _facing := 1

static func make(p_animations: MDSCharacterAnimations) -> MDSCharacterSprite:
	var s := MDSCharacterSprite.new()
	s.name = "Visual"
	s.setup(p_animations)
	return s

func _ready() -> void:
	animation_finished.connect(_on_played)
	animation_looped.connect(_on_played)
	frame_changed.connect(_frame_sound)

func setup(p_animations: MDSCharacterAnimations) -> void:
	if animations and animations.changed.is_connected(_rebuild):
		animations.changed.disconnect(_rebuild)
	animations = p_animations
	if animations:
		animations.changed.connect(_rebuild)
	_rebuild()

func _rebuild() -> void:
	if not animations:
		return
	sprite_frames = animations.get_frames()
	scale = animations.scale
	texture_filter = TEXTURE_FILTER_NEAREST if animations.pixel_art else TEXTURE_FILTER_LINEAR
	set_facing(_facing)
	_actions.clear()
	_show(_base, _base_seconds, 1.0, true)

func set_facing(facing: int) -> void:
	_facing = facing
	if not animations:
		return
	flip_h = (facing < 0) == animations.art_faces_right
	position = Vector2(animations.offset.x * facing, animations.offset.y)

## What the state shows. [param seconds]: how long it lasts, if known.
func set_base(key: StringName, seconds := 0.0, restart := false) -> void:
	var same := key == _base
	_base = key
	_base_seconds = seconds
	if _actions.is_empty() and (restart or not same):
		_show(key, seconds, 1.0, restart)

## Shows [param key] over the state until [param by] lets go ([method release]), or with
## [param once] until it has played. Returns whether there was something to show.
func set_action(key: StringName, by: Variant, seconds := 0.0, speed := 1.0, once := false) -> bool:
	if not animations or animations.resolve(key, not key in MDSAnimationKeys.EXACT) == &"":
		return false
	_drop(by)
	_actions.append({"by": by, "key": key, "seconds": seconds, "speed": speed, "once": once})
	_show(key, seconds, speed, true)
	return true

## [param by] is done: back to what else is going on, or to the state.
func release(by: Variant) -> void:
	if _actions.is_empty():
		return
	var was_seen := is_same(_actions[-1]["by"], by)
	_drop(by)
	if was_seen:
		_show_top()

func _drop(by: Variant) -> void:
	for i in range(_actions.size() - 1, -1, -1):
		if is_same(_actions[i]["by"], by):
			_actions.remove_at(i)

## Back to the state.
func clear_actions() -> void:
	if not _actions.is_empty():
		_actions.clear()
		_show_top()

func has_action() -> bool:
	return not _actions.is_empty()

func _show_top() -> void:
	if _actions.is_empty():
		_show(_base, _base_seconds, 1.0, false)
	else:
		var a := _actions[-1]
		_show(a["key"], a["seconds"], a["speed"], false)

func _show(key: StringName, seconds: float, speed: float, restart: bool) -> void:
	if not animations:
		return
	var resolved := animations.resolve(key)
	if resolved == &"":
		return
	var s := maxf(0.01, speed)
	if seconds > 0.0 and animations.fits(resolved):
		s *= animations.get_length(resolved) / seconds
	speed_scale = s
	showing = resolved
	if restart:
		stop()
	play(resolved)
	_frame_sound()

var _sounded := Vector3i(-1, -1, -1) ## the animation, frame and process frame of the last sound

## Plays the sound on the frame showing ([member MDSAnimationClip.frame_sounds]), once.
func _frame_sound() -> void:
	if Engine.is_editor_hint() or not animations or not is_playing():
		return
	var clip := animations.get_clip(showing)
	if not clip or clip.frame_sounds.is_empty() or not clip.frame_sounds.has(frame):
		return
	var at := Vector3i(hash(showing), frame, Engine.get_process_frames())
	if at == _sounded:
		return
	_sounded = at
	MDSSfx.play(clip.frame_sounds[frame], self)

func _on_played() -> void:
	if not _actions.is_empty() and _actions[-1]["once"]:
		_actions.pop_back()
		_show_top()
