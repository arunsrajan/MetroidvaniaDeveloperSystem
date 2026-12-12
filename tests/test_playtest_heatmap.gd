extends "res://tests/test_case.gd"
## Playtest heatmaps. The game counts the deaths and the time spent in each room into its
## exploration file (MDSWorldGame.room_deaths, room_seconds, note_death), and the editor's World
## map shows them with its Playtest colours: each room from cool to hot by its time, its deaths
## as a number, a legend and a summary.
##
## The world: Hall_01 (start) | Well_01 | Shrine_01, side by side.

const DIR := TMP + "/playtest_heatmap"
const WORLD := DIR + "/heat.mdsworld.json"
const EXPLORED := DIR + "/heat_exploration.json"
const PLAYER := "extends CharacterBody2D\n"

var world: MDSWorld

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR.path_join(f)))
	world = MDSWorld.new()
	world.path = WORLD
	world.data.name = "Heat"
	MDSTilesetFactory.get_or_create(DIR + "/tiles.tres")
	world.set_setting("room_tileset", DIR + "/tiles.tres")
	var room := world.get_default_room_size()
	var ids := ["Hall_01", "Well_01", "Shrine_01"]
	for i in ids.size():
		world.add_room(ids[i], Rect2(Vector2(i * room.x, 0), room), 0)
		MDSWorldSceneTools.create_scene_for_room(world, ids[i], DIR + "/%s.tscn" % ids[i].to_snake_case())
	world.set_start_room("Hall_01")
	world.save()
	await _playing()
	await _again()
	await _editor_map()
	_durations()

func _game() -> MDSWorldGame:
	var game := MDSWorldGame.new()
	game.world_file = WORLD
	game.starting_room = "Hall_01"
	game.fade_time = 0.0
	game.gate_cooldown = 0.0
	game.load_on_start = false
	game.save_file = DIR + "/save.json"
	game.exploration_file = EXPLORED
	var s := GDScript.new()
	s.source_code = PLAYER
	s.reload()
	var player: CharacterBody2D = s.new()
	player.name = "Player"
	player.add_to_group(&"player", true)
	game.add_child(player)
	game.player = player
	return game

func _file() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXPLORED))
	return data if data is Dictionary else {}

func _playing() -> void:
	var game := _game()
	var kit := MDSGameplay.new()
	kit.death_delay = 5.0
	game.add_child(kit)
	add_child(game)
	await game.room_loaded
	# Time played is counted in physics steps: 24 of them are 0.4 s, however busy the machine.
	await physics_frames(24)
	game.load_room("Well_01")
	await game.room_loaded
	var data := _file()
	var hall := float(data.get("seconds", {}).get("Hall_01", 0.0))
	check(hall >= 0.35 and hall < 5.0, "the time in a room is written when the player leaves it (%.2f s)" % hall)
	check(not data.get("seconds", {}).has("Shrine_01"), "a room never entered has no time")
	check(game._exploration_timer != null and game._exploration_timer.wait_time <= 15.0, "and it is written now and then while the player stays (a playtest stopped from the editor)")
	kit.on_player_died(game.player)
	check(int(game.room_deaths.get("Well_01", 0)) == 1, "a death counts for the room the player died in")
	check(int(_file().get("deaths", {}).get("Well_01", 0)) == 1, "and is written at once")
	game.note_death("Well_01")
	game.note_death("Hall_01")
	check(int(_file().deaths.Well_01) == 2 and int(_file().deaths.Hall_01) == 1, "each one counts")
	game.queue_free()
	await get_tree().process_frame

