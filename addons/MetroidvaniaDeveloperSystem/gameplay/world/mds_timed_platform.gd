@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_timed_platform.svg")
class_name MDSTimedPlatform
extends MDSPlatform
## A platform that appears and vanishes on a cycle: there for [member on_time] seconds, gone for
## [member off_time], starting [member phase] seconds into the cycle (give a row of them phases a
## step apart for a run of disappearing blocks). It blinks for [member warn_time] seconds before it
## vanishes. With a [member condition], it follows that instead: there while it is met (a
## switch's [code]flag:lever_1[/code]). [MDSRoomCheck] counts it as a floor.

signal appeared
signal vanished

## Seconds it is there in each cycle.
@export var on_time := 2.0
## Seconds it is gone in each cycle.
@export var off_time := 2.0
## Seconds into the cycle it starts at.
@export var phase := 0.0
## Seconds it blinks before vanishing.
@export var warn_time := 0.5
## When set, it is there while this MDS condition is met (no cycle).
@export var condition := ""

var _t := 0.0
var _poll := 0.0

func _ready() -> void:
	super()
	_t = phase

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var on: bool
	if not condition.strip_edges().is_empty():
		_poll -= delta
		if _poll > 0.0:
			return
		_poll = 0.2
		var kit := MDSGameplay.find_from(self)
		on = kit != null and kit.are_met(PackedStringArray([condition]))
	else:
		var cycle := maxf(on_time + off_time, 0.01)
		_t = fmod(_t + delta, cycle)
		on = _t < on_time
		var blinking := on and _t > on_time - warn_time
		modulate.a = 0.4 if blinking and fmod(_t, 0.16) < 0.08 else 1.0
	if on != solid:
		set_solid(on)
		(appeared if on else vanished).emit()

func platform_kind() -> String:
	return "timed"
