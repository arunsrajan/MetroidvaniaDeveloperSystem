@tool
class_name MDSWorldGenerator
extends RefCounted
## Generates several connected areas at once, each a dungeon of its own style
## ([MDSDungeonGenerator]). First the world plan: the abilities are shared out between the areas
## in order (area 1 hands out the first ones, area 2 the next...), each area after the first opens
## off an earlier one, and the door into it needs the last ability the area before it hands out,
## so the areas are played in order with backtracking between them. Each area is planned knowing
## the abilities the earlier areas hand out. Then the areas are laid out one by one, each beside
## the area it opens off with its start room touching it ([member MDSDungeonGenerator.entrance_near]),
## and joined by a locked door from a room of the earlier area (not its boss room or escape run)
## into that start room.
##
## Last, the whole world is played from the first area's start ([MDSAnalysis], the Progress tab's
## spheres): every generated room has to be reached, so the world can be finished. Doors are also
## held against the rooms' traverse signatures ([method MDSTraversal.check_world]) where rooms have
## them. An attempt that fails is taken back and the next one tried. All the areas are one undo step.
##
## A Hybrid area's shafts are bare, climbed with cling grip ([constant MDSHybridRooms.CLIMB_ABILITY]):
## when the player hasn't it on arriving there, a small starter area ([constant STARTER_STYLE],
## [constant STARTER_ROOMS] rooms, in the Hybrid area's Tiles) goes before it and hands it out,
## and the door into the Hybrid area needs it.
##
## Plain data, no editor needed.
## [codeblock]
## var gen := MDSWorldGenerator.new()
## gen.area_count = 3
## gen.styles = ["flowing", "interlocked", "flowing"]
## gen.seed_value = 7
## var report := gen.generate(world, Vector2i(0, 0))
## print(report.ok, " ", report.areas.size(), " areas, ", report.rooms.size(), " rooms")
## [/codeblock]

const VERSION := 1
const NEIGHBOURS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## How far a new area's box reaches back over the area it opens off, in paint cells, so its rooms
## wrap around that area's edge and touch it (the area's outline doesn't fill its whole box).
const OVERLAPS: Array[int] = [8, 14]
## The style and size of the starter area that hands out cling grip before a Hybrid area.
const STARTER_STYLE := "starter"
const STARTER_ROOMS := 5

## How many areas (2 or more makes it a world; 1 is a single dungeon).
var area_count := 3
## Abilities handed out across the world, in order. They are shared out between the areas.
var abilities: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple"]
## Abilities the player already has at the start.
var held: PackedStringArray = []
## The style of each area: a preset name ("flowing", "interlocked") or an [MDSStyleProfile].
## Areas past the end of the list alternate Flowing and Interlocked.
var styles: Array = []
## The name of each area; an empty or missing name gets a random one.
var names: PackedStringArray = []
## The color of each area on the map; a missing or transparent one gets a color far from the
## other areas'.
var colors: Array = []
## The colors of each area's rock and open space where its style cuts passages (the Screens
## style, see [member MDSStyleProfile.passage_rock] and [member MDSStyleProfile.passage_back]);
## a missing or transparent one keeps the style's own.
var rock_colors: Array = []
var back_colors: Array = []
## The Tiles of each area ({room_tileset, looks, accent, accent_share, frame}, see
## [member MDSStyleProfile.looks] and [MDSRoomLooks]); a missing or empty one keeps the style's.
var tiles: Array = []
var seed_value := 0
## Rooms in each area (0: each style's own range).
var room_count := 0
var layer := 0
## Whole worlds tried before giving up.
var attempts := 6
## Make the first area's start room the world's start when the world has none.
var set_start := true
## Make the first area's start room the world's start even when the world starts elsewhere, so
## the game starts here with [member held] (Already has).
var move_start := false

var _rng := RandomNumberGenerator.new()

