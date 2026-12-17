@tool
@icon("res://addons/MDS25D/icons/mds25d_view.svg")
class_name MDS25DView
extends Node
## Shows an MDS game in 2.5D: the 2D game runs as it always does (movement, collision, combat,
## rooms, gates, the room camera), and a 3D world is drawn under it, seen through a perspective
## camera that follows the 2D camera exactly ([MDS25DCamera]).
##
## Add it to the game scene, under the [MDSWorldGame] (or turn on [b]2.5D view[/b] in the world's
## settings: [code]view_25d[/code], and the MDS 2.5D add-on adds one). For every room it shows:
## - the room's own 3D scene, when the world names one ([code]scene_3d[/code] on the room), placed
##   where the room is, with its origin on the room's origin and z = 0 on the play plane;
## - otherwise the room built in 3D from its 2D collision ([MDS25DRoomBuilder], [member room_style]).
## The flat ground, the 2D backgrounds and MDS's drawn 2.5D are hidden while the 3D shows (the
## physics stays). Characters get a 3D look from an [MDS25DModel] under them; with
## [member auto_models] the player and enemies get the built-in figure until they have one.
##
## With MDS-SRP running ([MDSPipeline]), the 3D world is drawn inside the pipeline's world layer, so
## the Look's glow, fog, light shafts and colour grading cover the 3D rooms too.

const GROUP := &"mds25d_view"
## The world setting that turns the view on, and those that tune it.
const SETTING := "view_25d"
const SETTING_ANGLE := "view_25d_angle"
const SETTING_PPM := "view_25d_ppm"
## The room key naming a room's 3D scene.
const ROOM_SCENE_KEY := "scene_3d"

## The game shown. Empty: the parent, else the running [MDSWorldGame].
@export var game: MDSWorldGame
## Pixels in one metre: how big the 2D world is in 3D. 64 makes a 64 px tile one metre.
@export var pixels_per_metre := MDS25DSpace.DEFAULT_PPM
## The camera's perspective, top to bottom (degrees): small is flat, large is deep.
@export_range(5.0, 100.0, 0.5) var view_angle := 30.0
## How rooms without a 3D scene are built.
@export var room_style: MDS25DRoomStyle
## Hide the room's flat ground (it still collides).
@export var hide_2d_ground := true
## Hide the 2D backgrounds (parallax, animated backgrounds, backdrops): they would be drawn over the
## 3D world. They come back as layers in depth in a later version of MDS 2.5D.
@export var hide_2d_backgrounds := true
## Bodies in these groups get an [MDS25DModel] (the built-in figure) if they have none.
@export var auto_models: PackedStringArray = ["player", "enemy"]
@export_group("Light")
## A sun with shadows. Off: light the 3D world yourself.
@export var sun := true
@export var sun_color := Color(1.0, 0.95, 0.85)
@export_range(0.0, 8.0, 0.05) var sun_energy := 1.1
## Where the sun shines from: degrees down from level, and degrees from straight behind the camera
## toward the right.
@export var sun_angles := Vector2(50.0, -35.0)
## The world's look (sky, ambient light, fog, glow). Empty: a plain one, unless the scene already
## has a WorldEnvironment.
@export var environment: Environment

## The 3D root everything 3D hangs under.
var root3d: Node3D
## The camera of the screen.
var camera: MDS25DCamera
## The rooms shown: room id -> their Node3D.
var rooms: Dictionary = {}
var _pipeline: MDSPipeline
var _pipe_cameras: Dictionary = {} ## layer name -> MDS25DCamera
var _hidden: Array = [] ## [CanvasItem, what it was]
var _sun: DirectionalLight3D
var _env: WorldEnvironment
var _room_nodes: Dictionary = {} ## room id -> the 2D room node it was built from

## The view of [param tree], or null.
static func find(tree: SceneTree) -> MDS25DView:
	return tree.get_first_node_in_group(GROUP) as MDS25DView if tree else null

