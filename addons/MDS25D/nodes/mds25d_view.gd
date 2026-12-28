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
## own 3D scene play ([member room_animations], [method animations]), hazards show in 3D, an
## animated 3D background stands behind each room ([member background_3d]), the rooms next door are
## readied ahead so a room change doesn't stop ([member preload_rooms], [member transition_time]),
## and a room's [MDS25DPath] bends its play plane in 3D. An area that is a ring ([method
## MDSWorld.get_area_ring]) stands as one, seen from outside, with its [constant BACKDROP_KEY] behind
## and in the middle of it, and an area can be lit its own way ([MDS25DLook]). [member art_style] gives it all one look (toon bands and an outline).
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
## The value (on a room, its area, or the world's settings) naming a room's 3D background preset
## ("none", "auto", or one of [constant MDS25DBackground.PRESETS]).
const ROOM_BACKGROUND_KEY := "background_3d"
## The area's, or the room's, own light: see [MDS25DLook].
const LOOK_KEY := "look_3d"
## The room, area or world value naming an [MDS25DRoomStyle] of its own (a path), with its kit: a
## room's wins over its area's, that over the world's, and that over [member room_style].
const ROOM_STYLE_KEY := "room_style_3d"
## The value of a room that names the changes made by hand to the pieces of its kit (a path to an
## [MDS25DRoomEdits]).
const ROOM_EDITS_KEY := "pieces_3d"
## The area's 3D scene that stands behind all its rooms while the player is in one of them (the far side
## of a tower's hollow, mountains): [code]{"scene": "res://....glb", "at": [x, y], "depth": m,
## "animations": {...}, "shadows": false}[/code]. Its origin is at [code]at[/code] (px on the map;
## without it the area's upper left corner) on the play plane, or [code]depth[/code] m before (+) or
## behind it (-), turned as a room there is. [code]animations[/code] is as a room's
## ([constant ROOM_ANIM_KEY]).
const BACKDROP_KEY := "backdrop_3d"
## The color of an enemy's built-in 3D body when it gives none ([MDS25DCreature]).
const ENEMY_COLOR := Color("#b8403a")
## On a room's 3D that is its own scene (not built from its collision).
const SCENE_META := &"mds25d_scene"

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
## How rooms without a 3D scene are built. A room, its area or the world can have its own (the value
## [code]room_style_3d[/code]).
@export var room_style: MDS25DRoomStyle
## Hide the room's flat ground (it still collides).
@export var hide_2d_ground := true
## Hide the 2D backgrounds (parallax, animated backgrounds, backdrops): they would be drawn over the
## 3D world. The room's animated background comes back in 3D as the far sky of [member background_3d].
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
## The light and air of the game ([MDS25DAtmosphere]): sky, sun, haze, colours, what drifts by. A room,
## its area or the world can have its own (the value [code]atmosphere_25d[/code]), and one blends into
## the next as the player walks over. With one, [member environment] and the sun's settings above
## are not used.
@export var atmosphere: MDS25DAtmosphere
## Seconds one atmosphere takes to become the next.
@export_range(0.0, 30.0, 0.1) var atmosphere_time := 2.5
## MDS's 2D lights ([MDSLight]) light the 3D world too ([MDS25DLights]).
@export var lights_3d := true
## How far in front of the play plane the 3D lights stand (m).
@export_range(0.0, 10.0, 0.05) var light_depth := 1.2
## How strong the 3D lights are, compared with the 2D ones.
@export_range(0.0, 16.0, 0.05) var light_energy_scale := 1.5
@export_group("Effects")
## Hit particles fly in 3D, the player throws up dust, and ice or shock covers the model it hits
## ([MDS25DEffects]).
@export var effects_3d := true
## The places an attack warns of glow softly, with no hard edge, in place of MDS's plain shapes and
## areas ([method MDS25DEffects.zone_from_2d]).
@export var soft_zones := false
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
@export_group("Background")
## An animated 3D background behind every room ([MDS25DBackground]): the room's own animated
## background (its [code]background[/code], as MDS draws it in 2D) as a far sky, silhouette layers
## in the haze between (hills, trees, kelp, spires, crystals, pines, mushrooms, ruins) that sway and
## glow, light shafts, and particles in the air (leaves, bubbles, embers, snow, rain, spores).
@export var background_3d := true
## The preset: auto picks it from the room's 2D background ([method MDS25DBackground.preset_for_style];
## a room without one has none, and keeps its plain back wall).
## A room, its area or the world can set their own with the value [constant ROOM_BACKGROUND_KEY].
@export_enum("auto", "none", "hills", "forest", "water", "embers", "crystals", "snow", "storm", "spores", "ruins", "sky") var background_preset := "auto"
## Shows the room's 2D animated background as the far sky (off: a plain gradient sky).
@export var background_sky := true
## A room with a 3D background has no plain back wall ([member MDS25DRoomStyle.back_wall]), so the
## background shows behind it.
@export var background_replaces_wall := true
## How far behind the play plane the sky is (m).
@export_range(5.0, 300.0, 1.0) var background_depth := 40.0
@export_group("Room changes")
## Readies the 3D of the rooms the current room's gates lead to while the player is still here: a
## room's own 3D scene is loaded in the background and put in the 3D world unseen, so its shaders
## and textures are ready on the graphics card; going through the gate then shows the room at once,
## with no stop. (The game loads their 2D scenes ahead too: [member MDSWorldGame.preload_gate_rooms].)
## The built-in 3D bodies of their enemies ([MDS25DCreature]) are made ahead as well, one room a
## frame once the room change is over, and enemies alike share them.
@export var preload_rooms := true
## How long a room change takes (s), out and back in together: the fade to black and back, or a
## slide or blend of the camera. 0: the game's own ([member MDSRoomCamera.transition_time]).
@export_range(0.0, 2.0, 0.01) var transition_time := 0.2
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
var _watched: Node2D ## whose moves [member effects] shows
var _settings_read := false
var _pipeline: MDSPipeline
var _pipe_cameras: Dictionary = {} ## layer name -> MDS25DCamera
var _hidden: Array = [] ## [CanvasItem, what it was]
var _sun: DirectionalLight3D
var _light_base := {} ## the light without a look of an area's ([MDS25DLook], every key)
var _light_from := {}
var _light_to := {}
var _light := {} ## the light now
var _light_left := 0.0
var _on_ring := false
var _sun_turned := 0.0
var _backdrop: Node3D
var _backdrop_spec := {}
var _env: WorldEnvironment
## The wind where the player is (0 to 1), from the value [code]wind_25d[/code] of the place ([MDS25DWind]).
var wind := MDS25DWind.new()
## What stands far behind, while an atmosphere shows ([MDS25DDistance]).
var distance: MDS25DDistance
## The air round the camera, while an atmosphere shows ([MDS25DAir]).
var air: MDS25DAir
var _look_from: MDS25DAtmosphere
var _look_to: MDS25DAtmosphere
var _look: MDS25DAtmosphere ## what shows now
var _look_at := 1.0
var _look_check := 0.0
var _look_room := ""
var _fill: DirectionalLight3D
var _by_player: OmniLight3D
var _room_nodes: Dictionary = {} ## room id -> the 2D room node it was built from
var _backgrounds: Dictionary = {} ## room id -> MDS25DBackground
var _warm_bg: Dictionary = {} ## room id -> its MDS25DBackground made ahead, unseen
var _open_styles := {} ## MDS25DRoomStyle -> it without its back wall, for rooms with a 3D background
var _place_styles := {} ## path -> MDS25DRoomStyle: those of places, kept loaded once used
var _bad_styles := {} ## the paths of styles warned of
var _warm: Dictionary = {} ## room id -> {path, node}: a gate room's 3D scene, ready and unseen
var _warming: Dictionary = {} ## room id -> MDSBackgroundLoad of its 3D scene
var _enemy_rooms: Array = [] ## room ids whose enemies' 3D bodies are still to make ahead
var _enemies_seen: Dictionary = {} ## room scene path -> true once its enemies' bodies are made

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
		if game.has_method(&"add_stream_files"):
			# A room's 3D scene loads in the background before the room is put in around the player.
			game.add_stream_files(_stream_files_of)
		if game.has_signal(&"room_placed"):
			game.room_placed.connect(_on_room_placed)
		if &"draws_rings" in game:
			game.draws_rings = true
		_apply_transition_time()
	MDS25DWind.ensure_globals()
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

