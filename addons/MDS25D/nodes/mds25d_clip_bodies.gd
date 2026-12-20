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
## standing on them while they are in never counts as on safe ground.
##
## It goes on while the player is in a room next door ([member MDSWorldGame.stream_rooms]). Nothing
## moves in the editor.

const GROUP := &"mds25d_clip_bodies"

## The clip of the room's 3D scene that moves them.
@export var clip := "Traps"
## How fast it plays (1 as made), platforms and hazards alike.
@export_range(0.0, 4.0, 0.05, "or_greater") var speed := 1.0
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
var _view: MDS25DView
var _ppm := MDS25DSpace.DEFAULT_PPM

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
	_move()

func _physics_process(delta: float) -> void:
	if _clip:
		time = fposmod(time + delta * speed, _clip.length)
		_move()

func _process(_delta: float) -> void:
	if not _clip or not _find_view():
		return
	var shown := _view.animations(_room_id())
	if not shown:
		return
	if hide_2d:
		visible = false
	if shown.is_playing(clip):
		shown.pause(clip)
	shown.seek(clip, time)

## Where (px, in the room) the part of [param n] is [param ahead] seconds from now.
func place_of(n: Node2D, ahead := 0.0) -> Vector2:
	if not _clip or not _tracks.has(n):
		return n.position
	var at := _clip.position_track_interpolate(_tracks[n], fposmod(time + ahead * speed, _clip.length))
	return Vector2(at.x, -at.y) * _ppm - position

func _move() -> void:
	for n: Node2D in _tracks:
		if not is_instance_valid(n):
			continue
		var to := place_of(n)
		if not _popping.has(n):
			n.position = to
		elif (n as MDSHazard).hitbox:
			(n as MDSHazard).hitbox.active = to.distance_to(n.position) <= pop_reach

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