func _enter_tree() -> void:
	add_to_group(GROUP)

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not game:
		game = get_parent() as MDSWorldGame
	if not game:
		game = MDSWorldGame.instance
	if not room_style:
		room_style = MDS25DRoomStyle.new()
	if game:
		_read_settings()
		if hide_2d_backgrounds:
			# Set before the first room is dressed (the game starts deferred).
			game.room_parallax = false
			game.room_background = false
			game.depth_25d = 2
		game.room_loaded.connect(_on_room_loaded)
		game.room_streamed.connect(_on_room_streamed)
	root3d = Node3D.new()
	root3d.name = "World3D"
	add_child(root3d)
	camera = MDS25DCamera.new()
	camera.name = "Camera3D"
	_tune(camera)
	add_child(camera)
	camera.make_current()
	_make_light()
	get_tree().node_added.connect(_on_node_added)
	for g in auto_models:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node2D:
				_give_model.call_deferred(n)
	if game and game.room_node and not game.current_room.is_empty():
		_on_room_loaded(game.current_room)

func _read_settings() -> void:
	if not game.world:
		return
	var a: Variant = game.world.get_setting(SETTING_ANGLE, null)
	if a != null and float(a) > 0.0:
		view_angle = float(a)
	var p: Variant = game.world.get_setting(SETTING_PPM, null)
	if p != null and float(p) > 0.0:
		pixels_per_metre = float(p)

func _tune(c: MDS25DCamera) -> void:
	c.pixels_per_metre = pixels_per_metre
	c.view_angle = view_angle

func _make_light() -> void:
	if sun:
		_sun = DirectionalLight3D.new()
		_sun.name = "Sun"
		_sun.light_color = sun_color
		_sun.light_energy = sun_energy
		_sun.shadow_enabled = true
		_sun.directional_shadow_max_distance = 120.0
		_sun.rotation_degrees = Vector3(-sun_angles.x, sun_angles.y, 0.0)
		root3d.add_child(_sun)
	var has_env := not get_tree().root.find_children("*", "WorldEnvironment", true, false).is_empty()
	if environment or not has_env:
		_env = WorldEnvironment.new()
		_env.name = "Environment"
		_env.environment = environment if environment else default_environment()
		root3d.add_child(_env)

## The plain look used when none is given: a dark sky color, soft ambient light.
static func default_environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#10141c")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8090b0")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return e

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_follow_pipeline()

# --- Rooms --------------------------------------------------------------------------------------

func _on_room_loaded(id: String) -> void:
	_show_room(id, game.room_node)
	# Rooms no longer loaded (left behind, unstreamed) go.
	for other: String in rooms.keys():
		var n: Node = _room_nodes.get(other)
		if other != id and (not is_instance_valid(n) or not n.is_inside_tree()):
			remove_room(other)

func _on_room_streamed(id: String) -> void:
	_show_room(id, game.streamed.get(id))

## Shows room [param id] (its 2D node [param room]) in 3D, again if it was shown.
func _show_room(id: String, room: Node2D) -> void:
	if not room:
		return
	if rooms.has(id) and _room_nodes.get(id) == room:
		return
	remove_room(id)
	var built := build_room(id, room)
	if not built:
		return
	rooms[id] = built
	_room_nodes[id] = room
	root3d.add_child(built)
	if hide_2d_ground:
		_hide_ground(room)
	if not room.tree_exiting.is_connected(_on_room_gone):
		room.tree_exiting.connect(_on_room_gone.bind(id, room))

func _on_room_gone(id: String, room: Node2D) -> void:
	if _room_nodes.get(id) == room:
		remove_room(id)

