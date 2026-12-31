extends "res://tests/test_case.gd"
## The health bar (MDSHealthBar, MDSHud.health_look, MDSGameplay.health_unit) and menu themes on
## everything outside the pause menu.
## - a game that says nothing has its marks, its five health and its looks as before;
## - with a health unit a point is many health: hits, healing, upgrades, charms and assist mode go by
##   points, fights take as many hits as before, and saves made without one are brought over;
## - what a hit took stays, then drains; healing flows; little left beats; more health is a longer bar;
## - the HUD, dialogue, shop, title, notices, prompts and the small map wear the game's theme, unless
##   the theme is for the menus only.

const Fixture := preload("res://tests/game_fixture.gd")
const PLAYER := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player.tscn")

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	await _points()
	await _saves()
	_bar_moves()
	await _hud()
	await _looks()
	get_tree().paused = false

func _game(unit := 1, theme_path := "", look := MDSHud.HealthLook.MARKS) -> MDSWorldGame:
	var world := Fixture.build()
	if not theme_path.is_empty():
		world.set_setting(MDSMenuTheme.SETTING, theme_path)
		world.save()
	MDSWorld._cache.erase(Fixture.WORLD)
	var game := MDSWorldGame.new()
	game.world_file = Fixture.WORLD
	game.exploration_file = ""
	game.save_file = ""
	var player := PLAYER.instantiate()
	player.name = "Player"
	game.add_child(player)
	game.player = player
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	kit.health_unit = unit
	game.add_child(kit)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	game.add_child(ui)
	var map := MDSWorldMapView.new()
	map.name = "Map"
	map.world_file = Fixture.WORLD
	map.follow_player = true
	map.size = Vector2(240, 160)
	ui.add_child(map)
	game.map_view = map
	for e: Array in [["AreaTitle", MDSAreaTitle], ["ObjectiveBanner", MDSObjectiveBanner], ["TitleScreen", MDSTitleScreen]]:
		var n: Control = (e[1] as GDScript).new()
		n.name = e[0]
		ui.add_child(n)
	MDSGameplayUi.add_to(ui)
	(ui.get_node("Hud") as MDSHud).health_look = look
	add_child(game)
	for i in 6:
		await get_tree().process_frame
	return game

func _end(game: MDSWorldGame) -> void:
	game.queue_free()
	await get_tree().process_frame
	get_tree().paused = false

func _hit(h: MDSHealth, points: int) -> int:
	h._iframes = 0.0
	return h.take_damage(points)

func _points() -> void:
	var game := await _game()
	var kit := MDSGameplay.find(game)
	var h := MDSHealth.of(game.player)
	check(kit.health_unit == 1 and h.get_max() == 5 and _hit(h, 1) == 1 and h.current == 4, "a game that says nothing has five health and loses one to a hit")
	await _end(game)

	game = await _game(20)
	kit = MDSGameplay.find(game)
	h = MDSHealth.of(game.player)
	check(h.get_max() == 100 and h.current == 100 and kit.player_max_health() == 100, "with a unit of 20 it has 100 (%d of %d)" % [h.current, h.get_max()])
	check(_hit(h, 1) == 20 and h.current == 80 and kit.health == 80, "a hit of one point takes 20")
	check(_hit(h, 2) == 40 and h.current == 40, "one of two takes 40")
	h.damage_taken_multiplier = 0.5
	check(_hit(h, 1) == 10 and h.current == 30, "assist mode's half damage takes half a point")
	h.damage_taken_multiplier = 0.0
	check(_hit(h, 3) <= 1, "and no damage takes none")
	h.damage_taken_multiplier = 1.0
	h.set_current(30)
	h.heal(1)
	check(h.current == 50, "a point of healing gives 20 back")
	MDSHealEffect.new().apply(game.player)
	check(h.current == 70, "so does an item that heals one")
	kit.raise_max_health(1)
	check(h.get_max() == 120 and h.current == 120, "an upgrade adds a point's worth and fills it")
	h.stats.defense = 1
	check(_hit(h, 2) == 20 and _hit(h, 1) == 20, "armor takes whole points off, and leaves one, as ever")
	h.stats.defense = 0
	var charm := MDSEquipmentData.new()
	charm.id = "warm"
	charm.stat_mods = {"max_health": 2}
	charm.slot_cost = 1
	kit.register_item(charm)
	kit.add_item("warm")
	kit.equipped.append("warm")
	kit.equipment_changed.emit()
	check(kit.player_max_health() == 160 and h.get_max() == 160, "a charm of two points adds 40 (%d)" % h.get_max())
	kit.refill()
	var hits := 0
	while not h.is_dead() and hits < 20:
		_hit(h, 1)
		hits += 1
	check(hits == 8, "eight points take eight hits, as eight marks would (%d)" % hits)
	h.revive()
	var poison := MDSStatusEffect.new()
	poison.id = "test_poison"
	poison.damage_per_tick = 1
	poison.tick_interval = 0.1
	poison.duration = 0.15
	h.apply_status(poison)
	h._tick_statuses(0.11)
	check(h.current == 140, "poison's point is worth as much as any (%d)" % h.current)
	await _end(game)

