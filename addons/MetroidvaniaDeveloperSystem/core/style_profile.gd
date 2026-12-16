@tool
class_name MDSStyleProfile
extends Resource
## How a generated area feels: how many rooms, how big, how many loops and routes, what
## kind of gates, how far keys sit from their locks, how often saves come. Two presets:
## [method flowing] (few big rooms, one main route, ability gates, a save before each hard
## run, an escape run at the end), [method interlocked] (many screen-sized rooms, loops
## and parallel routes, keys and levers as well as abilities, shortcuts back to benches,
## more dead ends and optional rooms) and [method screens] (rooms of whole screens, as hand-made
## platformer rooms: one screen, a row of them or a column, walled all round and filled edge to
## edge, their openings lined up with the screen grid) and [method hybrid] (rooms of whole screens
## built from blocks and shafts, after Dead Cells' hybrid approach, see [MDSHybridRooms]).
## [MDSProgressionGenerator] and [MDSDungeonGenerator] read it.
##
## Its Tiles ([member room_tileset], [member looks], [member accent], [member frame]) say which
## tiles the area's rooms are painted with, a look picked for each room (see [MDSRoomLooks]).
##
## Room sizes are in screens (the world's default room size); the generators turn them into
## paint cells.

@export var style_name := "custom"
@export_group("Rooms")
## How many rooms an area has, at least and at most.
@export var rooms_min := 10
@export var rooms_max := 16
## A room's size in screens, smallest and largest (x across, y down).
@export var room_min_screens := Vector2(1, 1)
@export var room_max_screens := Vector2(2, 2)
## Share of tall, narrow rooms (vertical shafts).
@export_range(0.0, 1.0) var shafts := 0.12
## Rooms are rectangles of whole screens, one or a row or a column of them, with doors lined
## up with the screen grid (see [method MDSAreaGenerator.partition_screens],
## [method MDSAreaTools.add_screen_door]).
@export var screen_rooms := false
## With [member screen_rooms] and a "screens" interior: rooms are cut as passages through solid
## rock (see [method MDSScreenRooms.passage]), each shaped by the abilities its doors need. Every
## room of the area, its boss arena too, is drawn in [member passage_back] and
## [member passage_rock].
@export var passages := false
## With a "hybrid" interior: its rooms are crossed without cling grip, one screen tall with their
## blocks hanging from the ceiling, walked and jumped through from door to door (the starter area
## that hands out cling grip before a Hybrid area, see [method hybrid_starter]). A plank goes in
## only where a room can't be crossed without one.
@export var climb_planks := false
## Lay the area's rooms out in one row, side by side, so its doors are in their walls at floor
## height (the starter area, whose rooms are walked through with no climbing).
@export var one_row := false
## A passage's color behind it, and of its rock deep in.
@export var passage_back := MDSScreenRooms.BACK_COLOR
@export var passage_rock := MDSScreenRooms.ROCK_COLOR
## The area's outline (see [enum MDSAreaGenerator.Shape]).
@export var area_shape: MDSAreaGenerator.Shape = MDSAreaGenerator.Shape.HYBRID
@export_group("Layout")
## Extra loops beyond the main route, at least and at most.
@export var loops_min := 1
@export var loops_max := 2
## Parallel routes: 1 is one main route; more add routes that leave the main one and join it
## again further on.
@export var routes := 1
## Shortcuts: one-way doors from deep in the area back to a save or hub, opened from the far
## side.
@export var shortcuts_min := 0
@export var shortcuts_max := 1
## Share of rooms that are dead ends, at most.
@export_range(0.0, 1.0) var dead_end_share := 0.1
## Share of rooms off the main route (optional), roughly.
@export_range(0.0, 1.0) var optional_share := 0.2
@export_group("Gates")
## Locks on the main route (each needs something found before it).
@export var locks := 2
## Share of locks that need an ability (the rest need a key or a lever).
@export_range(0.0, 1.0) var ability_share := 0.85
## How far a key sits from its lock, in rooms, near the start of the area and later on.
@export var key_distance_early := Vector2i(0, 2)
@export var key_distance_late := Vector2i(0, 2)
@export_group("Pacing")
## A save room every this many rooms along the main route (0: only before hard runs).
@export var save_every := 0
## A save room before each lock (a hard run follows it).
@export var save_before_locks := true
## A save room at most this many rooms before the boss.
@export var boss_save_within := 2
## The area ends with a boss room.
@export var boss := true
## The last stretch is an escape run: no saves, no side rooms, one way out.
@export var escape_run := false
## The rooms of the escape run.
@export var escape_rooms := 3
@export_group("Interiors")
## The cave styles room interiors use (see [MDSCaveShapes]): path rooms, hubs, boss rooms.
@export var interior_path := "outdoor"
@export var interior_hub := "outdoor"
@export var interior_boss := "arena"
## A run of open ground at least this many screens long (0: no check), for flowing movement.
@export var flow_screens := 0.0
@export_group("Tiles")
## The tileset the area's new room scenes paint with (empty: the world's Room tileset).
@export var room_tileset := ""
## The looks the area's rooms are painted in, one picked for each room (rooms joined by a door get
## different ones where there are enough): [{set, terrain, weight, name}] (a terrain of
## [member room_tileset]; weight: how often it is picked, 1 to 5). Empty: the terrain Generate is
## given. See [MDSRoomLooks].
@export var looks: Array = []
## A terrain ({set, terrain, name}) painted on a share ([member accent_share]) of each room's
## blocks, so the rock isn't all one look. Empty: none.
@export var accent: Dictionary = {}
@export_range(0.0, 1.0) var accent_share := 0.25
## A terrain ({set, terrain, name}) for each room's walls, ceiling and floor, the same in every room
## of the area. Empty: the room's own look.
@export var frame: Dictionary = {}
## A terrain ({set, terrain, name}) for the back wall behind each room's rock and in its shafts,
## kept darker than the rock. Empty: the tileset's foliage, as before.
@export var back: Dictionary = {}
## On: the tiles of the looks, the accent and the frame are solid. Any of them
## [member room_tileset] gives no collision shape gets a full-tile one when room scenes are made
## (see [method MDSRoomLooks.make_solid]). Off: they collide as the tileset says.
@export var solid_tiles := true

