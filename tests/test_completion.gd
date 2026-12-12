extends "res://tests/test_case.gd"
## Completion: items found, bosses beaten and rooms visited, per area and overall, as a percentage
## weighted by the world setting "completion" (items and bosses by default). A world never
## scanned is indexed from its room scenes when the game first needs it. The pause menu's map shows
## the line, the map the areas' percentages, and save slots a summary.

const Fix := preload("res://tests/collectibles_fixture.gd")
const Fixture := preload("res://tests/game_fixture.gd")

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_math()
	await _game()

func _math() -> void:
	var t := {"items": {"total": 4, "found": 1}, "bosses": {"total": 1, "found": 1}, "rooms": {"total": 3, "found": 3}, "secrets": {"total": 0, "found": 0}}
	var w := {"items": 1.0, "bosses": 1.0, "rooms": 0.0, "secrets": 0.0}
	check_near(MDSCollectibles.percent(t, w), 62.5, 0.01, "items 1/4 and bosses 1/1, equally")
	w.rooms = 2.0
	check_near(MDSCollectibles.percent(t, w), 81.25, 0.01, "rooms weighted twice")
	w.secrets = 5.0
	check_near(MDSCollectibles.percent(t, w), 81.25, 0.01, "a total with nothing in it doesn't count")
	check(MDSCollectibles.percent(t, {}) == 100.0, "nothing counted: 100")
	var world := MDSWorld.new()
	check(MDSCollectibles.weights(world) == {"items": 1.0, "bosses": 1.0, "rooms": 0.0, "secrets": 0.0}, "by default items and bosses count")
	world.set_setting("completion", {"rooms": 1, "bosses": 0})
	var ww := MDSCollectibles.weights(world)
	check(ww.rooms == 1.0 and ww.bosses == 0.0 and ww.items == 1.0, "the world setting changes them")

func _game() -> void:
	Fix.build() # no index: never scanned in the editor
	var game := Fixture.make_game("", "")
	game.world_file = Fix.WORLD
	game.map_view.world_file = Fix.WORLD
	game.map_view.show_area_completion = true
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	var changes := [0]
	game.completion_changed.connect(func() -> void: changes[0] += 1)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	var c := game.completion()
	check(MDSCollectibles.has_index(game.world), "a world never scanned is indexed from its scenes")
	check(c.items.total == 4 and c.items.found == 0 and c.bosses.total == 1 and c.rooms.found == 1, "nothing found yet, one room visited (%s)" % [c])
	check_near(c.percent, 0.0, 0.01, "0%")
	check(changes[0] >= 1, "entering a room tells")
	var before: int = changes[0]
	(game.room_node.get_node("Items/RedKey") as MDSPickup).collect()
	check(changes[0] > before, "an item found tells")
	c = game.completion()
	check(c.items.found == 1 and c.by_area.Woods.items.found == 1, "the key counts, in its area")
	check_near(c.percent, 12.5, 0.01, "1 of 4 items and no boss: 12.5%")
	check_near(float(game.map_view.area_completion.get("Woods", -1.0)), 33.3, 0.1, "the map knows the Woods' completion (%s)" % [game.map_view.area_completion])
	game.defeat_boss("golem")
	c = game.completion()
	check(c.bosses.found == 1, "a boss beaten counts, any letter case")
	check_near(c.percent, 62.5, 0.01, "62.5%")
	game.store_object("Woods_02/SecretWall")
	check(game.completion().secrets.found == 1, "a secret wall broken counts as a secret")
	check_near(game.completion().percent, 62.5, 0.01, "but not toward the percentage by default")
	var line := MDSPauseMenu.completion_text(game.completion())
	check(line == "62% complete  ·  Items 1 / 4  ·  Bosses 1 / 1", "the pause menu's line over the map ('%s')" % line)
	check(MDSPauseMenu.completion_text({}) == "", "nothing to count: no line")
	var data := game.get_save_data()
	check(data.summary.percent == 62.5 and data.summary.items == [1, 4] and data.summary.area == "Woods", "a save has a summary (%s)" % [data.summary])
	game.queue_free()
	await get_tree().process_frame
