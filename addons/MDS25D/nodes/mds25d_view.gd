@tool
@icon("res://addons/MDS25D/icons/mds25d_view.svg")
class_name MDS25DView
extends Node
## Shows an MDS game in 2.5D: the 2D game runs as it always does (movement, collision, combat,
## rooms, gates, the room camera), and a 3D world is drawn under it, seen through a camera that
## follows the 2D camera exactly ([MDS25DCamera]): in perspective, or orthographic with a tilt
## ([member projection], [member tilt]).
##
## Add it to the game scene, under the [MDSWorldGame] (or turn on [b]2.5D view[/b] in the world's
## settings: [code]view_25d[/code], and the MDS 2.5D add-on adds one). For every room it shows:
## - the room's own 3D scene, when the world names one ([code]scene_3d[/code] on the room), placed
##   where the room is, with its origin on the room's origin and z = 0 on the play plane;
## - otherwise the room built in 3D from its 2D collision ([MDS25DRoomBuilder], [member room_style]).
## The flat ground, the 2D backgrounds and MDS's drawn 2.5D are hidden while the 3D shows (the
## physics stays). Characters get a 3D look from an [MDS25DModel] under them; with
## [member auto_models] the player, enemies and bosses get a built-in one until they have one.
## Pickups, doors, switches, benches and the like get an [MDS25DObject] ([member auto_objects]),
## [MDS25DProp]s in a room are shown in 3D, MDS's 2D lights light the 3D too ([member lights_3d]),
## hit particles and dust fly in 3D ([member effects_3d]), MDS's water and waterfalls stand in 3D
## ([member water_3d]), machine props turn ([member MDS25DProp.spin]), the animations made in a room's
## own 3D scene play ([member room_animations], [method animations]), and a room's [MDS25DPath]
## bends its play plane in 3D. [member art_style] gives it all one look (toon bands and an outline).
##
## With MDS-SRP running ([MDSPipeline]), the 3D world is drawn inside the pipeline's world layer, so
## the Look's glow, fog, light shafts and colour grading cover the 3D rooms too.

const GROUP := &"mds25d_view"
## The world setting that turns the view on, and those that tune it.
const SETTING := "view_25d"
const SETTING_ANGLE := "view_25d_angle"
const SETTING_PPM := "view_25d_ppm"
const SETTING_PROJECTION := "view_25d_projection"
const SETTING_TILT := "view_25d_tilt"
## The room key naming a room's 3D scene.
const ROOM_SCENE_KEY := "scene_3d"
## The room key saying how its 3D scene's own animations play ([MDS25DSceneAnimations]):
## {play, speed, clips: {clip: {play, loop, speed, flag}}}.
const ROOM_ANIM_KEY := "scene_3d_animations"