## The player it shows (null: none yet).
func get_player() -> Node2D:
	if not is_instance_valid(_player) and is_inside_tree():
		_player = get_tree().get_first_node_in_group(&"player") as Node2D
	return _player if is_instance_valid(_player) else null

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
	_steady()
	_time += delta
	if not _warming.is_empty():
		_pump_warm()
	if not _enemy_rooms.is_empty() and game and not game.changing_room:
		_warm_enemies_of(_enemy_rooms.pop_front())
	_tick_place(delta)
	_tick_backgrounds(delta)
	_tick_look(delta)
	MDS25DShapes.spin_all(get_tree(), 0.0 if animations_paused else delta * animation_speed)
	if lights:
		lights.prune()
		lights.sync(self, _time)
	if effects and effects_3d:
		var who := get_player()
		if who != _watched:
			_watched = who
			effects.watch_player(who)
		effects.tick(who, delta)

## Keeps a shake from leaving the view beside the player. The room camera puts back the offset the
## camera had when the shake began; begun while the camera director holds the view (a boss off
## screen, say), that is the director's, and once it lets go everything stands that far off.
func _steady() -> void:
	var rc: MDSRoomCamera = game.room_camera if game else null
	if not rc or rc.directed or rc.using_phantom or not is_instance_valid(rc.camera) or bool(rc.get(&"_busy")):
		return
	if rc.get(&"_shake_base") != Vector2.ZERO:
		rc.set(&"_shake_base", Vector2.ZERO)
	if not rc.is_shaking() and rc.camera.offset != Vector2.ZERO:
		rc.camera.offset = Vector2.ZERO

# --- Atmosphere and wind --------------------------------------------------------------------------

## The value [param key] of room [param id], else its area's, else the world's (null: none has it).
func place_value(id: String, key: String) -> Variant:
	var all := place_values(game.world if game else null, id, key)
	return all[0] if not all.is_empty() else null

