extends "res://tests/test_case.gd"
## The generate dialogs' Already has abilities carry into the game: the Dungeon and World
## generators write what the player has in the start area to the world (start_abilities), the
## dialogs open with them ticked, the Progress analysis counts them from the start, and the game
## gives them on a fresh start, on a new game and with every save loaded, as does a player played
## without a game.

const Fixture := preload("res://tests/game_fixture.gd")
const SAVE := "user://mds_test_start_abilities.json"
const KEY := "metroidvania_developer_system/world_file"

func _run() -> void:
	_world_setting()
	_dungeon()
	_world_generator()
	_analysis()
	await _dialogs()
	await _game()
	_player_without_game()

func _world_setting() -> void:
	var world := MDSWorld.new()
	check(world.get_start_abilities().is_empty(), "a world starts the player with nothing")
	world.set_start_abilities(PackedStringArray(["wall_jump", "Double Jump", "wall_jump"]))
	check(Array(world.get_start_abilities()) == ["wall_jump", "double_jump"], "start abilities are kept as ability ids, once each")
	var copy := MDSWorld.new()
	copy.data = JSON.parse_string(JSON.stringify(world.data))
	check(Array(copy.get_start_abilities()) == ["wall_jump", "double_jump"], "and saved with the world")

func _dungeon() -> void:
	var world := MDSWorld.new()
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.flowing()
	gen.seed_value = 8
	gen.held = PackedStringArray(["wall_jump", "glide"])
	var r := gen.generate(world, "First Reach", Vector2i.ZERO)
	check(r.ok and world.get_start_room() in r.rooms, "a dungeon in an empty world holds its start")
	check(Array(world.get_start_abilities()) == ["wall_jump", "glide"], "and the world starts the player with its Already has abilities")
	# Another area, the game starting elsewhere: what the player has on arriving there was found on the way.
	var other := MDSDungeonGenerator.new()
	other.profile = MDSStyleProfile.flowing()
	other.seed_value = 9
	other.held = PackedStringArray(["dash"])
	var r2 := other.generate(world, "Second Reach", Vector2i.ZERO)
	check(r2.ok and not world.get_start_room() in r2.rooms, "a second dungeon doesn't hold the start")
	check(Array(world.get_start_abilities()) == ["wall_jump", "glide"], "so the start abilities stay as they were")

func _world_generator() -> void:
	var world := MDSWorld.new()
	var gen := MDSWorldGenerator.new()
	gen.area_count = 2
	gen.seed_value = 2
	gen.held = PackedStringArray(["double_jump"])
	var r := gen.generate(world, Vector2i.ZERO)
	check(r.ok and world.get_start_room() == r.start, "a world generated starts in its first area")
	check(Array(world.get_start_abilities()) == ["double_jump"], "with the World dialog's Already has abilities")
	# Over a world that starts elsewhere, the new areas don't change what the game starts with.
	var old := MDSWorld.new()
	var cell := old.get_paint_cell()
	old.add_room("Old", Rect2(Vector2.ZERO, cell * Vector2(12, 8)), 0, "Old Town")
	old.set_start_room("Old")
	var r2 := gen.generate(old, Vector2i.ZERO)
	check(r2.ok and old.get_start_room() == "Old" and old.get_start_abilities().is_empty(), "areas added to a world that starts elsewhere leave its start abilities alone")

func _analysis() -> void:
	var world := MDSWorld.new()
	var a := world.add_room("A", Rect2(0, 0, 1152, 648), 0, "")
	var b := world.add_room("B", Rect2(1152, 0, 1152, 648), 0, "")
	world.get_gates(a)["right1"] = {"pos": [1152, 520], "side": "right"}
	world.get_gates(b)["left1"] = {"pos": [0, 520], "side": "left"}
	world.connect_gates(a, "right1", b, "left1")
	world.set_gate_value(a, "right1", "requires", ["wall_jump"])
	world.set_start_room(a)
	var before := MDSAnalysis.new(MDSGraph.from_world(world, {}), world, {})
	before.find_quests = false
	before.run()
	check(not before.sphere_of.has(b), "a door needing wall jump keeps the player out with nothing to start with")
	world.set_start_abilities(PackedStringArray(["wall_jump"]))
	var after := MDSAnalysis.new(MDSGraph.from_world(world, {}), world, {})
	after.find_quests = false
	after.run()
	check(int(after.sphere_of.get(b, -1)) == 0, "starting with wall jump, the Progress analysis reaches it from the start")

func _dialogs() -> void:
	var world := MDSWorld.new()
	world.set_start_abilities(PackedStringArray(["wall_jump"]))
	var d := MDSDungeonGenerateDialog.new()
	add_child(d)
	d.setup(world, Vector2i.ZERO, 0)
	var gen := d.make_generator()
	check("wall_jump" in gen.held and not "wall_jump" in gen.abilities, "the Dungeon dialog opens with the world's start abilities ticked Already has")
	d.queue_free()
	var w := MDSWorldGenerateDialog.new()
	add_child(w)
	w.setup(world, Vector2i.ZERO, 0)
	var wgen := w.make_generator()
	check("wall_jump" in wgen.held and not "wall_jump" in wgen.abilities, "so does the World dialog")
	w.queue_free()
	await get_tree().process_frame

func _game() -> void:
	_clean()
	var world := Fixture.build()
	world.set_start_abilities(PackedStringArray(["wall_jump", "glide"]))
	world.save()
	MDSWorld._cache.erase(Fixture.WORLD)
	var game := Fixture.make_game("", SAVE)
	var gained: Array = []
	game.ability_gained.connect(func(a: String) -> void: gained.append(a))
	add_child(game)
	await game.room_loaded
	check(game.has_ability("wall_jump") and game.has_ability("glide") and not game.has_ability("dash"), "a fresh game starts the player with the world's start abilities")
	check(gained.is_empty(), "quietly, as never found")
	game.grant_ability("dash")
	check(game.save_game() == OK, "save")
	game.abilities.clear()
	check(game.load_game(), "load")
	await game.room_loaded
	check(game.has_ability("wall_jump") and game.has_ability("glide") and game.has_ability("dash"), "a save brings back what was found, with the start abilities")
	game.new_game()
	await game.room_loaded
	check(game.has_ability("wall_jump") and game.has_ability("glide") and not game.has_ability("dash"), "a new game starts with them again and forgets what was found")
	game.set_save_data({"room": "Garden_01"})
	await game.room_loaded
	check(game.has_ability("wall_jump") and game.has_ability("glide"), "a save made before the world started the player with them gets them too")
	game.queue_free()
	await get_tree().process_frame
	_clean()
	Fixture.build()

func _player_without_game() -> void:
	var had := ProjectSettings.has_setting(KEY)
	var was: Variant = ProjectSettings.get_setting(KEY) if had else null
	var world := Fixture.build()
	world.set_start_abilities(PackedStringArray(["wall_jump"]))
	world.save()
	MDSWorld._cache.erase(Fixture.WORLD)
	ProjectSettings.set_setting(KEY, Fixture.WORLD)
	var player := MDSPlayer.new()
	check(player.has_ability("wall_jump") and not player.has_ability("dash"), "a player played without a game has the project world's start abilities")
	player.free()
	if had:
		ProjectSettings.set_setting(KEY, was)
	else:
		ProjectSettings.clear(KEY)
	MDSWorld._cache.erase(Fixture.WORLD)
	Fixture.build()

func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
