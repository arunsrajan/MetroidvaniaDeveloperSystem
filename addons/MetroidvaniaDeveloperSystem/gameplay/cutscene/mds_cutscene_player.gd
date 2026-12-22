@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_cutscene.svg")
class_name MDSCutscenePlayer
extends Node
## Plays a [MDSCutscene]: its steps one after another (side by side where a step doesn't
## [member MDSCutsceneStep.wait]). Put it in a room with [member autoplay], call [method play]
## from code, or let an [MDSCutsceneTrigger] start it.
##
## While it plays, a skippable cutscene ends at once when the player presses one of
## [member skip_actions] (outside a conversation): [method skip] runs the rest of the steps
## instantly, so flags are set, actors stand where they would, the music and the fade are as the
## cutscene leaves them, then the camera and the player are given back. Lines of a skipped
## conversation set their flags when their condition is met, choices aside. The player is always
## unlocked at the end, and the camera released, whatever the steps did.
##
## A ROOM step moves the player to another room, at once (put a FADE before and after it): this node
## goes along, plays the rest there and is freed at the end.
##
## A VIDEO step shows a film over the whole screen, above the fade, and holds the game still
## meanwhile; a skip cuts it short.

signal started(cutscene: MDSCutscene)
signal finished(cutscene: MDSCutscene, skipped: bool)

@export var cutscene: MDSCutscene
## Plays as the room starts.
@export var autoplay := false
@export var skip_actions: Array[StringName] = [&"pause"]

var playing := false
var skipping := false
var step_index := -1
var _running := 0
var _fade_rect: ColorRect
var _lock_reason: StringName
## The video playing now (null: none).
var _video: VideoStreamPlayer
## Whether it left its room by a ROOM step.
var _moved := false

## The room it plays in: node paths in steps start there.
func get_room() -> Node:
	var game := MDSWorldGame.instance
	if game and is_instance_valid(game.room_node) and game.room_node.is_ancestor_of(self):
		return game.room_node
	if owner:
		return owner
	return get_parent()

func get_player() -> Node2D:
	var game := MDSWorldGame.instance
	if game and is_instance_valid(game.player):
		return game.player
	return get_tree().get_first_node_in_group(&"player") as Node2D if is_inside_tree() else null

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_lock_reason = StringName("cutscene_%d" % get_instance_id())
	if autoplay and cutscene:
		play.call_deferred()

## Plays the cutscene of the [MDSCutscenePlayer] or [MDSCutsceneTrigger] at [param path] in
## [param room] (a Preview from the editor). Returns whether one started.
static func play_from_request(room: Node, path: String) -> bool:
	if room == null or path.is_empty():
		return false
	var n := room.get_node_or_null(path)
	if n is MDSCutscenePlayer and (n as MDSCutscenePlayer).cutscene:
		(n as MDSCutscenePlayer).play.call_deferred()
		return true
	if n is MDSCutsceneTrigger and (n as MDSCutsceneTrigger).cutscene:
		var t := n as MDSCutsceneTrigger
		t.get_cutscene_player().play.call_deferred(t.cutscene)
		return true
	return false

## Plays [param p_cutscene] (null: [member cutscene]). Asynchronous: it returns at the end.
## Does nothing while it is already playing.
func play(p_cutscene: MDSCutscene = null) -> void:
	if p_cutscene:
		cutscene = p_cutscene
	if playing or cutscene == null or not is_inside_tree():
		return
	if _lock_reason == &"":
		_lock_reason = StringName("cutscene_%d" % get_instance_id())
	playing = true
	skipping = false
	started.emit(cutscene)
	var guard := 0
	step_index = 0
	while step_index < cutscene.steps.size() and is_inside_tree():
		guard += 1
		if guard > 10000:
			push_warning("MDSCutscenePlayer: %s loops; stopped" % cutscene.id)
			break
		var s := cutscene.steps[step_index]
		step_index += 1
		if s == null:
			continue
		if s.kind == MDSCutsceneStep.Kind.BRANCH:
			if _met(s.condition):
				var to := cutscene.find_label(s.goto)
				if to >= 0:
					step_index = to
			continue
		if s.kind == MDSCutsceneStep.Kind.ROOM:
			await _change_room(s)
		elif skipping:
			_apply(s)
		elif s.wait:
			await _run(s)
		else:
			_run(s)
	while _running > 0 and is_inside_tree():
		await get_tree().process_frame
	_end()