## The world plan, without laying anything out: one entry per area, in order:
## {index (the area's place in [member styles], [member names]...: a starter area has the index of
## the Hybrid area it goes before), name (as given; may be empty), style (preset name or
## "custom"), found (abilities it hands out), held (abilities the player has on arriving), parent
## (the place in the plan of the area it opens off; -1 for the first), requires (what the door
## into it needs; empty when nothing), starter (true for a starter area, see [constant STARTER_STYLE])}.
func make_plan(attempt := 0) -> Array:
	_rng.seed = hash("mds_world:%d:%d:%d" % [VERSION, seed_value, attempt])
	var count := maxi(1, area_count)
	var plan: Array = []
	var place_of: Dictionary = {} ## area index -> its place in the plan
	var start := 0
	var have := PackedStringArray(held)
	var last_found := ""
	var climb := MDSHybridRooms.CLIMB_ABILITY
	for i in count:
		var share := abilities.size() / count + (1 if i < abilities.size() % count else 0)
		var share_of := abilities.slice(start, start + share)
		start += share
		var parent := -1
		var requires := PackedStringArray()
		if i > 0:
			parent = place_of[_rng.randi_range(0, i - 1) if i > 1 else 0]
			if not last_found.is_empty():
				requires = PackedStringArray([last_found])
		# A Hybrid area's bare shafts are climbed with cling grip: a starter area before it hands
		# it out when the player hasn't it yet, and the door on into the Hybrid area needs it.
		if MDSHybridRooms.profile_wanted(profile_for(i)) and not climb in have:
			plan.append({"index": i, "name": "", "style": STARTER_STYLE, "found": PackedStringArray([climb]),
				"held": PackedStringArray(have), "parent": parent, "requires": requires, "starter": true})
			have.append(climb)
			parent = plan.size() - 1
			requires = PackedStringArray([climb])
		var found := PackedStringArray()
		for a in share_of:
			if not a in have:
				found.append(a)
		place_of[i] = plan.size()
		plan.append({"index": i, "name": names[i] if i < names.size() else "", "style": _style_name(i),
			"found": found, "held": PackedStringArray(have), "parent": parent, "requires": requires, "starter": false})
		have.append_array(found)
		if not found.is_empty():
			last_found = found[found.size() - 1]
	return plan

## The style profile of area [param index].
func profile_for(index: int) -> MDSStyleProfile:
	var s: Variant = styles[index] if index < styles.size() else null
	if s is MDSStyleProfile:
		return s
	if s is String and not str(s).is_empty():
		return MDSStyleProfile.preset(s)
	return MDSStyleProfile.flowing() if index % 2 == 0 else MDSStyleProfile.interlocked()

## Area [param index]'s profile with its rock and open-space colors ([member rock_colors],
## [member back_colors]) and its Tiles ([member tiles]); with [param starter], the starter area's
## before it ([constant STARTER_STYLE]), in the same Tiles.
func _colored_profile(index: int, starter := false) -> MDSStyleProfile:
	var profile := MDSStyleProfile.preset(STARTER_STYLE) if starter else profile_for(index)
	var rock := _color_at(rock_colors, index)
	var back := _color_at(back_colors, index)
	if rock.a > 0.0 or back.a > 0.0:
		profile = profile.duplicate()
		if rock.a > 0.0:
			profile.passage_rock = rock
		if back.a > 0.0:
			profile.passage_back = back
	var own: Dictionary = tiles[index] if index < tiles.size() and tiles[index] is Dictionary else {}
	if not own.is_empty():
		profile = profile.duplicate()
		MDSRoomLooks.apply(profile, own)
	return profile

static func _color_at(list: Array, index: int) -> Color:
	return list[index] if index < list.size() and list[index] is Color else Color.TRANSPARENT

func _style_name(index: int) -> String:
	return profile_for(index).style_name