## The game shown. Empty: the parent, else the running [MDSWorldGame].
@export var game: MDSWorldGame
## Pixels in one metre: how big the 2D world is in 3D. 64 makes a 64 px tile one metre.
@export var pixels_per_metre := MDS25DSpace.DEFAULT_PPM
enum ViewProjection { PERSPECTIVE, ORTHOGRAPHIC }
## PERSPECTIVE: things behind the play plane move slower as the view scrolls ([member view_angle]).
## ORTHOGRAPHIC: no perspective; everything moves together, and [member tilt] shows the tops.
@export var projection: ViewProjection = ViewProjection.PERSPECTIVE
## The camera's perspective, top to bottom (degrees): small is flat, large is deep.
@export_range(5.0, 100.0, 0.5) var view_angle := 30.0
## With ORTHOGRAPHIC: how far the camera looks down (degrees; 0 straight on). The 3D world is
## stretched up to match ([MDS25DMapping]), so the play plane still lines up with the 2D game.
@export_range(0.0, 60.0, 0.5) var tilt := 0.0
## One look for all the 3D: toon bands of light and an outline. Empty: Godot's own shading.
@export var art_style: MDS25DArtStyle
## How rooms without a 3D scene are built.
@export var room_style: MDS25DRoomStyle
## Hide the room's flat ground (it still collides).
@export var hide_2d_ground := true
## Hide the 2D backgrounds (parallax, animated backgrounds, backdrops): they would be drawn over the
## 3D world. They come back as layers in depth in a later version of MDS 2.5D.
@export var hide_2d_backgrounds := true
## Bodies in these groups get an [MDS25DModel] (the built-in figure) if they have none.
@export var auto_models: PackedStringArray = ["player", "enemy", "boss"]
## 3D scenes for enemies and bosses: a class name ("MDSBoss"), a group, a script path or a node
## name -> a PackedScene (or its path). The first that fits wins; others get the built-in creature.
@export var enemy_models: Dictionary = {}
## Gameplay objects ([MDS25DObject]) get a 3D look by themselves.
@export var auto_objects := true
## 3D scenes for objects: a kind ([constant MDS25DObject.KINDS]), a class name or a script path ->
## a PackedScene (or its path).
@export var object_models: Dictionary = {}
## Things further than this from the camera are not drawn (m; 0: everything is drawn).
@export_range(0.0, 1000.0, 1.0) var draw_distance := 0.0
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
## MDS's 2D lights ([MDSLight]) light the 3D world too ([MDS25DLights]).
@export var lights_3d := true
## How far in front of the play plane the 3D lights stand (m).
@export_range(0.0, 10.0, 0.05) var light_depth := 1.2
## How strong the 3D lights are, compared with the 2D ones.
@export_range(0.0, 16.0, 0.05) var light_energy_scale := 1.5
@export_group("Effects")
## Hit particles fly in 3D, and the player throws up dust ([MDS25DEffects]).
@export var effects_3d := true
@export_group("Water")
## MDS's 2D water ([MDSWater], [MDSWaterfall], [MDSHotWaterfall]) stands in 3D too
## ([MDS25DWater]); its 2D drawing hides while the 3D shows (swimming and pushes still work).
@export var water_3d := true
## How far a pool reaches behind the play plane (m; below 0: the room style's
## [member MDS25DRoomStyle.depth_back]).
@export_range(-1.0, 30.0, 0.05) var water_depth_back := -1.0
## How far a pool reaches in front of the play plane (m; below 0: the room style's
## [member MDS25DRoomStyle.depth_front]).
@export_range(-1.0, 10.0, 0.05) var water_depth_front := -1.0
## How far a waterfall stands from the play plane (m; - behind). A fall set to BACKGROUND or
## FOREGROUND, or with the metadata [code]mds25d_depth[/code], stands where that says.
@export_range(-30.0, 10.0, 0.05) var waterfall_depth := -0.4
@export_group("Animations")
## Plays the animations made in a room's own 3D scene (a .glb's clips from Blender: a turning wheel,
## swaying plants) as the room loads, as its [constant ROOM_ANIM_KEY] value says, and those in
## props' scenes. Off: they stand still until game code plays them ([method animations]).
@export var room_animations := true
## How fast every room's animations and turning props play (1 as made, 0.5 half speed).
@export_range(0.0, 4.0, 0.05, "or_greater") var animation_speed := 1.0:
	set(v):
		animation_speed = maxf(v, 0.0)
		for id: String in rooms:
			var a := animations(id)
			if a:
				a.view_speed = animation_speed
## Holds every room's animations and turning props where they are.
@export var animations_paused := false:
	set(v):
		animations_paused = v
		for id: String in rooms:
			var a := animations(id)
			if a:
				a.paused = v

## The 3D root everything 3D hangs under.
var root3d: Node3D
## The camera of the screen.
var camera: MDS25DCamera
## The rooms shown: room id -> their Node3D.
var rooms: Dictionary = {}
## Where the 2D world is drawn in 3D (the tilt's stretch, the current room's depth path).
var mapping := MDS25DMapping.new()
## The 3D lights made from MDS lights, and the 3D effects.
var lights: MDS25DLights
var effects: MDS25DEffects
var _time := 0.0
var _player: Node2D
var _settings_read := false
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
		if game.world:
			_settings_read = true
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
	_update_mapping()
	_make_light()
	lights = MDS25DLights.new()
	lights.depth = light_depth
	lights.energy_scale = light_energy_scale
	lights.draw_distance = draw_distance
	effects = MDS25DEffects.new(self, root3d)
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
	var pr: Variant = game.world.get_setting(SETTING_PROJECTION, null)
	if pr != null:
		projection = ViewProjection.ORTHOGRAPHIC if str(pr).to_lower().begins_with("orth") or str(pr) == "1" else ViewProjection.PERSPECTIVE
	var t: Variant = game.world.get_setting(SETTING_TILT, null)
	if t != null:
		tilt = clampf(float(t), 0.0, 60.0)

