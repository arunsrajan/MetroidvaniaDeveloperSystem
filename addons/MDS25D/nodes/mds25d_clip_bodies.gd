@tool
@icon("res://addons/MDS25D/icons/mds25d_clip_bodies.svg")
class_name MDS25DClipBodies
extends Node2D
## Moves 2D bodies by a clip of the room's own 3D scene ([code]scene_3d[/code]): moving platforms,
## saws, rolling or swinging blades, crushers and pop-up spikes animated in Blender. Put one in the
## room, and under it an [MDSPlatform], an [MDSHazard] or any other 2D node named as the part of the
## 3D scene it goes with (Mover1, Saw1...). Each is put where that part is, every physics frame, and
## the clip shown in 3D is held to the same clock: what is seen is what is stood on or hurt by,
## whatever speed the room's other animations play at ([code]scene_3d_animations[/code]).
##
## A part's origin is the middle of its body, and its place is keyed in the clip itself (a part
## under another moving part isn't followed). Parts without a 2D node are only seen; 2D nodes without
## a part stay where they are. Give the clip only these parts, and the scenery another clip.
##
## Pop-up hazards ([member pop_up], by name) stay where they are placed, which is where their part is
## when it is out, and hurt only while it is within [member pop_reach] of there. So the player
## standing on them while they are in never counts as on safe ground. They make their sounds as they
## come out and go in ([method MDSHazard.set_out]), and they follow the hazard's switch
## ([member MDSHazard.control]: TIMED, FLAG, MANUAL): while it is off, the part is held in, out of
## the way, in 3D too, and doesn't hurt.
##
## Every other [MDSHazard] under it follows its switch too: while it is off its part (and the parts
## under it) stops where it is, in 3D as well, and goes on from there when it comes back on, so a
## saw stops on its rail and a crusher hangs still. A laser, fire jet or electric fence (by its
## [member MDSHazard.look]) also goes dark: its part is hidden while it is off. A hazard always on
## keeps the clip's time. Hazards sound as [MDSHazard] says (each look's built-in sounds, or yours).
##
## Each part, platform or hazard, can have settings of its own ([member parts], by name): its
## [code]speed[/code] (one saw faster than another), [code]reverse[/code] (a platform going the
## other way round its path), [code]offset[/code] (seconds into the clip it starts at, so two alike
## aren't in step), [code]flag[/code] (it moves only while that story flag is set: a lift a lever
## starts; [code]flag_inverted[/code] for the other way) and [code]paused[/code]. It goes as they
## say in 2D and 3D alike. [member speeds] is the short way to give only speeds. From game code:
## [method set_part], [method part_settings].
##
## With [member follow] it is the other way round: the clip goes as the room's animations have it (with a
## flag, as a dial with [code]steps[/code]), and the bodies go where their parts are: a rung on a great
## wheel that a switch turns, a drawbridge that carries who stands on it.
##
## It goes on while the player is in a room next door ([member MDSWorldGame.stream_rooms]). Nothing
## moves in the editor.

const GROUP := &"mds25d_clip_bodies"

## The clip of the room's 3D scene that moves them.
@export var clip := "Traps"
## The bodies follow the clip as the room's own animations play it ([code]scene_3d_animations[/code]),
## instead of playing it themselves. [member speed], [member speeds] and [member parts] do nothing then.
@export var follow := false
## How fast it plays (1 as made), platforms and hazards alike.
@export_range(0.0, 4.0, 0.05, "or_greater") var speed := 1.0
## Speeds of single parts, by name ([code]*[/code] for any ending), times [member speed]:
## [code]{"Saw1": 2.0, "Crusher*": 0.5}[/code]. A name of its own wins over one with a [code]*[/code].
@export var speeds: Dictionary = {}
## Settings of single parts, by name ([code]*[/code] for any ending; a name of its own wins):
## [code]{"Mover1": {"speed": 0.5, "reverse": true, "offset": 1.5}, "Lift*": {"flag": "lift_lever"}}[/code].
## Keys: [constant PART_KEYS].
@export var parts: Dictionary = {}

## The settings a part can have, with their defaults.
const PART_KEYS := {"speed": 1.0, "reverse": false, "offset": 0.0, "flag": "", "flag_inverted": false, "paused": false}
## Names of the [MDSHazard]s that pop up ([code]*[/code] for any ending).
@export var pop_up: PackedStringArray = ["Spikes*"]
## How close (px) a pop-up hazard's part must be to its place to hurt.
@export_range(0.0, 256.0, 1.0, "or_greater") var pop_reach := 14.0
## Hides the 2D drawing while the 3D shows.
@export var hide_2d := true

