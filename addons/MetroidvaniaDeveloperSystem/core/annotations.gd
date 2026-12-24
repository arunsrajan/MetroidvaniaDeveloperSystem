@tool
class_name MDSAnnotations
extends RefCounted
## Designer annotations that MetSys' MapData.txt has no place for: room names and types,
## boss labels, build status, ability gates on doors, extra links (elevators, cross-layer
## transitions), map pins and notes.
##
## Stored as JSON next to the map file ("MapData.txt" -> "MapData.mds.json") so it can be
## versioned and diffed. Rooms are keyed by scene UID and doors by edge key, so moving
## scene files around does not lose data.

signal changed

const VERSION := 1
## The notes file beside a map: "MapData.txt" -> "MapData.mds.json".
const NOTES_EXTENSION := ".mds.json"

const ROOM_TYPES: PackedStringArray = [
	"", "normal", "corridor", "hub", "save", "boss", "mini_boss", "shop", "npc",
	"fast_travel", "secret", "treasure", "challenge", "transition",
]
const STATUSES: PackedStringArray = ["", "idea", "blockout", "art_pass", "polish", "done"]
const PIN_KINDS: PackedStringArray = ["note", "todo", "secret", "bug", "idea"]

var path := ""
var data: Dictionary = {}

func _init() -> void:
	clear()

func clear() -> void:
	data = {
		"version": VERSION,
		"start_room": "",
		"rooms": {},
		"doors": {},
		"links": [],
		"pins": [],
		"settings": {"save_distance_warn": 4},
	}

static func path_for_map(map_path: String) -> String:
	return map_path.get_basename() + NOTES_EXTENSION

static func load_for_map(map_path: String) -> MDSAnnotations:
	var ann := MDSAnnotations.new()
	ann.path = path_for_map(map_path)
	# Notes from before 3.1 (MapData.idp.json) are read, and saved under the new name.
	var old := MDSLegacy.old_notes_path(map_path, ann.path)
	var source := old if not old.is_empty() else ann.path
	if FileAccess.file_exists(source):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(source))
		if parsed is Dictionary:
			for key in parsed:
				ann.data[key] = parsed[key]
		else:
			push_warning("Metroidvania Developer System: could not parse %s" % source)
	return ann

func save() -> Error:
	if path.is_empty():
		return ERR_FILE_BAD_PATH
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t", true))
	file.close()
	return OK

func _touch() -> void:
	changed.emit()

# --- Rooms -------------------------------------------------------------------

func get_room(id: String) -> Dictionary:
	return data.rooms.get(id, {})

func get_room_value(id: String, key: String, default: Variant = "") -> Variant:
	return get_room(id).get(key, default)

func set_room_value(id: String, key: String, value: Variant) -> void:
	var room: Dictionary = data.rooms.get(id, {})
	var empty: bool = value == null or (value is String and value.is_empty()) or (value is Array and value.is_empty())
	if empty:
		room.erase(key)
	else:
		room[key] = value
	if room.is_empty():
		data.rooms.erase(id)
	else:
		data.rooms[id] = room
	_touch()

func get_room_grants(id: String) -> PackedStringArray:
	return PackedStringArray(get_room_value(id, "grants", []))

# --- Doors -------------------------------------------------------------------

func get_door(key: String) -> Dictionary:
	return data.doors.get(key, {})

func get_door_requires(key: String) -> PackedStringArray:
	return PackedStringArray(get_door(key).get("requires", []))

func set_door_value(key: String, field: String, value: Variant) -> void:
	var door: Dictionary = data.doors.get(key, {})
	var empty: bool = value == null or (value is String and value.is_empty()) or (value is Array and value.is_empty())
	if empty:
		door.erase(field)
	else:
		door[field] = value
	if door.is_empty():
		data.doors.erase(key)
	else:
		data.doors[key] = door
	_touch()

## Room id the door can only be passed *from*, or "" when two-way.
func get_door_one_way_from(key: String) -> String:
	return get_door(key).get("one_way_from", "")

# --- Links (elevators, teleporters, cross-layer transitions) -------------------

func get_links() -> Array:
	return data.links

func add_link(a: String, b: String, note := "") -> void:
	for link in data.links:
		if (link.a == a and link.b == b) or (link.a == b and link.b == a):
			return
	data.links.append({"a": a, "b": b, "note": note, "requires": []})
	_touch()