## The values [param key] that count for room [param id] of [param world] (an [MDSWorld], or null),
## the one that wins first: its own, its area's, the world's, without those not set.
static func place_values(world: Object, id: String, key: String) -> Array:
	var out: Array = []
	if not world:
		return out
	if world.has_method(&"get_room_value"):
		out.append(world.call(&"get_room_value", id, key, null))
	if world.has_method(&"get_room_area") and world.has_method(&"get_areas"):
		var area := str(world.call(&"get_room_area", id))
		if not area.is_empty():
			out.append(((world.call(&"get_areas") as Dictionary).get(area, {}) as Dictionary).get(key))
	if world.has_method(&"get_setting"):
		out.append(world.call(&"get_setting", key, null))
	return out.filter(func(v: Variant) -> bool: return v != null)

## The room style the places of room [param id] of [param world] name ([constant ROOM_STYLE_KEY]), or
## null: none does. One that can't be loaded is passed over for the next, and its path added to
## [param bad]. The game and the editor's preview both ask here, so they agree.
static func place_style(world: Object, id: String, bad: Array = []) -> MDS25DRoomStyle:
	for v: Variant in place_values(world, id, ROOM_STYLE_KEY):
		if v is MDS25DRoomStyle:
			return v
		var path := str(v)
		if path.is_empty():
			continue
		var style := load(path) as MDS25DRoomStyle if ResourceLoader.exists(path) else null
		if style:
			return style
		bad.append(path)
	return null

## How room [param id] is built from its collision: the style its places name ([constant
## ROOM_STYLE_KEY]), else [member room_style]. After changing one while the game runs, call
## [method rebuild_rooms].
func room_style_of(id: String) -> MDS25DRoomStyle:
	var bad: Array = []
	var style := place_style(game.world if game else null, id, bad)
	for path: String in bad:
		if not _bad_styles.has(path):
			_bad_styles[path] = true
			push_warning("MDS25DView: %s (%s of room %s) is not an MDS25DRoomStyle; the next one is used." % [path, ROOM_STYLE_KEY, id])
	if not style:
		return room_style
	if not style.resource_path.is_empty():
		_place_styles[style.resource_path] = style
	return style

## The changes made by hand to the pieces of room [param id] of [param world] ([constant ROOM_EDITS_KEY]),
## or null. A path that can't be loaded is added to [param bad].
static func edits_in(world: Object, id: String, bad: Array = []) -> MDS25DRoomEdits:
	if not world or not world.has_method(&"get_room_value"):
		return null
	var path := str(world.call(&"get_room_value", id, ROOM_EDITS_KEY, ""))
	if path.is_empty():
		return null
	var out := load(path) as MDS25DRoomEdits if ResourceLoader.exists(path) else null
	if not out:
		bad.append(path)
	return out

## The atmosphere of room [param id] as things stand (null: none).
func atmosphere_of(id: String) -> MDS25DAtmosphere:
	var a := MDS25DAtmosphere.pick(place_value(id, MDS25DAtmosphere.ROOM_KEY), MDSGameplay.find(game) if game else null)
	return a if a else atmosphere

## The atmosphere that shows now (between two while one becomes the next), or null.
func current_atmosphere() -> MDS25DAtmosphere:
	return _look

## Goes over to [param to] in [param seconds] (below 0: [member atmosphere_time]). It lasts until the
## player comes to a place with another one.
func show_atmosphere(to: MDS25DAtmosphere, seconds := -1.0) -> void:
	if not to or to == _look_to:
		return
	var time := seconds if seconds >= 0.0 else atmosphere_time
	_look_from = _look
	_look_to = to
	_look_at = 0.0 if _look_from and time > 0.0 else 1.0
	_look_time = maxf(time, 0.001)
	_apply_look()

var _look_time := 2.5

func _tick_place(delta: float) -> void:
	var id := game.current_room if game else ""
	var kit := MDSGameplay.find(game) if game else null
	_look_check -= delta
	if _look_check <= 0.0 or id != _look_room:
		_look_check = 0.2
		_look_room = id
		if not id.is_empty():
			wind.use(MDS25DWind.read(place_value(id, MDS25DWind.ROOM_KEY)))
		show_atmosphere(atmosphere_of(id) if not id.is_empty() else atmosphere)
	if not id.is_empty():
		wind.tick(get_tree(), kit, delta)
	if _look_at < 1.0:
		_look_at = minf(_look_at + delta / _look_time, 1.0)
		_apply_look()
	if get_player():
		var at := to_world(_player.global_position, MDS25DModel.depth_of(_player, pixels_per_metre))
		MDS25DWind.set_player(at + Vector3(0, -0.3, 0))
		if _by_player:
			_by_player.global_position = at + Vector3(0.0, 0.7, 1.7)
	if distance and camera:
		distance.follow(camera.global_position)
	if air and camera:
		air.follow(Vector3(camera.global_position.x, camera.global_position.y, 0.0))

