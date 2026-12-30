extends "res://tests/test_case.gd"
## Menu themes (MDSMenuTheme): the looks of the pause menu's Map and Inventory tabs.
## - five templates suit 2D games and five 2.5D ones, each readable, with a focus that can be seen;
## - a world with none has the kit's own menus, unchanged;
## - a game shows the theme its developer picked (the world setting menu_theme), or the menu's own,
##   and nothing in the menu lets the player pick another;
## - every inventory layout lists the items as buttons, uses them, and is walked with ui_* actions;
## - clicks on a themed map still point at the right place;
## - the dialog shows them, gives the game one as an undoable step, and changes only copies.

const Fixture := preload("res://tests/game_fixture.gd")

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	var size_before := get_window().size
	get_window().size = Vector2i(1152, 648)
	_templates()
	await _playing()
	await _layouts()
	await _dialog()
	get_window().size = size_before
	get_tree().paused = false

func _lum(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)

func _ratio(a: Color, b: Color) -> float:
	return (maxf(_lum(a), _lum(b)) + 0.05) / (minf(_lum(a), _lum(b)) + 0.05)

func _templates() -> void:
	var by_kind := {MDSMenuTheme.MadeFor.GAMES_2D: 0, MDSMenuTheme.MadeFor.GAMES_25D: 0}
	var looks: Dictionary = {}
	for p in MDSMenuTheme.templates():
		var t := MDSMenuTheme.load_from(p)
		if not check(t != null, "%s loads" % p):
			continue
		by_kind[t.made_for] += 1
		looks[t.rooms] = true
		check(not t.title.is_empty() and not t.suits.is_empty() and t.title_font and t.body_font, "%s has a name, its type of game and its type" % t.title)
		var panel := Color(t.panel, 1.0).lerp(t.panel_tone, 0.3 * t.panel_strength)
		for pair: Array in [[t.text, panel, "text"], [t.text_dim, panel, "small text"], [t.accent, panel, "headings"], [t.text, t.slot, "names on items"], [t.tab_text, t.tab, "tabs"], [t.tab_open_text, t.tab_open, "the open tab"], [t.button_text, t.button, "buttons"]]:
			check(_ratio(pair[0], pair[1]) >= 4.5, "%s: %s can be read (%.1f)" % [t.title, pair[2], _ratio(pair[0], pair[1])])
		check(_ratio(t.focus, panel) >= 3.0 and _ratio(t.focus, t.slot) >= 3.0, "%s: the focus can be seen" % t.title)
	check(by_kind.values() == [5, 5], "five for 2D games, five for 2.5D ones (%s)" % [by_kind.values()])
	check(looks.size() == 10, "each draws its rooms in its own way (%d)" % looks.size())

func _game(theme_path: String) -> MDSWorldGame:
	var world := Fixture.build()
	if not theme_path.is_empty():
		world.set_setting(MDSMenuTheme.SETTING, theme_path)
		world.save()
	MDSWorld._cache.erase(Fixture.WORLD)
	var game := MDSWorldGame.new()
	game.world_file = Fixture.WORLD
	game.exploration_file = ""
	var player := CharacterBody2D.new()
	player.name = "Player"
	game.add_child(player)
	game.player = player
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	var ui := CanvasLayer.new()
	game.add_child(ui)
	var menu := MDSPauseMenu.new()
	menu.name = "PauseMenu"
	ui.add_child(menu)
	add_child(game)
	for i in 4:
		await get_tree().process_frame
	for e: Array in [["gate_key", 0, 1], ["red_flask", 1, 2], ["heart", 3, 1], ["page", 4, 3]]:
		var d := MDSItemData.new()
		d.id = e[0]
		d.display_name = str(e[0]).capitalize()
		d.description = "About " + d.display_name
		d.category = e[1]
		kit.register_item(d)
		kit.add_item(e[0], e[2])
	return game

func _menu(game: MDSWorldGame) -> MDSPauseMenu:
	return game.find_children("*", "MDSPauseMenu", true, false)[0]

func _end(game: MDSWorldGame) -> void:
	_menu(game).close()
	game.queue_free()
	await get_tree().process_frame

## Every word the controls under [param root] show or offer.
func _words(root: Node, out: Array = []) -> Array:
	for n in root.get_children(true):
		if n is Label or n is Button:
			out.append(str(n.text))
			out.append(str(n.tooltip_text))
		if n is OptionButton:
			for i in n.item_count:
				out.append(n.get_item_text(i))
		_words(n, out)
	return out

