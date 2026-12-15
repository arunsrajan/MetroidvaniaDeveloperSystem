@tool
class_name MDSSrpDebugger
extends EditorDebuggerPlugin
## The editor's line to the running game's [MDSPipeline]: hears its pass timings (with
## profiling on) and sends it a debug view or a profiling switch. The MCP tools
## mds_srp_stats and mds_srp_debug_view go through it.

## The capture prefix of its messages.
const CAPTURE := "mds_srp"
## Game -> editor: the pipeline's stats ([method MDSPipeline.get_stats] plus look, views, the quality in use and the graphics card).
const STATS := "mds_srp:stats"
## Editor -> game: show this debug view ("" the picture).
const DEBUG_VIEW := "mds_srp:debug_view"
## Editor -> game: profiling on (true) or off.
const PROFILING := "mds_srp:profiling"
## How long a report counts as fresh (ms).
const RECENT_MSEC := 3000

static var _latest := {}
static var _heard_at := -1
static var _instance: MDSSrpDebugger

func _init() -> void:
	_instance = self

## What the running game's pipeline last reported; empty when nothing was heard lately.
static func latest() -> Dictionary:
	if _heard_at < 0 or Time.get_ticks_msec() - _heard_at > RECENT_MSEC:
		return {}
	return _latest.duplicate(true)

## Sends [param message] with [param data] to every running game. False: none is running.
static func send(message: String, data: Array) -> bool:
	if _instance == null:
		return false
	var sent := false
	for s in _instance.get_sessions():
		var session := s as EditorDebuggerSession
		if session and session.is_active():
			session.send_message(message, data)
			sent = true
	return sent

func _has_capture(capture: String) -> bool:
	return capture == CAPTURE

func _capture(message: String, data: Array, _session_id: int) -> bool:
	if message == STATS and not data.is_empty() and data[0] is Dictionary:
		_latest = data[0]
		_heard_at = Time.get_ticks_msec()
		return true
	return false

func _setup_session(session_id: int) -> void:
	get_session(session_id).stopped.connect(func() -> void:
		_latest = {}
		_heard_at = -1)