## Plans and lays out the areas in [param world], the first with its top-left paint cell at
## [param at]. Returns {ok, areas: [{name, style, rooms, found, held, parent (area name or ""),
## entry: {from, to, requires} (the door into it; {} for the first)}], rooms (every new room),
## start (the first area's start room), check: {spheres, unreached (new rooms the play-through
## never reached)}, doors (problems [method MDSTraversal.check_world] found in new rooms), attempts,
## issues (text)}. Nothing is written when no attempt works (ok false).
func generate(world: MDSWorld, at := Vector2i.ZERO) -> Dictionary:
	var report := {"ok": false, "areas": [], "rooms": [], "start": "", "check": {}, "doors": [], "attempts": 0, "issues": []}
	var why: PackedStringArray = []
	for attempt in maxi(1, attempts):
		report.attempts = attempt + 1
		world.checkpoint()
		var tried := _try(world, at, attempt)
		if tried.ok:
			tried.attempts = attempt + 1
			return tried
		world.discard_since_checkpoint()
		for w: String in tried.issues:
			if not w in why:
				why.append(w)
	report.issues.append("No world of %d areas could be laid out and finished in %d attempts." % [area_count, attempts])
	report.issues.append_array(why)
	return report

## What [method generate] would lay out, without changing [param world]: the world is generated
## in a copy of it. The same settings make the same areas as Generate. Returns {ok, issues, areas:
## [{name, style, color, found, parent (area index; -1 for the first), requires (the door into
## it), plan ([MDSProgressionGraph] as laid out), rooms (indices into rooms)}], plus the view the
## generate dialogs draw ([MDSPlanViews]): rooms [{cells, kind, grants, area, node, id,
## optional}], doors [{a, b, requires, one_way}] (the doors inside each area and those between
## areas) and area_colors; and plan, every area's plan joined into one graph (node ids
## "<area index>:<node id>", joined by the doors between areas). [method apply_preview] then writes
## that world without laying it out again (it keeps the generated copy's data and Generate's report
## for that, in "world_data" and "report", with the world's [member MDSWorld.revision] it was made
## from in "revision").
func preview(world: MDSWorld, at := Vector2i.ZERO) -> Dictionary:
	var copy := MDSWorld.new()
	var revision := world.revision
	copy.data = world.data.duplicate(true)
	var r := generate(copy, at)
	var out := {"ok": r.ok, "issues": r.issues, "areas": [], "rooms": [], "doors": [], "area_colors": [], "plan": null,
		"report": r, "world_data": copy.data if r.ok else {}, "revision": revision}
	if not r.ok:
		return out
	var joined := MDSProgressionGraph.new()
	var room_index: Dictionary = {} ## room id -> index in out.rooms
	var area_index: Dictionary = {} ## area name -> index
	var first_start := ""
	for ai in r.areas.size():
		var info: Dictionary = r.areas[ai]
		area_index[info.name] = ai
		var gen: Dictionary = copy.get_areas()[info.name].get("gen", {})
		var plan := MDSProgressionGraph.from_dict(gen.get("plan", {}))
		var color := copy.get_area_color(info.name)
		var entry := {"name": info.name, "style": info.style, "color": color, "found": info.found,
			"parent": area_index.get(info.parent, -1), "requires": info.entry.get("requires", []), "plan": plan, "rooms": []}
		out.area_colors.append(color)
		var room_of: Dictionary = {} ## node id -> room id
		for id: String in info.rooms:
			var rg: Dictionary = copy.get_room_value(id, "gen", {})
			var node_id := str(rg.get("node", ""))
			var node := plan.get_node(node_id) if plan.has_node(node_id) else {"kind": "", "grants": [], "optional": false}
			room_of[node_id] = id
			room_index[id] = out.rooms.size()
			entry.rooms.append(out.rooms.size())
			out.rooms.append({"cells": copy.get_room_cells(id), "kind": str(node.kind), "grants": node.grants,
				"area": ai, "node": node_id, "id": id, "optional": node.get("optional", false)})
		for node_id in plan.get_node_ids():
			var node := plan.get_node(node_id)
			joined.add_node("%d:%s" % [ai, node_id], node.kind, node.grants, node.get("optional", false), int(node.get("segment", 0)))
		for e: Dictionary in plan.edges:
			joined.add_edge("%d:%s" % [ai, e.a], "%d:%s" % [ai, e.b], e.requires, e.one_way, str(e.get("kind", "path")))
			if room_of.has(e.a) and room_of.has(e.b):
				out.doors.append({"a": room_index[room_of[e.a]], "b": room_index[room_of[e.b]], "requires": e.requires, "one_way": e.one_way})
		if ai == 0:
			first_start = "0:%s" % plan.start
		out.areas.append(entry)
	# The doors between areas.
	for ai in r.areas.size():
		var door: Dictionary = r.areas[ai].entry
		if door.is_empty() or not room_index.has(door.from) or not room_index.has(door.to):
			continue
		out.doors.append({"a": room_index[door.from], "b": room_index[door.to], "requires": door.requires, "one_way": false})
		var a: Dictionary = out.rooms[room_index[door.from]]
		var b: Dictionary = out.rooms[room_index[door.to]]
		joined.add_edge("%d:%s" % [a.area, a.node], "%d:%s" % [b.area, b.node], door.requires, false, "area")
	# Every area's start is a "start" node, so the world's start is set once they are all in.
	joined.start = first_start
	out.plan = joined
	return out

