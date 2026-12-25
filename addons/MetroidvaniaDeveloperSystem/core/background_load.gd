@tool
class_name MDSBackgroundLoad
extends RefCounted
## A resource file loaded in the background (Godot's threaded loading): rooms loaded ahead
## ([member MDSWorldGame.preload_gate_rooms], MDS 2.5D's [member MDS25DView.preload_rooms]).
## [method take] hands back the file as it is now: when it was saved again since the load began (an
## editor tool, a test), the newer copy, or null to load it afresh. A load that is never taken is
## ended with [method finish], so an old copy isn't left waiting for the next ask for that file.
##
## Only a few are loaded at a time ([method most_at_once]); the others wait in line, first come first
## served. Godot loads files on the few threads it keeps for slow work, and does other slow work there
## too, such as making ready what is about to be drawn. With all of them busy loading big 3D scenes,
## the loads wait for the drawing and the drawing waits for a free thread: the game stops for good. So
## one thread is left free wherever there is more than one.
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
## How many files are loaded at a time (0: [method most_at_once] finds out).
static var at_once := 0
static var _loading: Array[MDSBackgroundLoad] = []
static var _waiting: Array[WeakRef] = [] ## one that nobody keeps any more is not loaded

var _begun := false
var _ended := false

## Starts loading [param p_path] in the background; null when there is no such file.
static func start(p_path: String) -> MDSBackgroundLoad:
	if p_path.is_empty() or not ResourceLoader.exists(p_path):
		return null
	var l := MDSBackgroundLoad.new()
	l.path = p_path
	l.file_time = FileAccess.get_modified_time(p_path)
	_go_on()
	if _waiting.is_empty() and _loading.size() < most_at_once():
		return l if l._begin() else null
	_waiting.append(weakref(l))
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not tree.process_frame.is_connected(_go_on):
		tree.process_frame.connect(_go_on)
	return l

## How many files are loaded at a time: [member at_once], or else one fewer than Godot can load side by
## side (the project settings [code]threading/worker_pool[/code]), and at least one.
static func most_at_once() -> int:
	if at_once > 0:
		return at_once
	var threads := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	if threads < 0:
		threads = OS.get_processor_count()
	return maxi(1, int(threads * float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio", 0.3))) - 1)

## Begins the next in line where others are done. Called every frame while any wait.
static func _go_on() -> void:
	for l: MDSBackgroundLoad in _loading.duplicate():
		if l.is_done():
			_loading.erase(l)
	while not _waiting.is_empty() and _loading.size() < most_at_once():
		var ref: WeakRef = _waiting.pop_front()
		var l := ref.get_ref() as MDSBackgroundLoad
		if l and not l._ended and not l._begin():
			l._ended = true
	var tree := Engine.get_main_loop() as SceneTree
	if _waiting.is_empty() and tree and tree.process_frame.is_connected(_go_on):
		tree.process_frame.disconnect(_go_on)

func _begin() -> bool:
	_begun = ResourceLoader.load_threaded_request(path) == OK
	if _begun:
		_loading.append(self)
	return _begun

## Whether it has loaded (or failed).
func is_done() -> bool:
	return _ended or (_begun and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS)

## The resource, waiting for it if it isn't done (one still in line is loaded now); null when it failed or the file was saved again
## since without the newer copy at hand (load it afresh then).
func take() -> Resource:
	if _ended:
		return null
	_ended = true
	_loading.erase(self)
	var r := ResourceLoader.load_threaded_get(path) if _begun else load(path)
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
		_loading.erase(self)
		if _begun:
			ResourceLoader.load_threaded_get(path)