func _again() -> void:
	var game := _game()
	add_child(game)
	await game.room_loaded
	check(int(game.room_deaths.get("Well_01", 0)) == 2 and float(game.room_seconds.get("Hall_01", 0.0)) >= 0.35, "a restarted game goes on counting from the file")
	await physics_frames(12)
	game.load_room("Well_01")
	await game.room_loaded
	game.load_room("Hall_01")
	await game.room_loaded
	var data := _file()
	check(float(data.seconds.get("Hall_01", 0.0)) >= 0.53, "times add up over playtests (%.2f s)" % float(data.seconds.get("Hall_01", 0.0)))
	check(MDSWorldGame.read_exploration(world, DIR).has("deaths"), "the editor reads them with the rest of the exploration file")
	# Give the editor a clear picture: Hall has the most time, Well the deaths.
	game.room_seconds = {"Hall_01": 120.0, "Well_01": 30.0}
	game.room_deaths = {"Well_01": 3}
	game._save_exploration()
	var saved := _file()
	game.reset_exploration()
	check(game.room_deaths.is_empty() and game.room_seconds.is_empty(), "a new game forgets them")
	game.queue_free()
	await get_tree().process_frame
	var f := FileAccess.open(EXPLORED, FileAccess.WRITE)
	f.store_string(JSON.stringify(saved))
	f.close()

func _editor_map() -> void:
	var canvas := MDSWorldCanvas.new()
	canvas.size = Vector2(900, 500)
	canvas.exploration_dir = DIR
	add_child(canvas)
	canvas.set_data(world, null, {})
	check(canvas.explored.is_empty(), "the World map reads nothing until asked")
	canvas.set_color_mode(MDSMapCanvas.ColorMode.PLAYTEST)
	check(canvas.explored.get("file", "") == EXPLORED, "the Playtest colours read the last playtest")
	check(is_equal_approx(canvas.playtest_seconds("Hall_01"), 120.0) and canvas.playtest_deaths("Well_01") == 3, "with each room's time and deaths")
	var hall := canvas.get_room_color("Hall_01")
	var well := canvas.get_room_color("Well_01")
	var shrine := canvas.get_room_color("Shrine_01")
	check(hall.is_equal_approx(MDSWorldCanvas.COLOR_PLAYTEST_HOT), "the room with the most time is hot")
	check(well.r < hall.r and well.b > hall.b and not well.is_equal_approx(MDSWorldCanvas.COLOR_PLAYTEST_COOL), "one with a quarter of it is cooler")
	check(shrine.is_equal_approx(MDSWorldCanvas.COLOR_PLAYTEST_NONE), "one with no time is dark")
	var legend := canvas.get_legend()
	check(legend.any(func(item: Array) -> bool: return str(item[0]).contains("2m 00s")), "the legend gives the most time")
	check(legend.any(func(item: Array) -> bool: return str(item[0]).contains("Deaths")), "and says how deaths show")
	var summary := canvas.playtest_summary()
	check(summary.contains("most time in Hall_01 (2m 00s)") and summary.contains("most deaths in Well_01 (3)") and summary.contains("3 deaths in all"), "a summary for the status bar: %s" % summary)
	canvas.fit_to_layer()
	canvas.redraw()
	await get_tree().process_frame
	canvas.set_color_mode(MDSMapCanvas.ColorMode.AREA)
	check(not canvas.get_room_color("Hall_01").is_equal_approx(MDSWorldCanvas.COLOR_PLAYTEST_HOT), "another colour mode leaves them")
	var empty := MDSWorldCanvas.new()
	empty.exploration_dir = DIR + "/nothing_here"
	add_child(empty)
	empty.set_data(world, null, {})
	empty.set_color_mode(MDSMapCanvas.ColorMode.PLAYTEST)
	check(empty.playtest_summary().begins_with("No playtest times yet") and empty.get_room_color("Hall_01").is_equal_approx(MDSWorldCanvas.COLOR_PLAYTEST_NONE), "with no playtest, it says so and every room is dark")
	canvas.queue_free()
	empty.queue_free()
	await get_tree().process_frame

func _durations() -> void:
	check(MDSWorldCanvas.duration_text(45.2) == "45s" and MDSWorldCanvas.duration_text(125) == "2m 05s" and MDSWorldCanvas.duration_text(3780) == "1h 03m", "durations in words")
