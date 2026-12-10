@tool
class_name MDSDungeonBiome
extends RefCounted
## A biome: how the generator's rooms of an area look (see
## docs/plans/procedural_dungeon_generator_plan.md, 3.6 and 3.6b). A small JSON file in
## [constant FOLDER] (the plugin's) or [constant USER_FOLDER] (the project's own, which wins on
## a clash of names):
## [codeblock]
## {
##   "name": "Cavern", "description": "...",
##   "palette": "cave",                       # the rock's tileset palette (MDSTilesetFactory.PALETTES)
##   "parallax": "deep_cavern",               # the area's parallax (an MDSParallaxBackground preset)
##   "background": {"type": "none"},          # the Background layer's fill; none lets the parallax show
##   "darkness": [0.1, 0.5],                  # a room's darkness in the first sphere and in the last
##   "stamps": {"set": "res://....stamps.tres", "category": "moss", "scale": 0.5},  # along floors
##   "styles": {"normal": {...}, "hub": {...}, "corridor": {...}, "shaft": {...}, "boss": {...}, "small": {...}},
##   "hazard_kinds": ["spikes", "pit"],       # MDSRoomHazards.KINDS
##   "music": "", "boss_music": ""            # copied to the area when given
## }
## [/codeblock]
## A style is Generate cave's "cave" fill (style, shape, width, depth, variance, profile...).
## [method fills] picks one by the room's role and shape (a corridor taller than wide is a
## shaft) and adds the hazards its place on the difficulty curve gets: none in the first
## spheres, rising to many in the last; none in safe rooms.

const FOLDER := "res://addons/MetroidvaniaDeveloperSystem/biomes"
const USER_FOLDER := "res://mds_biomes"
const DEFAULT := "cavern"
## Roles that keep their style key; the rest are "normal" or "small".
const STYLE_OF_ROLE := {
	"hub": "hub", "corridor": "corridor", "boss": "boss", "mini_boss": "boss", "challenge": "boss",
	"entrance": "small", "save": "small", "shop": "small", "treasure": "small", "secret": "small", "goal": "small",
}
## Roles where the player rests or arrives: never hazards.
const SAFE_ROLES: PackedStringArray = ["entrance", "save", "shop", "goal", "boss", "treasure"]

var id := ""
var data: Dictionary = {}
## The name of its tileset's file (tiles/<name>_tileset.tres); empty: [member id]. A biome
## with another rock ([method override]) keeps its own.
var tiles_name := ""

## The interior styles [method override] offers, by style key ([code]styles[/code]): each
## changes the rooms of every role but shafts (which need their climbs) and the boss's arena.
const INTERIORS := {
	"rooms": {"normal": {"style": "rooms", "depth": 3}, "hub": {"style": "rooms", "depth": 1}, "small": {"style": "rooms", "depth": 1}, "corridor": {"style": "linear"}},
	"cave": {"normal": {"shape": "skeleton"}, "hub": {}, "small": {"shape": "skeleton", "variance": 0.4}, "corridor": {}},
	"arena": {"normal": {"style": "arena"}, "hub": {"style": "arena"}, "small": {"style": "arena"}, "corridor": {"style": "linear"}},
}


## The ids of the biomes there are, sorted.
static func ids() -> PackedStringArray:
	var out: PackedStringArray = []
	for folder in [FOLDER, USER_FOLDER]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for f in DirAccess.get_files_at(folder):
			if f.get_extension() == "json" and not f.get_basename() in out:
				out.append(f.get_basename())
	out.sort()
	return out


## Biome [param biome_id], or the default one when there is no such file (see [member id]).
static func find(biome_id: String) -> MDSDungeonBiome:
	var b := MDSDungeonBiome.new()
	for folder in [USER_FOLDER, FOLDER]:
		var path: String = folder.path_join(biome_id.strip_edges().to_lower() + ".json")
		if not biome_id.strip_edges().is_empty() and FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				b.id = biome_id.strip_edges().to_lower()
				b.data = parsed
				return b
	if biome_id != DEFAULT:
		return find(DEFAULT)
	b.id = DEFAULT
	return b


func get_name() -> String:
	return str(data.get("name", id.capitalize()))


func palette() -> String:
	var p := str(data.get("palette", "cave"))
	return p if MDSTilesetFactory.PALETTES.has(p) else "cave"


## The biome's tileset for rooms whose scenes are in [param scene_folder]: made there (under
## tiles/) the first time, in its palette.
func tileset(scene_folder: String) -> TileSet:
	return MDSTilesetFactory.get_or_create(tileset_path(scene_folder), palette())


## Where [method tileset] keeps it.
func tileset_path(scene_folder: String) -> String:
	return scene_folder.path_join("tiles/%s_tileset.tres" % (tiles_name if not tiles_name.is_empty() else id))