## Seconds into the clip.
var time := 0.0
var _clip: Animation
var _tracks := {} ## 2D node -> its part's position track
var _popping := {} ## MDSHazard -> true
var _in_place := {} ## pop-up MDSHazard -> its part's position (3D, local) when furthest in
var _parts := {} ## MDSHazard -> its part in the 3D scene shown
var _own := {} ## hazard or part with a speed of its own -> its own seconds into the clip (a hazard stands still while off)
var _part_tracks := {} ## node with its own seconds -> [[track, path under its part]] (position, rotation, scale)
## Hazard looks whose part is hidden while they are off.
const DARK_WHEN_OFF := [MDSHazard.Look.LASER, MDSHazard.Look.FLAME, MDSHazard.Look.ELECTRIC]
var _view: MDS25DView
var _ppm := MDS25DSpace.DEFAULT_PPM
var _kit: MDSGameplay

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	# A room next door is inert, but in view.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = -10 # before the player moves
	var game := MDSWorldGame.instance
	var id := _room_id()
	if not game or id.is_empty():
		return
	_find_view()
	var path := str(game.world.get_room_value(id, MDS25DView.ROOM_SCENE_KEY, ""))
	_clip = read_clip(path, clip)
	if not _clip:
		push_warning("MDS25DClipBodies: the 3D scene of room %s (%s) has no clip \"%s\"; what is under %s stays still." % [id, path, clip, name])
		return
	for t in _clip.get_track_count():
		if _clip.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		var part := _clip.track_get_path(t)
		if part.get_name_count() == 0:
			continue
		var n := get_node_or_null(NodePath(part.get_name(part.get_name_count() - 1))) as Node2D
		if n:
			_tracks[n] = t
			if n is MDSHazard and _pops_up(n.name):
				_popping[n] = true
				_in_place[n] = _furthest_in(n, t)
			if not follow and (n is MDSHazard or _has_own(String(n.name))):
				_own[n] = fposmod(time + float(part_settings(String(n.name)).offset), _clip.length)
	for n: Node2D in _own:
		_part_tracks[n] = _tracks_of(String(n.name))
	_move()

func _physics_process(delta: float) -> void:
	if _clip and follow:
		var played := _view.animations(_room_id()) if _find_view() else null
		if played:
			time = played.position(clip)
		_move()
	elif _clip:
		time = fposmod(time + delta * speed, _clip.length)
		for n: Node in _own:
			if is_instance_valid(n) and not _still(n):
				_own[n] = fposmod(_own[n] + delta * speed_of(n), _clip.length)
		_move()

func _process(_delta: float) -> void:
	if not _clip or not _find_view():
		return
	var shown := _view.animations(_room_id())
	if not shown:
		return
	if hide_2d:
		visible = false
	if follow:
		return
	if shown.is_playing(clip):
		shown.pause(clip)
	shown.seek(clip, time)
	_show_hazards(shown)

## Shows each part with seconds of its own at them, a pop-up hazard held in while off, a laser,
## fire jet or electric fence hidden while off.
func _show_hazards(shown: MDS25DSceneAnimations) -> void:
	for n: Node in _part_tracks:
		if not is_instance_valid(n):
			continue
		var part := _part_of(n, shown)
		if not part:
			continue
		var h := n as MDSHazard
		if _popping.has(n) and not h.is_on():
			part.position = _in_place[n]
		elif not is_equal_approx(_own[n], time):
			_pose(part, _part_tracks[n], _own[n])
		if h and h.look in DARK_WHEN_OFF:
			part.visible = h.is_out()

## How fast [param n]'s part goes: [member speed] times its own ([member speeds]).
## How fast [param n]'s part goes through the clip, in seconds a second: [member speed] times its
## own; below 0 when it goes in [code]reverse[/code].
func speed_of(n: Node) -> float:
	var st := part_settings(String(n.name))
	return speed * maxf(float(st.speed), 0.0) * (-1.0 if st.reverse else 1.0)

## The settings of the part named [param part_name]: [constant PART_KEYS], from [member parts] and
## [member speeds].
func part_settings(part_name: String) -> Dictionary:
	var out := PART_KEYS.duplicate()
	var own: Variant = _named(speeds, part_name)
	if own != null:
		out.speed = float(own)
	var more: Variant = _named(parts, part_name)
	if more is Dictionary:
		for k: String in PART_KEYS:
			if (more as Dictionary).has(k):
				out[k] = more[k]
	return out

## Changes the settings of the part named [param part_name] (some of [constant PART_KEYS]), now and
## from now on: [code]set_part("Mover1", {"reverse": true})[/code], [code]{"paused": true}[/code].
func set_part(part_name: String, settings: Dictionary) -> void:
	var had: Dictionary = (parts.get(part_name, {}) as Dictionary).duplicate() if parts.get(part_name) is Dictionary else {}
	had.merge(settings, true)
	parts[part_name] = had
	if not _clip:
		return
	for n: Node2D in _tracks:
		if is_instance_valid(n) and String(n.name) == part_name and not _own.has(n):
			_own[n] = time
			_part_tracks[n] = _tracks_of(part_name)

static func _named(d: Dictionary, part_name: String) -> Variant:
	if d.has(part_name):
		return d[part_name]
	for k: Variant in d:
		if part_name.match(str(k)):
			return d[k]
	return null

func _has_own(part_name: String) -> bool:
	return part_settings(part_name) != PART_KEYS

