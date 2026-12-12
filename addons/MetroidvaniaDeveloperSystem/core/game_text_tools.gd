@tool
class_name MDSGameTextTools
extends RefCounted
## Gathers every text a game made with the kit shows its player into one translation template
## (a .pot file), for translators: the kit's own menus and notices ([constant
## MDSGameText.TEMPLATE]) and the game's own words found in the project:
## - items, equipment and abilities: names and descriptions; enemies: names and bestiary text;
## - conversations: who speaks, what they say, and the choices;
## - in scenes, the texts set on the kit's nodes: an NPC's name and prompt, a lore tablet's title
##   and text, the prompts of switches, gates, benches and dialogue triggers;
## - in world files, each area's title (else its name), subtitle and objective.
## Each text is listed once, with the files it comes from. Ids, flags and conditions are not text
## and stay out. Translate the template into a .po per language, add those to Project Settings >
## Localization, and the game shows them ([MDSGameText]).

const DEFAULT_PATH := "res://locale/game_text.pot"
## Properties of the kit's resources that the player reads.
const RESOURCE_TEXT := {
	"MDSItemData": ["display_name", "description"],
	"MDSAbilityData": ["display_name", "description"],
	"MDSEnemyData": ["display_name", "bestiary_text"],
	"MDSDialogueLine": ["speaker", "text"],
	"MDSQuestData": ["title", "description"],
	"MDSQuestStep": ["text", "marker_title"],
	"MDSStatusEffect": ["display_name"],
}
## Properties of the kit's nodes that the player reads, as set in a scene.
const NODE_TEXT := ["npc_name", "prompt", "prompt_text", "saved_text", "title", "text"]
const SKIP_DIRS := ["res://.godot", "res://addons"]

## msgid -> the files it comes from, for the game's own texts under [param root] (the kit's not
## included).
static func collect(root := "res://") -> Dictionary:
	var found := {}
	var seen := {}
	for path in _files(root):
		if MDSWorld.is_world_file(path):
			_world(path, found)
		elif path.get_extension() in ["tscn", "scn"]:
			var scene := ResourceLoader.load(path) as PackedScene
			if scene:
				_scene(scene, path, found, seen)
		elif path.get_extension() in ["tres", "res"]:
			var res := ResourceLoader.load(path)
			if res:
				_resource(res, path, found, seen)
	return found

## The kit's own texts: the msgids of [constant MDSGameText.TEMPLATE].
static func kit_messages() -> PackedStringArray:
	var out := PackedStringArray()
	var f := FileAccess.open(MDSGameText.TEMPLATE, FileAccess.READ)
	if not f:
		return out
	for line in f.get_as_text().split("\n"):
		if line.begins_with("msgid \"") and line != "msgid \"\"":
			out.append(unquote(line.trim_prefix("msgid ")))
	return out

## The template as text: the kit's texts first, then the game's. Returns {text, messages, kit, game}.
static func pot_text(root := "res://") -> Dictionary:
	var game := collect(root)
	var kit := kit_messages()
	var lines := PackedStringArray([
		"# Texts the game shows its player, to translate (made by the Metroidvania Developer System).",
		"# Translate it into a .po per language and add those to Project Settings > Localization.",
		"msgid \"\"", "msgstr \"\"",
		"\"MIME-Version: 1.0\\n\"",
		"\"Content-Type: text/plain; charset=UTF-8\\n\"",
		"\"Content-Transfer-Encoding: 8bit\\n\"", ""])
	var written := {}
	for m in kit:
		written[m] = true
		lines.append_array(["#: Metroidvania Developer System", "msgid " + quote(m), "msgstr \"\"", ""])
	var mine := game.keys()
	mine.sort()
	var game_count := 0
	for m: String in mine:
		if written.has(m):
			continue
		written[m] = true
		game_count += 1
		var from: PackedStringArray = game[m]
		lines.append("#: " + " ".join(from.slice(0, 8)))
		lines.append_array(["msgid " + quote(m), "msgstr \"\"", ""])
	return {"text": "\n".join(lines), "messages": written.size(), "kit": kit.size(), "game": game_count}

