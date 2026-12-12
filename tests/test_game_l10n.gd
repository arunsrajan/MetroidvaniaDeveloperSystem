extends "res://tests/test_case.gd"
## The game's text in the player's language (MDSGameText, locale/game/, MDSGameTextTools):
## - the kit's catalogs load, cover every kit text (Russian, Hindi, Tamil) and break no
##   placeholder; mds_game.pot is current and no kit text is put together where it can't be
##   translated;
## - in Russian the kit's text, the game's own names (a translation of the game's) and patterns
##   with values come out translated; the editor gets the text as written;
## - the Options have a Language row that switches the language, kept in the options file;
## - the dialogue box shows a line translated, reads right to left only in a language written so
##   that has a translation, and types Tamil letter by letter, never half a letter;
## - the exporter gathers the game's own text from resources, scenes and world files, ids left
##   out, into one template after the kit's.

const Extractor := preload("res://tools/l10n/extractor.gd")
const Validator := preload("res://tools/l10n/validator.gd")
const DIR := TMP + "/game_l10n"

var _locale := ""
var _added: Array[Translation] = []

func _run() -> void:
	_locale = TranslationServer.get_locale()
	DirAccess.make_dir_recursive_absolute(DIR)
	MDSOptions.reset()
	MDSOptions.path = DIR + "/options.cfg"
	DirAccess.remove_absolute(MDSOptions.path) # a run before's choice
	MDSGameText.unload()
	_catalogs()
	_template()
	_russian()
	await _options()
	await _dialogue()
	_tamil()
	_exporter()
	_end()

func _game_translation(locale: String, messages: Dictionary) -> void:
	var tr := Translation.new()
	tr.locale = locale
	for k: String in messages:
		tr.add_message(k, messages[k])
	TranslationServer.add_translation(tr)
	_added.append(tr)

func _catalogs() -> void:
	var kit := MDSGameTextTools.kit_messages()
	check(kit.size() > 100 and "Map" in kit and "Bought %s" in kit, "the template lists the kit's text (%d)" % kit.size())
	for lang in ["ru", "hi", "ta"]:
		var path: String = MDSGameText.LOCALE_DIR + "/" + lang + ".po"
		var tr := ResourceLoader.load(path, "Translation", ResourceLoader.CACHE_MODE_IGNORE) as Translation
		if not check(tr != null and tr.locale == lang, "%s.po loads, for %s" % [lang, lang]):
			continue
		var missing := []
		var errors := []
		for m in kit:
			var text := str(tr.get_message(m))
			if text.is_empty():
				missing.append(m)
				continue
			var found := Validator.problems(lang, m, text)
			if not found.errors.is_empty():
				errors.append("%s: %s" % [m, found.errors])
		check(missing.is_empty(), "%s translates every kit text (missing %s)" % [lang, missing.slice(0, 4)])
		check(errors.is_empty(), "%s keeps every placeholder (%s)" % [lang, errors.slice(0, 3)])
	MDSGameText.ensure_loaded()
	var codes: Array = MDSGameText.languages().map(func(l: Dictionary) -> String: return l.code)
	check(codes[0] == "en" and "ru" in codes and "hi" in codes and "ta" in codes, "the languages: English, then the catalogs' (%s)" % [codes])
	check(MDSGameText.language_name("ta") == "தமிழ்" and MDSGameText.language_name("ru") == "Русский", "each named in itself")

func _template() -> void:
	Extractor.game_mode = true
	var ex := Extractor.extract()
	check(FileAccess.get_file_as_string(Extractor.GAME_POT) == Extractor.pot_text(ex.messages), "locale/game/mds_game.pot is current (tools/l10n/extract.gd -- --game makes it)")
	var todo: Array = ex.todo.map(func(t: Dictionary) -> String: return "%s:%d %s" % [t.file, t.line, t.text])
	check(todo.is_empty(), "no kit text is put together in code past translation (%d: %s)" % [todo.size(), todo.slice(0, 5)])
	Extractor.game_mode = false

