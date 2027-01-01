extends "res://tests/test_case.gd"
## Files loaded in the background (MDSBackgroundLoad): only so many at a time, the others in line, so
## that a thread stays free for what the drawing waits for. Before, a room with many big neighbours
## (3D scenes) took every thread Godot loads with, and the game stopped for good.
## And a room that begins with a conversation: the dark of the room change clears in a paused game too.

const DIR := TMP + "/background_load"
const WORLD := DIR + "/one.mdsworld.json"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	check(MDSBackgroundLoad.most_at_once() >= 1, "there is always one at a time at least (%d here)" % MDSBackgroundLoad.most_at_once())
	await _in_line()
	await _dark()
	await _talk()
	MDSBackgroundLoad.at_once = 0

func _file(i: int) -> String:
	var path := DIR + "/part_%d.tres" % i
	var g := Gradient.new()
	g.set_meta(&"number", i)
	ResourceSaver.save(g, path)
	return path

func _in_line() -> void:
	MDSBackgroundLoad.at_once = 2
	# Two that go on until the test ends them: small files are loaded before one can look.
	var busy: Array[MDSBackgroundLoad] = [MDSBackgroundLoad.new(), MDSBackgroundLoad.new()]
	MDSBackgroundLoad._loading.append_array(busy)
	var all: Array[MDSBackgroundLoad] = []
	for i in 6:
		all.append(MDSBackgroundLoad.start(_file(i)))
	await get_tree().process_frame
	await get_tree().process_frame
	check(MDSBackgroundLoad._loading == busy and MDSBackgroundLoad._waiting.size() == 6, "while two are loading, six more wait (%d, %d)" % [MDSBackgroundLoad._loading.size(), MDSBackgroundLoad._waiting.size()])
	check(not all[5].is_done(), "one in line isn't done")
	var last := all[5].take()
	check(last != null and last.get_meta(&"number") == 5, "one taken while in line is loaded at once")
	all[4].finish()
	check(all[4].is_done() and all[4].take() == null, "one ended while in line is never loaded")
	# Nobody asks how they are doing: they go on by themselves.
	busy[0]._ended = true
	busy[1]._ended = true
	var most := 0
	for i in 120:
		most = maxi(most, MDSBackgroundLoad._loading.size())
		if MDSBackgroundLoad._waiting.is_empty():
			break
		await get_tree().process_frame
	check(MDSBackgroundLoad._waiting.is_empty() and most <= 2, "the line goes on by itself, two at a time at most (%d)" % most)
	for i in 4:
		var r := all[i].take()
		check(r != null and r.get_meta(&"number") == i, "number %d is loaded" % i)
	check(MDSBackgroundLoad._loading.is_empty(), "and nothing is left loading")
	check(MDSBackgroundLoad.start(DIR + "/none.tres") == null, "a file that isn't there: null")
	MDSBackgroundLoad.at_once = 1
	var first := MDSBackgroundLoad.start(_file(7))
	MDSBackgroundLoad.start(_file(8)) # nobody keeps it
	var third := MDSBackgroundLoad.start(_file(9))
	for i in 120:
		if first.is_done() and third.is_done():
			break
		await get_tree().process_frame
	check(first.is_done() and third.is_done(), "one that nobody keeps doesn't hold up the line")
	first.finish()
	third.finish()

func _dark() -> void:
	var world := MDSWorld.new()
	world.path = WORLD
	world.add_room("Only", Rect2(0, 0, 640, 384))
	var root := Node2D.new()
	root.name = "Only"
	save_scene(root, DIR + "/only.tscn")
	root.free()
	world.set_room_scene("Only", DIR + "/only.tscn")
	world.save()
	MDSWorld._cache.erase(WORLD)
	var game := MDSWorldGame.new()
	game.world_file = WORLD
	game.save_file = ""
	game.exploration_file = ""
	game.load_on_start = false
	game.fade_time = 0.2
	game.starting_room = "Only"
	# As a conversation does that begins where the player arrives.
	var arrived: Array[bool] = []
	game.room_loaded.connect(func(_id: String) -> void:
		arrived.append(game.is_faded())
		get_tree().paused = true)
	add_child(game)
	for i in 120:
		await get_tree().process_frame
		if not arrived.is_empty():
			break
	check(arrived == [true], "the player arrives while it is still dark (%s)" % [arrived])
	await get_tree().create_timer(0.6, true).timeout
	check(get_tree().paused and not game.is_faded(), "the dark clears although the game is paused")
	get_tree().paused = false
	game.queue_free()
	await get_tree().process_frame

