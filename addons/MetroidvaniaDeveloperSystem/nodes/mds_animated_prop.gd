@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_character_animations.svg")
class_name MDSAnimatedProp
extends Node2D
## An animated object of a room: a tree swaying, a bush, a lamp flickering, a banner, a waterwheel.
## Its art is an [MDSCharacterAnimations], made from spritesheets, picture frames or an Aseprite
## file the way the player's and the enemies' are ("Set up animations..." in the inspector).
##
## How it plays is its [member mode]: it loops [member animation] all the time; or it rests on its
## first frame and plays [member pass_animation] while a body of [member pass_groups] (the player,
## an enemy, a boss) passes through it; or both: it loops, and plays [member pass_animation] while
## something passes through, then loops again.
##
## A body sets it off only while it moves or acts in it ([method is_body_active]): faster than
## [member min_speed], or attacking, or doing a move. One standing still in it leaves it as it is.
## A pass animation that loops plays over and over while a body moves or acts in it; when none
## does, it ends the round it is on and goes back.
##
## The Room view's Animated tool places them in its Animated (background) and Animated
## (foreground) layers. Save the animations as [code]*.animated.tres[/code]: the tool lists every
## such file. It draws itself (no child nodes), in the editor too.

## A body of [member pass_groups] came into it.
signal body_passed_in(body: Node2D)
## A body of [member pass_groups] that was in it left it.
signal body_passed_out(body: Node2D)

## How it plays: [constant ALWAYS] loops [member animation] whatever passes; [constant ON_PASS]
## rests on its first frame and animates only while something passes through it; [constant MIXED]
## loops, and plays [member pass_animation] while something passes through.
enum Mode { ALWAYS, ON_PASS, MIXED }

## The animation it loops.
const IDLE := &"idle"
## The animation it plays while something passes through it.
const PASS := &"pass"
## The bodies that pass through it by default: the player, the enemies and the bosses.
const PASS_GROUPS: PackedStringArray = ["player", "enemy", "boss"]
## The files the Room view lists.
const SUFFIX := ".animated.tres"
## What it draws with no animations (to be seen and picked).
const PLACEHOLDER := Rect2(-16, -48, 32, 48)

## Its art: spritesheets and an animation for each of its keys ([constant IDLE], [constant PASS]).
@export var animations: MDSCharacterAnimations:
	set(v):
		if animations and animations.changed.is_connected(_on_animations_changed):
			animations.changed.disconnect(_on_animations_changed)
		animations = v
		if animations:
			animations.changed.connect(_on_animations_changed)
		_on_animations_changed()
## How it plays: all the time, only while something passes through it, or both.
@export var mode: Mode = Mode.MIXED:
	set(v):
		mode = v
		_restart()
## The animation it loops (it plays the nearest one it has when it has no such animation). In
## [constant Mode.ON_PASS] it rests on its first frame.
@export var animation: StringName = IDLE:
	set(v):
		animation = v
		_restart()
## Played while a body of [member pass_groups] passes through it. [constant Mode.ON_PASS] plays
## [member animation] instead when it has no such animation; [constant Mode.MIXED] goes on looping.
@export var pass_animation: StringName = PASS
## The groups of the bodies that pass through it: "player", "enemy" (every enemy, bosses too),
## "boss".
@export var pass_groups: PackedStringArray = PASS_GROUPS
## How fast (px/s) a body must move in it to set it off; one acting (attacking, doing a move) sets
## it off however fast it goes. 0: being in it is enough, even standing still.
@export_range(0.0, 400.0, 1.0, "or_greater", "suffix:px/s") var min_speed := 20.0
## How fast it plays (1: at the animation's own fps).
@export_range(0.0, 4.0, 0.01, "or_greater") var speed := 1.0
## Starts on a frame of its own, so a row of them doesn't move in step.
@export var random_start := true:
	set(v):
		random_start = v
		_restart()
## Drawn mirrored.
@export var flip_h := false:
	set(v):
		flip_h = v
		queue_redraw()
