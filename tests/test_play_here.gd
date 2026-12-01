extends "res://tests/test_case.gd"
## "Play from here" plays the room's own world: the request names it, a game scene made for that
## world is picked before one made for another, and an MDSWorldGame made for another world (like
## a main scene set to one world) plays the requested room's world instead of starting in its own
## first room.

const DIR := TMP + "/play_here"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR + "/rooms")
	DirAccess.make_dir_recursive_absolute(DIR + "/far/away")
	var room_a := _room(DIR + "/rooms/a.tscn")
	var room_b := _room(DIR + "/rooms/b.tscn")
	var world_a := _world(DIR + "/a.mdsworld.json", room_a)
	var world_b := _world(DIR + "/b.mdsworld.json", room_b)
	# The request carries the world.
	check(MDSRuntime.write_play_request(room_b, "", Vector3i.ZERO, Vector2(10, 20), "", world_b) == OK, "writes a request")
	var req := MDSRuntime.take_play_request()
	check(req.get("world", "") == world_b and req.scene_path == room_b, "the request names the room's world (%s)" % req)
	# The world a game plays.
	check(MDSWorldGame.play_world(world_a, {}) == world_a, "a normal run plays the game's own world")
	check(MDSWorldGame.play_world(world_a, {"world": world_b, "scene_path": room_b}) == world_b, "a room of another world: that world")
	check(MDSWorldGame.play_world(world_a, {"world": world_b, "scene_path": room_a}) == world_a, "a room the game's world has: its own")
	check(MDSWorldGame.play_world("", {"world": world_b, "scene_path": room_b}) == world_b, "no world set: the room's")
	check(MDSWorldGame.play_world(world_a, {"world": DIR + "/gone.mdsworld.json", "scene_path": room_b}) == world_a, "a world file that is gone: the game's own")
	# Picking the game scene.
	var game_a := _game(DIR + "/game_a.tscn", world_a)
	var game_b := _game(DIR + "/far/away/game_b.tscn", world_b)
	MDSPlayHere._cache_time = -INF
	var found := MDSPlayHere.find_game_scenes().filter(func(c: Dictionary) -> bool: return c.path in [game_a, game_b])
	check(found.size() == 2 and found.all(func(c: Dictionary) -> bool: return c.world_file in [world_a, world_b]), "game scenes are found with their world (%s)" % [found])
	check(MDSPlayHere.pick_game_scene(room_b) == game_a, "without a world, the nearest game scene")
	check(MDSPlayHere.pick_game_scene(room_b, world_b) == game_b, "with the room's world, the game scene made for it, even farther away")
	check(MDSPlayHere.pick_game_scene(room_a, world_a) == game_a, "and for the other world, its own")
	for f in [game_a, game_b]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	MDSPlayHere._cache_time = -INF

func _room(path: String) -> String:
	var n := Node2D.new()
	n.name = path.get_file().get_basename().capitalize()
	var packed := PackedScene.new()
	packed.pack(n)
	ResourceSaver.save(packed, path)
	n.free()
	return path

func _world(path: String, room_scene: String) -> String:
	var world := MDSWorld.new()
	world.path = path
	var id := world.add_room("R1", Rect2(0, 0, 1152, 648))
	world.set_room_scene(id, room_scene)
	world.save()
	MDSWorld._cache.erase(path)
	return path

func _game(path: String, world_path: String) -> String:
	var g := MDSWorldGame.new()
	g.name = "Game"
	g.world_file = world_path
	var packed := PackedScene.new()
	packed.pack(g)
	ResourceSaver.save(packed, path)
	g.free()
	return path