## Skips the rest of the cutscene (see the class description). Only while it plays.
func skip() -> void:
	if playing:
		skipping = true
		var box := _box()
		if box and box.call(&"is_open"):
			box.call(&"end")

func _end() -> void:
	var was_skipped := skipping
	var p := get_player()
	if p is MDSPlayer:
		(p as MDSPlayer).unlock_input(_lock_reason)
		(p as MDSPlayer).walk_target = NAN
	var director := _director()
	if director:
		director.release()
	playing = false
	skipping = false
	step_index = -1
	finished.emit(cutscene, was_skipped)
	if _moved:
		queue_free()

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not playing or skipping or cutscene == null or not cutscene.skippable:
		return
	var box := _box()
	if box and box.call(&"is_open"):
		return
	for a in skip_actions:
		if InputMap.has_action(a) and event.is_action_pressed(a, false, true):
			get_viewport().set_input_as_handled()
			skip()
			return

# --- Steps --------------------------------------------------------------------------------------

func _run(s: MDSCutsceneStep) -> void:
	_running += 1
	match s.kind:
		MDSCutsceneStep.Kind.CAMERA_FOCUS:
			var n := _node(s.target) as Node2D
			var d := _director()
			if d and n:
				d.focus_on(n, s.zoom, s.seconds if s.seconds > 0.0 else 1e6)
				if s.seconds > 0.0:
					await _wait(s.seconds)
		MDSCutsceneStep.Kind.CAMERA_FRAME:
			var d := _director()
			if d:
				d.frame_world(_to_world_rect(s.area), s.seconds if s.seconds > 0.0 else INF)
				if s.seconds > 0.0:
					await _wait(s.seconds)
		MDSCutsceneStep.Kind.MOVE_ACTOR:
			await _move(s)
		MDSCutsceneStep.Kind.DIALOGUE:
			await _dialogue(s)
		MDSCutsceneStep.Kind.WAIT:
			await _wait(s.seconds)
		MDSCutsceneStep.Kind.FADE:
			await _fade(s)
		MDSCutsceneStep.Kind.VIDEO:
			await _play_video(s)
		_:
			_apply(s)
	_running -= 1

## Does [param s] at once (a skip, or a step with nothing to wait for).
func _apply(s: MDSCutsceneStep) -> void:
	var p := get_player()
	match s.kind:
		MDSCutsceneStep.Kind.LOCK_PLAYER:
			if p is MDSPlayer:
				(p as MDSPlayer).lock_input(_lock_reason)
		MDSCutsceneStep.Kind.UNLOCK_PLAYER:
			if p is MDSPlayer:
				(p as MDSPlayer).unlock_input(_lock_reason)
		MDSCutsceneStep.Kind.CAMERA_RELEASE:
			var d := _director()
			if d:
				d.release()
		MDSCutsceneStep.Kind.MOVE_ACTOR:
			var n := _node(s.target) as Node2D
			if n:
				n.global_position = _destination(s, n)
				if n is MDSPlayer:
					(n as MDSPlayer).walk_target = NAN
					(n as MDSPlayer).velocity.x = 0.0
		MDSCutsceneStep.Kind.DIALOGUE:
			_dialogue_flags(s.dialogue)
		MDSCutsceneStep.Kind.SET_FLAG:
			_set_flag(s.flag)
		MDSCutsceneStep.Kind.ANIMATION:
			if not skipping:
				_animate(_node(s.target), s.animation)
		MDSCutsceneStep.Kind.SOUND:
			if not skipping:
				MDSSfx.play(s.sound_event, _node(s.target))
		MDSCutsceneStep.Kind.MUSIC:
			var m := _music()
			if m:
				if s.music:
					m.play(s.music)
				else:
					m.follow_area()
		MDSCutsceneStep.Kind.FADE:
			_fade_layer().color = Color(s.fade_color, s.fade_alpha)
		MDSCutsceneStep.Kind.ABILITY:
			var game := MDSWorldGame.instance
			if game and s.ability:
				var kit := MDSGameplay.find(game)
				if kit:
					kit.register_ability(s.ability)
				game.grant_ability(MDSGameplay.normalize_id(s.ability.id))