## The point of the picture on the node's position, 0..1 (0.5, 1: the bottom middle, it stands there).
@export var anchor := Vector2(0.5, 1.0):
	set(v):
		anchor = v
		queue_redraw()
@export_group("Editor")
## Animate it in the editor (off: it shows its first frame there).
@export var preview_in_editor := true

var _playing: StringName = &""
var _frame := 0
var _time := 0.0 ## into the frame shown, in frames of the animation's fps
var _passing := false ## playing the pass animation: back to its loop (or rest) at its end
var _resting := false ## Mode.ON_PASS with nothing passing: still on its first frame
var _inside: Dictionary = {} ## bodies in it now: instance id -> the body
var _last_pos: Dictionary = {} ## instance id -> where the body was the last time it was looked for
var _active := false ## a body in it moves or acts

func _ready() -> void:
	_restart()

func _on_animations_changed() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST if animations and animations.pixel_art else TEXTURE_FILTER_PARENT_NODE
	_restart()

## Whether it has frames to show.
func is_usable() -> bool:
	return animations != null and animations.is_usable()

func _frames() -> SpriteFrames:
	return animations.get_frames() if is_usable() else null

## The animation it plays for [param key] (its own or the nearest it has, empty: none).
func resolve(key: StringName) -> StringName:
	return animations.resolve(key) if is_usable() else &""

## The animation it shows now.
func get_playing() -> StringName:
	return _playing

## The frame it shows now.
func get_frame() -> int:
	return _frame

## Whether it is playing its pass animation (something passes through it, or did and the round
## isn't over).
func is_passing() -> bool:
	return _passing

## Whether it is still, resting on its first frame ([constant Mode.ON_PASS] with nothing passing).
func is_resting() -> bool:
	return _resting

## Whether a body moving or acting in it sets it off now.
func is_active() -> bool:
	return _active

## The bodies passing through it now.
func get_bodies_inside() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for b: Variant in _inside.values():
		if is_instance_valid(b):
			out.append(b)
	return out

## Back to the start of its loop (or its rest).
func _restart() -> void:
	_back(true)

## Back to how it is with nothing passing: its loop (from a frame of its own with
## [param random] and [member random_start]) or, in [constant Mode.ON_PASS], its rest.
func _back(random: bool) -> void:
	_passing = false
	_time = 0.0
	_playing = resolve(animation)
	_frame = 0
	_resting = mode == Mode.ON_PASS
	var f := _frames()
	if random and random_start and not _resting and f and _playing != &"":
		var n := f.get_frame_count(_playing)
		# From its place in the room: the same each time the room loads.
		_frame = posmod(hash(Vector2i(position.round())), maxi(1, n))
	queue_redraw()

## The animation it plays while something passes through it (empty: none, it goes on as it was).
func get_pass_key() -> StringName:
	if not is_usable():
		return &""
	if pass_animation != &"" and animations.has_key(pass_animation):
		return pass_animation
	return resolve(animation) if mode == Mode.ON_PASS else &""

## Plays [param key] from its start as its pass animation: once, or over and over while something
## is in it if it loops; then back to its loop or rest. Returns whether it has such an animation.
func play_once(key: StringName) -> bool:
	if not is_usable() or key == &"" or not animations.has_key(key):
		return false
	_playing = key
	_frame = 0
	_time = 0.0
	_passing = true
	_resting = false
	queue_redraw()
	return true

func _process(delta: float) -> void:
	if Engine.is_editor_hint() and not preview_in_editor:
		return
	advance(delta)