## Flowing: a few big rooms in one long route for fast movement, gated by abilities, with
## a save before each hard run and an escape run after the boss.
static func flowing() -> MDSStyleProfile:
	var p := MDSStyleProfile.new()
	p.style_name = "flowing"
	p.rooms_min = 8
	p.rooms_max = 12
	p.room_min_screens = Vector2(2, 1)
	p.room_max_screens = Vector2(3, 2)
	p.shafts = 0.15
	p.area_shape = MDSAreaGenerator.Shape.FREEFORM
	p.loops_min = 1
	p.loops_max = 2
	p.routes = 1
	p.shortcuts_min = 0
	p.shortcuts_max = 1
	p.dead_end_share = 0.1
	p.optional_share = 0.2
	p.locks = 2
	p.ability_share = 0.85
	p.key_distance_early = Vector2i(0, 2)
	p.key_distance_late = Vector2i(0, 2)
	p.save_every = 0
	p.save_before_locks = true
	p.boss_save_within = 1
	p.boss = true
	p.escape_run = true
	p.escape_rooms = 2
	p.interior_path = "outdoor"
	p.interior_hub = "linear"
	p.interior_boss = "arena"
	p.flow_screens = 2.0
	return p

## Interlocked: many screen-sized rooms woven together by loops and parallel routes, keys
## and levers as well as abilities, and shortcuts back to benches.
static func interlocked() -> MDSStyleProfile:
	var p := MDSStyleProfile.new()
	p.style_name = "interlocked"
	p.rooms_min = 20
	p.rooms_max = 40
	p.room_min_screens = Vector2(1, 1)
	p.room_max_screens = Vector2(2, 1)
	p.shafts = 0.15
	p.area_shape = MDSAreaGenerator.Shape.HYBRID
	p.loops_min = 4
	p.loops_max = 8
	p.routes = 3
	p.shortcuts_min = 2
	p.shortcuts_max = 4
	p.dead_end_share = 0.25
	p.optional_share = 0.4
	p.locks = 4
	p.ability_share = 0.4
	p.key_distance_early = Vector2i(1, 2)
	p.key_distance_late = Vector2i(3, 8)
	p.save_every = 5
	p.save_before_locks = false
	p.boss_save_within = 2
	p.boss = true
	p.escape_run = false
	p.interior_path = "cave"
	p.interior_hub = "rooms"
	p.interior_boss = "arena"
	p.flow_screens = 0.0
	return p