func _apply_look() -> void:
	if not _look_to:
		return
	_look = _look_to if _look_at >= 1.0 or not _look_from else _look_from.blended(_look_to, smoothstep(0.0, 1.0, _look_at))
	if not _fill:
		# The first one: the sky, the light from it, the light by the player and the air.
		if not _env:
			_env = WorldEnvironment.new()
			_env.name = "Environment"
			root3d.add_child(_env)
		_env.environment = _look.make_environment()
		if not _sun:
			_sun = DirectionalLight3D.new()
			_sun.name = "Sun"
			_sun.shadow_enabled = true
			root3d.add_child(_sun)
		_sun.directional_shadow_max_distance = 70.0
		_sun.directional_shadow_blend_splits = true
		_fill = DirectionalLight3D.new()
		_fill.name = "SkyLight"
		_fill.rotation_degrees = Vector3(-30.0, -15.0, 0.0)
		root3d.add_child(_fill)
		_by_player = OmniLight3D.new()
		_by_player.name = "PlayerLight"
		_by_player.omni_attenuation = 1.4
		root3d.add_child(_by_player)
		air = MDS25DAir.new()
		root3d.add_child(air)
		distance = MDS25DDistance.new()
		distance.name = "Distance"
		root3d.add_child(distance)
	_look.apply_to(_env.environment)
	_sun.light_color = _look.sun_color
	_sun.light_energy = _look.sun_energy
	_sun.visible = _look.sun_energy > 0.0
	_sun.rotation_degrees = Vector3(-_look.sun_angles.x, _look.sun_angles.y, 0.0)
	_fill.light_color = _look.fill_color
	_fill.light_energy = _look.fill_energy
	_fill.visible = _look.fill_energy > 0.0
	_by_player.light_color = _look.player_light
	_by_player.light_energy = _look.player_light_energy
	_by_player.omni_range = _look.player_light_range
	_by_player.visible = _look.player_light_energy > 0.0
	RenderingServer.global_shader_parameter_set(MDS25DWind.HAZE, Color(_look.haze_color, _look.haze_on_far))
	air.use(_look)
	distance.use(_look_from, _look_to, 1.0 if _look_at >= 1.0 or not _look_from else smoothstep(0.0, 1.0, _look_at))

# --- Rooms --------------------------------------------------------------------------------------

func _on_room_loaded(id: String) -> void:
	_place_current(id)
	# Rooms no longer loaded (left behind, unstreamed) go.
	for other: String in rooms.keys():
		var n: Node = _room_nodes.get(other)
		if other != id and (not is_instance_valid(n) or not n.is_inside_tree()):
			remove_room(other)
	if preload_rooms:
		var next: Array = game.get_gate_rooms(id) if game.has_method(&"get_gate_rooms") else []
		warm_rooms(next)
		_warm_backgrounds(next)
		for other: String in next:
			if not _enemy_rooms.has(other):
				_enemy_rooms.append(other)

## The new room is in place, before the camera moves over and the screen fades back in: its 3D is
## built now, so the change shows it (a slide sees both rooms).
func _on_room_placed(id: String) -> void:
	_apply_transition_time()
	_place_current(id)

## Shows the current room [param id] in 3D (once a room change has put it in place).
func _place_current(id: String) -> void:
	if not _settings_read and game.world:
		# The game reads its world after its children are ready.
		_settings_read = true
		_read_settings()
		_update_mapping()
		for c: MDS25DCamera in [camera] + _pipe_cameras.values():
			if c and is_instance_valid(c):
				_tune(c)
	_bend(id)
	_show_room(id, game.room_node)
	_place_backdrop(id)
	_set_look(id)

## The current room's depth path bends the play plane, or its area does, being a ring; what is shown
## already follows.
func _bend(id: String) -> void:
	var before := mapping.bend_cuts()
	var pivot := game.player.global_position if game.player else game.room_node.global_position
	var old := mapping.place_at(pivot)
	var path := MDS25DPath.find_in(game.room_node)
	var area := game.world.get_room_area(id) if game.world else ""
	var ring := game.world.get_area_ring(area) if game.world and not path else Vector2.ZERO
	_on_ring = ring.y > 0.0
	if _on_ring:
		mapping.set_ring(ring.x, ring.y)
	else:
		mapping.set_path(path)
	if mapping.bend_cuts() == before:
		return
	var shown := rooms.duplicate()
	for other: String in shown:
		var room: Variant = _room_nodes.get(other)
		if not is_instance_valid(room) or not (room as Node).is_inside_tree():
			remove_room(other)
		elif (shown[other] as Node3D).has_meta(SCENE_META) and (not shown[other] is MDS25DBakedRoom or MDS25DRoomBake.fits(shown[other], mapping, (room as Node2D).global_position)):
			_place_again(room, shown[other])
		else:
			# Built from its collision, along the bends.
			remove_room(other)
			_show_room(other, room)
	if shown.is_empty() or (game.has_method(&"is_faded") and game.is_faded()):
		return
	# What the player stands on stays before the camera, which goes over to where the bends want it.
	var go := mapping.place_at(pivot) * old.affine_inverse()
	for c: MDS25DCamera in [camera] + _pipe_cameras.values():
		if c and is_instance_valid(c):
			c.ease_in(go * c.transform, maxf(transition_time, 0.35))