## Takes the player to the room of [param s], this node along (the room it is in may be freed).
func _change_room(s: MDSCutsceneStep) -> void:
	var game := MDSWorldGame.instance
	if not game or not game.world or not game.world.has_room(s.room):
		push_warning("MDSCutscenePlayer: no room \"%s\" to go to" % s.room)
		return
	while game.changing_room and is_inside_tree():
		await get_tree().process_frame
	if get_parent() != game:
		owner = null
		reparent(game)
		_moved = true
	var at := Vector2.INF
	if s.gate.is_empty():
		var half := 32.0
		if game.player and game.player.has_method(&"get_spawn_extent"):
			half = (game.player.call(&"get_spawn_extent") as Vector2).y
		at = game.world.get_origin(s.room) + s.to + Vector2(0, -half - 1.0)
	await game.load_room(s.room, s.gate, at, MDSRoomCamera.Transition.CUT)

func _move(s: MDSCutsceneStep) -> void:
	var n := _node(s.target) as Node2D
	if n == null:
		return
	var dest := _destination(s, n)
	if n is MDSPlayer:
		var pl := n as MDSPlayer
		var sp := s.speed
		if s.seconds > 0.0:
			sp = absf(dest.x - pl.global_position.x) / s.seconds
		pl.lock_input(_lock_reason)
		pl.walk_to(dest.x, sp)
		while pl.is_walking() and not skipping and is_inside_tree():
			await get_tree().physics_frame
		if skipping:
			_apply(s)
		return
	var dist := n.global_position.distance_to(dest)
	var time := s.seconds if s.seconds > 0.0 else dist / (s.speed if s.speed > 0.0 else 160.0)
	if time <= 0.0:
		n.global_position = dest
		return
	var from := n.global_position
	var t := 0.0
	while t < time and not skipping and is_inside_tree() and is_instance_valid(n):
		await get_tree().process_frame
		if not get_tree().paused:
			t += get_process_delta_time()
		n.global_position = from.lerp(dest, clampf(t / time, 0.0, 1.0))
	if is_instance_valid(n):
		n.global_position = dest

func _destination(s: MDSCutsceneStep, n: Node2D) -> Vector2:
	var marker := _node(s.to_node, false) as Node2D
	if marker:
		return marker.global_position
	var room := get_room() as Node2D
	var dest := room.to_global(s.to) if room else s.to
	return Vector2(dest.x, n.global_position.y) if n is MDSPlayer else dest

func _dialogue(s: MDSCutsceneStep) -> void:
	if s.dialogue == null:
		return
	var box := _box()
	if box == null:
		_dialogue_flags(s.dialogue)
		return
	box.call(&"start", s.dialogue, _node(s.speaker, false))
	if box.call(&"is_open"):
		await box.finished
	if skipping:
		_dialogue_flags(s.dialogue, true)

## Sets the flags of [param d]'s lines whose condition is met (lines with choices aside; with
## [param only_unseen], the lines the box hadn't reached).
func _dialogue_flags(d: MDSDialogueData, only_unseen := false) -> void:
	if d == null:
		return
	var from := 0
	if only_unseen:
		var box := _box()
		from = d.lines.size() if box == null else maxi(0, int(box.get(&"line_index")) + 1)
	for i in range(from, d.lines.size()):
		var l := d.lines[i]
		if l and l.choices.is_empty() and _met(l.condition):
			_set_flag(l.set_flag)
			if l.start_quest and MDSGameplay.find_from(self):
				MDSGameplay.find_from(self).start_quest(l.start_quest)

func _fade(s: MDSCutsceneStep) -> void:
	var r := _fade_layer()
	var goal := Color(s.fade_color, s.fade_alpha)
	if s.seconds <= 0.0:
		r.color = goal
		return
	var start := r.color
	if start.a <= 0.0:
		start = Color(s.fade_color, 0.0)
	var t := 0.0
	while t < s.seconds and not skipping and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()
		r.color = start.lerp(goal, clampf(t / s.seconds, 0.0, 1.0))
	r.color = goal