## Writes the world a [method preview] of [param world] laid out, as one undo step, without laying
## it out again, and returns what [method generate] returned for it. The world has to be as it was
## when the preview was made (its [member MDSWorld.revision] the same): otherwise, or when the
## preview failed, nothing is written and {} is returned.
static func apply_preview(world: MDSWorld, laid: Dictionary) -> Dictionary:
	if not laid.get("ok", false) or (laid.get("world_data", {}) as Dictionary).is_empty() or int(laid.get("revision", -1)) != world.revision:
		return {}
	world.checkpoint()
	world.data = (laid.world_data as Dictionary).duplicate(true)
	world.notify_replaced()
	return (laid.report as Dictionary).duplicate(true)

func _try(world: MDSWorld, at: Vector2i, attempt: int) -> Dictionary:
	var report := {"ok": false, "areas": [], "rooms": [], "start": "", "check": {}, "doors": [], "attempts": attempt + 1, "issues": []}
	var plan := make_plan(attempt)
	var laid: Array = [] ## per area: {name, rooms}
	var had_start := not world.get_start_room().is_empty()
	for place in plan.size():
		var entry: Dictionary = plan[place]
		var i: int = entry.index
		var starter: bool = entry.get("starter", false)
		var gen := MDSDungeonGenerator.new()
		gen.profile = _colored_profile(i, starter)
		var color := _color_at(colors, i)
		if color.a > 0.0 and not starter:
			gen.area_color = color
		gen.abilities = entry.found
		gen.held = entry.held
		# The next area's door asks for what this one hands out, so hand all of it out.
		gen.give_all = true
		gen.seed_value = int(hash(("mds_world_starter:%d:%d:%d" if starter else "mds_world_area:%d:%d:%d") % [seed_value, attempt, i]) & 0x7fffffff)
		gen.room_count = STARTER_ROOMS if starter else room_count
		gen.layer = layer
		gen.set_start = false
		gen.own_undo_step = false
		var name: String = entry.name
		if name.is_empty() or world.has_area(name):
			var namer := MDSAreaGenerator.new()
			namer.seed_value = gen.seed_value
			name = namer.random_name(world)
		var info := {"name": name, "style": entry.style, "rooms": [], "found": entry.found, "held": entry.held, "parent": "", "entry": {}}
		if place == 0:
			var r := gen.generate(world, name, at)
			if not r.ok:
				report.issues.append("%s: %s" % [name, " ".join(r.issues)])
				return report
			info.rooms = r.rooms
			report.start = r.room_of[MDSProgressionGraph.from_dict(r.plan).start]
		else:
			var parent: Dictionary = laid[entry.parent]
			info.parent = parent.name
			# A starter area's door to the area before it or after it is in its room's wall at
			# floor height where it can be, so no ladder of planks leads up to it.
			var low := 2 if entry.get("starter", false) else (1 if (plan[entry.parent] as Dictionary).get("starter", false) else 0)
			var joined := _add_joined(world, gen, name, parent.rooms, entry.requires, low)
			if joined.is_empty():
				report.issues.append("%s could not be laid out beside %s with a door between them." % [name, parent.name])
				return report
			info.rooms = joined.rooms
			info.entry = joined.entry
		laid.append(info)
		report.areas.append(info)
		report.rooms.append_array(info.rooms)
	if (set_start and not had_start) or move_start:
		world.set_start_room(report.start)
	# The game starts in the first area: what the player has there is what the game starts with.
	if world.get_start_room() == report.start:
		world.set_start_abilities(held)
	var check := check_world(world, report.rooms, report.start)
	report.check = check
	if not check.unreached.is_empty():
		report.issues.append("The world can't be finished: %d room(s) are never reached." % check.unreached.size())
		return report
	for issue: Dictionary in MDSTraversal.check_world(world):
		if issue.room in report.rooms:
			report.doors.append(issue)
	for info: Dictionary in report.areas:
		var gen_value: Dictionary = (world.get_areas()[info.name] as Dictionary).get("gen", {}).duplicate(true)
		gen_value["world"] = {"seed": seed_value, "version": VERSION, "parent": info.parent, "found": Array(info.found)}
		world.set_area_value(info.name, "gen", gen_value)
	report.ok = true
	return report

