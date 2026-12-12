@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_game_text.svg")
class_name MDSGameText
extends RefCounted
## The game's text in the player's language. Every word the kit shows the player goes through
## Godot's translation in its main domain, the one a game's own translations (Project Settings >
## Localization) are in, so [method TranslationServer.set_locale] changes the kit's menus, notices
## and prompts together with the game's own text. The editor panel keeps its own language
## ([MDSL10n]), in a domain of its own.
##
## Text set whole on a control (a label's or a button's text) is translated by Godot as it is
## shown. Text put together in code goes through [method tf] and [method tnf], which translate
## the pattern before the values go in: [code]MDSGameText.tf("Bought %s", [name])[/code]. Names
## from the game's data (items, abilities, enemies, dialogue) are translation keys: their
## [code]get_display_name()[/code] and the dialogue box translate them as they are shown, and ids
## stay as they are, so conditions and saves don't change with the language.
##
## The kit ships catalogs of its own text in [constant LOCALE_DIR] ([code]mds_game.pot[/code], the
## template, and a .po per language); [method ensure_loaded] adds them. In the editor every
## function gives the text as written, so what the editor shows and saves never changes.
##
## Letters the game's font lacks (Devanagari, Tamil, Arabic, Chinese...) come from the player's
## system fonts, which Godot's fonts fall back to by themselves ([member FontFile.allow_system_fallback]);
## a game that wants the same look everywhere sets a font that covers its languages in its theme.

const LOCALE_DIR := "res://addons/MetroidvaniaDeveloperSystem/locale/game"
## The template of the kit's game text, for translators of a new language.
const TEMPLATE := LOCALE_DIR + "/mds_game.pot"
## The choice that follows the system's language.
const AUTO := "auto"
## The language the text is written in.
const SOURCE := "en"
## Names of languages in themselves, for the options' language list (others: Godot's name).
const NATIVE_NAMES := {"en": "English", "ru": "Русский", "hi": "हिन्दी", "ta": "தமிழ்", "zh_CN": "简体中文",
	"es": "Español", "ar": "العربية", "fr": "Français", "de": "Deutsch", "ja": "日本語", "pt_BR": "Português (Brasil)",
	"ko": "한국어", "ur": "اردو", "bn": "বাংলা", "id": "Bahasa Indonesia", "tr": "Türkçe", "it": "Italiano", "pl": "Polski"}
## Where the catalogs are (the tests point it elsewhere).
static var locale_dir := LOCALE_DIR
static var _loaded: Array[Translation] = []
static var _ready := false

## [param text] in the player's language. [param context] tells apart the same English words
## that mean different things.
static func t(text: String, context := "") -> String:
	if text.is_empty() or Engine.is_editor_hint():
		return text
	ensure_loaded()
	return String(TranslationServer.translate(StringName(text), StringName(context)))

## [param text] translated, then formatted with [param args] (one value, or an Array of them).
static func tf(text: String, args: Variant, context := "") -> String:
	return t(text, context) % args

## [param singular] or [param plural], as the player's language counts [param n].
static func tn(singular: String, plural: String, n: int, context := "") -> String:
	if Engine.is_editor_hint():
		return singular if n == 1 else plural
	ensure_loaded()
	return String(TranslationServer.translate_plural(StringName(singular), StringName(plural), n, StringName(context)))

## [method tn], then formatted with [param args] (by default [param n] itself).
static func tnf(singular: String, plural: String, n: int, args: Variant = null, context := "") -> String:
	return tn(singular, plural, n, context) % (n if args == null else args)

## Adds the kit's catalogs to the TranslationServer, once.
static func ensure_loaded() -> void:
	if _ready:
		return
	_ready = true
	if not DirAccess.dir_exists_absolute(locale_dir):
		return
	for f in DirAccess.get_files_at(locale_dir):
		if not f.ends_with(".po"):
			continue
		var tr := ResourceLoader.load(locale_dir.path_join(f), "Translation") as Translation
		if tr:
			TranslationServer.add_translation(tr)
			_loaded.append(tr)

## Takes the kit's catalogs out again, to load them afresh (the tests use it).
static func unload() -> void:
	for tr in _loaded:
		TranslationServer.remove_translation(tr)
	_loaded.clear()
	_ready = false

## The languages the game can show: the source, the kit's catalogs and the game's own, as
## [{code, name}], [constant AUTO] not included.
static func languages() -> Array[Dictionary]:
	ensure_loaded()
	var codes: Array[String] = [SOURCE]
	for code in TranslationServer.get_loaded_locales():
		if not code in codes:
			codes.append(code)
	var out: Array[Dictionary] = []
	for code in codes:
		out.append({"code": code, "name": language_name(code)})
	return out

## [param code]'s name in its own language, where known.
static func language_name(code: String) -> String:
	if NATIVE_NAMES.has(code):
		return NATIVE_NAMES[code]
	var name := TranslationServer.get_locale_name(code)
	return name if not name.is_empty() else code

## Shows the game in [param code] ([constant AUTO]: the system's language).
static func set_language(code: String) -> void:
	ensure_loaded()
	TranslationServer.set_locale(OS.get_locale() if code.is_empty() or code == AUTO else code)

## Whether [param locale] (empty: the one shown) is written right to left.
static func is_right_to_left(locale := "") -> bool:
	var ts := TextServerManager.get_primary_interface()
	return ts.is_locale_right_to_left(locale if not locale.is_empty() else TranslationServer.get_locale())

## Whether the text shown now reads right to left: the language is one written so, and there is a
## translation into it (a game in English stays left to right on an Arabic system).
static func shows_right_to_left() -> bool:
	if Engine.is_editor_hint() or not is_right_to_left():
		return false
	var lang := TranslationServer.get_locale().get_slice("_", 0)
	for code in TranslationServer.get_loaded_locales():
		if code.get_slice("_", 0) == lang:
			return true
	return false

## Where the letters of [param text] end, as the reader sees them: a letter with the marks joined
## to it (Hindi, Tamil) or an emoji counts once. The typewriter stops only at these.
static func letter_ends(text: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	if text.is_empty():
		return out
	var ts := TextServerManager.get_primary_interface()
	var breaks := ts.string_get_character_breaks(text, TranslationServer.get_locale())
	for b in breaks:
		if b > 0 and (out.is_empty() or b > out[out.size() - 1]):
			out.append(b)
	if out.is_empty() or out[out.size() - 1] != text.length():
		out.append(text.length())
	return out
