@tool
class_name MDSBackgroundLoad
extends RefCounted
## A resource file loaded in the background (Godot's threaded loading): rooms loaded ahead
## ([member MDSWorldGame.preload_gate_rooms], MDS 2.5D's [member MDS25DView.preload_rooms]).
## [method take] hands back the file as it is now: when it was saved again since the load began (an
## editor tool, a test), the newer copy, or null to load it afresh. A load that is never taken is
## ended with [method finish], so an old copy isn't left waiting for the next ask for that file.
## [codeblock]
## var next := MDSBackgroundLoad.start("res://rooms/crypt_01.tscn")
## ...
## if next.is_done():
##     var scene := next.take() as PackedScene
## [/codeblock]

## The file loaded.
var path := ""
## The file's modified time when the load began.
var file_time := 0
var _ended := false

## Starts loading [param p_path] in the background; null when there is no such file.
static func start(p_path: String) -> MDSBackgroundLoad:
	if p_path.is_empty() or not ResourceLoader.exists(p_path):
		return null
	if ResourceLoader.load_threaded_request(p_path) != OK:
		return null
	var l := MDSBackgroundLoad.new()
	l.path = p_path
	l.file_time = FileAccess.get_modified_time(p_path)
	return l

## Whether it has loaded (or failed).
func is_done() -> bool:
	return _ended or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS

## The resource, waiting for it if it isn't done; null when it failed or the file was saved again
## since without the newer copy at hand (load it afresh then).
func take() -> Resource:
	if _ended:
		return null
	_ended = true
	var r := ResourceLoader.load_threaded_get(path)
	# Saved again since (the cache holds the newer copy): that one.
	if ResourceLoader.has_cached(path):
		var cached := ResourceLoader.get_cached_ref(path)
		if cached and cached != r:
			return cached
	if r and FileAccess.get_modified_time(path) != file_time:
		return null
	return r

## Ends the load without using it (waits for it when it is under way). Safe to call again.
func finish() -> void:
	if not _ended:
		_ended = true
		ResourceLoader.load_threaded_get(path)