## Lays out area [param name] with [param gen] beside the rooms [param parent_rooms], trying each
## side in turn, and joins it to them with a door needing [param requires]. The area is taken
## away again when no room of it touches the parent where it may. {} when no side works; else
## {rooms, entry: {from, to, requires}}.
## [param low]: 1 when the door should be at the floor of the earlier area's room, 2 at the new
## area's (see [method _floor_join]).
func _add_joined(world: MDSWorld, gen: MDSDungeonGenerator, name: String, parent_rooms: Array, requires: PackedStringArray, low := 0) -> Dictionary:
	var box := _cell_box(world, parent_rooms)
	var near: Dictionary = {}
	for p: String in parent_rooms:
		if _can_open_from(world, p):
			near.merge(world.get_room_cells(p))
	gen.entrance_near = near
	var sides: Array[Vector2i] = []
	for overlap in OVERLAPS:
		var right := [Vector2i(box.end.x - overlap, box.position.y), Vector2i(box.position.x, box.end.y - overlap)]
		if _rng.randf() < 0.5:
			right.reverse()
		sides.append_array(right)
	for at: Vector2i in sides:
		var r := gen.generate(world, name, at)
		if not r.ok:
			continue
		var pair := _floor_join(world, parent_rooms, r, low == 2) if low > 0 else []
		if pair.is_empty():
			pair = _pick_join(world, parent_rooms, r)
		if not pair.is_empty():
			var doors := MDSAreaTools.add_door(world, pair[0], pair[1], false, pair[2] if pair.size() > 2 else {}, pair[3] if pair.size() > 2 else {})
			if not doors.is_empty():
				if not requires.is_empty():
					world.set_gate_value(pair[0], doors[0], "requires", Array(requires))
					world.set_gate_value(pair[1], doors[1], "requires", Array(requires))
				return {"rooms": r.rooms, "entry": {"from": pair[0], "to": pair[1], "requires": Array(requires)}}
		for id: String in r.rooms:
			world.remove_room(id)
		world.remove_area(name)
	return {}

## Whether a new area may open off room [param id]: not a boss room or part of an escape run.
static func _can_open_from(world: MDSWorld, id: String) -> bool:
	var g: Dictionary = world.get_room_value(id, "gen", {})
	return str(g.get("kind", "")) != "boss" and not "escape" in g.get("tags", []) and str(world.get_room_value(id, "type", "")) != "boss"