func _saves() -> void:
	var game := await _game(20)
	var kit := MDSGameplay.find(game)
	var h := MDSHealth.of(game.player)
	kit.mds_set_save_data({"version": 2, "quests": {}, "health": 4, "max_health": 6, "currency": 12})
	check(kit.max_health == 120 and kit.health == 80 and h.current == 80 and h.get_max() == 120, "4 of 6 saved before there was a unit are 80 of 120 (%d of %d)" % [kit.health, kit.max_health])
	var d := kit.mds_get_save_data()
	check(int(d.health_unit) == 20 and int(d.health) == 80, "it saves the unit with its health")
	kit.mds_set_save_data(d)
	check(kit.max_health == 120 and kit.health == 80, "which loads as it was")
	kit.mds_set_save_data({"version": 2, "quests": {}, "currency": 3})
	check(kit.max_health == 100 and kit.health == 100, "a save that says nothing of health has it full")
	kit.mds_set_save_data({})
	check(kit.max_health == 100 and kit.health == 100, "and so has a new game")
	await _end(game)
	game = await _game()
	kit = MDSGameplay.find(game)
	kit.mds_set_save_data(d)
	check(kit.max_health == 6 and kit.health == 4, "a game without a unit reads that save as 4 of 6 (%d of %d)" % [kit.health, kit.max_health])
	kit.mds_set_save_data({"version": 2, "quests": {}, "health": 3, "max_health": 7})
	check(kit.max_health == 7 and kit.health == 3, "and its own as ever")
	await _end(game)

func _bar_moves() -> void:
	var shake := MDSOptions.shake
	var b := MDSHealthBar.new()
	b.size = Vector2(300, 16)
	add_child(b)
	b.set_process(false)
	b.show_value(100, 100)
	check(b.get_shown() == Vector2(1, 1) and not b.is_moving(), "it starts as it is, with nothing moving")
	b.show_value(60, 100)
	for i in 12:
		b._process(1.0 / 60.0)
	check(b.get_shown().x < 0.63 and b.get_shown().y > 0.99, "a fifth of a second after a hit the health is gone and its piece still shows (%s)" % b.get_shown())
	for i in 90:
		b._process(1.0 / 60.0)
	check(is_equal_approx(b.get_shown().x, 0.6) and b.get_shown().y < 0.61 and not b.is_moving(), "then the piece has drained (%s)" % b.get_shown())
	b.show_value(90, 100)
	b._process(0.05)
	var part := b.get_shown().x
	check(part > 0.6 and part < 0.85, "healing flows in (%.2f)" % part)
	for i in 90:
		b._process(1.0 / 60.0)
	check(is_equal_approx(b.get_shown().x, 0.9), "up to where it should be")
	check(not b.is_low(), "at 90 of 100 nothing beats")
	b.show_value(20, 100)
	check(b.is_low(), "at 20 it does")
	b.show_value(0, 100)
	check(not b.is_low(), "with nothing left it doesn't")
	b.show_value(100, 100, true)
	check(b.get_shown() == Vector2(1, 1) and not b.is_moving(), "a game loaded shows its health at once")
	b.show_value(60, 100, true)
	b.show_value(60, 120)
	check(is_equal_approx(b.get_shown().x, 0.5) and not b.is_moving(), "a higher maximum loses no health on the way (%s)" % b.get_shown())
	MDSOptions.shake = 0.0
	b.show_value(30, 120)
	b._process(0.016)
	check(b._face.position == Vector2.ZERO, "without screen shake a hit does not jolt it")
	MDSOptions.shake = shake
	for l in MDSMenuTheme.templates():
		b.look = MDSMenuTheme.load_from(l)
		for kind in MDSHealthBar.Kind.values():
			b.kind = kind
			for h: float in [6.0, 7.0, 16.0, 24.0]:
				b.size = Vector2(120, h)
				check(Geometry2D.triangulate_polygon(b._points()).size() >= 3, "%s: a bar %d px high has a shape" % [b.look.title, h])
	b.queue_free()

