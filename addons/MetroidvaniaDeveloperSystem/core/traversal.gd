@tool
class_name MDSTraversal
extends RefCounted
## What a player can cross with which abilities, in tiles. Built from the Gameplay Kit's
## movement numbers ([method from_config]): jump height v²/2g, jump length, dash length, a
## second jump, wall jumps (climb any wall), grapple reach, gliding. [method signature] says,
## for every pair of a room's gates, the smallest ability sets that get a player from one to
## the other ([method MDSRoomPainter.climb_reach] does the walking, jumping and falling).
## [method check_world] then holds every gate requirement against those signatures: a door
## that needs dash where both rooms can be crossed without it is too easy; a door no ability
## gets to is blocked.
##
## A room's signature is kept in its [code]traverse[/code] value ([method store]):
## {"left1>right1": [[], ["dash"]], ...}, a list of minimal ability sets per gate pair.
##
## Plain data, no editor needed.
## [codeblock]
## var t := MDSTraversal.from_config(MDSMovementConfig.new(), 32.0)
## var sig := t.signature(open_cells, {"left1": Vector2i(1, 9), "right1": Vector2i(30, 4)})
## print(sig["left1>right1"]) # e.g. [["double_jump"], ["wall_jump"]]
## [/codeblock]

## The abilities a signature tries, alone and in pairs.
const ABILITIES: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple", "glide"]
## The abilities the generators' dialogs list to hand out or start with: those above, cling grip
## (climbing walls, as a wall jump does here) and fly (up and across as far as a flight goes,
## see [method params]).
const GENERATOR_ABILITIES: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple", "glide", "cling_grip", "fly"]

var tile := 32.0
var jump_px := 90.0
var jump_length_px := 160.0
var dash_px := 96.0
var air_jump_px := 90.0
var grapple_px := 260.0
var glide_factor := 2.0
## How far one flight goes (fly ability): fly_speed × fly_time, px.
var fly_px := 720.0

## The movement of [param config] (an [MDSMovementConfig]) on tiles of [param tile_size] px.
static func from_config(config: Resource, tile_size := 32.0) -> MDSTraversal:
	var t := MDSTraversal.new()
	t.tile = tile_size
	var g := float(config.get("gravity")) if config else 1500.0
	var v := float(config.get("jump_velocity")) if config else 520.0
	var run := float(config.get("max_run_speed")) if config else 260.0
	var fall := float(config.get("fall_gravity_multiplier")) if config else 1.6
	t.jump_px = v * v / (2.0 * g)
	var up_time := v / g
	var down_time := sqrt(2.0 * t.jump_px / (g * fall))
	t.jump_length_px = run * (up_time + down_time)
	t.dash_px = (float(config.get("dash_speed")) * float(config.get("dash_time"))) if config else 96.0
	t.air_jump_px = t.jump_px
	t.grapple_px = float(config.get("grapple_range")) if config else 260.0
	if config and config.get("fly_speed") != null:
		var ft := float(config.get("fly_time"))
		# No time limit: as far as anything in a room is.
		t.fly_px = float(config.get("fly_speed")) * (ft if ft > 0.0 else 100.0)
	return t

## How far a player gets with [param abilities], in tiles: {jump_h, jump_w, wall_climb}.
func params(abilities: Array) -> Dictionary:
	var h := jump_px
	var w := jump_length_px * 0.5
	if "double_jump" in abilities:
		h += air_jump_px
		w += jump_length_px * 0.35
	if "grapple" in abilities:
		h = maxf(h, grapple_px)
		w = maxf(w, grapple_px * 0.6)
	if "dash" in abilities:
		w += dash_px
	if "glide" in abilities:
		w *= glide_factor
	if "fly" in abilities:
		h = maxf(h, fly_px * 0.5)
		w = maxf(w, fly_px * 0.5)
	return {
		"jump_h": maxi(1, int(floor(h / tile))),
		"jump_w": maxi(1, int(floor(w / tile))),
		"wall_climb": "wall_jump" in abilities or "cling_grip" in abilities or "fly" in abilities,
	}

## The standing cells reachable from [param from] in [param open] (tile cells, cell -> true)
## with [param abilities].
func reach(open: Dictionary, from: Vector2i, abilities: Array = [], land: Dictionary = {}) -> Dictionary:
	var p := params(abilities)
	return MDSRoomPainter.climb_reach(open, from, p.jump_h, p.jump_w, land, p.wall_climb)

## Whether a player standing on one of [param seen] can get into gate cell [param to]: stand
## on it, or jump up into it from close enough below.
func touches(open: Dictionary, seen: Dictionary, to: Vector2i, abilities: Array = []) -> bool:
	if seen.has(to):
		return true
	var p := params(abilities)
	for s: Vector2i in seen:
		if absi(s.x - to.x) > p.jump_w or s.y < to.y:
			continue
		if s.y - to.y <= MDSRoomPainter._rise(open, s, p.jump_h, p.wall_climb):
			return true
	return false

## Whether gate cell [param to] can be reached from gate cell [param from] with [param abilities].
func can_cross(open: Dictionary, from: Vector2i, to: Vector2i, abilities: Array = [], land: Dictionary = {}) -> bool:
	if not open.has(from) or not open.has(to):
		return false
	return touches(open, reach(open, from, abilities, land), to, abilities)

## The ability sets tried: none, each of [param abilities], and each pair.
static func ability_sets(abilities: PackedStringArray = ABILITIES) -> Array:
	var out: Array = [[]]
	for a in abilities:
		out.append([a])
	for i in abilities.size():
		for j in range(i + 1, abilities.size()):
			out.append([abilities[i], abilities[j]])
	return out