## The door between an earlier area and a new one: a room of the earlier area that is not its boss
## or escape run, touching a room of the new area before its first lock (its start first).
## [from, to] or [].
func _pick_join(world: MDSWorld, parent_rooms: Array, laid: Dictionary) -> Array:
	var plan := MDSProgressionGraph.from_dict(laid.plan)
	var entry_rooms: Array[String] = []
	var start_room: String = laid.room_of.get(plan.start, "")
	for node_id: String in laid.room_of:
		var node := plan.get_node(node_id)
		if int(node.segment) == 0 and not "escape" in node.tags:
			entry_rooms.append(laid.room_of[node_id])
	var owner: Dictionary = {}
	for id: String in entry_rooms:
		for c: Vector2i in world.get_room_cells(id):
			owner[c] = id
	var best: Array = []
	var best_score := -1
	for p: String in parent_rooms:
		if not _can_open_from(world, p):
			continue
		var g: Dictionary = world.get_room_value(p, "gen", {})
		var touching: Dictionary = {}
		for c: Vector2i in world.get_room_cells(p):
			for d in NEIGHBOURS:
				if owner.has(c + d):
					touching[owner[c + d]] = true
		for to: String in touching:
			var score := (100 if to == start_room else 0) + int(g.get("segment", 0))
			if score > best_score:
				best_score = score
				best = [p, to]
	return best

## A door in a wall between an earlier area's room and a new area's entry room (see
## [method _pick_join]), at the bottom row of the room on the low side ([param new_low]: the new
## area's; else the earlier one's), so it opens at that room's floor: [from, to, from cells, to
## cells (the cells either side of the door may go between)], or [] when no such wall is shared.
func _floor_join(world: MDSWorld, parent_rooms: Array, laid: Dictionary, new_low: bool) -> Array:
	var plan := MDSProgressionGraph.from_dict(laid.plan)
	var entry_rooms: Array[String] = []
	for node_id: String in laid.room_of:
		var node := plan.get_node(node_id)
		if int(node.segment) == 0 and not "escape" in node.tags:
			entry_rooms.append(laid.room_of[node_id])
	var start_room: String = laid.room_of.get(plan.start, "")
	var best: Array = []
	var best_score := -1
	for p: String in parent_rooms:
		if not _can_open_from(world, p):
			continue
		var pa := world.get_room_cells(p)
		for to: String in entry_rooms:
			var pb := world.get_room_cells(to)
			var low_cells := pb if new_low else pa
			var other := pa if new_low else pb
			var bottom := -(1 << 30)
			for c: Vector2i in low_cells:
				bottom = maxi(bottom, c.y)
			var fa: Dictionary = {}
			var fb: Dictionary = {}
			for c: Vector2i in low_cells:
				if c.y != bottom:
					continue
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
					if other.has(c + d):
						(fb if new_low else fa)[c] = true
						(fa if new_low else fb)[c + d] = true
			if fa.is_empty():
				continue
			var score := (100 if to == start_room else 0) + int((world.get_room_value(p, "gen", {}) as Dictionary).get("segment", 0))
			if score > best_score:
				best_score = score
				best = [p, to, fa, fb]
	return best

## The paint-cell box around [param rooms].
static func _cell_box(world: MDSWorld, rooms: Array) -> Rect2i:
	var lo := Vector2i(2147483647, 2147483647)
	var hi := -lo
	for id: String in rooms:
		for c: Vector2i in world.get_room_cells(id):
			lo = lo.min(c)
			hi = hi.max(c)
	if hi.x < lo.x:
		return Rect2i()
	return Rect2i(lo, hi - lo + Vector2i.ONE)

## Plays [param rooms] of [param world] from [param start] the way the Progress tab does, other
## rooms left out. {spheres (how many), unreached (rooms never reached), gained (what was picked
## up, in order)}.
static func check_world(world: MDSWorld, rooms: Array, start: String) -> Dictionary:
	var copy := MDSWorld.new()
	copy.data = world.data.duplicate(true)
	for id in copy.get_room_ids():
		if not id in rooms:
			copy.remove_room(id)
	copy.set_start_room(start)
	var analysis := MDSAnalysis.new(MDSGraph.from_world(copy, {}), copy, {})
	analysis.find_quests = false # the project's own quests don't belong to this world
	analysis.run()
	var unreached: Array[String] = []
	for id: String in rooms:
		if not analysis.sphere_of.has(id):
			unreached.append(id)
	var gained: Array = []
	for s: Dictionary in analysis.spheres:
		gained.append_array(Array(s.gained))
	return {"spheres": analysis.spheres.size(), "unreached": unreached, "gained": gained}