func _hud() -> void:
	var game := await _game()
	var hud: MDSHud = game.get_node("UI/Hud")
	check(hud.health_look == MDSHud.HealthLook.MARKS and hud.health_bar == null and hud.boss_bar.visible, "without being told, the HUD has its marks and its boss bar")
	check(hud.get_menu_theme() == null and hud.find_children("*", "MDSHealthBar", true, false).is_empty(), "and no theme")
	await _end(game)

	game = await _game(20, "", MDSHud.HealthLook.BAR)
	hud = game.get_node("UI/Hud")
	var kit := MDSGameplay.find(game)
	var h := MDSHealth.of(game.player)
	check(hud.health_bar != null and hud.health_bar.current == 100 and hud.health_bar.maximum == 100, "a HUD with a bar shows 100 of 100")
	var was := hud.health_bar.size.x
	_hit(h, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	check(hud.health_bar.current == 80 and hud.health_bar.is_moving(), "a hit moves it")
	kit.raise_max_health(1)
	was = hud.bar_px * 5.0
	for i in 90:
		hud._process(1.0 / 30.0)
	check_near(hud.health_bar.size.x, was * 1.2, 1.5, "an upgrade makes it a fifth longer")
	hud.bar_max_length = 200.0
	for i in 90:
		hud._process(1.0 / 30.0)
	check_near(hud.health_bar.size.x, 200.0, 0.6, "but never longer than its most")
	var boss := MDSBoss.new()
	boss.boss_name = "The Warden"
	boss.phases = [MDSBossPhase.make(1.0, []), MDSBossPhase.make(0.5, [])]
	var boss_health := MDSHealth.new()
	boss_health.name = "Health"
	boss_health.stats = MDSCombatStats.make(40)
	boss.add_child(boss_health)
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	game.add_child(boss)
	kit.current_boss = "The Warden"
	kit.boss_node = boss
	kit.boss_started.emit("The Warden")
	await get_tree().process_frame
	await get_tree().process_frame
	check(hud.is_boss_bar_shown() and hud.boss_health_bar.is_visible_in_tree() and not hud.boss_bar.visible, "the boss's health is a bar like it")
	check(hud.boss_health_bar.current == 40 and hud.boss_health_bar.marks == PackedFloat32Array([0.5]), "with a mark where its next phase begins (%d, %s)" % [hud.boss_health_bar.current, hud.boss_health_bar.marks])
	hud.health_look = MDSHud.HealthLook.MARKS
	check(hud.health_bar == null and hud.boss_bar.visible, "and it can go back to marks")
	await _end(game)

func _count_boards(root: Node) -> int:
	var n := 0
	for c in root.get_children(true):
		n += (1 if c is MDSMenuBoard else 0) + _count_boards(c)
	return n

func _talk() -> MDSDialogueData:
	var data := MDSDialogueData.new()
	var line := MDSDialogueLine.new()
	line.speaker = "Quill"
	line.text = "Well?"
	line.choices = [{"text": "Yes", "next": -1}]
	data.lines = [line]
	return data

func _looks() -> void:
	# None: nothing wears one.
	var game := await _game()
	var ui := game.get_node("UI")
	var kit_theme := MDSGameplayUi.get_theme()
	var box: MDSDialogueBox = ui.get_node("DialogueBox")
	box.start(_talk())
	(ui.get_node("Toast") as MDSToast).show_text("Something")
	(ui.get_node("AreaTitle") as MDSAreaTitle).show_title("x")
	(ui.get_node("ObjectiveBanner") as MDSObjectiveBanner).show_objective("Go")
	await get_tree().process_frame
	check(box.theme == kit_theme and box.get_menu_theme() == null and _count_boards(ui) == 0, "without a theme the screens have the kit's look (%d boards)" % _count_boards(ui))
	check((ui.get_node("Map") as MDSWorldMapView).menu_theme == null, "and so has the small map")
	box.end()
	var l := Label.new()
	game.add_child(l)
	MDSMenuSkin.dress_prompt(l, l)
	check(not l.has_theme_stylebox_override(&"normal"), "and prompts are plain words")
	await _end(game)

	var path := MDSMenuTheme.templates()[8]
	var look := MDSMenuTheme.load_from(path)
	game = await _game(20, path, MDSHud.HealthLook.BAR)
	ui = game.get_node("UI")
	var hud: MDSHud = ui.get_node("Hud")
	check(hud.get_menu_theme() == look and hud.health_bar.look == look and hud.mana_bar.look == look and hud.boss_health_bar.look == look, "the HUD's bars wear the game's theme")
	check((ui.get_node("Map") as MDSWorldMapView).menu_theme == look and _count_boards(ui.get_node("Map")) == 1, "the small map wears it, on a board")
	box = ui.get_node("DialogueBox")
	for i in 2:
		box.start(_talk())
		box.advance()
		await get_tree().process_frame
		check(box.get_menu_theme() == look and box.theme == look.get_theme() and _count_boards(box) == 1, "the dialogue box does, on one board however often it opens")
		var picks := box.get_choice_buttons()
		check(picks.size() == 1 and picks[0].has_focus(), "its choices still take the focus")
		box.end()
	var shop := MDSShop.new()
	game.add_child(shop)
	var shop_screen: MDSShopScreen = ui.get_node("ShopScreen")
	shop_screen.open(shop)
	check(shop_screen.get_menu_theme() == look and _count_boards(shop_screen) == 1, "the shop does")
	shop_screen.close()
	var toast: MDSToast = ui.get_node("Toast")
	toast.show_text("One")
	check(toast.get_menu_theme() == look and _count_boards(toast) == 1 and toast.get_current_text() == "One", "notices do")
	var popup: MDSAbilityPopup = ui.get_node("AbilityPopup")
	popup.show_ability(load("res://addons/MetroidvaniaDeveloperSystem/gameplay/data/dash.tres"))
	check(popup.get_menu_theme() == look and _count_boards(popup) == 1, "the ability popup does")
	popup.close()
	(ui.get_node("ObjectiveBanner") as MDSObjectiveBanner).show_objective("Go")
	check(_count_boards(ui.get_node("ObjectiveBanner")) == 1, "the objective does")
	var title: MDSTitleScreen = ui.get_node("TitleScreen")
	title.show_title()
	check(title.get_menu_theme() == look and _count_boards(title) == title.slot_count, "the title does, each slot on a board (%d)" % _count_boards(title))
	title.close()
	l = Label.new()
	l.text = "Talk"
	game.add_child(l)
	MDSMenuSkin.dress_prompt(l, l)
	MDSMenuSkin.place_prompt(l, Vector2(100, 50))
	check(l.has_theme_stylebox_override(&"normal") and absf(l.position.x + l.size.x * 0.5 - 100.0) < 1.0 and absf(l.position.y + l.size.y - 50.0) < 1.0, "a prompt stands on a small board, its foot where it is put (%s %s)" % [l.position, l.size])
	await _end(game)

	# A theme for the menus only.
	var only := look.duplicate() as MDSMenuTheme
	only.whole_game = false
	var at := TMP + "/menus_only.tres"
	ResourceSaver.save(only, at)
	game = await _game(1, at)
	ui = game.get_node("UI")
	box = ui.get_node("DialogueBox")
	box.start(_talk())
	check(box.get_menu_theme() == null and (ui.get_node("Hud") as MDSHud).get_menu_theme() == null, "a theme for the menus only leaves the game's screens alone")
	box.end()
	var menu: MDSPauseMenu = ui.get_node("PauseMenu")
	menu.open(MDSPauseMenu.Tab.MAP)
	check(menu.get_menu_theme() != null and not menu.get_menu_theme().whole_game, "and dresses the pause menu")
	menu.open(MDSPauseMenu.Tab.OPTIONS)
	for i in 6:
		await get_tree().process_frame
	var list: ScrollContainer = menu.options.find_children("*", "ScrollContainer", true, false)[0]
	check(list.scroll_vertical == 0, "the options start at their first heading (at %d)" % list.scroll_vertical)
	menu.close()
	await _end(game)
	DirAccess.remove_absolute(at)
	# Words over a game are read on light and dark.
	for p in MDSMenuTheme.templates():
		var t := MDSMenuTheme.load_from(p)
		var ink := MDSMenuSkin.world_ink(t)
		check(absf(ink[0].get_luminance() - ink[1].get_luminance()) > 0.4, "%s: words over the game stand apart from their outline" % t.title)
		for pair: Array in [[t.health, "health"], [t.mana, "mana"], [t.boss, "a boss"], [t.health_low, "low health"], [t.health_lost, "what a hit took"]]:
			var a: Color = pair[0]
			var d := absf(a.r - t.bar_empty.r) + absf(a.g - t.bar_empty.g) + absf(a.b - t.bar_empty.b)
			check(d > 0.42, "%s: %s stands apart from an empty bar (%.2f)" % [t.title, pair[1], d])