## Puts a room's own 3D scene [param built] where its 2D [param room] is drawn now, and what stands in it.
func _place_again(room: Node2D, built: Node3D) -> void:
	built.transform = mapping.place_at(room.global_position)
	for c in built.get_children():
		if c is Node3D and (c as Node3D).top_level:
			built.remove_child(c)
			c.queue_free()
	var had := built.get_children()
	_add_props(room, built)
	if water_3d:
		_add_water(room, built)
	for c in built.get_children():
		if not had.has(c):
			if art_style and c.name == &"Props":
				art_style.apply(c, true)
			if draw_distance > 0.0:
				set_draw_distance(c, draw_distance)

## Puts the 3D scene behind the area of room [param id] ([constant BACKDROP_KEY]) in its place; that
## of another area goes.
func _place_backdrop(id: String) -> void:
	var spec := backdrop_of(id)
	if spec != _backdrop_spec or not is_instance_valid(_backdrop):
		if is_instance_valid(_backdrop):
			_backdrop.queue_free()
		_backdrop = null
		_backdrop_spec = spec
		if spec.is_empty():
			return
		var scene := load(spec.scene) as PackedScene
		var made := scene.instantiate() if scene else null
		if not made is Node3D:
			if made:
				made.free()
			push_warning("MDS25DView: the backdrop %s is not a 3D scene." % spec.scene)
			return
		_backdrop = made
		_backdrop.name = "Backdrop3D"
		if not spec.shadows:
			for g: GeometryInstance3D in _backdrop.find_children("*", "GeometryInstance3D", true, false):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if art_style:
			art_style.apply(_backdrop, true)
		root3d.add_child(_backdrop)
		var a := MDS25DSceneAnimations.attach(_backdrop, spec.animations, MDSGameplay.find(game))
		if a:
			a.view_speed = animation_speed
			a.paused = animations_paused
	_backdrop.transform = mapping.place_at(spec.at, spec.depth)

