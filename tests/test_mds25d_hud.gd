extends "res://tests/test_case.gd"
## [MDS25DHud]: MDSHud with marks of health of the game's own: each shape and a picture draw, and it
## still shows the player's health.

const Fixture := preload("res://tests/game_fixture.gd")

func _run() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	var kit := MDSGameplay.new()
	game.add_child(kit)
	var layer := CanvasLayer.new()
	game.add_child(layer)
	var hud := MDS25DHud.new()
	layer.add_child(hud)
	add_child(game)
	await game.room_loaded
	var drawn := [0]
	hud.draw.connect(func() -> void: drawn[0] += 1)
	for m: String in MDS25DHud.Mark:
		var was: int = drawn[0]
		hud.mark = MDS25DHud.Mark[m]
		await get_tree().process_frame
		await get_tree().process_frame
		check(drawn[0] > was, "health drawn as %s" % m.to_lower())
	hud.full_mark = PlaceholderTexture2D.new()
	hud.queue_redraw()
	await get_tree().process_frame
	check(hud.get_health().y > 0 and hud is MDSHud, "it shows the player's health (%s), as MDSHud does" % hud.get_health())
	for wide: float in [0.5, 1.0]:
		check(Geometry2D.triangulate_polygon(MDS25DHud._drop(Vector2.ZERO, 14.0, wide)).size() > 0, "a drop can be filled")
		check(Geometry2D.triangulate_polygon(MDS25DHud._blade(Vector2.ZERO, 14.0, wide)).size() > 0, "a leaf can be filled")
	game.queue_free()
	await get_tree().process_frame
