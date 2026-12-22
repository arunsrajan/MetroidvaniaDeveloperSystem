@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_time_loop.svg")
class_name MDSTimeLoop
extends MDSRewindable
## Someone or something stuck in the same few seconds, over and over: a man who drops his key, a golem
## that slams the floor. The player breaks the loop with the [code]rewind[/code] ability, but only at
## the right moment: in the last [member window] seconds before it starts again (a ring shows it).
##
## It says where it is in story flags, so clips of an MDS 2.5D scene, an [MDSHazard] (control FLAG) and
## barriers follow it: [member moment_flag] is set in that last moment and cleared as the loop starts
## again (a clip played by it falls, and flies back), [member end_flag] for [member end_time] seconds as
## it ends (a slam that hurts), [member caught_flag] while it is caught.
##
## [member loop_times] has a loop for each stage. With [member hits] 0 each rewind in time ends a stage.
## With more, being rewound only catches it: it hangs open for [member open_time] seconds, must be hit
## that often (its area is [member hit_size]), and starts again if it wasn't: a boss that can't be hurt
## in any other way. After the last stage it is free for good and [member flag] is set. Leaving the
## room or dying before that starts it at its first stage again.

## The loop starts again.
signal restarted
## It was rewound in time.
signal caught
## It was hit while caught ([param left] more end the stage).
signal struck(left: int)
## A stage ended ([param stage] of them have).
signal stage_ended(stage: int)
## The last stage ended: it is free.
signal freed

## Seconds of its loop, one for each stage.
@export var loop_times := PackedFloat32Array([3.0])
## The last seconds of the loop, in which it can be rewound.
@export var window := 0.8
## Conditions for it to run at all (empty: always).
@export var runs_when: PackedStringArray = []
@export_group("Story flags")
## Set in the last [member window] seconds of each loop.
@export var moment_flag := "":
	set(v):
		moment_flag = v
		_update_meta()
## Set for [member end_time] seconds as a loop ends by itself.
@export var end_flag := "":
	set(v):
		end_flag = v
		_update_meta()
@export var end_time := 0.25
## Set while it is caught.
@export var caught_flag := "":
	set(v):
		caught_flag = v
		_update_meta()
## Counts the stages that ended.
@export var stage_flag := "":
	set(v):
		stage_flag = v
		_update_meta()
@export_group("Caught")
## Seconds it stays caught.
@export var open_time := 4.0
## Hits that end a stage while it is caught (0: rewinding it is enough).
@export var hits := 0
## Where it can be hit, centred on the node.
@export var hit_size := Vector2(96, 96):
	set(v):
		hit_size = v
		queue_redraw()

## How many stages have ended.
var stage := 0
## Seconds into the loop.
var clock := 0.0
var _caught_left := 0.0
var _end_left := 0.0
var _hits_left := 0

func _validate_property(p: Dictionary) -> void:
	if p.name in ["target", "mode", "moving_flag", "rewind_time", "past_offset", "past_rotation", "hold_time", "holds_when", "falls_when", "fall_time", "past_solid", "seconds"]:
		p.usage = PROPERTY_USAGE_NONE

func _update_meta() -> void:
	var grants: PackedStringArray = []
	for f: String in [flag, moment_flag, end_flag, caught_flag, stage_flag]:
		if not f.strip_edges().is_empty():
			grants.append("flag:" + MDSGameplay.normalize_id(f))
	if not stage_flag.strip_edges().is_empty():
		for i in loop_times.size() + 1:
			grants.append("flag:%s=%d" % [MDSGameplay.normalize_id(stage_flag), i])
	set_meta(&"mds_grants", grants)

func _ready() -> void:
	_update_meta()
	if Engine.is_editor_hint():
		return
	_object = self
	_kit = MDSGameplay.find_from(self)
	_game = _kit.get_game() if _kit else MDSWorldGame.instance
	if hits > 0:
		var hb := MDSHurtbox.make(MDSHurtbox.Team.NEUTRAL, hit_size)
		hb.name = "Hurtbox"
		add_child(hb)
	_restart()
	if _kit:
		_kit.flag_changed.connect(_on_flag_changed)

