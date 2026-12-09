@tool
extends SceneTree
## Generates the dungeon demo, a small world made by the dungeon generator alone:
##   examples/dungeon_demo/dungeon_demo.mdsworld.json
##   examples/dungeon_demo/rooms/*.tscn
##   examples/dungeon_demo/rooms/tiles/*_tileset.tres (and their PNGs)
##   examples/dungeon_demo/game.tscn
##
## Three areas (Overgrown, Cavern, Flooded) and three abilities (dash, double jump, wall jump)
## found in them, a key, a secret, a shop, save rooms and a boss before the goal. Every room's
## cave, rock, background, stamps and objects are the generator's (Generate dungeon with
## Interiors and Populate on); the game scene is Scenes > Create game scene's, with the Gameplay
## Kit. A fixed seed: a run always builds the same world.
##
##   godot --headless --path . --script res://examples/dungeon_demo/build_dungeon_demo.gd

const DEMO_DIR := "res://examples/dungeon_demo"
const ROOMS_DIR := DEMO_DIR + "/rooms"
const WORLD_PATH := DEMO_DIR + "/dungeon_demo.mdsworld.json"
const GAME_PATH := DEMO_DIR + "/game.tscn"
const SEED := 3
const BOX := Rect2i(0, 0, 96, 64)


func _init() -> void:
	build_all.call_deferred()
	_quit_after.call_deferred()


func _quit_after() -> void:
	quit(0)


## Builds the world, its rooms and the game scene. Returns the report of the generator.
static func build_all() -> Dictionary:
	DirAccess.make_dir_recursive_absolute(ROOMS_DIR)
	for f in DirAccess.get_files_at(ROOMS_DIR):
		if f.ends_with(".tscn"):
			DirAccess.remove_absolute(ROOMS_DIR.path_join(f))
	var world := MDSWorld.new()
	world.data.name = "Dungeon Demo"
	world.path = WORLD_PATH
	world.set_setting("scene_folder", ROOMS_DIR)
	var g := generator()
	var r := g.generate_world(world, BOX, 0)
	if not r.ok:
		push_error("The dungeon demo wasn't made: %s" % [r.issues])
		return r
	world.save()
	_build_game_scene(world)
	print("Dungeon demo built at %s: %d rooms, %s" % [DEMO_DIR, world.get_room_ids().size(), r.get("placed", {})])
	return r


## The generator the demo is made with.
static func generator() -> MDSDungeonGenerator:
	var g := MDSDungeonGenerator.new()
	g.seed_value = SEED
	g.areas = [
		{"name": "Overgrown", "size": 8, "biome": "overgrown"},
		{"name": "Cavern", "size": 9, "biome": "cavern"},
		{"name": "Flooded", "size": 9, "biome": "flooded"},
	]
	g.abilities = ["dash", "double_jump", "wall_jump"]
	g.keys = 1
	g.secrets = 1
	g.shops = 1
	g.boss = "Warden"
	g.interiors = true
	g.populate = true
	g.set_start = true
	return g


static func _build_game_scene(world: MDSWorld) -> void:
	var err := MDSWorldSceneTools.create_game_scene(world, GAME_PATH, true)
	if err != OK:
		push_error("Failed to create the game scene: %s" % error_string(err))
		return
	var game := (load(GAME_PATH) as PackedScene).instantiate() as MDSWorldGame
	game.save_file = "user://dungeon_demo_save.json"
	game.exploration_file = "user://dungeon_demo_exploration.json"
	var packed := PackedScene.new()
	packed.pack(game)
	ResourceSaver.save(packed, GAME_PATH)
	game.free()