func _update_mapping() -> void:
	mapping.ppm = pixels_per_metre
	mapping.tilt = tilt if projection == ViewProjection.ORTHOGRAPHIC else 0.0

func _tune(c: MDS25DCamera) -> void:
	c.pixels_per_metre = pixels_per_metre
	c.view_angle = view_angle
	c.projection = Camera3D.PROJECTION_ORTHOGONAL if projection == ViewProjection.ORTHOGRAPHIC else Camera3D.PROJECTION_PERSPECTIVE
	c.tilt = tilt
	c.mapping = mapping

## Changes the projection and tilt while the game runs; rooms are built again to match.
func set_projection(p_projection: ViewProjection, p_tilt := -1.0) -> void:
	projection = p_projection
	if p_tilt >= 0.0:
		tilt = p_tilt
	var old := mapping.stretch()
	_update_mapping()
	for c: MDS25DCamera in [camera] + _pipe_cameras.values():
		if c and is_instance_valid(c):
			_tune(c)
	if not is_equal_approx(old, mapping.stretch()):
		rebuild_rooms()

## The 3D point the 2D point [param p] (px) is drawn at, [param depth] m in front of the play plane.
func to_world(p: Vector2, depth := 0.0) -> Vector3:
	return mapping.to_world(p, depth)

## The basis of a thing standing at 2D x [param x] (turned with a depth path, stretched with a tilt).
func basis_at(x: float) -> Basis:
	return mapping.basis_at(x)

## Every room shown, built again (after the mapping changed).
func rebuild_rooms() -> void:
	var shown := _room_nodes.duplicate()
	for id: String in shown:
		remove_room(id)
	for id: String in shown:
		var room: Node2D = shown[id]
		if is_instance_valid(room) and room.is_inside_tree():
			_show_room(id, room)

## The 3D scene [member enemy_models] gives [param body], or null.
func enemy_model_for(body: Node) -> PackedScene:
	return _model_in(enemy_models, body, "")

## The 3D scene [member object_models] gives [param obj] of kind [param kind], or null.
func object_model_for(obj: Node, kind: String) -> PackedScene:
	return _model_in(object_models, obj, kind)

static func _model_in(models: Dictionary, n: Node, kind: String) -> PackedScene:
	if models.is_empty() or not n:
		return null
	var keys: Array = []
	if not kind.is_empty():
		keys.append(kind)
	var sc := n.get_script() as Script
	while sc:
		if not sc.get_global_name().is_empty():
			keys.append(String(sc.get_global_name()))
		if not sc.resource_path.is_empty():
			keys.append(sc.resource_path)
		sc = sc.get_base_script()
	keys.append(String(n.name))
	for g in n.get_groups():
		keys.append(String(g))
	for k: String in keys:
		if models.has(k):
			var v: Variant = models[k]
			if v is String and ResourceLoader.exists(v):
				v = load(v)
			if v is PackedScene:
				return v
	return null

## Stops drawing everything under [param node] further than [param dist] m from the camera.
static func set_draw_distance(node: Node, dist: float) -> void:
	for c in node.find_children("*", "GeometryInstance3D", true, false):
		var g := c as GeometryInstance3D
		g.visibility_range_end = dist
		g.visibility_range_end_margin = dist * 0.1
		g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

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

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_follow_pipeline()
	_time += delta
	MDS25DShapes.spin_all(get_tree(), 0.0 if animations_paused else delta * animation_speed)
	if lights:
		lights.prune()
		lights.sync(self, _time)
	if effects and effects_3d:
		if not _player or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group(&"player") as Node2D
			if _player:
				effects.watch_player(_player)
		effects.tick(_player, delta)

# --- Rooms --------------------------------------------------------------------------------------