func _playing() -> void:
	var game := await _game("")
	var menu := _menu(game)
	menu.open(MDSPauseMenu.Tab.INVENTORY)
	check(menu.get_menu_theme() == null and menu.map.menu_theme == null and menu.tabs.theme == null and menu.map.material == null, "a world without a theme has the kit's own menus")
	check(menu.inventory.get_buttons().size() == 4 and menu.inventory.get_buttons()[0].text == "Gate Key" and menu.find_children("*", "MDSMenuSkin", true, false).is_empty(), "its inventory is the list it was")
	await _end(game)

	var templates := MDSMenuTheme.templates()
	var picked := templates[7]
	game = await _game(picked)
	menu = _menu(game)
	var chosen := MDSMenuTheme.load_from(picked)
	for tab in MDSPauseMenu.TAB_NAMES.size():
		menu.open(tab)
		await get_tree().process_frame
		check(menu.get_menu_theme() == chosen and menu.map.menu_theme == chosen and menu.tabs.theme == chosen.get_theme(), "%s is in the theme picked" % MDSPauseMenu.TAB_NAMES[tab])
		menu.close()
	menu.open(MDSPauseMenu.Tab.OPTIONS)
	await get_tree().process_frame
	var words := " / ".join(_words(menu).map(func(w: String) -> String: return w.to_lower()))
	for p in templates:
		check(not words.contains(MDSMenuTheme.load_from(p).title.to_lower()), "the player is offered no %s" % MDSMenuTheme.load_from(p).title)
	check(not words.contains("theme"), "and no choice of theme")
	check(not MDSOptions.new().get_script().get_script_property_list().any(func(p: Dictionary) -> bool: return str(p.name).contains("theme")), "nor do the player's saved options hold one")
	menu.close()
	# Its own, over the world's.
	menu.menu_theme = MDSMenuTheme.load_from(templates[0])
	menu.open(MDSPauseMenu.Tab.MAP)
	check(menu.get_menu_theme() == menu.menu_theme, "a theme on the menu itself goes before the world's")
	menu.menu_theme = null
	check(menu.get_menu_theme() == chosen, "without it, the world's again")
	# The map still points where it is drawn.
	for i in 3:
		await get_tree().process_frame
	var mid := menu.map.size * 0.5
	menu.map.set_zoom(3.0)
	var before := menu.map.screen_to_world(mid)
	menu.map.set_zoom(5.0, mid)
	check(before == Vector2.INF or before.distance_to(menu.map.screen_to_world(mid)) < 2.0, "a themed map zooms about the point under the mouse")
	await _end(game)

	game = await _game("res://nowhere/gone.tres")
	menu = _menu(game)
	menu.open(MDSPauseMenu.Tab.MAP)
	check(menu.get_menu_theme() == null, "a theme that is gone leaves the kit's own menus")
	await _end(game)

func _layouts() -> void:
	var game := await _game("")
	var menu := _menu(game)
	var kit := MDSGameplay.find(game)
	var flask := kit.get_item_data("red_flask")
	flask.effect = MDSItemEffect.new()
	for l in MDSMenuTheme.Layout.values():
		var t := MDSMenuTheme.load_from(MDSMenuTheme.templates()[0]).duplicate() as MDSMenuTheme
		t.layout = l
		t.empty_places = true
		menu.menu_theme = t
		menu.open(MDSPauseMenu.Tab.INVENTORY)
		for i in 3:
			await get_tree().process_frame
		var name: String = MDSMenuTheme.Layout.keys()[l]
		var ids := menu.inventory.get_buttons().map(func(b: Button) -> String: return b.get_meta(&"mds_item"))
		check(ids == ["gate_key", "red_flask", "heart", "page"], "%s lists the items, a category after the other (%s)" % [name, ids])
		var first := menu.inventory.get_buttons()[0]
		check(first.has_focus(), "%s: the first has the focus" % name)
		var seen := {}
		for step in 12:
			var f := get_viewport().gui_get_focus_owner()
			if f and f.has_meta(&"mds_item"):
				seen[f.get_meta(&"mds_item")] = true
			var next := f.find_valid_focus_neighbor(SIDE_RIGHT) if f else null
			if not next or not next.has_meta(&"mds_item"):
				next = f.find_valid_focus_neighbor(SIDE_BOTTOM) if f else null
			if not next or not next.has_meta(&"mds_item"):
				break
			next.grab_focus()
		check(seen.size() == 4, "%s: right and down reach every item (%s)" % [name, seen.keys()])
		var told := menu.inventory.find_children("*", "Label", true, false).map(func(x: Label) -> String: return x.text)
		check("About Page" in told, "%s tells about the item picked" % name)
		menu.close()
	await _end(game)

func _dialog() -> void:
	var world := Fixture.build()
	var d := MDSMenuThemeDialog.new()
	add_child(d)
	d.setup(world)
	await get_tree().process_frame
	check(d._cards.size() >= 10, "the gallery shows the templates (%d)" % d._cards.size())
	check(d.get_used().is_empty() and MDSMenuTheme.load_from(d.path).made_for == MDSMenuTheme.MadeFor.GAMES_2D, "a 2D game's gallery opens on a 2D one")
	var p := MDSMenuTheme.templates()[2]
	d.select(p)
	d.use(p)
	check(str(world.get_setting(MDSMenuTheme.SETTING, "")) == p and MDSMenuTheme.of_world(world).resource_path == p, "Use in this game sets the world's theme")
	world.undo()
	check(d.get_used().is_empty(), "which is a step to undo")
	var before := MDSMenuTheme.load_from(p).accent
	d.change(&"accent", Color.RED)
	check(MDSMenuTheme.load_from(p).accent == before, "a template is not changed")
	var had := DirAccess.dir_exists_absolute(MDSMenuTheme.OWN_DIR)
	var own := d.make_copy("Test theme")
	check(own.begins_with(MDSMenuTheme.OWN_DIR) and d.is_own() and d.path == own, "a copy is the developer's own (%s)" % own)
	d.change(&"accent", Color.RED)
	d.change(&"layout", MDSMenuTheme.Layout.ORBIT)
	d.save()
	var saved := ResourceLoader.load(own, "", ResourceLoader.CACHE_MODE_IGNORE) as MDSMenuTheme
	check(saved.accent == Color.RED and saved.layout == MDSMenuTheme.Layout.ORBIT and MDSMenuTheme.load_from(p).accent == before, "its changes are saved, and the template is as it was")
	d.undo()
	d.undo()
	check(d.shown.accent == before, "changes are undone one by one")
	d.queue_free()
	DirAccess.remove_absolute(own)
	if not had:
		DirAccess.remove_absolute(MDSMenuTheme.OWN_DIR)
	await get_tree().process_frame