## A conversation right where the player arrives, in the air: it begins once the room is seen and the
## player stands on its floor.
func _talk() -> void:
	var world := MDSWorld.new()
	world.path = DIR + "/talk.mdsworld.json"
	world.add_room("Hall", Rect2(0, 0, 640, 640))
	world.add_room("Only", Rect2(9000, 0, 640, 384))
	world.set_room_scene("Only", DIR + "/only.tscn")
	var root := Node2D.new()
	root.name = "Hall"
	var ground := StaticBody2D.new()
	ground.name = "Floor"
	var cs := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(640, 64)
	cs.shape = box
	cs.position = Vector2(320, 608)
	ground.add_child(cs)
	root.add_child(ground)
	var says := MDSDialogueTrigger.new()
	says.name = "Says"
	says.trigger = MDSDialogueTrigger.Trigger.TOUCH
	says.size = Vector2(200, 500)
	says.position = Vector2(320, 570)
	says.dialogue = MDSDialogueData.new()
	root.add_child(says)
	save_scene(root, DIR + "/hall.tscn")
	root.free()
	world.set_room_scene("Hall", DIR + "/hall.tscn")
	world.save()
	MDSWorld._cache.erase(world.path)
	var talks := Node.new()
	var script := GDScript.new()
	script.source_code = "extends Node\nvar seen: Array = []\nfunc start(_d: Resource, _by: Node) -> void:\n\tvar g := MDSWorldGame.instance\n\tseen.append([g.is_room_shown(), g.player.is_on_floor()])\n"
	script.reload()
	talks.set_script(script)
	talks.add_to_group(&"mds_dialogue_box")
	add_child(talks)
	var player := CharacterBody2D.new()
	player.add_to_group(&"player", true)
	player.collision_layer = 1 | MDSGameplaySetup.player_detect_mask()
	var ps := CollisionShape2D.new()
	var pb := RectangleShape2D.new()
	pb.size = Vector2(32, 64)
	ps.shape = pb
	player.add_child(ps)
	var falls := GDScript.new()
	falls.source_code = "extends CharacterBody2D\nfunc _physics_process(delta: float) -> void:\n\tvelocity.y = minf(velocity.y + 980.0 * delta, 900.0)\n\tmove_and_slide()\n"
	falls.reload()
	player.set_script(falls)
	var game := MDSWorldGame.new()
	game.world_file = world.path
	game.save_file = ""
	game.exploration_file = ""
	game.load_on_start = false
	game.fade_time = 0.2
	game.starting_room = "Hall"
	game.add_child(player)
	game.player = player
	add_child(game)
	var in_air := false
	for i in 240:
		await get_tree().physics_frame
		in_air = in_air or (game.current_room == "Hall" and not player.is_on_floor())
		if not (talks.get("seen") as Array).is_empty():
			break
	check(in_air and talks.get("seen") == [[true, true]], "a conversation where the player arrives begins once the room is seen and the player stands (%s)" % [talks.get("seen")])
	(talks.get("seen") as Array).clear()
	await game.load_room("Only")
	await game.load_room("Hall")
	for i in 3:
		await get_tree().physics_frame
	await game.load_room("Only")
	for i in 60:
		await get_tree().physics_frame
	check(game.current_room == "Only" and (talks.get("seen") as Array).is_empty(), "it doesn't follow a player who left before it began (%s)" % [talks.get("seen")])
	# The game stands still (a title, a menu) before the player has landed.
	await game.load_room("Hall")
	check(not player.is_on_floor(), "the player is still falling")
	get_tree().paused = true
	for i in 200:
		await get_tree().physics_frame
	check((talks.get("seen") as Array).is_empty(), "nothing is said while the game is paused (%s)" % [talks.get("seen")])
	get_tree().paused = false
	for i in 120:
		await get_tree().physics_frame
		if not (talks.get("seen") as Array).is_empty():
			break
	check(talks.get("seen") == [[true, true]], "...it is once the game goes on (%s)" % [talks.get("seen")])
	game.queue_free()
	talks.queue_free()
	await get_tree().process_frame