## Its art changed where [param art] says (an empty or missing value keeps the biome's):
## [code]interior[/code] (a key of [constant INTERIORS]), [code]rock[/code] (a tile palette,
## [constant MDSTilesetFactory.PALETTES]), [code]parallax[/code] (a preset id),
## [code]stamps[/code] (a stamp set's path, or "none") and [code]stamp_category[/code].
## Returns what it couldn't use.
func override(art: Dictionary) -> PackedStringArray:
	var bad: PackedStringArray = []
	var interior := str(art.get("interior", ""))
	if not interior.is_empty():
		if INTERIORS.has(interior):
			var styles: Dictionary = (data.get("styles", {}) as Dictionary).duplicate(true)
			for key: String in INTERIORS[interior]:
				styles[key] = (INTERIORS[interior][key] as Dictionary).duplicate()
			data.styles = styles
		else:
			bad.append("no interior style %s (%s)" % [interior, ", ".join(PackedStringArray(INTERIORS.keys()))])
	var rock := str(art.get("rock", ""))
	if not rock.is_empty():
		if MDSTilesetFactory.PALETTES.has(rock):
			if rock != palette():
				tiles_name = "%s_%s" % [id, rock]
			data.palette = rock
		else:
			bad.append("no rock %s" % rock)
	var parallax := str(art.get("parallax", ""))
	if not parallax.is_empty():
		data.parallax = parallax
	var stamps := str(art.get("stamps", ""))
	var category := str(art.get("stamp_category", ""))
	if stamps == "none":
		data.erase("stamps")
	elif not stamps.is_empty() or not category.is_empty():
		var s: Dictionary = (data.get("stamps", {}) as Dictionary).duplicate()
		if not stamps.is_empty() and stamps != str(s.get("set", "")):
			s = {"set": stamps, "scale": float(s.get("scale", 0.5))}
		if not category.is_empty():
			s.category = category
		data.stamps = s
	return bad


## The stamp sets in the project (MDSStampSet files), for picking one.
static func stamp_sets() -> PackedStringArray:
	var out: PackedStringArray = []
	_find_stamp_sets("res://", out)
	out.sort()
	return out


static func _find_stamp_sets(folder: String, out: PackedStringArray) -> void:
	for d in DirAccess.get_directories_at(folder):
		if not d.begins_with(".") and not (folder == "res://" and d == "tests"):
			_find_stamp_sets(folder.path_join(d), out)
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(".tres"):
			var file := FileAccess.open(folder.path_join(f), FileAccess.READ)
			if file and file.get_line().contains("script_class=\"MDSStampSet\""):
				out.append(folder.path_join(f))


## The categories of the stamp set at [param path], sorted.
static func stamp_categories(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var set_res := load(path) as MDSStampSet if ResourceLoader.exists(path) else null
	if set_res:
		for c in set_res.categories:
			for part in str(c).split(",", false):
				if not part.strip_edges() in out and not part.strip_edges().is_empty():
					out.append(part.strip_edges())
	out.sort()
	return out


## The darkness of a room [param t] of the way through the spheres (0: the first, 1: the last).
func darkness(t: float) -> float:
	var d: Variant = data.get("darkness", [0.0, 0.0])
	if d is Array and d.size() == 2:
		return clampf(lerpf(float(d[0]), float(d[1]), clampf(t, 0.0, 1.0)), 0.0, 1.0)
	return clampf(float(d), 0.0, 1.0) if d is float or d is int else 0.0


## The style key ([code]styles[/code]) of a room of [param role], [param size] px.
static func style_key(role: String, size: Vector2) -> String:
	var key: String = STYLE_OF_ROLE.get(role, "normal")
	if key == "corridor" and size.y > size.x:
		return "shaft"
	return key


## The hazard level ([constant MDSRoomHazards.LEVELS]) of a room of [param role] [param t] of
## the way through the spheres.
static func hazard_level(role: String, t: float) -> String:
	if role in SAFE_ROLES:
		return "none"
	if role == "challenge":
		return "many"
	if t < 0.34:
		return "none"
	if t < 0.6:
		return "few"
	if t < 0.9:
		return "some"
	return "many"


## Generate cave's fills for a room of [param role], [param size] px, [param t] of the way
## through the spheres: the cave style, its hazards, the background and the stamps (loaded; left
## out with a warning in [param warnings] when the set can't be). [param tiles] gives the rock.
func fills(role: String, size: Vector2, t: float, tiles: TileSet, warnings: PackedStringArray = PackedStringArray()) -> Dictionary:
	var out := {}
	var styles: Dictionary = data.get("styles", {})
	var key := style_key(role, size)
	var cave: Dictionary = (styles.get(key, styles.get("normal", {})) as Dictionary).duplicate(true)
	var level := hazard_level(role, t)
	if level != "none":
		cave.hazards = level
		if data.has("hazard_kinds"):
			cave.hazard_kinds = Array(data.hazard_kinds)
	if not cave.is_empty():
		out.cave = cave
	if data.has("background"):
		out.background = (data.background as Dictionary).duplicate()
	var painter := MDSRoomPainter.for_tile_set(tiles)
	if painter.has_terrains():
		var first: Array = painter.get_terrains()[0]
		out.terrain = {"type": "terrain", "set": first[0], "terrain": first[1]}
	var stamps: Dictionary = data.get("stamps", {})
	var path := str(stamps.get("set", ""))
	if not path.is_empty():
		var set_res: Resource = load(path) if ResourceLoader.exists(path) else null
		if set_res is MDSStampSet:
			var s := stamps.duplicate()
			s.set = set_res
			out.stamps = s
		else:
			var w := "biome %s: its stamp set %s can't be loaded, so no stamps" % [id, path]
			if not w in warnings:
				warnings.append(w)
	return out


## What the area gets: its parallax, and its music when the biome names any.
func area_values() -> Dictionary:
	var out := {"biome": id}
	for key in ["parallax", "music", "boss_music"]:
		if not str(data.get(key, "")).is_empty():
			out[key] = str(data[key])
	return out
