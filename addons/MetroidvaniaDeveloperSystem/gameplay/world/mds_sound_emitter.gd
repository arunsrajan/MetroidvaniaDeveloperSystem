@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sound_emitter.svg")
class_name MDSSoundEmitter
extends Node2D
## Sounds of one object, or of a place, with no code. Under an object it hears the object's signals
## ([member on_signals]: [code]switched[/code] of a lever, [code]rewound[/code] of a statue...), and
## then the sound the kit would play for that signal stays quiet. It can hum while the object is
## there or moves ([member loop_event]) and make a sound now and then ([member every_event]): dripping
## water, a creaking chain. Anywhere in a room it does the last two for the place it stands at.
##
## Every sound is an event of the game's [MDSSoundBank], by name, played by its [MDSSfx].

## The parent's signals and the event each plays (an empty event: none, not the kit's either).
@export var on_signals: Dictionary[StringName, StringName] = {}
## Plays on and on, following the emitter: its stream should loop.
@export var loop_event: StringName = &""
## The loop is on only while all of these are met ([code]flag:mill[/code], an ability...).
@export var loop_when: PackedStringArray = []
## The loop is on only while the parent moves (a lift, a swinging gate).
@export var loop_while_moving := false
## Plays again and again...
@export var every_event: StringName = &""
## ...after between x and y seconds...
@export var every := Vector2(3.0, 8.0)
## ...while all of these are met.
@export var every_when: PackedStringArray = []

var _loop: MDSSfx.Loop
var _wait := 0.0
var _kit: MDSGameplay
var _last := Vector2.INF
var _still := 0.0

func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	_kit = MDSGameplay.find_from(self)
	_wait = randf_range(0.0, every.y)
	var parent := get_parent()
	for s: StringName in on_signals:
		var event: StringName = on_signals[s]
		if not parent.has_signal(s):
			push_warning("MDSSoundEmitter: %s has no signal %s." % [parent.name, s])
		elif not event.is_empty():
			MDSSfx.connect_bare(parent, s, func() -> void: MDSSfx.play(event, self))

func _exit_tree() -> void:
	if _loop:
		_loop.end()
	_loop = null

func is_looping() -> bool:
	return _loop != null and _loop.is_on()

func _met(conditions: PackedStringArray) -> bool:
	return conditions.is_empty() or (_kit != null and _kit.are_met(conditions))

func _physics_process(delta: float) -> void:
	if not loop_event.is_empty():
		var on := is_visible_in_tree() and _met(loop_when)
		if loop_while_moving:
			var at := global_position
			_still = 0.0 if _last != Vector2.INF and at.distance_to(_last) > 0.05 else _still + delta
			on = on and _last != Vector2.INF and _still < 0.15
			_last = at
		if on and not is_looping() and MDSSfx.instance:
			_loop = MDSSfx.instance.play_loop(loop_event, self)
		elif not on and _loop:
			_loop.end(0.3)
			_loop = null
	if not every_event.is_empty() and is_visible_in_tree():
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(every.x, every.y)
			if _met(every_when):
				MDSSfx.play(every_event, self)
