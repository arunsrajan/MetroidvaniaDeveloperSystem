@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sequence.svg")
class_name MDSSequence
extends Node2D
## Things to use in the right order: bells or pipes that play a tune, tiles to step on, levers. Its
## [MDSSwitch] children (or those of an [MDSPlane] under it, for things in another plane of the room)
## are the things, numbered 1, 2, 3... as they stand in the tree; give them Mode
## TIMED (a moment, no flag), so they can be used again. [member order] is the order that solves it,
## and [member flag] is set then. A wrong one only means starting over; what was right so far counts
## when it can be the beginning of the order again.
##
## Each switch sounds its note ([member notes], a chime made in code) and has its number over it as
## dots ([member show_marks]), so the order can also be seen. An [MDSSequenceHint] plays the order,
## or a part of it, to the player.

## [param step] of [member order] have been used rightly.
signal advanced(step: int)
## A wrong one was used after at least one right one.
signal mistaken
## The whole order was used: solved.
signal completed

## The numbers of the switches (from 1), in the order to use them. One can come more than once.
@export var order := PackedInt32Array([1, 2, 3])
## The story flag set when it is solved.
@export var flag := "":
	set(v):
		flag = v
		if flag.strip_edges().is_empty():
			if has_meta(&"mds_grants"):
				remove_meta(&"mds_grants")
		else:
			set_meta(&"mds_grants", PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)]))
## The pitch of each switch in Hz, 0: silent. Switches beyond the list go on up a five-note scale.
@export var notes: PackedFloat32Array = []
@export_range(-60.0, 12.0, 0.5) var volume_db := -8.0
## Shows each switch's number over it as dots.
@export var show_marks := true
## How high over a switch its mark is (px).
@export var mark_height := 96.0
@export var mark_color := Color(0.75, 0.9, 1.0)

## How many of [member order] have been used rightly.
var progress := 0
const _SCALE := [0, 2, 4, 7, 9]
const _GLOW := 0.45
static var _chimes: Dictionary = {}
var _used: Array[int] = []
var _switches: Array[MDSSwitch] = []
var _glow: Dictionary = {} ## number -> seconds its mark still shines
var _wrong := 0.0
var _marks: Node2D
var _voice: AudioStreamPlayer2D

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# Its own, and those in the planes of the room it reaches into.
	var found: Array[Node] = []
	for c in get_children():
		found.append(c)
		if c is MDSPlane:
			found.append_array(c.get_children())
	for c in found:
		if c is MDSSwitch:
			_switches.append(c)
			var n := _switches.size()
			(c as MDSSwitch).switched.connect(func(on: bool) -> void:
				if on:
					_use(n))
	_marks = Node2D.new()
	_marks.z_index = 30
	_marks.draw.connect(_draw_marks)
	add_child(_marks)

## Its switches, number 1 first.
func get_switches() -> Array[MDSSwitch]:
	return _switches

func is_solved() -> bool:
	var kit := MDSGameplay.find_from(self)
	return kit != null and not flag.strip_edges().is_empty() and MDSGameplay.truthy(kit.get_flag(flag))

func _use(n: int) -> void:
	sound(n)
	glow(n)
	if is_solved() or order.is_empty():
		return
	_used.append(n)
	if _used.size() > order.size():
		_used.pop_front()
	var was := progress
	# The most of what was used last that can be the order's beginning.
	progress = 0
	for k in range(_used.size(), 0, -1):
		var fits := true
		for i in k:
			if _used[_used.size() - k + i] != order[i]:
				fits = false
				break
		if fits:
			progress = k
			break
	if progress == order.size():
		_used.clear()
		advanced.emit(progress)
		var kit := MDSGameplay.find_from(self)
		if kit and not flag.strip_edges().is_empty():
			kit.set_flag(flag)
		completed.emit()
	elif progress > was:
		advanced.emit(progress)
	elif was > 0:
		_wrong = _GLOW
		mistaken.emit()

## The pitch of switch [param n] (Hz).
func note_of(n: int) -> float:
	if n >= 1 and n <= notes.size():
		return notes[n - 1]
	var i := maxi(n - 1, 0)
	return 392.0 * pow(2.0, floorf(i / 5.0) + _SCALE[i % 5] / 12.0)

## Sounds the note of switch [param n], from [param at] (null: from the switch).
func sound(n: int, at: Node2D = null) -> void:
	var hz := note_of(n)
	if hz <= 0.0 or not is_inside_tree():
		return
	if not _voice:
		_voice = AudioStreamPlayer2D.new()
		_voice.bus = MDSSfx.bus_or_master(&"SFX")
		add_child(_voice)
	var from: Node2D = at
	if not from:
		from = _switches[n - 1] if n >= 1 and n <= _switches.size() else self
	_voice.global_position = from.global_position
	_voice.volume_db = volume_db
	_voice.stream = chime(hz)
	_voice.play()

## Makes the mark of switch [param n] shine for a moment.
func glow(n: int) -> void:
	_glow[n] = _GLOW
	if _marks:
		_marks.queue_redraw()

## A bell-like note of [param hz], made once.
static func chime(hz: float) -> AudioStreamWAV:
	var key := roundi(hz * 10.0)
	if _chimes.has(key):
		return _chimes[key]
	var rate := 22050
	var data := PackedByteArray()
	var n := int(rate * 0.9)
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := sin(TAU * hz * t) * exp(-4.0 * t) + 0.35 * sin(TAU * hz * 2.0 * t) * exp(-6.0 * t) + 0.18 * sin(TAU * hz * 2.76 * t) * exp(-9.0 * t)
		data.encode_s16(i * 2, int(clampf(v * 0.6 * minf(t * 200.0, 1.0), -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	_chimes[key] = w
	return w

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or (_glow.is_empty() and _wrong <= 0.0):
		return
	_wrong = maxf(0.0, _wrong - delta)
	for n: int in _glow.keys():
		_glow[n] -= delta
		if _glow[n] <= 0.0:
			_glow.erase(n)
	_marks.queue_redraw()

func _draw_marks() -> void:
	if not show_marks:
		return
	for i in _switches.size():
		var c := Color(1.0, 0.45, 0.4) if _wrong > 0.0 else mark_color
		var at := _marks.to_local(_switches[i].global_position) + Vector2(0, -mark_height)
		draw_mark(_marks, at, i + 1, c, 1.0 if is_solved() else float(_glow.get(i + 1, 0.0)) / _GLOW)

## Draws the mark of number [param n] on [param on] at [param at]: a disc with as many dots,
## [param lit] 0 (dim) to 1 (shining).
static func draw_mark(on: CanvasItem, at: Vector2, n: int, color: Color, lit := 0.0) -> void:
	on.draw_circle(at, 19.0, Color(0.04, 0.05, 0.07, 0.8))
	on.draw_circle(at, 17.0, Color(color, 0.12 + 0.5 * lit))
	on.draw_arc(at, 18.0, 0.0, TAU, 28, Color(color, 0.55 + 0.45 * lit), 2.0, true)
	var dot := Color(color.lightened(0.6 * lit), 0.8 + 0.2 * lit)
	for i in n:
		on.draw_circle(at if n == 1 else at + Vector2.from_angle(-PI * 0.5 + TAU * i / n) * 9.0, 3.6 if n < 6 else 2.6, dot)