func remove_link(index: int) -> void:
	if index >= 0 and index < data.links.size():
		data.links.remove_at(index)
		_touch()

func set_link_value(index: int, field: String, value: Variant) -> void:
	if index >= 0 and index < data.links.size():
		data.links[index][field] = value
		_touch()

# --- Pins --------------------------------------------------------------------

func get_pins() -> Array:
	return data.pins

## [param pos] is in cell units (fractional, so pins can sit anywhere inside a cell).
func add_pin(layer: int, pos: Vector2, text: String, kind := "note") -> void:
	data.pins.append({"layer": layer, "x": pos.x, "y": pos.y, "text": text, "kind": kind})
	_touch()

func remove_pin(index: int) -> void:
	if index >= 0 and index < data.pins.size():
		data.pins.remove_at(index)
		_touch()

# --- Misc --------------------------------------------------------------------

func get_start_room() -> String:
	return data.get("start_room", "")

func set_start_room(id: String) -> void:
	data.start_room = id
	_touch()

## The abilities the player has from the start, before finding any ([code]start_abilities[/code]
## in the settings): the generators' Already has abilities for the start area
## ([member MDSDungeonGenerator.held], [member MDSWorldGenerator.held]). [MDSWorldGame] gives them
## on a new game and with every save loaded, and a player played without a game has them too.
func get_start_abilities() -> PackedStringArray:
	var out := PackedStringArray()
	for a: Variant in get_setting("start_abilities", []):
		var id := str(a).strip_edges().to_lower().replace(" ", "_")
		if not id.is_empty() and not id in out:
			out.append(id)
	return out

func set_start_abilities(abilities: PackedStringArray) -> void:
	set_setting("start_abilities", Array(abilities))

func get_setting(key: String, default: Variant) -> Variant:
	return data.get("settings", {}).get(key, default)

func set_setting(key: String, value: Variant) -> void:
	if not data.has("settings"):
		data.settings = {}
	data.settings[key] = value
	_touch()

## Every ability name mentioned anywhere (grants, door and link requirements).
func get_known_abilities() -> PackedStringArray:
	var ret: PackedStringArray = []
	for room in data.rooms.values():
		for a in room.get("grants", []):
			if not a in ret:
				ret.append(a)
	for door in data.doors.values():
		for a in door.get("requires", []):
			if not a in ret:
				ret.append(a)
	for link in data.links:
		for a in link.get("requires", []):
			if not a in ret:
				ret.append(a)
	ret.sort()
	return ret

## Splits "dash, double jump" into ["dash", "double_jump"].
## A condition (an objective's [code]areas[name].objective_done_when[/code], a gate's or a
## barrier's requirement) as [kind, target]: [code]ability:dash[/code] (or just [code]dash[/code]),
## [code]object:<id>[/code] (a stored object), [code]boss:<name>[/code] (a defeated boss), and the
## Gameplay Kit's [code]item:<id>[/code] (or [code]item:<id>>=<n>[/code], see
## [method parse_item_requirement]), [code]flag:<name>[/code] and [code]quest:<id>[/code] (a
## quest done). A bare name is an ability. With [code]![/code] before it ([code]!flag:valve[/code])
## it is met while the rest isn't: ["not", the rest].
static func parse_condition(condition: String) -> Array:
	var c := condition.strip_edges()
	if c.begins_with("!"):
		return ["not", c.substr(1).strip_edges()]
	for kind in ["ability", "object", "boss", "item", "flag", "quest"]:
		if c.begins_with(kind + ":"):
			return [kind, c.substr(kind.length() + 1).strip_edges()]
	return ["ability", c]

## [id, count] of an [code]item:[/code] condition's target: "red_key" is ["red_key", 1],
## "health_fragment>=4" is ["health_fragment", 4]. Ids are lowercase, words joined by "_".
static func parse_item_requirement(target: String) -> Array:
	var v := target.strip_edges()
	var at := v.find(">=")
	var id := v.substr(0, at) if at >= 0 else v
	var n := maxi(1, v.substr(at + 2).strip_edges().to_int()) if at >= 0 else 1
	return [id.strip_edges().to_lower().replace(" ", "_"), n]

static func parse_list(text: String) -> PackedStringArray:
	var ret: PackedStringArray = []
	for part in text.split(",", false):
		var s := part.strip_edges().to_lower().replace(" ", "_")
		if not s.is_empty() and not s in ret:
			ret.append(s)
	return ret
