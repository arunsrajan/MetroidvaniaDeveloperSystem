extends "res://tests/test_case.gd"
## MDSSecretCover: takes the room's foreground over a hidden place when the game runs, fades it as
## the player walks in, has no collision, counts as a secret toward completion and stays open after
## leaving the room and after a save and load.

const Fixture := preload("res://tests/game_fixture.gd")
const AT := Vector2(850, 450)

var game: MDSWorldGame
var found := [0]

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	check(MDSSoundBank.DEFAULT_EVENTS.has(&"secret_found"), "the sound bank has a secret_found event")
	var placed := MDSRoomObjects.gameplay_object("secret_cover", Vector2(300, 0), 576)
	check(placed is MDSSecretCover and MDSCollectibles.kind_of(placed) == "secret", "the Room view can place one, and it counts as a secret")
	placed.free()
	Fixture.build()
	_add_cover()
	game = _game()
	add_child(game)
	await game.room_loaded
	await physics_frames(5)
	var cover := game.room_node.get_node_or_null("Secret") as MDSSecretCover
	check(cover != null, "the room has the cover")
	if not cover:
		return
	cover.revealed.connect(func() -> void: found[0] += 1)
	var fg := game.room_node.get_node("Foreground") as TileMapLayer
	check(cover.tiles != null and cover.tiles.get_used_cells().size() == 4, "it takes the 4 foreground tiles inside it (%d)" % (cover.tiles.get_used_cells().size() if cover.tiles else -1))
	check(fg.get_used_cells() == [Vector2i(10, 10)], "the foreground keeps the tile outside it")
	check(cover.get_node_or_null("Inside") is Sprite2D, "it takes the foreground stamp inside it")
	check(game.room_node.get_node_or_null("MDSItems/StampsForeground/Outside") is Sprite2D, "and leaves the one outside")
	check(cover.collision_layer == 0 and not cover.monitorable, "it has no collision")
	var c := game.completion()
	check(c.secrets.total == 1 and c.secrets.found == 0, "completion counts it as a secret, not yet found")
	check(cover.modulate.a == 1.0 and cover.visible, "it covers the place until the player walks in")
	var p := game.player
	p.global_position = AT + Vector2(-140, 60)
	p.velocity = Vector2.ZERO
	await physics_frames(3)
	check(not p.test_move(p.global_transform, Vector2(120, 0)), "nothing stops the player walking in")
	p.global_position = AT + Vector2(0, 40)
	await physics_frames(4)
	check(cover.is_revealed and found[0] == 1, "walking in reveals it, once")
	await physics_frames(12)
	check(cover.modulate.a == 0.0 and not cover.visible, "it fades away")
	check(game.completion().secrets.found == 1, "and counts as found")
	game.load_room("Garden_02", "left1")
	await game.room_loaded
	game.load_room("Garden_01", "right1")
	await game.room_loaded
	await physics_frames(3)
	_check_open("after leaving the room and coming back")
	var save := game.get_save_data()
	game.queue_free()
	await get_tree().process_frame
	game = _game()
	add_child(game)
	await game.room_loaded
	game.set_save_data(save)
	await game.room_loaded
	await physics_frames(3)
	_check_open("after a save and a load")
	check(game.completion().secrets.found == 1, "it still counts as found after a save and a load")
	game.queue_free()
	await get_tree().process_frame

func _check_open(when: String) -> void:
	var cover := game.room_node.get_node_or_null("Secret") as MDSSecretCover
	check(cover != null and cover.is_revealed and not cover.visible, "it stays open %s" % when)
	var fg := game.room_node.get_node("Foreground") as TileMapLayer
	check(fg.get_used_cells() == [Vector2i(10, 10)], "its tiles stay hidden %s" % when)

func _game() -> MDSWorldGame:
	var g := Fixture.make_game()
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	g.add_child(kit)
	g.remove_child(g.player)
	g.player.free()
	var pl: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	g.add_child(pl)
	g.player = pl
	return g

## Garden_01 gets a Foreground layer (4 tiles under the cover, 1 away from it), a foreground stamp
## under it and one away from it, and the cover.
func _add_cover() -> void:
	var path := Fixture.DIR + "/garden_01.tscn"
	var root: Node = (load(path) as PackedScene).instantiate()
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.1, 0.1, 0.12))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(32, 32)
	src.create_tile(Vector2i.ZERO)
	ts.add_source(src, 0)
	var fg := TileMapLayer.new()
	fg.name = "Foreground"
	fg.tile_set = ts
	fg.z_index = 20
	root.add_child(fg)
	# Cells (26, 13), (27, 13), (26, 14), (27, 14): middles at 848..880, 432..464, under the cover.
	for cell in [Vector2i(26, 13), Vector2i(27, 13), Vector2i(26, 14), Vector2i(27, 14), Vector2i(10, 10)]:
		fg.set_cell(cell, 0, Vector2i.ZERO)
	var items := Node2D.new()
	items.name = "MDSItems"
	root.add_child(items)
	var stamps := Node2D.new()
	stamps.name = "StampsForeground"
	stamps.z_index = 24
	items.add_child(stamps)
	for n in [["Inside", AT + Vector2(-20, 10)], ["Outside", Vector2(300, 300)]]:
		var s := Sprite2D.new()
		s.name = n[0]
		s.position = n[1]
		stamps.add_child(s)
	var cover := MDSSecretCover.new()
	cover.name = "Secret"
	cover.position = AT
	cover.size = Vector2(160, 160)
	cover.fade_time = 0.05
	root.add_child(cover)
	for n in [fg, items, stamps, cover]:
		n.owner = root
	for s in stamps.get_children():
		s.owner = root
	check(save_scene(root, path) == OK, "Garden_01 saved with its cover")
	root.free()
	load_fresh(path)