func _on_room_loaded(id: String) -> void:
	if not _settings_read and game.world:
		# The game reads its world after its children are ready.
		_settings_read = true
		_read_settings()
		_update_mapping()
		for c: MDS25DCamera in [camera] + _pipe_cameras.values():
			if c and is_instance_valid(c):
				_tune(c)
	# The current room's depth path bends the play plane; rooms already shown follow it.
	var before := mapping.bend_cuts()
	mapping.set_path(MDS25DPath.find_in(game.room_node))
	if mapping.bend_cuts() != before:
		for other: String in rooms.keys():
			if other != id:
				remove_room(other)
		remove_room(id)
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
	_add_props(room, built)
	if art_style:
		art_style.apply(built, true)
	if water_3d:
		_add_water(room, built)
	if draw_distance > 0.0:
		set_draw_distance(built, draw_distance)
	root3d.add_child(built)
	_animate(id, built)
	if hide_2d_ground:
		_hide_ground(room)
	if water_3d:
		_hide_water(room)
	if lights_3d and lights:
		lights.add_under(room, root3d)
	if auto_objects:
		for n in room.find_children("*", "", true, false):
			_give_object(n)
	if not room.tree_exiting.is_connected(_on_room_gone):
		room.tree_exiting.connect(_on_room_gone.bind(id, room))

## Gives room [param id]'s 3D [param built] its animations ([MDS25DSceneAnimations]).
func _animate(id: String, built: Node3D) -> MDS25DSceneAnimations:
	var cfg := animation_settings(id)
	if not room_animations:
		cfg["play"] = false
		var clips: Dictionary = (cfg.get("clips", {}) as Dictionary).duplicate(true) if cfg.get("clips") is Dictionary else {}
		for k: Variant in clips:
			if clips[k] is Dictionary:
				clips[k].erase("play")
		cfg["clips"] = clips
	var a := MDS25DSceneAnimations.attach(built, cfg, MDSGameplay.find(game) if game else null)
	if a:
		a.view_speed = animation_speed
		a.paused = animations_paused
	return a

## How room [param id]'s 3D scene animates: its [constant ROOM_ANIM_KEY] value ({} when unset).
func animation_settings(id: String) -> Dictionary:
	if not game or not game.world:
		return {}
	var v: Variant = game.world.get_room_value(id, ROOM_ANIM_KEY, {})
	return (v as Dictionary).duplicate(true) if v is Dictionary else {}

## The animations of room [param id]'s 3D (empty: the room the player is in), or null when nothing
## in it moves. [code]animations().play("GateOpen")[/code], [code].pause()[/code], [code].speed = 0.5[/code].
func animations(id := "") -> MDS25DSceneAnimations:
	if id.is_empty() and game:
		id = game.current_room
	var built: Node3D = rooms.get(id)
	return MDS25DSceneAnimations.of(built) if built and is_instance_valid(built) else null

## Plays clip [param clip] of room [param id]'s 3D scene (empty: the current room); false when it has none.
func play_animation(clip: StringName, id := "", from_start := false) -> bool:
	var a := animations(id)
	return a.play(clip, from_start) if a else false

## Stops clip [param clip] (empty: all) of room [param id]'s 3D scene (empty: the current room).
func stop_animation(clip: StringName = &"", id := "") -> void:
	var a := animations(id)
	if a:
		a.stop(clip)

func _on_room_gone(id: String, room: Node2D) -> void:
	if _room_nodes.get(id) == room:
		remove_room(id)