## Writes the template ([method pot_text]) to [param path]. Returns {path, messages, kit, game} or
## {error}.
static func export_pot(path := DEFAULT_PATH, root := "res://") -> Dictionary:
	var out := pot_text(root)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		return {"error": "can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())]}
	f.store_string(out.text)
	f.close()
	out.erase("text")
	out["path"] = path
	return out

## [param text] as a .po string, quotes and line breaks escaped.
static func quote(text: String) -> String:
	return "\"%s\"" % text.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\t", "\\t")

static func unquote(text: String) -> String:
	var s := text.strip_edges().trim_prefix("\"").trim_suffix("\"")
	return s.replace("\\n", "\n").replace("\\t", "\t").replace("\\\"", "\"").replace("\\\\", "\\")

static func _add(found: Dictionary, text: Variant, from: String) -> void:
	if not (text is String or text is StringName):
		return
	var s := str(text)
	if s.strip_edges().is_empty():
		return
	if not found.has(s):
		found[s] = PackedStringArray()
	if not from in found[s]:
		found[s].append(from)

static func _files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if dir in SKIP_DIRS:
		return out
	for f in DirAccess.get_files_at(dir):
		var p := dir.path_join(f)
		if MDSWorld.is_world_file(p) or f.get_extension() in ["tscn", "scn", "tres", "res"]:
			out.append(p)
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(_files(dir.path_join(d)))
	return out

static func _class_of(obj: Object) -> String:
	var sc := obj.get_script() as Script
	while sc:
		var n := String(sc.get_global_name())
		if RESOURCE_TEXT.has(n) or n == "MDSDialogueData":
			return n
		sc = sc.get_base_script()
	return ""

static func _resource(res: Resource, from: String, found: Dictionary, seen: Dictionary) -> void:
	if res == null or seen.has(res.get_instance_id()) or res is Texture or res is Script or res is PackedScene or res is AudioStream or res is Mesh:
		return
	seen[res.get_instance_id()] = true
	var cls := _class_of(res)
	for prop: String in RESOURCE_TEXT.get(cls, []):
		_add(found, res.get(prop), from)
	if cls == "MDSDialogueLine":
		for ch: Variant in res.get("choices"):
			if ch is Dictionary:
				_add(found, (ch as Dictionary).get("text", ""), from)
	# The resources it holds: a conversation's lines, a shop's items, a drop table's...
	for p in res.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE) or p.name == "script":
			continue
		_inner(res.get(p.name), from, found, seen)

static func _inner(v: Variant, from: String, found: Dictionary, seen: Dictionary) -> void:
	if v is Resource:
		_resource(v, from, found, seen)
	elif v is Array:
		for e: Variant in v:
			_inner(e, from, found, seen)
	elif v is Dictionary:
		for e: Variant in (v as Dictionary).values():
			_inner(e, from, found, seen)

static func _scene(scene: PackedScene, from: String, found: Dictionary, seen: Dictionary) -> void:
	var state := scene.get_state()
	for i in state.get_node_count():
		var kit_node := false
		var texts := {}
		for j in state.get_node_property_count(i):
			var prop := String(state.get_node_property_name(i, j))
			var v: Variant = state.get_node_property_value(i, j)
			if prop == "script" and v is Script:
				kit_node = String((v as Script).get_global_name()).begins_with("MDS")
			elif prop in NODE_TEXT:
				texts[prop] = v
			else:
				_inner(v, from, found, seen)
		if kit_node:
			for prop: String in texts:
				_add(found, texts[prop], from)

static func _world(path: String, found: Dictionary) -> void:
	var world := MDSWorld.load_world(path)
	if not world:
		return
	var areas := world.get_areas()
	for area: String in areas:
		var a: Variant = areas[area]
		if not a is Dictionary:
			continue
		var title := str(a.get("title", ""))
		_add(found, title if not title.is_empty() else area, path)
		_add(found, a.get("subtitle", ""), path)
		_add(found, a.get("objective", ""), path)