## Screens: rooms of whole screens like hand-made platformer rooms (one screen, two or three
## side by side, or a column of two or three), each walled all round and filled edge to edge
## (cave style "screens", see [MDSScreenRooms]), their openings on the screen grid; loops, keys
## and levers as well as abilities, as Interlocked.
static func screens() -> MDSStyleProfile:
	var p := interlocked()
	p.style_name = "screens"
	p.rooms_min = 12
	p.rooms_max = 20
	p.room_min_screens = Vector2(1, 1)
	p.room_max_screens = Vector2(3, 2)
	p.shafts = 0.25
	p.screen_rooms = true
	p.passages = true
	p.loops_min = 2
	p.loops_max = 4
	p.routes = 2
	p.shortcuts_min = 1
	p.shortcuts_max = 2
	p.locks = 3
	p.save_every = 4
	p.interior_path = "screens"
	p.interior_hub = "screens"
	p.interior_boss = "arena"
	return p

## Hybrid: rooms of whole screens, as Screens, built from hand-made pieces after Dead Cells'
## hybrid approach (cave style "hybrid", see [MDSHybridRooms]): halls along each screen row's
## floor and bands of solid blocks between them, cut into blocks and shafts of random number,
## width and place, walled all round and filled edge to edge, in the area's tiles (no passage
## colors). Loops, keys and levers as well as abilities, as Screens.
static func hybrid() -> MDSStyleProfile:
	var p := screens()
	p.style_name = "hybrid"
	p.passages = false
	p.interior_path = "hybrid"
	p.interior_hub = "hybrid"
	p.interior_boss = "arena"
	_sunken_gardens(p)
	return p

## The Sunken Gardens pack's TileSet, the Hybrid style's tiles when the pack is in the project.
const SUNKEN_GARDENS := "res://asset_packs/sunken_gardens/sunken_gardens_tileset.tres"

## Gives [param p] the Sunken Gardens tiles when the pack is there: rooms in Garden limestone or
## Garden ruin (rooms joined by a door get different ones), a share of the blocks in Garden ruin,
## walls, ceiling and floor in Deep ground, and the dark Garden wall behind the rock. Without the pack, the world's tiles as before.
static func _sunken_gardens(p: MDSStyleProfile) -> void:
	if not ResourceLoader.exists(SUNKEN_GARDENS):
		return
	p.room_tileset = SUNKEN_GARDENS
	p.looks = [{"set": 0, "terrain": 0, "weight": 3, "name": "Garden limestone"},
		{"set": 1, "terrain": 0, "weight": 2, "name": "Garden ruin"}]
	p.accent = {"set": 1, "terrain": 0, "name": "Garden ruin"}
	p.accent_share = 0.3
	p.frame = {"set": 2, "terrain": 0, "name": "Deep ground"}
	p.back = {"set": 3, "terrain": 0, "name": "Garden wall"}

## The starter area before a Hybrid area ([MDSWorldGenerator]): a few Hybrid rooms one screen
## tall in one row, walked and jumped through, which hand out cling grip ([member climb_planks]);
## no boss. Its rooms take the Hybrid area's tiles (Sunken Gardens by default).
static func hybrid_starter() -> MDSStyleProfile:
	var p := hybrid()
	p.style_name = "starter"
	p.climb_planks = true
	p.one_row = true
	p.area_shape = MDSAreaGenerator.Shape.RECTANGLE
	p.rooms_min = 4
	p.rooms_max = 6
	p.room_min_screens = Vector2(1, 1)
	p.room_max_screens = Vector2(2, 1)
	p.shafts = 0.0
	# One room after another in a row: no loops or side branches.
	p.loops_min = 0
	p.loops_max = 0
	p.dead_end_share = 0.0
	p.optional_share = 0.0
	p.shortcuts_min = 0
	p.shortcuts_max = 0
	p.locks = 0
	p.boss = false
	p.interior_boss = "hybrid"
	return p

