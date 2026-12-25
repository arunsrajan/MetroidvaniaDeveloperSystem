@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_wave_arena.svg")
class_name MDSWaveArena
extends Area2D
## A fight with enemies that come in waves: when the player walks into it ([member size], centred on the
## node) its [member doors] close and the first wave is there; when all of a wave have fallen the next
## one comes, and after the last the doors open and the story flag [member flag] is set. Beaten, it is
## beaten for good. If the player dies it starts over as the room loads again.
##
## The waves are its children, in order: each a [Node2D] (Wave1, Wave2...) with the enemies ([MDSEnemy])
## of that wave under it, where they are to stand. Until their wave comes they aren't there. An
## [MDSPuzzle] with [code]solved_when = ["flag:<flag>"][/code] saves the game as it is won.
##
## For a boss, use an [MDSBossArena]; for enemies without end, an [MDSSpawner].

signal fight_started
## Wave [param index] (from 0) came.
signal wave_started(index: int)
signal fight_won

@export var size := Vector2(900, 480):
	set(v):
		size = v.max(Vector2(16, 16))
		queue_redraw()
@export var doors: Array[MDSArenaDoor] = []
## The story flag set once it is won, and kept in the save.
@export var flag := "":
	set(v):
		flag = v
		if flag.strip_edges().is_empty():
			if has_meta(&"mds_grants"):
				remove_meta(&"mds_grants")
		else:
			set_meta(&"mds_grants", PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)]))
## Conditions for it to start at all (empty: none).
@export var starts_when: PackedStringArray = []
## Seconds between a wave's last enemy falling and the next wave.
@export_range(0.0, 20.0, 0.1) var pause := 1.2
## The next wave comes already when this many of the last one still stand (0: when all have fallen).
@export_range(0, 20) var overlap := 0
## Seconds an enemy that comes stands dazed first.
@export_range(0.0, 10.0, 0.05) var grace := 0.5
## Played while it goes on, in place of the area's music (empty: the music goes on).
@export var music: AudioStream
## What the camera shows while it goes on (px in the world; empty: it follows the player).
@export var frame_area := Rect2()

var fighting := false
var won := false
## The wave there now (-1: none yet).
var wave := -1
var _waves: Array[Node2D] = []
var _standing: Array[MDSEnemy] = []
var _wait := -1.0
var _kit: MDSGameplay

func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return
	# Before they are ready: they come again with the fight, whatever the save says of them.
	for en in find_children("*", "", true, false):
		if en is MDSEnemy:
			(en as MDSEnemy).respawn = MDSEnemy.Respawn.ON_ROOM_LOAD

func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	collision_layer = 0
	collision_mask = MDSGameplaySetup.player_detect_mask()
	for c in get_children():
		if c is Node2D and not c is CollisionShape2D and not c is CollisionPolygon2D and not _in(c).is_empty():
			_waves.append(c)
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D).is_empty():
		var cs := CollisionShape2D.new()
		cs.name = "Shape"
		var r := RectangleShape2D.new()
		r.size = size
		cs.shape = r
		add_child(cs)
	_kit = MDSGameplay.find_from(self)
	won = _kit != null and not flag.strip_edges().is_empty() and MDSGameplay.truthy(_kit.get_flag(flag))
	for w in _waves:
		if won:
			w.queue_free()
		else:
			w.visible = false
			w.process_mode = Node.PROCESS_MODE_DISABLED
	if won:
		_waves.clear()
	if _kit:
		_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _look_in.call_deferred())

static func _in(w: Node) -> Array:
	return w.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is MDSEnemy)

## How many waves it has.
func wave_count() -> int:
	return _waves.size()

## The enemies of the waves so far still standing.
func standing() -> Array[MDSEnemy]:
	_standing = _standing.filter(func(e: Variant) -> bool: return is_instance_valid(e) and not (e as MDSEnemy).dying)
	return _standing

func _look_in() -> void:
	if not is_inside_tree() or fighting or won or not can_process():
		return
	for b in get_overlapping_bodies():
		if b.is_in_group(&"player"):
			start()
			return

## Starts the fight (the player walked in).
func start() -> void:
	if fighting or won or _waves.is_empty() or not starts_when.is_empty() and not (_kit and _kit.are_met(starts_when)):
		return
	fighting = true
	for d in doors:
		if is_instance_valid(d):
			d.close()
	var game := MDSWorldGame.instance
	var m := MDSBossArena._music(game)
	if m and music:
		m.play_boss(music)
	var dir := MDSBossArena._director(game)
	if dir and frame_area.has_area():
		dir.reveal(frame_area)
	fight_started.emit()
	_next()

func _next() -> void:
	wave += 1
	_wait = -1.0
	var w := _waves[wave]
	w.visible = true
	w.process_mode = Node.PROCESS_MODE_INHERIT
	for en: MDSEnemy in _in(w):
		_standing.append(en)
		en.face_player()
		if grace > 0.0:
			en.stun(grace)
	wave_started.emit(wave)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not fighting:
		_look_in()
		return
	var last := wave >= _waves.size() - 1
	if standing().size() > (0 if last else overlap):
		return
	if last:
		_win()
		return
	if _wait < 0.0:
		_wait = pause
	_wait -= delta
	if _wait <= 0.0:
		_next()

func _win() -> void:
	fighting = false
	won = true
	for d in doors:
		if is_instance_valid(d):
			d.open()
	_let_go()
	if _kit and not flag.strip_edges().is_empty():
		_kit.set_flag(flag)
	fight_won.emit()

func _let_go() -> void:
	var game := MDSWorldGame.instance
	var m := MDSBossArena._music(game)
	if m and music:
		m.end_boss()
	var dir := MDSBossArena._director(game)
	if dir and frame_area.has_area() and dir.is_overriding():
		dir.release()

func _exit_tree() -> void:
	if not Engine.is_editor_hint() and fighting:
		# Left while it went on: the player fell.
		fighting = false
		_let_go()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := Rect2(-size * 0.5, size)
	var c := Color(0.95, 0.55, 0.25)
	draw_rect(r, Color(c, 0.07))
	draw_rect(r, Color(c, 0.8), false, 2.0)
	draw_string(ThemeDB.fallback_font, r.position + Vector2(8, 18), "Wave arena%s" % (": " + flag if not flag.is_empty() else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.75, 0.5))