func _russian() -> void:
	MDSGameText.set_language("ru")
	check(TranslationServer.get_locale().begins_with("ru"), "set_language(ru)")
	check(MDSGameText.t("Map") == "Карта" and MDSGameText.tf("Bought %s", "X") == "Куплено: X" and MDSGameText.tf("Needs %s and %s", ["A", "B"]) == "Нужно: A и B", "the kit's text and patterns in Russian (%s)" % MDSGameText.tf("Bought %s", "X"))
	check(MDSGameText.t("Not a kit text") == "Not a kit text", "a text with no translation stays as written")
	_game_translation("ru", {"Crypt Key": "Ключ склепа"})
	var key := MDSItemData.new()
	key.id = "crypt_key"
	key.display_name = "Crypt Key"
	check(key.get_display_name() == "Ключ склепа" and key.id == "crypt_key", "the game's own name comes from the game's translation, the id stays (%s)" % key.get_display_name())
	check(MDSGameText.tf("Bought %s", key.get_display_name()) == "Куплено: Ключ склепа", "a notice with a name, both translated")

func _options() -> void:
	var menu := MDSOptionsMenu.new()
	add_child(menu)
	await get_tree().process_frame
	var lang := menu.get_control("language") as Button
	check(lang != null, "the Options have a Language row")
	var vol: Label = null
	for c in menu.find_children("*", "Label", true, false):
		if (c as Label).text.ends_with("Master") or (c as Label).text.begins_with("Громкость"):
			vol = c
	check(vol != null and vol.text == "Громкость: Master", "a row put together in code shows in Russian (%s)" % (vol.text if vol else "none"))
	if lang:
		check(lang.text.contains("Авто"), "the row says Auto in Russian: %s" % lang.text)
		lang.pressed.emit() # Auto -> English
		await get_tree().process_frame
		check(MDSOptions.language == "en" and TranslationServer.get_locale() == "en", "a press picks the next language (%s)" % MDSOptions.language)
		var saved := ConfigFile.new()
		saved.load(MDSOptions.path)
		check(str(saved.get_value("display", "language", "")) == "en", "and the options file keeps it")
		lang = menu.get_control("language") as Button
		check(lang != null and lang.has_focus() and lang.text.contains("English"), "the rows are built again, the Language row keeps the focus (%s)" % (lang.text if lang else "none"))
		MDSOptions.load_options()
		check(MDSOptions.language == "en", "loaded back")
	menu.queue_free()
	MDSOptions.reset()
	MDSGameText.set_language("ru")

func _dialogue() -> void:
	var box := MDSDialogueBox.new()
	add_child(box)
	await get_tree().process_frame
	var d := MDSDialogueData.make("l10n", "You", ["Nothing yet."])
	box.start(d)
	box.advance() # the whole line
	check(box.get_visible_text() == "Пока ничего.", "the box shows the line translated (%s)" % box.get_visible_text())
	check(box._name.text == "Вы", "and who speaks (%s)" % box._name.text)
	check(box._panel.layout_direction != Control.LAYOUT_DIRECTION_RTL, "Russian reads left to right")
	box.end()
	TranslationServer.set_locale("ar")
	check(not MDSGameText.shows_right_to_left(), "Arabic with no translation: the game stays left to right")
	_game_translation("ar", {"Nothing yet.": "لا شيء بعد."})
	check(MDSGameText.shows_right_to_left(), "with one, it reads right to left")
	box.start(d)
	check(box._panel.layout_direction == Control.LAYOUT_DIRECTION_RTL and box._text.text == "لا شيء بعد.", "the box turns right to left")
	box.end()
	box.queue_free()
	get_tree().paused = false
	TranslationServer.set_locale("ru")