## What stands behind room [param id]'s area ([constant BACKDROP_KEY]): {scene, at, depth, animations,
## shadows}, or {}.
func backdrop_of(id: String) -> Dictionary:
	if not game or not game.world:
		return {}
	var area := game.world.get_room_area(id)
	var v: Variant = game.world.get_areas().get(area, {}).get(BACKDROP_KEY)
	var spec: Dictionary = v if v is Dictionary else {"scene": v} if v is String else {}
	var path := str(spec.get("scene", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return {}
	var at := Vector2(INF, INF)
	if spec.get("at") is Array and (spec.at as Array).size() == 2:
		at = Vector2(float(spec.at[0]), float(spec.at[1]))
	else:
		for other in game.world.get_area_rooms(area):
			at = at.min(game.world.get_room_bounds(other).position)
	return {"scene": path, "at": at, "depth": float(spec.get("depth", 0.0)), "shadows": bool(spec.get("shadows", false)),
		"animations": (spec.animations as Dictionary).duplicate(true) if spec.get("animations") is Dictionary else {}}

## What stands behind the area the player is in ([constant BACKDROP_KEY]), or null.
func backdrop() -> Node3D:
	return _backdrop if is_instance_valid(_backdrop) else null

## The look of room [param id] ([constant LOOK_KEY]): its area's with its own over it, without what
## neither names.
func look_of(id: String) -> Dictionary:
	if not game or not game.world:
		return {}
	var out := MDS25DLook.read(game.world.get_areas().get(game.world.get_room_area(id), {}).get(LOOK_KEY))
	out.merge(MDS25DLook.read(game.world.get_room_value(id, LOOK_KEY, null)), true)
	return out

## The light as it is now ([MDS25DLook], every key).
func current_look() -> Dictionary:
	return _light.duplicate()

## Lights room [param id] its own way ([constant LOOK_KEY]). An atmosphere ([MDS25DAtmosphere]) lights
## the place by itself: with one, looks are not used.
func _set_look(id: String) -> void:
	if _look_to or atmosphere_of(id):
		return
	var look := look_of(id)
	var env := _env.environment if _env else null
	if _light_base.is_empty():
		if look.is_empty():
			return
		_light_base = MDS25DLook.of(_sun, env)
		_light = _light_base.duplicate()
		if env:
			# The game's own Environment stays as it was saved.
			_env.environment = env.duplicate()
	var to := _light_base.merged(look, true)
	if to == _light_to:
		return
	var first := _light_to.is_empty()
	_light_from = _light
	_light_to = to
	_light_left = 0.0 if first else float(to.time)
	if first or _light_left <= 0.0:
		_light = to.duplicate()
	_light_now()

func _light_now() -> void:
	MDS25DLook.apply(_light, _sun, _env.environment if _env else null, _sun_heading())

func _sun_heading() -> float:
	return mapping.heading_at((camera.last_view.get("centre", Vector2.ZERO) as Vector2).x) if _on_ring else 0.0

func _tick_look(delta: float) -> void:
	if _light_left > 0.0 and not _look_to:
		_light_left = maxf(_light_left - delta, 0.0)
		_light = MDS25DLook.mix(_light_from, _light_to, smoothstep(0.0, 1.0, 1.0 - _light_left / maxf(float(_light_to.time), 0.001)))
		_light_now()
	elif _sun and (_on_ring or not is_zero_approx(_sun_turned)):
		_sun_turned = _sun_heading()
		var look := {"sun_down": sun_angles.x, "sun_side": sun_angles.y}
		if _look:
			look = {"sun_down": _look.sun_angles.x, "sun_side": _look.sun_angles.y}
		elif not _light.is_empty():
			look = _light
		MDS25DLook.aim(look, _sun, _sun_turned)

## Makes room changes take [member transition_time].
func _apply_transition_time() -> void:
	if transition_time <= 0.0 or not game:
		return
	game.fade_time = transition_time * 0.5
	if game.room_camera:
		game.room_camera.transition_time = transition_time

# --- Rooms readied ahead (preload_rooms) ---------------------------------------------------------

## Readies the 3D scenes of rooms [param ids] unseen ([member preload_rooms]); those readied before
## and not named go.
func warm_rooms(ids: Array) -> void:
	for id: String in _warm.keys():
		if not ids.has(id):
			_drop_warm(id)
	for id: String in _warming.keys():
		if not ids.has(id) and (_warming[id] as MDSBackgroundLoad).is_done():
			(_warming[id] as MDSBackgroundLoad).finish()
			_warming.erase(id)
	for id: String in ids:
		if rooms.has(id) or _warm.has(id) or _warming.has(id):
			continue
		var path := scene_path_of(id)
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var l := MDSBackgroundLoad.start(path)
		if l:
			_warming[id] = l
	if not _warming.is_empty():
		_pump_warm()

## The files room [param id] needs loaded before it is put in around the player: its 3D scene, what
## stands behind its area and the room styles its places name.
func _stream_files_of(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	for path: String in [scene_path_of(id), backdrop_of(id).get("scene", "")]:
		if not path.is_empty():
			out.append(path)
	for v: Variant in place_values(game.world if game else null, id, ROOM_STYLE_KEY):
		if v is String and not v.is_empty():
			out.append(v)
			if ResourceLoader.exists(v):
				break
	return out

## The 3D scene room [param id] names ([constant ROOM_SCENE_KEY]), or "".
func scene_path_of(id: String) -> String:
	return str(game.world.get_room_value(id, ROOM_SCENE_KEY, "")) if game and game.world else ""

## Whether room [param id]'s 3D scene is loaded and ready unseen.
func is_room_warm(id: String) -> bool:
	return _warm.has(id)

func _pump_warm() -> void:
	for id: String in _warming.keys():
		var l: MDSBackgroundLoad = _warming[id]
		if not l.is_done():
			continue
		_warming.erase(id)
		var scene := l.take() as PackedScene
		var inst := scene.instantiate() if scene else null
		if not inst is Node3D:
			if inst:
				inst.free()
			continue
		var n3 := inst as Node3D
		n3.name = "Warm3D_%s" % id
		# In the 3D world but not drawn: Godot readies its shaders and textures now.
		n3.visible = false
		root3d.add_child(n3)
		_warm[id] = {"path": l.path, "node": n3, "time": l.file_time}
		return # one a frame

## Makes the built-in 3D bodies of room [param id]'s enemies ahead ([method MDS25DCreature.warm]),
## from its 2D scene once that is loaded (the game loads it ahead). Returns how many were made.
func _warm_enemies_of(id: String) -> int:
	if not game or not game.world or not (auto_models.has("enemy") or auto_models.has("boss")):
		return 0
	var path := game.world.get_scene_path(id)
	if path.is_empty() or _enemies_seen.has(path):
		return 0
	if not ResourceLoader.has_cached(path):
		# Not loaded yet: another go later, while it is still a room next door.
		if game.has_method(&"get_gate_rooms") and (game.get_gate_rooms() as Array).has(id) and _enemy_rooms.size() < 16:
			_enemy_rooms.append(id)
		return 0
	_enemies_seen[path] = true
	var scene := load(path) as PackedScene
	var room := scene.instantiate() if scene else null
	if not room:
		return 0
	var made := 0
	var all: Array = [room] + room.find_children("*", "", true, false)
	for n: Node in all:
		if not (n is MDSEnemy or n.is_in_group(&"enemy") or n is MDSBoss):
			continue
		if enemy_model_for(n) or _has_own_model(n):
			continue
		var spec := MDS25DModel.creature_spec(n, 0.0, pixels_per_metre, ENEMY_COLOR)
		if MDS25DCreature.warm(spec.kind, spec.size, spec.color, root3d):
			made += 1
	room.free()
	return made

static func _has_own_model(n: Node) -> bool:
	for c in n.get_children():
		if c is MDS25DModel and ((c as MDS25DModel).model or (c as MDS25DModel).height > 0.0 or (c as MDS25DModel).color != ENEMY_COLOR):
			return true
	return false

func _drop_warm(id: String) -> void:
	var w: Dictionary = _warm.get(id, {})
	_warm.erase(id)
	var n: Node = w.get("node")
	if is_instance_valid(n):
		n.queue_free()

## Room [param id]'s 3D scene readied ahead, taken out of the ready ones (null when none for [param path]).
func _take_warm(id: String, path: String) -> Node3D:
	var w: Dictionary = _warm.get(id, {})
	if w.is_empty():
		return null
	_warm.erase(id)
	var n := w.get("node") as Node3D
	if not is_instance_valid(n):
		return null
	if str(w.get("path", "")) != path or FileAccess.get_modified_time(path) != int(w.get("time", -1)):
		# Another scene now, or the file saved again since: built afresh.
		n.queue_free()
		return null
	if n.get_parent():
		n.get_parent().remove_child(n)
	n.visible = true
	return n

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
	if background_3d:
		_add_background(id, built)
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
	var at_room := room.global_position if room.is_inside_tree() else room.position
	var no_wall := background_3d and background_replaces_wall and background_preset_of(id) != "none"
	var baked_elsewhere := false
	if not path.is_empty() and ResourceLoader.exists(path):
		var n3 := _take_warm(id, path)
		if n3:
			n3.position = mapping.to_world(at_room)
			n3.basis = mapping.basis_at(at_room.x)
		else:
			n3 = room_scene(path, room, mapping)
		if n3 is MDS25DBakedRoom:
			var baked := n3 as MDS25DBakedRoom
			if not is_equal_approx(baked.ppm, mapping.ppm):
				_warn_once("MDS25DView: room %s was baked at %s pixels per metre and is shown at %s; it is built from its collision. Bake it again." % [id, baked.ppm, mapping.ppm])
			if not MDS25DRoomBake.fits(baked, mapping, at_room):
				baked.free()
				n3 = null
				baked_elsewhere = true
			elif no_wall and baked.has_node(^"BackWall"):
				baked.get_node(^"BackWall").free()
		if n3:
			n3.name = "Room3D_%s" % id
			n3.set_meta(SCENE_META, true)
			return n3
		if not baked_elsewhere:
			push_warning("MDS25DView: %s of room %s is not a 3D scene; the room is built from its collision." % [path, id])
	var bounds := game.world.get_room_bounds(id) if game and game.world else Rect2()
	var style := room_style_of(id)
	if no_wall and style and style.back_wall:
		if not _open_styles.has(style):
			var open := style.duplicate() as MDS25DRoomStyle
			open.back_wall = false
			_open_styles[style] = open
		style = _open_styles[style]
	var bad: Array = []
	var edits := edits_in(game.world if game else null, id, bad)
	for file: String in bad:
		_warn_once("MDS25DView: %s (%s of room %s) is not an MDS25DRoomEdits; the room's pieces are as they are made." % [file, ROOM_EDITS_KEY, id])
	var book := MDS25DPieceBook.new(edits) if edits else null
	var built := MDS25DRoomBuilder.build(room, style, pixels_per_metre, bounds, mapping, book)
	if book:
		for o: Dictionary in book.orphans:
			_warn_once("MDS25DView: the change to %s in room %s does nothing: %s." % [(o.edit as MDS25DPieceEdit).title(), id, o.why])
	built.name = "Room3D_%s" % id
	return built

var _warned := {}

func _warn_once(text: String) -> void:
	if not _warned.has(text):
		_warned[text] = true
		push_warning(text)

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
	var id: Variant = _room_nodes.find_key(room)
	var style := room_style_of(id) if id is String else room_style
	var back := water_depth_back if water_depth_back >= 0.0 else (style.depth_back if style else 3.0)
	var front := water_depth_front if water_depth_front >= 0.0 else (style.depth_front if style else 0.6)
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

# --- Backgrounds ---------------------------------------------------------------------------------

## The 3D background preset of room [param id]: its own [constant ROOM_BACKGROUND_KEY], else its
## area's, else the world's, else [member background_preset]; "auto" is picked from the room's 2D
## background. "none": no background.
func background_preset_of(id: String) -> String:
	var v := ""
	if game and game.world:
		v = str(game.world.get_room_value(id, ROOM_BACKGROUND_KEY, ""))
		if v.is_empty():
			var area := game.world.get_room_area(id)
			if not area.is_empty():
				v = str((game.world.get_areas().get(area, {}) as Dictionary).get(ROOM_BACKGROUND_KEY, ""))
		if v.is_empty():
			v = str(game.world.get_setting(ROOM_BACKGROUND_KEY, ""))
	if v.is_empty():
		v = background_preset
	if v == "auto":
		# From the room's 2D animated background; a room with none keeps its plain back wall.
		var bg := _background_value(id)
		v = "none" if bg.is_empty() or MDSEnvironment.is_none(bg) else MDS25DBackground.preset_for_style(bg)
	return v

func _background_value(id: String) -> String:
	if game and game.has_method(&"get_background_value") and game.world:
		return game.get_background_value(id)
	return ""

## The 3D background of room [param id] (empty: the current room), or null.
func background(id := "") -> MDS25DBackground:
	if id.is_empty() and game:
		id = game.current_room
	var b: Variant = _backgrounds.get(id)
	return b if b and is_instance_valid(b) else null

## Room [param id]'s 3D background, made now (not yet in the 3D world); null when it has none.
func make_background(id: String) -> MDS25DBackground:
	var spec := _background_spec(id)
	if spec.is_empty():
		return null
	var bg := MDS25DBackground.make(spec.rect, spec)
	bg.set_meta(&"mds25d_spec", str(spec))
	return bg

## What room [param id]'s background is made from ({} when it has none).
func _background_spec(id: String) -> Dictionary:
	var preset := background_preset_of(id)
	if preset == "none" or not MDS25DBackground.PRESETS.has(preset):
		return {}
	var bounds := game.world.get_room_bounds(id) if game and game.world else Rect2()
	if bounds.size == Vector2.ZERO:
		return {}
	var a := mapping.to_world(bounds.position)
	var b := mapping.to_world(bounds.end)
	var rect := Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(b.x - a.x), absf(b.y - a.y)))
	var tint := Color(0, 0, 0, 0)
	var area := game.world.get_room_area(id) if game and game.world else ""
	if not area.is_empty() and game.world.has_method(&"get_area_color"):
		tint = game.world.get_area_color(area)
	var spec := {"preset": preset, "sky": _background_value(id) if background_sky else "", "sky_depth": background_depth, "rect": rect}
	if tint.a > 0.0 and tint != Color.WHITE:
		spec["tint"] = tint
	return spec

## Shows room [param id]'s 3D background (the one readied ahead when it is still right); null when
## it has none. It stands in the 3D world on its own and goes with the room ([method remove_room]).
func _add_background(id: String, _built: Node3D) -> MDS25DBackground:
	var bg: MDS25DBackground = _warm_bg.get(id)
	_warm_bg.erase(id)
	var spec := _background_spec(id)
	if bg and is_instance_valid(bg) and (spec.is_empty() or str(bg.get_meta(&"mds25d_spec", "")) != str(spec)):
		bg.queue_free()
		bg = null
	if spec.is_empty():
		return null
	if not bg or not is_instance_valid(bg):
		bg = MDS25DBackground.make(spec.rect, spec)
		bg.set_meta(&"mds25d_spec", str(spec))
		root3d.add_child(bg)
	bg.name = "Background3D_%s" % id
	bg.visible = true
	bg.process_mode = Node.PROCESS_MODE_INHERIT
	bg.speed = animation_speed
	bg.paused = animations_paused
	_backgrounds[id] = bg
	return bg

## Makes the backgrounds of rooms [param ids] ahead, unseen (with [member preload_rooms]), so
## showing one costs nothing; those made before and not named go.
func _warm_backgrounds(ids: Array) -> void:
	for id: String in _warm_bg.keys():
		if not ids.has(id):
			var old: Node = _warm_bg[id]
			_warm_bg.erase(id)
			if is_instance_valid(old):
				old.queue_free()
	if not background_3d:
		return
	for id: String in ids:
		if _backgrounds.has(id) or _warm_bg.has(id):
			continue
		var bg := make_background(id)
		if not bg:
			continue
		bg.name = "WarmBackground_%s" % id
		bg.visible = false
		# Still: its particles don't run, and its sky is drawn once (so its shader is ready).
		bg.process_mode = Node.PROCESS_MODE_DISABLED
		root3d.add_child(bg)
		bg.draw_sky_once()
		_warm_bg[id] = bg

func _tick_backgrounds(delta: float) -> void:
	if _backgrounds.is_empty():
		return
	var current := game.current_room if game else ""
	for id: String in _backgrounds.keys():
		var bg: MDS25DBackground = _backgrounds[id]
		if not is_instance_valid(bg):
			_backgrounds.erase(id)
			continue
		bg.speed = animation_speed
		bg.paused = animations_paused
		# One sky at a time: the room the player is in.
		if bg.sky():
			bg.sky().visible = id == current or _backgrounds.size() == 1
		bg.tick(delta, camera)

func remove_room(id: String) -> void:
	var bg: Node = _backgrounds.get(id)
	if bg and is_instance_valid(bg):
		bg.queue_free()
	_backgrounds.erase(id)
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
		_later(_burst_3d, n)
		return
	if effects_3d and effects and n is MDSAttackFX:
		_later(effects.body_from_2d, n)
		return
	if soft_zones and effects and n is MDSCombatZone:
		_later(effects.zone_from_2d, n)
		return
	if lights_3d and lights and n is MDSLight:
		_later(_add_light, n)
	if auto_objects and not MDS25DObject.kind_of(n).is_empty():
		_later(_give_object, n)
	if not auto_models.is_empty():
		# Bodies join their group in _ready, after they enter the tree.
		_later(_maybe_give_model, n)

## Calls [param what] with [param n] at the end of the frame, unless it is gone by then (a room that
## was left as soon as it was entered).
func _later(what: Callable, n: Node) -> void:
	_call_if_there.call_deferred(what, n.get_instance_id())

func _call_if_there(what: Callable, id: int) -> void:
	var n := instance_from_id(id)
	if n:
		what.call(n)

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
	# A shortcut door with a look of its own is one thing: its bars and its switch show none.
	if n.get_parent() is MDSShortcutDoor:
		for c in n.get_parent().get_children():
			if c is MDS25DObject:
				var none := MDS25DObject.new()
				none.name = "Object25D"
				none.kind = "none"
				n.add_child(none)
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
		m.color = ENEMY_COLOR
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
	for l: MDSBackgroundLoad in _warming.values():
		l.finish()
	_warming.clear()
	MDS25DCreature.clear_made()
	show_2d_ground()
	if lights:
		lights.clear()