## Old name of [method flowing], kept so existing scripts still work.
## @deprecated: Use [method flowing].
static func ori() -> MDSStyleProfile:
	return flowing()

## Old name of [method interlocked], kept so existing scripts still work.
## @deprecated: Use [method interlocked].
static func silksong() -> MDSStyleProfile:
	return interlocked()

## A preset by name ("flowing", "interlocked", "screens", "hybrid"; the old names "ori" and "silksong"
## still work); a copy of the custom defaults otherwise.
static func preset(preset_name: String) -> MDSStyleProfile:
	match preset_name.to_lower():
		"flowing", "ori":
			return flowing()
		"interlocked", "silksong", "hollow_knight", "hollow knight":
			return interlocked()
		"screens":
			return screens()
		"hybrid":
			return hybrid()
		"starter":
			return hybrid_starter()
	return MDSStyleProfile.new()

## True for the flowing preset (and profiles saved under its old name): the entrance is
## the leftmost room and the main route runs left to right.
func is_flowing() -> bool:
	return style_name in ["flowing", "ori"]

## Room sizes in paint cells for [param world] (its default room size and paint cell).
func room_cells(world: MDSWorld) -> Array[Vector2i]:
	var per := world.get_default_room_size() / world.get_paint_cell()
	var lo := Vector2i((room_min_screens * per).round()).max(Vector2i.ONE)
	var hi := Vector2i((room_max_screens * per).round()).max(lo)
	return [lo, hi]

## Sets an area generator's room sizes and shape from this profile, for [param world].
func apply_to(gen: MDSAreaGenerator, world: MDSWorld) -> void:
	var sizes := room_cells(world)
	gen.room_min = sizes[0]
	gen.room_max = sizes[1]
	gen.shape = area_shape
	gen.shafts = shafts
	gen.irregularity = 0.0 if screen_rooms else (0.2 if is_flowing() else 0.3)

## The fills for [method MDSRoomPainter.generate_cave] that suit a generated room of
## [param kind] (a [MDSProgressionGraph] node kind).
func cave_fills(kind: String) -> Dictionary:
	var style := interior_path
	if kind in ["hub", "save", "start"]:
		style = interior_hub
	elif kind == "boss":
		style = interior_boss
	var cave := {"style": style}
	if screen_rooms and passages:
		# Every room of the area in the same two colors, its boss arena too.
		if style == "screens":
			cave["passages"] = true
		cave["back_color"] = passage_back.to_html(false)
		cave["rock_color"] = passage_rock.to_html(false)
	if style == "hybrid" and climb_planks:
		cave["starter"] = true
	if style == "outdoor" or style == "linear":
		cave["shape"] = "skeleton"
	return {"cave": cave}

func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = get(p.name)
			if v is Vector2 or v is Vector2i:
				out[p.name] = [v.x, v.y]
			elif v is Color:
				out[p.name] = (v as Color).to_html()
			elif v is Array or v is Dictionary:
				out[p.name] = v.duplicate(true)
			else:
				out[p.name] = v
	return out

static func from_dict(d: Dictionary) -> MDSStyleProfile:
	var p := preset(str(d.get("style_name", "")))
	for k in d:
		if not k in p:
			continue
		var cur: Variant = p.get(k)
		var v: Variant = d[k]
		if cur is Vector2 and v is Array and v.size() == 2:
			v = Vector2(float(v[0]), float(v[1]))
		elif cur is Vector2i and v is Array and v.size() == 2:
			v = Vector2i(int(v[0]), int(v[1]))
		elif cur is int and (v is float or v is int):
			v = int(v)
		elif cur is float and (v is float or v is int):
			v = float(v)
		elif cur is Color and v is String:
			v = Color.from_string(v, cur)
		elif (cur is Array and not v is Array) or (cur is Dictionary and not v is Dictionary):
			continue
		elif cur is Array or cur is Dictionary:
			v = v.duplicate(true)
		p.set(k, v)
	return p