func _tamil() -> void:
	var text := "தமிழ் நாடு"
	var ends := MDSGameText.letter_ends(text)
	check(ends.size() > 0 and ends[0] == 1 and ends[1] == 3 and ends[2] == 5, "Tamil letters with their marks count once: %s" % [ends])
	var letters := MDSTextRevealLetters.make(10.0, 0.0, 0.0)
	var seen: Array[int] = []
	for i in 40:
		var n := letters.visible_characters(text, i * 0.05)
		if seen.is_empty() or seen[seen.size() - 1] != n:
			seen.append(n)
	var whole := true
	for n in seen:
		whole = whole and (n == 0 or n in ends)
	check(whole and seen[seen.size() - 1] == text.length(), "the typewriter never shows half a letter: %s" % [seen])
	check(letters.visible_characters("Hi, you.", 0.31) == 3, "and English still types one letter at a time")

func _exporter() -> void:
	var src := DIR + "/game"
	DirAccess.make_dir_recursive_absolute(src)
	var key := MDSItemData.new()
	key.id = "crypt_key"
	key.display_name = "Crypt Key"
	key.description = "Opens the crypt."
	ResourceSaver.save(key, src + "/crypt_key.tres")
	var talk := MDSDialogueData.make("elder_talk", "Elder Maru", ["Welcome, traveller."])
	talk.lines[0].condition = "met_elder"
	talk.lines[0].choices = [{"text": "Farewell", "set_flag": "said_bye"}]
	ResourceSaver.save(talk, src + "/elder_talk.tres")
	var root := Node2D.new()
	root.name = "Room"
	var tablet := MDSLoreTablet.new()
	tablet.name = "Tablet"
	tablet.title = "Old Stone"
	tablet.text = "Here the river began."
	root.add_child(tablet)
	save_scene(root, src + "/room.tscn")
	root.free()
	var world := {"format": MDSWorld.FORMAT, "areas": {"crypt": {"title": "The Crypt", "subtitle": "Where it sleeps", "objective": "Find the key"}}}
	var f := FileAccess.open(src + "/test" + MDSWorld.EXTENSION, FileAccess.WRITE)
	f.store_string(JSON.stringify(world))
	f.close()
	var found := MDSGameTextTools.collect(src)
	for want in ["Crypt Key", "Opens the crypt.", "Elder Maru", "Welcome, traveller.", "Farewell", "Old Stone", "Here the river began.", "The Crypt", "Where it sleeps", "Find the key"]:
		check(found.has(want), "the exporter finds \"%s\"" % want)
	for not_text in ["crypt_key", "elder_talk", "met_elder", "said_bye", "crypt"]:
		check(not found.has(not_text), "ids and flags are not text (%s)" % not_text)
	check(found.get("Old Stone", PackedStringArray()).has(src + "/room.tscn"), "each text says where it comes from")
	var out := DIR + "/game_text.pot"
	var r := MDSGameTextTools.export_pot(out, src)
	var pot := FileAccess.get_file_as_string(out)
	check(r.get("game", 0) == found.size() and r.get("kit", 0) > 100 and r.messages == r.kit + r.game, "the template: the kit's texts, then the game's (%s)" % [r])
	check(pot.contains("msgid \"Bought %s\"") and pot.contains("msgid \"Crypt Key\"") and pot.find("Bought %s") < pot.find("Crypt Key"), "both in the file, the kit's first")
	DirAccess.copy_absolute(out, DIR + "/as_po.po") # a translator's copy, still empty
	var tr := ResourceLoader.load(DIR + "/as_po.po", "Translation", ResourceLoader.CACHE_MODE_IGNORE) as Translation
	check(tr != null, "the template is a catalog Godot reads")

func _end() -> void:
	for tr in _added:
		TranslationServer.remove_translation(tr)
	MDSGameText.unload()
	TranslationServer.set_locale(_locale)
	MDSOptions.reset()
	MDSOptions.path = "user://mds_options.cfg"