## Whether [param n] stands still now: a hazard switched off, a part paused or waiting for its flag.
func _still(n: Node) -> bool:
	if n is MDSHazard and not (n as MDSHazard).is_on():
		return true
	if not _own.has(n):
		return false
	var st := part_settings(String(n.name))
	if st.paused:
		return true
	var flag := str(st.flag).strip_edges()
	if not flag.is_empty():
		if not _kit or not is_instance_valid(_kit):
			_kit = MDSGameplay.find_from(self)
		var on := MDSGameplay.truthy(_kit.get_flag(flag)) if _kit else false
		return on == bool(st.flag_inverted)
	return false

## The part of [param h] in the 3D scene shown, or null.
func _part_of(h: Node, shown: MDS25DSceneAnimations) -> Node3D:
	var found: Variant = _parts.get(h)
	if not is_instance_valid(found) or not shown.root or not shown.root.is_ancestor_of(found):
		found = shown.root.find_child(String(h.name), true, false) as Node3D if shown.root else null
		_parts[h] = found
	return found as Node3D

## Puts [param part] and the parts under it as the clip has them at [param at] seconds.
func _pose(part: Node3D, tracks: Array, at: float) -> void:
	for pair: Array in tracks:
		var n := part if String(pair[1]).is_empty() else part.get_node_or_null(NodePath(pair[1])) as Node3D
		if not n:
			continue
		var t: int = pair[0]
		match _clip.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				n.position = _clip.position_track_interpolate(t, at)
			Animation.TYPE_ROTATION_3D:
				n.quaternion = _clip.rotation_track_interpolate(t, at)
			Animation.TYPE_SCALE_3D:
				n.scale = _clip.scale_track_interpolate(t, at)

## The clip's position, rotation and scale tracks of the part named [param part_name] and the parts
## under it: [[track, path under the part]].
func _tracks_of(part_name: String) -> Array:
	var out: Array = []
	for t in _clip.get_track_count():
		if not _clip.track_get_type(t) in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var path := _clip.track_get_path(t)
		for i in path.get_name_count():
			if String(path.get_name(i)) == part_name:
				var rest := PackedStringArray()
				for k in range(i + 1, path.get_name_count()):
					rest.append(String(path.get_name(k)))
				out.append([t, "/".join(rest)])
				break
	return out

## Seconds into the clip [param n]'s part is at: its own (a hazard, or a part with its own speed), else the clip's.
func time_of(n: Node2D) -> float:
	return _own.get(n, time)

## Whether [param n] (a pop-up hazard) is held in now because it is switched off.
func is_held_in(n: MDSHazard) -> bool:
	return _popping.has(n) and not n.is_on()

## The position (3D, local) along track [param t] of [param n]'s part furthest from where it is out.
func _furthest_in(n: Node2D, t: int) -> Vector3:
	var best := _clip.position_track_interpolate(t, 0.0)
	var far := -1.0
	for i in 65:
		var at := _clip.position_track_interpolate(t, _clip.length * i / 64.0)
		var d := (Vector2(at.x, -at.y) * _ppm - position).distance_to(n.position)
		if d > far:
			far = d
			best = at
	return best

## Where (px, in the room) the part of [param n] is [param ahead] seconds from now.
func place_of(n: Node2D, ahead := 0.0) -> Vector2:
	if not _clip or not _tracks.has(n):
		return n.position
	var at := _clip.position_track_interpolate(_tracks[n], clampf(time, 0.0, _clip.length) if follow else fposmod(time_of(n) + (0.0 if _still(n) else ahead * speed_of(n)), _clip.length))
	return Vector2(at.x, -at.y) * _ppm - position

func _move() -> void:
	for n: Node2D in _tracks:
		if not is_instance_valid(n):
			continue
		var to := place_of(n)
		if not _popping.has(n):
			n.position = to
		else:
			(n as MDSHazard).set_out(to.distance_to(n.position) <= pop_reach)

func _pops_up(n: String) -> bool:
	for p in pop_up:
		if n.match(p):
			return true
	return false

func _find_view() -> MDS25DView:
	if not _view or not is_instance_valid(_view):
		_view = MDS25DView.find(get_tree())
		if _view:
			_ppm = _view.pixels_per_metre
	return _view

## The room it is in, whether the player is there or only near.
func _room_id() -> String:
	var game := MDSWorldGame.instance
	if not game or not game.world or not owner:
		return ""
	if game.room_node == owner:
		return game.current_room
	for id: String in game.streamed:
		if game.streamed[id] == owner:
			return id
	# Not placed yet (the room is just loading).
	for id in game.world.get_room_ids():
		if game.world.get_scene_path(id) == owner.scene_file_path:
			return id
	return ""

## Clip [param p_clip] of the 3D scene at [param path], read without making the scene; null when it has none.
static func read_clip(path: String, p_clip: String) -> Animation:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if not scene:
		return null
	var state := scene.get_state()
	for i in state.get_node_count():
		for k in state.get_node_property_count(i):
			var v: Variant = state.get_node_property_value(i, k)
			for lib: Variant in ((v as Dictionary).values() if v is Dictionary else [v]):
				if lib is AnimationLibrary and (lib as AnimationLibrary).has_animation(p_clip):
					return (lib as AnimationLibrary).get_animation(p_clip)
	return null