## The 3D of room [param id]: the world's 3D scene for it, else the room built from its collision.
func build_room(id: String, room: Node2D) -> Node3D:
	var path := ""
	if game and game.world:
		path = str(game.world.get_room_value(id, ROOM_SCENE_KEY, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var n3 := room_scene(path, room, mapping)
		if n3:
			n3.name = "Room3D_%s" % id
			return n3
		push_warning("MDS25DView: %s of room %s is not a 3D scene; the room is built from its collision." % [path, id])
	var bounds := game.world.get_room_bounds(id) if game and game.world else Rect2()
	var built := MDS25DRoomBuilder.build(room, room_style, pixels_per_metre, bounds, mapping)
	built.name = "Room3D_%s" % id
	return built

## The 3D scene at [param path] (a room's [constant ROOM_SCENE_KEY]) placed where [param room] is,
## drawn through [param map]: its origin on the room's origin, z = 0 on the play plane. Null when it
## can't be loaded or is not a 3D scene.
static func room_scene(path: String, room: Node2D, map: MDS25DMapping) -> Node3D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	var inst := scene.instantiate() if scene else null
	if not inst is Node3D:
		if inst:
			inst.free()
		return null
	var n3 := inst as Node3D
	var at := room.global_position if room.is_inside_tree() else room.position
	n3.position = map.to_world(at)
	n3.basis = map.basis_at(at.x)
	return n3

## The room's [MDS25DProp]s, in 3D under [param built].
func _add_props(room: Node, built: Node3D) -> int:
	var holder := make_props(room, mapping)
	if not holder:
		return 0
	# Rooms from a 3D scene are placed by their origin; props are in the world's frame.
	built.add_child(holder)
	holder.top_level = true
	return holder.get_child_count()

## The [MDS25DProp]s under [param room] in 3D, drawn through [param map] (null when there are none).
static func make_props(room: Node, map: MDS25DMapping) -> Node3D:
	var holder: Node3D
	for c in room.find_children("*", "Node2D", true, false):
		if not c is MDS25DProp or not (c as MDS25DProp).visible:
			continue
		var prop := c as MDS25DProp
		if not holder:
			holder = Node3D.new()
			holder.name = "Props"
		for copy: Dictionary in prop.placements():
			var made := prop.make_3d(map.ppm, copy)
			var at: Vector2 = copy.at
			var lean := MDS25DProp.lean_basis(float(copy.get("lean", 0.0)), float(copy.get("lean_side", 0.0)))
			made.transform = Transform3D(map.basis_at(at.x) * lean * Basis(Vector3.UP, deg_to_rad(float(copy.turn))) * made.basis, map.to_world(at, float(copy.depth)))
			holder.add_child(made)
	return holder

## The room's water in 3D under [param built] ([MDS25DWater]); how many pools and falls.
func _add_water(room: Node, built: Node3D) -> int:
	var back := water_depth_back if water_depth_back >= 0.0 else (room_style.depth_back if room_style else 3.0)
	var front := water_depth_front if water_depth_front >= 0.0 else (room_style.depth_front if room_style else 0.6)
	var holder := MDS25DWater.make(room, mapping, back, front, waterfall_depth)
	if not holder:
		return 0
	built.add_child(holder)
	holder.top_level = true
	return holder.get_child_count()

## Hides the drawing of the room's 2D water (it still works) while its 3D shows.
func _hide_water(room: Node) -> void:
	var already: Array = _hidden.map(func(h: Array) -> Object: return h[0])
	for w: Node in MDS25DWater.sources(room):
		var ci := w as CanvasItem
		if ci in already:
			continue
		_hidden.append([ci, ci.modulate, true])
		ci.modulate = Color(1, 1, 1, 0)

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
	if not n is Node2D:
		return
	if effects_3d and effects and n is MDSHitParticles:
		# Placed just after it is added.
		_burst_3d.call_deferred(n)
		return
	if lights_3d and lights and n is MDSLight:
		_add_light.call_deferred(n)
	if auto_objects and not MDS25DObject.kind_of(n).is_empty():
		_give_object.call_deferred(n)
	if not auto_models.is_empty():
		# Bodies join their group in _ready, after they enter the tree.
		_maybe_give_model.call_deferred(n)

func _burst_3d(p: Node) -> void:
	if is_instance_valid(p) and p.is_inside_tree():
		effects.from_2d(p as CPUParticles2D)

func _add_light(l: Node) -> void:
	if is_instance_valid(l) and l.is_inside_tree() and root3d:
		lights.add(l as MDSLight, root3d)

## Gives [param n] an [MDS25DObject] if it is an object and has none.
func _give_object(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or MDS25DObject.kind_of(n).is_empty():
		return
	for c in n.get_children():
		if c is MDS25DObject:
			return
	var o := MDS25DObject.new()
	o.name = "Object25D"
	n.add_child(o)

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
	if n.is_in_group(&"enemy") or n.is_in_group(&"boss"):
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
	if lights:
		lights.clear()
