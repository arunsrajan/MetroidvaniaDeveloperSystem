extends "res://tests/test_case.gd"
## The collectibles index and the map's item marks: the scan lists every item, upgrade, ability,
## map and secret wall a player can find (pickups that come back every visit aside), the World
## panel writes the list into the world file, and the map marks each item open until it is taken,
## then ticked. A map pickup, a map board or a map bought in a shop shows an area's rooms.

const Fix := preload("res://tests/collectibles_fixture.gd")
const Fixture := preload("res://tests/game_fixture.gd")
const EXPLORED := Fix.DIR + "/items_exploration.json"

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	if FileAccess.file_exists(EXPLORED):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(EXPLORED))
	var world := Fix.build()
	_collect(world)
	var db := await _scan(world)
	_index(world, db)
	_validator(world, db)
	_map_view(world)
	await _game()

func _collect(world: MDSWorld) -> void:
	var root := Fix.room(world, "Woods_02")
	var list := MDSCollectibles.collect("Woods_02", root)
	var kinds := list.map(func(e: Dictionary) -> String: return e.kind)
	check(kinds == ["health", "secret", "map"], "a room's collectibles: the fragment, the secret wall and the map, not the wall that needs the dash (%s)" % [kinds])
	check(list[0].id == "Woods_02/Heart" and list[0].item == "health_fragment" and list[0].position == [200.0, 200.0], "each with its object id, item and place (%s)" % [list[0]])
	check(list[2].get("area", "") == "Caves", "a map says which area")
	root.free()
	root = Fix.room(world, "Woods_01")
	list = MDSCollectibles.collect("Woods_01", root)
	check(list.size() == 1 and list[0].id == "Woods_01/Items/RedKey" and list[0].position == [400.0, 300.0], "a key in a group: its path and its place in the room (%s)" % [list])
	check(MDSCollectibles.loose_pickups(root) == PackedStringArray(["Loose"]), "a pickup that comes back every visit is left out and noted, currency isn't")
	var key := root.get_node("Items/RedKey")
	key.set_meta(&"mds_object_id", "custom_key")
	check(MDSCollectibles.object_id("Woods_01", key, root) == "custom_key", "an object id of its own wins")
	root.free()

func _scan(world: MDSWorld) -> Dictionary:
	var scanner := MDSSceneScanner.new(world.get_default_room_size())
	scanner.require_room_instance = false
	var paths: Array[String] = []
	for id in world.get_room_ids():
		paths.append(world.get_scene_path(id))
	var db: Dictionary = await scanner.scan_paths(paths)
	var meta: Dictionary = db.get(world.get_scene_path("Woods_01"), {})
	check(meta.get("items", []).size() == 1 and str(meta.items[0].id) == "/Items/RedKey", "the scan lists the items (%s)" % [meta.get("items", [])])
	check(Array(meta.get("loose_pickups", [])) == ["Loose"], "and the pickups that come back")
	return db

func _index(world: MDSWorld, db: Dictionary) -> void:
	check(not MDSCollectibles.has_index(world), "a world never scanned has no index")
	var lists := MDSCollectibles.lists_from_scan(world, db)
	check(lists["Woods_01"][0].id == "Woods_01/Items/RedKey", "the room's id goes in front of the scanned ids")
	check(MDSCollectibles.write_index(world, lists), "written into the world")
	check(not MDSCollectibles.write_index(world, lists), "a second scan with nothing new changes nothing")
	world.save()
	var again := MDSWorld.load_world(Fix.WORLD)
	check(MDSCollectibles.has_index(again) and MDSCollectibles.of_room(again, "Caves_01")[0].kind == "ability", "kept in the world file, room by room")
	var t := MDSCollectibles.totals(again)
	check(t.items.total == 4 and t.secrets.total == 1 and t.bosses.total == 1 and t.rooms.total == 3 and t.currency.total == 0, "totals: 4 items, 1 secret, 1 boss, 3 rooms (%s)" % [t])
	check(t.by_area.Woods.items.total == 3 and t.by_area.Caves.items.total == 1 and t.by_area.Caves.bosses.total == 1, "and by area")

func _validator(world: MDSWorld, db: Dictionary) -> void:
	var graph := MDSGraph.from_world(world, db)
	var analysis := MDSAnalysis.new(graph, world, db).run()
	var issues := MDSWorldValidator.run(world, analysis, db)
	var loose := issues.filter(func(i: Dictionary) -> bool: return str(i.message).contains("come back every visit"))
	check(loose.size() == 1 and loose[0].room_id == "Woods_01" and loose[0].severity == MDSValidator.Severity.INFO, "the Issues tab notes the pickup that comes back")

func _map_view(world: MDSWorld) -> void:
	var map := MDSWorldMapView.new()
	map.world = world
	check(not map.show_item_marks, "item marks are off unless a game turns them on")
	map.mark_visited("Woods_01")
	check(map.items_shown_in("Woods_01") and not map.items_shown_in("Woods_02"), "items show in the rooms visited")
	map.map_area("Caves")
	check(not map.items_shown_in("Caves_01"), "not on a map found, by default")
	map.item_marks_when = MDSWorldMapView.ItemMarks.MAPPED
	check(map.items_shown_in("Caves_01"), "or on a map found too, when asked")
	map.free()

func _game() -> void:
	var game := Fixture.make_game(EXPLORED, "")
	game.world_file = Fix.WORLD
	game.map_view.world_file = Fix.WORLD
	game.map_view.show_item_marks = true
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	check(game.map_view.found_objects == game.stored_objects, "the map's item marks follow what was taken")
	var key := game.room_node.get_node("Items/RedKey")
	check(game.object_id(key) == "Woods_01/Items/RedKey", "the game's object id is the index's")
	(key as MDSPickup).collect()
	check(game.map_view.found_objects.has("Woods_01/Items/RedKey"), "taken: ticked on the map")
	var mapped: Array = []
	game.area_mapped.connect(func(a: String) -> void: mapped.append(a))
	await game.load_room("Woods_02", "left1")
	var map_pickup := game.room_node.get_node("CavesMap") as MDSMapPickup
	check(map_pickup.get_area() == "Caves", "a map names its area")
	map_pickup.collect()
	check(game.is_area_mapped("Caves") and game.map_view.mapped_areas.has("Caves") and mapped == ["Caves"], "taking it maps the Caves (%s)" % [mapped])
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXPLORED))
	check("Caves" in file.get("mapped_areas", []), "kept in the exploration file at once")
	var effect := MDSMapEffect.new()
	check(effect.apply(game.player), "a map bought in a shop maps the area the player is in")
	check(game.is_area_mapped("Woods") and not effect.apply(game.player), "and isn't used up when it is known already")
	effect.area = "Nowhere"
	check(effect.apply(game.player) and game.is_area_mapped("Nowhere"), "or the area it names")
	var station := MDSMapStation.new()
	station.open_map = false
	station.area = "Deep"
	game.room_node.add_child(station)
	var used: Array = []
	station.used.connect(func(a: String) -> void: used.append(a))
	station.use()
	check(game.is_area_mapped("Deep") and used == ["Deep"], "a map board maps its area, and stays")
	var data := game.get_save_data()
	check("Caves" in data.get("mapped_areas", []), "the save keeps the maps found")
	game.mapped_areas.clear()
	game.set_save_data(data)
	check(game.is_area_mapped("Caves"), "and a load brings them back")
	game.queue_free()
	await get_tree().process_frame