## The 3D of room [param id]: the world's 3D scene for it, else the room built from its collision.
func build_room(id: String, room: Node2D) -> Node3D:
	var path := ""
	if game and game.world:
		path = str(game.world.get_room_value(id, ROOM_SCENE_KEY, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var scene := load(path) as PackedScene
		var inst := scene.instantiate() if scene else null
		if inst is Node3D:
			var n3 := inst as Node3D
			n3.position = MDS25DSpace.to_3d(room.global_position, pixels_per_metre)
			n3.name = "Room3D_%s" % id
			return n3
		if inst:
			inst.free()
		push_warning("MDS25DView: %s of room %s is not a 3D scene; the room is built from its collision." % [path, id])
	var bounds := game.world.get_room_bounds(id) if game and game.world else Rect2()
	var built := MDS25DRoomBuilder.build(room, room_style, pixels_per_metre, bounds)
	built.name = "Room3D_%s" % id
	return built

func remove_room(id: String) -> void:
	var n: Node3D = rooms.get(id)
	if n and is_instance_valid(n):
		n.queue_free()
	rooms.erase(id)
	_room_nodes.erase(id)

func _hide_ground(room: Node) -> void:
	_hidden = _hidden.filter(func(h: Array) -> bool: return is_instance_valid(h[0]))
	for n in room.find_children("*", "", true, false):
		var hide := false
		if n is MDSFreeform:
			hide = (n as MDSFreeform).is_collider()
		elif n is TileMapLayer:
			hide = (n as TileMapLayer).collision_enabled
		if hide:
			# Not visible = false: a hidden freeform or tile layer would stop colliding.
			# A freeform draws through internal children, so it fades as a whole.
			var ci := n as CanvasItem
			var whole := n is MDSFreeform
			_hidden.append([ci, ci.modulate if whole else ci.self_modulate, whole])
			if whole:
				ci.modulate = Color(1, 1, 1, 0)
			else:
				ci.self_modulate = Color(1, 1, 1, 0)

## Shows the 2D ground again (for comparisons and tests).
func show_2d_ground() -> void:
	for h in _hidden:
		if is_instance_valid(h[0]):
			if h[2]:
				(h[0] as CanvasItem).modulate = h[1]
			else:
				(h[0] as CanvasItem).self_modulate = h[1]
	_hidden.clear()

# --- Characters -----------------------------------------------------------------------------------

func _on_node_added(n: Node) -> void:
	if auto_models.is_empty() or not n is Node2D:
		return
	# Bodies join their group in _ready, after they enter the tree.
	_maybe_give_model.call_deferred(n)

func _maybe_give_model(n: Node) -> void:
	if not is_instance_valid(n):
		return
	for g in auto_models:
		if n.is_in_group(g):
			_give_model(n)
			return

func _give_model(n: Node2D) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	for c in n.get_children():
		if c is MDS25DModel:
			return
	var m := MDS25DModel.new()
	m.name = "Model25D"
	if n.is_in_group(&"enemy"):
		m.color = Color("#b8403a")
		m.limb_color = Color("#5a1f1c")
	n.add_child(m)

# --- MDS-SRP --------------------------------------------------------------------------------------

## With a pipeline running, its world layer draws the 3D world and its emissive layer the glowing
## 3D (see [MDS25DGlow]); the screen itself then draws no 3D.
func _follow_pipeline() -> void:
	var p := MDSPipeline.get_active(get_tree())
	if p != _pipeline:
		if _pipeline and is_instance_valid(_pipeline) and _pipeline.layers_rebuilt.is_connected(_place_pipeline_cameras):
			_pipeline.layers_rebuilt.disconnect(_place_pipeline_cameras)
		_pipeline = p
		if _pipeline:
			_pipeline.layers_3d = PackedStringArray(["world", "emissive"])
			_pipeline.layers_rebuilt.connect(_place_pipeline_cameras)
		_place_pipeline_cameras()
	elif _pipeline:
		# A Look can turn the pipeline off (no layers): the screen draws 3D again.
		var on := _pipeline.is_running() and _pipeline.get_layer_viewport(&"world") != null
		if get_viewport().disable_3d != on:
			get_viewport().disable_3d = on

func _place_pipeline_cameras() -> void:
	for layer_name: StringName in _pipe_cameras:
		var c: Node = _pipe_cameras[layer_name]
		if is_instance_valid(c) and (not _pipeline or c.get_viewport() != _pipeline.get_layer_viewport(layer_name)):
			c.queue_free()
	var keep := {}
	for layer_name: StringName in [&"world", &"emissive"]:
		var vp: SubViewport = _pipeline.get_layer_viewport(layer_name) if _pipeline else null
		if not vp:
			continue
		var c: MDS25DCamera = _pipe_cameras.get(layer_name)
		if not c or not is_instance_valid(c) or c.get_viewport() != vp:
			c = MDS25DCamera.new()
			c.name = "MDS25DCamera_%s" % layer_name
			_tune(c)
			if layer_name == &"emissive":
				c.cull_mask = MDS25DGlow.LAYER
				var e := Environment.new()
				e.background_mode = Environment.BG_CLEAR_COLOR
				e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
				c.environment = e
			vp.add_child(c)
			c.make_current()
		keep[layer_name] = c
	_pipe_cameras = keep
	var on := _pipeline != null and _pipeline.get_layer_viewport(&"world") != null
	get_viewport().disable_3d = on

## The camera drawing 3D into render layer [param layer_name] of the pipeline, or null.
func get_pipeline_camera(layer_name: StringName) -> MDS25DCamera:
	return _pipe_cameras.get(layer_name)

func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	if get_viewport():
		get_viewport().disable_3d = false
	show_2d_ground()
