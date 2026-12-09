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
	return scene_folder.path_join("tiles/%s_tileset.tres" % id)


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
