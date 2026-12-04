@tool
extends SceneTree
## Generates the combat styles demo: a gallery room with the light enemy version of all twenty
## [MDSCombatStyles], then a row of arenas with each style's boss, to play and judge by hand.
##   examples/combat_styles_demo/combat_styles_demo.mdsworld.json
##   examples/combat_styles_demo/rooms/*.tscn
##   examples/combat_styles_demo/tiles/cave_tileset.tres (and its PNG)
##   examples/combat_styles_demo/game.tscn
##
## Walking into an arena starts its fight. Leave by the gate on the right for the next one. The
## enemies and bosses are named by their style only: they take the rest from it when the game runs,
## and the Fight editor shows it read-only until "Make editable". Fixed seeds.
##
##   godot --headless --path . --script res://examples/combat_styles_demo/build_combat_styles_demo.gd

const DEMO_DIR := "res://examples/combat_styles_demo"
const ROOMS_DIR := DEMO_DIR + "/rooms"
const TILES := DEMO_DIR + "/tiles/cave_tileset.tres"
const WORLD_PATH := DEMO_DIR + "/combat_styles_demo.mdsworld.json"
const GAME_PATH := DEMO_DIR + "/game.tscn"
const ROOM := Vector2(1728, 864)
## The gallery is this many rooms wide.
const GALLERY_WIDTH := 3
const GALLERY := "Gallery"
const SEED := 91
const FLOOR_Y := 768.0

func _init() -> void:
	build_all()
	quit(0)

static func build_all() -> MDSWorld:
	DirAccess.make_dir_recursive_absolute(ROOMS_DIR)
	DirAccess.make_dir_recursive_absolute(TILES.get_base_dir())
	MDSTilesetFactory.get_or_create(TILES, "cave")
	var world := _build_world()
	_build_rooms(world)
	_build_game_scene(world)
	print("Combat styles demo built at %s" % DEMO_DIR)
	return world

## The room of a style's boss.
static func room_of(style: String) -> String:
	return style.to_pascal_case()

static func room_ids() -> Array:
	var ids: Array = [GALLERY]
	for s in MDSCombatStyles.STYLE_IDS:
		ids.append(room_of(s))
	return ids

static func _build_world() -> MDSWorld:
	var w := MDSWorld.new()
	w.path = WORLD_PATH
	w.data.name = "Combat Styles Demo"
	w.data.settings = {"default_room_size": [ROOM.x, ROOM.y], "grid": 32, "room_tileset": TILES}
	w.data.areas["Styles"] = {"title": "Combat Styles", "subtitle": "Twenty ways to fight", "color": "#e0705a", "parallax": "deep_cavern"}
	var ids := room_ids()
	var x := 0.0
	var edges: Array[float] = []
	for id: String in ids:
		var width := ROOM.x * (GALLERY_WIDTH if id == GALLERY else 1)
		w.add_room(id, Rect2(Vector2(x, 0), Vector2(width, ROOM.y)), 0, "Styles")
		x += width
		edges.append(x)
	for i in ids.size() - 1:
		w.add_gate(ids[i], Vector2(edges[i], 704), "right", "right1", false)
		w.add_gate(ids[i + 1], Vector2(edges[i], 704), "left", "left1", false)
		w.connect_gates(ids[i], "right1", ids[i + 1], "left1")
	for id in w.get_room_ids():
		w.set_room_scene(id, "%s/%s.tscn" % [ROOMS_DIR, id.to_snake_case()])
	w.set_start_room(GALLERY)
	w.save()
	MDSWorld._cache.erase(WORLD_PATH)
	return w

## Each room: an arena as Generate cave makes it, and its fighters.
static func _build_rooms(world: MDSWorld) -> void:
	var tiles := load(TILES) as TileSet
	var k := 0
	for id: String in world.get_room_ids():
		var path := "%s/%s.tscn" % [ROOMS_DIR, id.to_snake_case()]
		var root := Node2D.new()
		root.name = id
		MDSWorldSceneTools.apply_gate_nodes(world, id, root, true)
		_own(root, root)
		var packed := PackedScene.new()
		packed.pack(root)
		ResourceSaver.save(packed, path)
		root.free()
		var p := MDSRoomPainter.open(path, tiles)
		p.generate_cave(world, id, SEED + k, 0, 0, {}, {"cave": {"style": "arena"}})
		if id == GALLERY:
			_gallery(p.root)
		else:
			_arena(p.root, MDSCombatStyles.STYLE_IDS[k - 1])
		p.save()
		p.free_instance()
		k += 1

## The light version of every style, side by side, each waiting to see the player.
static func _gallery(root: Node) -> void:
	var width := ROOM.x * GALLERY_WIDTH
	var ids := MDSCombatStyles.STYLE_IDS
	var step := (width - 600.0) / float(ids.size() - 1)
	for i in ids.size():
		var e := MDSMoveEnemy.new()
		e.name = room_of(ids[i])
		e.style = ids[i]
		e.position = Vector2(400.0 + step * i, FLOOR_Y - (260.0 if _flies(ids[i]) else 60.0))
		root.add_child(e)
		e.owner = root

static func _arena(root: Node, style: String) -> void:
	var boss := MDSMoveBoss.new()
	boss.name = "Boss"
	boss.style = style
	boss.boss_name = MDSCombatStyles.name_of(style)
	boss.position = Vector2(ROOM.x * 0.7, FLOOR_Y - (300.0 if _flies(style) else 60.0))
	root.add_child(boss)
	boss.owner = root
	var arena := MDSBossArena.new()
	arena.name = "Arena"
	arena.size = ROOM
	arena.position = ROOM * 0.5
	root.add_child(arena)
	arena.owner = root
	arena.boss = boss

## Whether the style's fighter flies (it starts up in the air).
static func _flies(style: String) -> bool:
	var e := MDSMoveEnemy.new()
	MDSCombatStyles.setup_enemy(e, style)
	var flies := not e.uses_gravity
	e.free()
	return flies

## The game scene, as Scenes > Create game scene makes it (with the Gameplay Kit).
static func _build_game_scene(world: MDSWorld) -> void:
	var err := MDSWorldSceneTools.create_game_scene(world, GAME_PATH, true)
	if err != OK:
		push_error("Failed to create the game scene: %s" % error_string(err))
		return
	var game := (load(GAME_PATH) as PackedScene).instantiate() as MDSWorldGame
	game.save_file = "user://combat_styles_demo_save.json"
	game.exploration_file = "user://combat_styles_demo_exploration.json"
	var packed := PackedScene.new()
	packed.pack(game)
	ResourceSaver.save(packed, GAME_PATH)
	game.free()

static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		if not c.owner and c != root:
			c.owner = root
		_own(c, root)