func _restart() -> void:
	stage = 0
	clock = 0.0
	_caught_left = 0.0
	_end_left = 0.0
	state = State.DONE if _is_kept() else State.STILL
	_tell(moment_flag, false)
	_tell(end_flag, false)
	_tell(caught_flag, false)
	if not stage_flag.strip_edges().is_empty() and _kit:
		_kit.set_flag(stage_flag, loop_times.size() if state == State.DONE else 0)

func _tell(f: String, on: bool) -> void:
	if _kit and not f.strip_edges().is_empty() and MDSGameplay.truthy(_kit.get_flag(f)) != on:
		_kit.set_flag(f, on)

## Seconds its loop takes now.
func loop_time() -> float:
	return maxf(loop_times[mini(stage, loop_times.size() - 1)], 0.1) if not loop_times.is_empty() else 3.0

func is_caught() -> bool:
	return _caught_left > 0.0

## Whether it is in the moment in which it can be rewound.
func is_in_window() -> bool:
	return clock >= loop_time() - window

func _runs() -> bool:
	return runs_when.is_empty() or (_kit != null and _kit.are_met(runs_when))

func can_rewind() -> bool:
	return state == State.STILL and not is_caught() and is_in_window() and _runs() and (requires.is_empty() or (_kit != null and _kit.are_met(requires)))

func rewind() -> bool:
	if not can_rewind():
		return false
	clock = 0.0
	_caught_left = maxf(open_time, 0.01)
	_hits_left = hits
	_tell(moment_flag, false)
	_tell(end_flag, false)
	_tell(caught_flag, true)
	rewinding.emit()
	caught.emit()
	if hits <= 0:
		_end_stage()
	return true

func mds_take_hit(_info: MDSDamageInfo) -> int:
	if hits <= 0 or not is_caught() or state == State.DONE:
		return 0
	_hits_left -= 1
	struck.emit(maxi(_hits_left, 0))
	if _hits_left <= 0:
		_end_stage()
	return 1

func _end_stage() -> void:
	stage += 1
	if _kit and not stage_flag.strip_edges().is_empty():
		_kit.set_flag(stage_flag, stage)
	stage_ended.emit(stage)
	if stage >= loop_times.size():
		_let_go()
		_keep()
		rewound.emit()
		freed.emit()
	elif hits > 0:
		_let_go()

func _let_go() -> void:
	_caught_left = 0.0
	clock = 0.0
	_tell(caught_flag, false)

func _on_flag_changed(f: String, v: Variant) -> void:
	if not flag.strip_edges().is_empty() and f == MDSGameplay.normalize_id(flag) and MDSGameplay.truthy(v) != (state == State.DONE):
		_restart()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _end_left > 0.0:
		_end_left -= delta
		if _end_left <= 0.0:
			_tell(end_flag, false)
	if state != State.DONE:
		if not _runs():
			clock = 0.0
			_tell(moment_flag, false)
		elif is_caught():
			_caught_left -= delta
			if _caught_left <= 0.0:
				_let_go()
				restarted.emit()
		else:
			clock += delta
			if clock >= loop_time():
				clock = 0.0
				_end_left = end_time
				_tell(moment_flag, false)
				_tell(end_flag, end_time > 0.0)
				restarted.emit()
			else:
				_tell(moment_flag, is_in_window())
	_update_mark()

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(mark_color, 0.35), 1.0)
		if hits > 0:
			draw_rect(Rect2(-hit_size * 0.5, hit_size), mark_color, false, 1.0)
	if _marked or Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, 16.0, -PI * 0.5, PI, 24, mark_color, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-10, -16), Vector2(2, -24), Vector2(2, -8)]), mark_color)