## Moves the animation on by [param delta] seconds.
func advance(delta: float) -> void:
	var f := _frames()
	if _resting or not f or _playing == &"" or not f.has_animation(_playing):
		return
	var n := f.get_frame_count(_playing)
	if n <= 0:
		return
	var was := _frame
	_time += delta * f.get_animation_speed(_playing) * speed
	var guard := 0
	while _time >= f.get_frame_duration(_playing, _frame) and guard < 1000:
		guard += 1
		_time -= maxf(0.0001, f.get_frame_duration(_playing, _frame))
		if _frame + 1 < n:
			_frame += 1
		elif _passing:
			# Over and over while something is in it (a looping pass animation), else back.
			if _active and f.get_animation_loop(_playing):
				_frame = 0
			else:
				_back(false)
				return
		elif f.get_animation_loop(_playing):
			_frame = 0
		else:
			_time = 0.0
			break
	if _frame != was:
		queue_redraw()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or mode == Mode.ALWAYS or pass_groups.is_empty() or not is_inside_tree():
		return
	update_bodies(delta)

## Whether [param body] in it sets it off: it moves faster than [member min_speed] (its velocity,
## else how far it went in [param delta] seconds since [param was], where it was last), or it acts:
## its "Attacks" attacks, its "Visual" shows a move or an attack, or its own
## [code]mds_is_acting()[/code] says so.
func is_body_active(body: Node2D, delta: float, was: Variant = null) -> bool:
	if min_speed <= 0.0:
		return true
	if body.has_method(&"mds_is_acting") and bool(body.call(&"mds_is_acting")):
		return true
	var attacks := body.get_node_or_null(^"Attacks")
	if attacks and attacks.has_method(&"is_attacking") and bool(attacks.call(&"is_attacking")):
		return true
	var visual := body.get_node_or_null(^"Visual")
	if visual is MDSCharacterSprite and (visual as MDSCharacterSprite).has_action():
		return true
	if body is CharacterBody2D and (body as CharacterBody2D).velocity.length() > min_speed:
		return true
	if was is Vector2 and delta > 0.0:
		return body.global_position.distance_to(was) / delta > min_speed
	return false

## Looks for the bodies of [member pass_groups] in it (its box, around the body's position), as
## [param delta] seconds went by: those that came in and went out send [signal body_passed_in] and
## [signal body_passed_out]. When one starts moving or acting in it (one coming in moves), it plays
## its pass animation.
func update_bodies(delta := 1.0 / 60.0) -> void:
	var box := get_rect()
	var now: Dictionary = {}
	for g in pass_groups:
		for n in get_tree().get_nodes_in_group(StringName(g)):
			if n is Node2D and not now.has(n.get_instance_id()) and box.has_point(to_local((n as Node2D).global_position)):
				now[n.get_instance_id()] = n
	for id: int in _inside:
		if not now.has(id) and is_instance_valid(_inside[id]):
			body_passed_out.emit(_inside[id])
	var came: Array[Node2D] = []
	for id: int in now:
		if not _inside.has(id):
			came.append(now[id])
	_inside = now
	for b in came:
		body_passed_in.emit(b)
	var was_active := _active
	_active = false
	var seen: Dictionary = {}
	for id: int in now:
		var b: Node2D = now[id]
		# One coming in moved in; one there moves or acts.
		if b in came or is_body_active(b, delta, _last_pos.get(id)):
			_active = true
		seen[id] = b.global_position
	_last_pos = seen
	if _active and not was_active and not _passing:
		play_once(get_pass_key())

## The picture shown now.
func get_texture() -> Texture2D:
	var f := _frames()
	if not f or _playing == &"" or not f.has_animation(_playing) or f.get_frame_count(_playing) == 0:
		return null
	return f.get_frame_texture(_playing, clampi(_frame, 0, f.get_frame_count(_playing) - 1))

## Where the picture [param size] is drawn, in its own coordinates (not mirrored).
func _picture_rect(size: Vector2) -> Rect2:
	var k := animations.scale.abs() if animations else Vector2.ONE
	var s := size * k
	var offset := animations.offset if animations else Vector2.ZERO
	return Rect2(-anchor * s + offset, s)

## Its box in its own coordinates: that of the first frame of its loop (the same whatever frame
## is shown), mirrored with it.
func get_rect() -> Rect2:
	var f := _frames()
	var key := resolve(animation)
	var r := PLACEHOLDER
	if f and key != &"" and f.get_frame_count(key) > 0:
		var t := f.get_frame_texture(key, 0)
		if t:
			r = _picture_rect(t.get_size())
	if flip_h:
		r = Rect2(Vector2(-r.end.x, r.position.y), r.size)
	return r