## For every ordered pair of [param gates] (name -> tile cell in [param open]), the smallest
## ability sets that cross from the first to the second: {"a>b": [[...], ...]}; an empty list
## when none does.
func signature(open: Dictionary, gates: Dictionary, abilities: PackedStringArray = ABILITIES) -> Dictionary:
	var land := MDSRoomPainter.land_map(open)
	var sets := ability_sets(abilities)
	var out: Dictionary = {}
	var names: Array = gates.keys()
	names.sort()
	for a in names:
		# One reach per ability set from gate a serves every gate b.
		var seen_by: Array = []
		for s: Array in sets:
			seen_by.append(reach(open, gates[a], s, land) if open.has(gates[a]) else {})
		for b in names:
			if a == b:
				continue
			var passing: Array = []
			for i in sets.size():
				if open.has(gates[b]) and touches(open, seen_by[i], gates[b], sets[i]):
					passing.append(sets[i])
			out["%s>%s" % [a, b]] = minimal(passing)
	return out

## The sets of [param sets] none of the others is a part of.
static func minimal(sets: Array) -> Array:
	var out: Array = []
	for s: Array in sets:
		var covered := false
		for t: Array in sets:
			if t != s and t.size() < s.size() and t.all(func(x: Variant) -> bool: return x in s):
				covered = true
				break
		if not covered and not s in out:
			out.append(s)
	return out

## Whether a signature entry (a list of minimal sets) lets a player through holding [param have].
static func passes(entry: Array, have: Array) -> bool:
	for s: Array in entry:
		if s.all(func(x: Variant) -> bool: return x in have):
			return true
	return false

## The abilities among [param requires] (gate requirement strings): "dash", "ability:dash".
static func ability_requirements(requires: Array) -> Array:
	var out: Array = []
	for r in requires:
		var c := MDSAnnotations.parse_condition(str(r))
		if c[0] == "ability" and str(c[1]) in ABILITIES:
			out.append(str(c[1]))
		elif str(r) in ABILITIES:
			out.append(str(r))
	return out

## The tile cells of room [param id]'s gates: a gate's spot moved one tile into the room
## (tiles of [param tile_size] px, from the room's corner). name -> Vector2i.
static func gate_cells(world: MDSWorld, id: String, tile_size := 32.0) -> Dictionary:
	var out: Dictionary = {}
	var into := {"left": Vector2i.RIGHT, "right": Vector2i.LEFT, "top": Vector2i.DOWN, "bot": Vector2i.UP}
	var size := world.get_room_bounds(id).size
	var last := Vector2i((size / tile_size).floor()) - Vector2i.ONE
	for g in world.get_gates(id):
		var p := world.get_gate_local_pos(id, g)
		var c := Vector2i((p / tile_size).floor()).clamp(Vector2i.ZERO, last.max(Vector2i.ZERO))
		out[g] = c + into.get(world.get_gate_side(id, g), Vector2i.ZERO)
	return out

## The open (no terrain) tile cells of [param terrain] in [param rect].
static func open_cells(terrain: TileMapLayer, rect: Rect2i) -> Dictionary:
	var out: Dictionary = {}
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if terrain.get_cell_source_id(c) == -1:
				out[c] = true
	return out

## Works out room [param id]'s signature from its [param open] tile cells and keeps it in the
## room's traverse value. Returns it.
func store(world: MDSWorld, id: String, open: Dictionary) -> Dictionary:
	var sig := signature(open, gate_cells(world, id, tile))
	world.set_room_value(id, "traverse", sig)
	return sig

## Holds every door's ability requirements against the rooms' traverse signatures. A door
## that needs abilities is honest when at least one of its two rooms can't be crossed to it
## from that room's other gates without them; "too_easy" when both can, "blocked" when no
## ability set gets to it in either. Rooms with no signature are left out. Returns
## [{room, gate, problem, requires}].
static func check_world(world: MDSWorld) -> Array:
	var issues: Array = []
	var done: Dictionary = {}
	for id in world.get_room_ids():
		for g in world.get_gates(id):
			var gate := world.get_gate(id, g)
			var to := str(gate.get("to", ""))
			var key := MDSWorld.edge_key(id, g, to, str(gate.get("to_gate", "")))
			if done.has(key):
				continue
			done[key] = true
			var needs := ability_requirements(Array(world.get_door_requires(key)))
			if needs.is_empty():
				continue
			var ends: Array = [[id, g]]
			if world.has_gate(to, str(gate.get("to_gate", ""))):
				ends.append([to, str(gate.to_gate)])
			var known := false
			var enforced := false
			var reachable := false
			for end: Array in ends:
				var sig: Dictionary = world.get_room_value(end[0], "traverse", {})
				if sig.is_empty():
					continue
				for other in world.get_gates(end[0]):
					if other == end[1]:
						continue
					var entry: Array = sig.get("%s>%s" % [other, end[1]], [])
					known = true
					if not entry.is_empty():
						reachable = true
					var without: Array = []
					for a in ABILITIES:
						if not a in needs:
							without.append(a)
					if not passes(entry, without):
						enforced = true
			if not known:
				continue
			if not reachable:
				issues.append({"room": id, "gate": g, "problem": "blocked", "requires": needs})
			elif not enforced:
				issues.append({"room": id, "gate": g, "problem": "too_easy", "requires": needs})
	return issues
