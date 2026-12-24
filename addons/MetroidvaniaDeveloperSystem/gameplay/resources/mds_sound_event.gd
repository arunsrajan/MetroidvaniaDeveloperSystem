@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sound_event.svg")
class_name MDSSoundEvent
extends Resource
## One sound the game can play, such as a jump or a sword hit: one or more [member streams] (one is
## picked at random each time, never the same one twice in a row), its loudness, a pitch range for
## variety, the audio bus, whether it sounds from where it happens, and limits so it never piles up
## ([member cooldown], [member max_voices]). An event with no streams is silent: the game still
## asks for it, so adding a stream later is all it takes. [MDSSfx] plays them; an [MDSSoundBank]
## names them.

## The sounds to pick from. Empty: silent.
@export var streams: Array[AudioStream] = []:
	set(v):
		streams = v
		emit_changed()
## Loudness (dB, 0 as recorded).
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db := 0.0
## Each play picks a pitch between these (1 as recorded); a little spread keeps repeats from
## sounding the same.
@export_range(0.25, 4.0, 0.01) var pitch_min := 1.0
@export_range(0.25, 4.0, 0.01) var pitch_max := 1.0
## Audio bus it plays on. A bus the project lacks falls back to Master.
@export var bus: StringName = &"SFX"
## Sounds from where it happens (louder near the camera, panned left or right). Off: the same
## everywhere, as menu sounds are.
@export var positional := true
## How far away (px) a positional sound can still be heard.
@export_range(64.0, 8000.0, 1.0, "or_greater", "suffix:px") var max_distance := 2000.0
## Seconds before it can play again (asks in between are skipped).
@export_range(0.0, 2.0, 0.01, "suffix:s") var cooldown := 0.0
## How many of it can sound at once; one more stops the oldest.
@export_range(1, 32, 1) var max_voices := 4
## How often it plays when asked for: 1 always, 0.4 four times in ten (a grunt now and then).
@export_range(0.0, 1.0, 0.01) var chance := 1.0
## Another event of the bank that plays along with it, with its own settings: a voice with the swing
## of a sword. Empty: none.
@export var along: StringName = &""

## Whether it has nothing to play.
func is_silent() -> bool:
	for s in streams:
		if s:
			return false
	return true

## The index of the stream to play next: any but [param last] when there are two or more (-1: none).
func pick(last := -1) -> int:
	var usable: Array[int] = []
	for i in streams.size():
		if streams[i]:
			usable.append(i)
	if usable.is_empty():
		return -1
	if usable.size() > 1:
		usable.erase(last)
	return usable[randi() % usable.size()]

## A pitch from [member pitch_min] to [member pitch_max].
func pick_pitch() -> float:
	var lo := minf(pitch_min, pitch_max)
	var hi := maxf(pitch_min, pitch_max)
	return lo if is_equal_approx(lo, hi) else randf_range(lo, hi)

static func make(p_streams: Array = [], p_bus := &"SFX", p_positional := true, p_cooldown := 0.0, p_max_voices := 4) -> MDSSoundEvent:
	var e := MDSSoundEvent.new()
	var typed: Array[AudioStream] = []
	for s in p_streams:
		if s is AudioStream:
			typed.append(s)
	e.streams = typed
	e.bus = p_bus
	e.positional = p_positional
	e.cooldown = p_cooldown
	e.max_voices = p_max_voices
	return e