## Whether [param p] (in this node's parent space) is on its box.
func has_point(p: Vector2) -> bool:
	return get_rect().has_point(transform.affine_inverse() * p)

func _draw() -> void:
	var t := get_texture()
	if not t:
		if Engine.is_editor_hint():
			draw_rect(PLACEHOLDER, Color(1, 0.6, 0.85, 0.25))
			draw_rect(PLACEHOLDER, Color(1, 0.6, 0.85, 0.9), false, 1.0)
		return
	if flip_h:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect(t, _picture_rect(t.get_size()), false)

## Its animations as a file of the project.
func get_animations_path() -> String:
	return animations.resource_path if animations and not animations.resource_path.contains("::") else ""

# --- Data (undo, copies) ---------------------------------------------------------------------

const DATA_PROPS: PackedStringArray = ["animations", "mode", "animation", "pass_animation", "min_speed", "speed", "random_start", "flip_h", "anchor", "preview_in_editor", "transform", "z_index", "modulate"]

func to_data() -> Dictionary:
	var d := {"name": String(name), "pass_groups": pass_groups.duplicate()}
	for k in DATA_PROPS:
		d[k] = get(k)
	var meta: Dictionary = {}
	for k in get_meta_list():
		meta[k] = get_meta(k)
	if not meta.is_empty():
		d.meta = meta
	return d

static func from_data(d: Dictionary) -> MDSAnimatedProp:
	var p := MDSAnimatedProp.new()
	apply_data(p, d)
	if not str(d.get("name", "")).is_empty():
		p.name = d.name
	return p

## Sets [param p] from [param d] (see [method to_data]), leaving equal values alone.
static func apply_data(p: MDSAnimatedProp, d: Dictionary) -> void:
	for k in DATA_PROPS:
		if d.has(k) and p.get(k) != d[k]:
			p.set(k, d[k])
	if d.has("pass_groups") and p.pass_groups != d.pass_groups:
		p.pass_groups = (d.pass_groups as PackedStringArray).duplicate()
	var meta: Dictionary = d.get("meta", {})
	for k in meta:
		if not p.has_meta(k) or p.get_meta(k) != meta[k]:
			p.set_meta(k, meta[k])
	for k in p.get_meta_list():
		if not meta.has(k):
			p.remove_meta(k)

# --- Files ------------------------------------------------------------------------------------

## The animated objects of the project: its [code]*.animated.tres[/code] files.
static func find_in_project(root := "res://", depth := 7) -> Array[MDSCharacterAnimations]:
	var out: Array[MDSCharacterAnimations] = []
	for p in MDSFreeformStyle._find_files(root, SUFFIX, depth):
		var a := load(p) as MDSCharacterAnimations
		if a:
			out.append(a)
	return out

## The name of animated object [param a] in lists: its file's.
static func display_name(a: MDSCharacterAnimations) -> String:
	if not a or a.resource_path.is_empty():
		return "Animated object"
	return a.resource_path.get_file().trim_suffix(SUFFIX).capitalize()

## A new animated object saved at [param path] (a [code]*.animated.tres[/code]), for its
## Set up animations: no sheets yet, an idle loop and a pass-through animation to come. Null when
## it can't be written.
static func create_file(path: String) -> MDSCharacterAnimations:
	var file := path if path.ends_with(SUFFIX) else path.get_basename() + SUFFIX
	var a := MDSCharacterAnimations.new()
	a.pixel_art = false
	if ResourceSaver.save(a, file) != OK:
		return null
	a.take_over_path(file)
	# Through the singleton: this script is in games too, where the editor's classes aren't.
	if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface"):
		var fs: Object = Engine.get_singleton(&"EditorInterface").get_resource_filesystem()
		if fs:
			fs.call(&"update_file", file)
	return a