## Plays the video of [param s] to its end (or a skip) on a layer over everything.
func _play_video(s: MDSCutsceneStep) -> void:
	if s.video == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 91
	layer.name = "CutsceneVideo"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var frame := AspectRatioContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.ratio = 16.0 / 9.0
	layer.add_child(frame)
	var film := VideoStreamPlayer.new()
	film.stream = s.video
	film.expand = true
	film.volume_db = s.video_volume_db
	frame.add_child(film)
	add_child(layer)
	_video = film
	# Paused, the game holds still; this node goes on, to hear a skip.
	var tree := get_tree()
	var holds := s.pause_game and not tree.paused
	var mode := process_mode
	if holds:
		process_mode = Node.PROCESS_MODE_ALWAYS
		tree.paused = true
		# A room that goes away during the video doesn't leave the game paused.
		layer.tree_exiting.connect(func() -> void: tree.paused = false)
	film.play()
	while film.is_playing() and not skipping:
		var picture := film.get_video_texture()
		if picture and picture.get_height() > 0:
			frame.ratio = float(picture.get_width()) / picture.get_height()
		await tree.process_frame
		if not is_instance_valid(film) or not is_inside_tree():
			return
	film.stop()
	_video = null
	if holds:
		process_mode = mode
	remove_child(layer)
	layer.queue_free()

func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds and not skipping and is_inside_tree():
		await get_tree().process_frame
		if not get_tree().paused:
			t += get_process_delta_time()

# --- Helpers ------------------------------------------------------------------------------------

## The node at [param path] from the room; empty: the player (or null without [param or_player]).
func _node(path: NodePath, or_player := true) -> Node:
	if path.is_empty():
		return get_player() if or_player else null
	var room := get_room()
	return room.get_node_or_null(path) if room else null

func _to_world_rect(r: Rect2) -> Rect2:
	var room := get_room() as Node2D
	return Rect2(room.to_global(r.position), r.size) if room else r

func _director() -> MDSCameraDirector:
	var game := MDSWorldGame.instance
	if game and game.room_camera:
		return game.room_camera.get_director()
	return null

func _box() -> Node:
	if not is_inside_tree():
		return null
	var box := get_tree().get_first_node_in_group(&"mds_dialogue_box")
	return box if box and box.has_method(&"start") and box.has_signal(&"finished") else null

func _music() -> MDSMusic:
	if not is_inside_tree():
		return null
	return _find_music(get_tree().root)

func _find_music(n: Node) -> MDSMusic:
	if n is MDSMusic:
		return n
	for c in n.get_children():
		var m := _find_music(c)
		if m:
			return m
	return null

func _fade_layer() -> ColorRect:
	if not is_instance_valid(_fade_rect):
		var layer := CanvasLayer.new()
		layer.layer = 90
		layer.name = "CutsceneFade"
		add_child(layer)
		_fade_rect = ColorRect.new()
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_rect.color = Color(0, 0, 0, 0)
		layer.add_child(_fade_rect)
	return _fade_rect

func _animate(n: Node, anim: StringName) -> void:
	if n == null or anim == &"":
		return
	var ap: AnimationPlayer = n as AnimationPlayer
	if ap == null:
		for c in n.find_children("*", "AnimationPlayer", true, false):
			ap = c
			break
	if ap and ap.has_animation(anim):
		ap.play(anim)
		return
	if n is AnimatedSprite2D:
		var spr := n as AnimatedSprite2D
		if spr.sprite_frames and spr.sprite_frames.has_animation(anim):
			spr.play(anim)
		return
	if n.has_method(&"play_animation"):
		n.call(&"play_animation", anim)

func _met(c: String) -> bool:
	if c.strip_edges().is_empty():
		return true
	var kit := MDSGameplay.find_from(self)
	return kit != null and kit.are_met(PackedStringArray([c]))

func _set_flag(f: String) -> void:
	var id := f.strip_edges()
	if id.is_empty():
		return
	var kit := MDSGameplay.find_from(self)
	if kit == null:
		return
	if id.begins_with("!"):
		kit.set_flag(id.substr(1), false)
	else:
		kit.set_flag(id)
