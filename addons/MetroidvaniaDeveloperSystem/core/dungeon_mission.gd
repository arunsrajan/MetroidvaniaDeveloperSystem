@tool
class_name MDSDungeonMission
extends RefCounted
## What a dungeon or a world is for, before it has any shape: its rooms as abstract nodes with
## roles (entrance, normal, corridor, hub, save, shop, treasure, secret, boss, goal) and the
## passages between them with their locks. The first stage of the dungeon generator (see
## docs/plans/procedural_dungeon_generator_plan.md); the map layout, room interiors and
## contents come after it.
##
## It is built in **regions**, one per lock. Region 0 is what the player reaches from the
## entrance with the abilities they start with. Each lock (an ability, or a key that is used up)
## opens one more region, entered through a door that requires it, from a room of an earlier
## region. [MDSDungeonLocks] then puts each lock's key or ability in a room the player can reach
## before that door. On top of that:
## - **payoff**: each ability also opens small branches off rooms reached before it was found,
##   so finding it sends the player back ([member min_payoff] of them),
## - **loops**: extra passages inside a region (the map is a graph with cycles, not a tree),
## - **shortcuts**: one-way passages from deep in a region back to earlier ground,
## - **secrets**: hidden dead ends, **saves** every [member saves_every] rooms or fewer,
##   a **boss** guarding the **goal**.
##
## With several [member areas], the regions are shared out among them in order, so each new
## area is entered through a locked door, and payoff branches send the player back into earlier
## areas (see [MDSWorldMission]).
##
## Plain data, no editor needed, and the same seed gives the same mission:
## [codeblock]
## var m := MDSDungeonMission.new()
## m.seed_value = 7
## m.rooms = 18
## m.abilities = ["dash", "double_jump"]
## var result := m.generate()   # {ok, mission, report, attempts}
## [/codeblock]

## The algorithm's version: bump it when a change would alter the mission a seed gives, and
## keep the old branch, so a seed written down today still gives today's mission.
const VERSION := 1
## Roles a node can have.
const ROLES: PackedStringArray = ["entrance", "normal", "corridor", "hub", "save", "shop", "treasure", "secret", "boss", "goal"]
## Edge kinds: "path" (inside a region), "gate" (into a region, locked), "area" (into a region
## of the next area, locked), "loop", "payoff", "holder" (to the room holding a lock's key or
## ability), "shortcut" (one-way), "secret" (hidden), "boss" (into the boss room), "goal".
const KINDS: PackedStringArray = ["path", "gate", "area", "loop", "payoff", "holder", "shortcut", "secret", "boss", "goal"]
## Most passages a room may have.
const MAX_DEGREE := 4

var seed_value := 0
## Rooms wanted in all (roughly: the result is within a few of it). Ignored when every entry of
## [member areas] gives its own size.
var rooms := 16
## The areas, in the order the player reaches them: [{name, biome, size}]. Empty: one area.
var areas: Array = []
## Abilities found here, in the order they are found.
var abilities: PackedStringArray = []
## Abilities the player has on arrival (they may lock doors from the start).
var start_abilities: PackedStringArray = []
## Keys (each opens one door and is used up).
var keys := 1
## 0 to 1: how many extra passages make loops inside a region.
var loops := 0.25
## 0 to 1: how bushy a region grows (0: one long chain, 1: a bush).
var branching := 0.45
## 0 to 1: the chance a region gets a one-way shortcut back to earlier ground.
var shortcuts := 0.5
var secrets := 1
var shops := 1
## The boss guarding the goal; empty: no boss.
var boss := "Boss"
## Rooms a save may be away, at most.
var saves_every := 4
## Earlier branches each ability opens, at least.
var min_payoff := 2
## 0 to 1: the share of two-door rooms that are corridors.
var corridor_share := 0.25
## Missions made to find one that passes every check ([method generate]).
var tries := 32

## The mission being built: [{id, role, area, region, grants: Array, boss}].
var nodes: Array = []
## [{a, b, requires: Array, one_way (only a to b), kind}].
var edges: Array = []
var entrance := -1
var goal := -1
## Locks in the order they open regions: ability ids and "item:key_N".
var locks: PackedStringArray = []
## The lock that opens each region ("" for region 0, or an open region with no lock left).
var region_locks: PackedStringArray = []
## The region each region is entered from (-1 for region 0): the player has always been through
## it, so passages back into it (shortcuts, world loops) can't skip a lock.
var region_from: PackedInt32Array = []
## The node a lock's key or ability is in (lock -> node id), set by [MDSDungeonLocks].
var holders: Dictionary = {}

var _rng := RandomNumberGenerator.new()


## Builds missions from seeds derived from [member seed_value] until one passes every check of
## [method MDSDungeonLocks.verify], at most [member tries] of them, and keeps it; when none
## passes, the one with the fewest issues. Returns {ok, mission ([method to_dict]), report,
## attempts}.
func generate() -> Dictionary:
	var best: Dictionary = {}
	var best_report: Dictionary = {}
	var attempts := 0
	for attempt in maxi(1, tries):
		attempts += 1
		build(attempt)
		var report := MDSDungeonLocks.verify(self)
		if best.is_empty() or report.issues.size() < best_report.issues.size() or (report.ok and report.score > best_report.score):
			best = to_dict()
			best_report = report
		if report.ok:
			break
	return {"ok": best_report.get("ok", false), "mission": best, "report": best_report, "attempts": attempts}


## Builds one mission from the seed of [param attempt] (0: [member seed_value] itself).
func build(attempt := 0) -> void:
	nodes.clear()
	edges.clear()
	holders.clear()
	_rng.seed = hash([seed_value, "mission", VERSION, attempt])
	locks = _lock_order()
	var area_list := _area_list()
	var n_regions := maxi(locks.size() + 1, area_list.size())
	region_locks = PackedStringArray([""])
	region_from = PackedInt32Array([-1])
	for r in range(1, n_regions):
		region_locks.append(locks[r - 1] if r - 1 < locks.size() else "")
	var area_of := _region_areas(area_list.size(), n_regions)
	var sizes := _region_sizes(area_list, area_of)

	# Regions, each entered from an earlier one through its lock.
	entrance = _add_node("entrance", area_of[0], 0)
	var members: Array = [_grow(entrance, 0, area_of[0], sizes[0])]
	for r in range(1, n_regions):
		var at := _attach_point(r, area_of[r] != area_of[r - 1])
		region_from.append(nodes[at].region)
		var entry := _add_node("normal", area_of[r], r)
		var lock := region_locks[r]
		_add_edge(at, entry, [lock] if not lock.is_empty() else [], "area" if area_of[r] != area_of[r - 1] else "gate")
		members.append(_grow(entry, r, area_of[r], sizes[r]))

	MDSDungeonLocks.place(self, _rng)
	_payoff()
	_boss_and_goal(members[n_regions - 1])
	_loops(members)
	_shortcuts(members)
	_secrets()
	_roles()
	_saves()


## The mission as plain data (for previews, the next stages and tests).
func to_dict() -> Dictionary:
	var names: Array = []
	for a in _area_list():
		names.append(str(a.get("name", "")))
	return {
		"version": VERSION, "seed": seed_value, "nodes": nodes.duplicate(true), "edges": edges.duplicate(true),
		"entrance": entrance, "goal": goal, "locks": Array(locks), "region_locks": Array(region_locks), "region_from": Array(region_from),
		"holders": holders.duplicate(), "areas": names, "start_abilities": Array(start_abilities),
		"abilities": Array(abilities), "min_payoff": min_payoff, "saves_every": saves_every,
	}


## A mission from [method to_dict]'s data, to check it again ([method MDSDungeonLocks.verify])
## or after later stages have changed its rooms and passages.
static func from_dict(d: Dictionary) -> MDSDungeonMission:
	var m := MDSDungeonMission.new()
	m.seed_value = int(d.get("seed", 0))
	m.nodes = d.get("nodes", []).duplicate(true)
	m.edges = d.get("edges", []).duplicate(true)
	m.entrance = int(d.get("entrance", -1))
	m.goal = int(d.get("goal", -1))
	m.locks = PackedStringArray(d.get("locks", []))
	m.region_locks = PackedStringArray(d.get("region_locks", []))
	m.region_from = PackedInt32Array(d.get("region_from", []))
	m.holders = d.get("holders", {}).duplicate()
	m.start_abilities = PackedStringArray(d.get("start_abilities", []))
	m.abilities = PackedStringArray(d.get("abilities", []))
	m.min_payoff = int(d.get("min_payoff", m.min_payoff))
	m.saves_every = int(d.get("saves_every", m.saves_every))
	m.areas = []
	for n in d.get("areas", []):
		m.areas.append({"name": str(n)})
	return m


# --- Building blocks ---------------------------------------------------------------------------

func _add_node(role: String, area: int, region: int) -> int:
	var id := nodes.size()
	nodes.append({"id": id, "role": role, "area": area, "region": region, "grants": [], "boss": ""})
	return id


func _add_edge(a: int, b: int, requires: Array, kind: String, one_way := false) -> void:
	edges.append({"a": a, "b": b, "requires": requires.duplicate(), "one_way": one_way, "kind": kind})


func degree(id: int) -> int:
	var n := 0
	for e: Dictionary in edges:
		if e.a == id or e.b == id:
			n += 1
	return n


## Neighbours of every node, all passages, both ways: id -> [ids].
func adjacency() -> Dictionary:
	var adj: Dictionary = {}
	for n: Dictionary in nodes:
		adj[n.id] = []
	for e: Dictionary in edges:
		adj[e.a].append(e.b)
		adj[e.b].append(e.a)
	return adj


## Hops from [param sources] over every passage, locks ignored: id -> hops.
func hops_from(sources: Array) -> Dictionary:
	var adj := adjacency()
	var dist: Dictionary = {}
	var queue: Array = []
	for s in sources:
		dist[s] = 0
		queue.append(s)
	while not queue.is_empty():
		var id: int = queue.pop_front()
		for n: int in adj[id]:
			if not dist.has(n):
				dist[n] = dist[id] + 1
				queue.append(n)
	return dist


func _lock_order() -> PackedStringArray:
	var out := PackedStringArray()
	for a in abilities:
		if not a.is_empty() and not a in out and not a in start_abilities:
			out.append(a)
	# Keys go between the abilities, never first when there are abilities to find first.
	for k in maxi(0, keys):
		var at := _rng.randi_range(mini(1, out.size()), out.size())
		out.insert(at, "item:key_%d" % (k + 1))
	return out


func _area_list() -> Array:
	if areas.is_empty():
		return [{"name": "", "size": rooms}]
	return areas


## How many rooms each region grows to, so each area ends up near its size: the rooms added
## later (key and ability rooms, payoff branches, the boss and goal) are taken off the area
## they will land in, then what is left is shared among the area's regions.
func _region_sizes(area_list: Array, area_of: PackedInt32Array) -> PackedInt32Array:
	var n_areas := area_list.size()
	var n_regions := area_of.size()
	var given := true
	for a: Dictionary in area_list:
		if int(a.get("size", 0)) <= 0:
			given = false
	var want := PackedInt32Array()
	for i in n_areas:
		want.append(int(area_list[i].get("size", 0)) if given else rooms / n_areas + (1 if i < rooms % n_areas else 0))
	# Where the added rooms land: a lock's room in the region before the one it opens, its
	# payoff branches a region further back, the boss and goal in the last region.
	var extras := PackedInt32Array()
	extras.resize(n_areas)
	for k in locks.size():
		extras[area_of[k]] += 1
		if not locks[k].begins_with("item:"):
			extras[area_of[maxi(0, k - 1)]] += maxi(0, min_payoff)
	extras[area_of[n_regions - 1]] += 2 if not boss.is_empty() else 1
	var sizes := PackedInt32Array()
	sizes.resize(n_regions)
	for i in n_areas:
		var regions: Array = []
		for r in n_regions:
			if area_of[r] == i:
				regions.append(r)
		var left := maxi(regions.size() * 2, want[i] - extras[i])
		for j in regions.size():
			sizes[regions[j]] = left / regions.size() + (1 if j < left % regions.size() else 0)
	return sizes


## Which area each region is in: in order, every area at least one region.
func _region_areas(n_areas: int, n_regions: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r in n_regions:
		out.append(mini(n_areas - 1, r * n_areas / n_regions))
	return out


## A region of [param size] rooms grown from [param entry]: a tree, bushier with [member branching].
func _grow(entry: int, region: int, area: int, size: int) -> Array:
	var members: Array = [entry]
	for k in maxi(0, size - 1):
		var parent: int = members[members.size() - 1]
		if _rng.randf() < branching or degree(parent) >= MAX_DEGREE - 1:
			var open: Array = members.filter(func(m: int) -> bool: return degree(m) < MAX_DEGREE - 1)
			if not open.is_empty():
				parent = open[_rng.randi_range(0, open.size() - 1)]
		var child := _add_node("normal", area, region)
		_add_edge(parent, child, [], "path")
		members.append(child)
	return members


## The room of an earlier region that region [param r] is entered from: mostly the previous
## region, sometimes an older one (so the player goes back); far from the entrance when a new
## area starts there.
func _attach_point(r: int, new_area: bool) -> int:
	var from_region := r - 1
	if not new_area and r > 1 and _rng.randf() < 0.35:
		from_region = _rng.randi_range(0, r - 2)
	var cands: Array = nodes.filter(func(n: Dictionary) -> bool: return n.region == from_region and n.role in ["normal", "entrance"] and degree(n.id) < MAX_DEGREE)
	if cands.is_empty():
		cands = nodes.filter(func(n: Dictionary) -> bool: return n.region < r and n.role in ["normal", "entrance"] and degree(n.id) < MAX_DEGREE)
	if cands.is_empty():
		return entrance
	if new_area:
		var dist := hops_from([entrance])
		cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(dist.get(a.id, 0)) > int(dist.get(b.id, 0)))
		return cands[_rng.randi_range(0, mini(2, cands.size() - 1))].id
	return cands[_rng.randi_range(0, cands.size() - 1)].id


## Branches each ability opens off rooms reached before it was found.
func _payoff() -> void:
	for a in abilities:
		if not holders.has(a):
			continue
		var found_in: int = nodes[holders[a]].region
		var opened := _lock_region(a)
		for k in maxi(0, min_payoff):
			var cands: Array = nodes.filter(func(n: Dictionary) -> bool:
				return n.region <= found_in and n.region < opened and n.role in ["normal", "entrance"] and degree(n.id) < MAX_DEGREE and n.id != holders[a])
			if cands.is_empty():
				break
			# Older ground first: the further back, the more of a return trip.
			cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.region < y.region)
			var pick: Dictionary = cands[_rng.randi_range(0, mini(cands.size() - 1, maxi(1, cands.size() / 2)))]
			var room := _add_node("treasure", pick.area, pick.region)
			_add_edge(pick.id, room, [a], "payoff")


## The region lock [param lock] opens (a very large number when it opens none).
func _lock_region(lock: String) -> int:
	var r := region_locks.find(lock)
	return r if r >= 0 else 1 << 30


func _boss_and_goal(last: Array) -> void:
	var dist := hops_from([entrance])
	var cands: Array = last.filter(func(id: int) -> bool: return degree(id) < MAX_DEGREE and nodes[id].role in ["normal", "entrance"])
	if cands.is_empty():
		cands = last
	cands.sort_custom(func(a: int, b: int) -> bool: return int(dist.get(a, 0)) > int(dist.get(b, 0)))
	var at: int = cands[0]
	var region: int = nodes[at].region
	var area: int = nodes[at].area
	if boss.is_empty():
		goal = _add_node("goal", area, region)
		_add_edge(at, goal, [], "goal")
		return
	var boss_room := _add_node("boss", area, region)
	nodes[boss_room].boss = boss
	nodes[boss_room].grants = ["boss:" + boss]
	_add_edge(at, boss_room, [], "boss")
	goal = _add_node("goal", area, region)
	_add_edge(boss_room, goal, ["boss:" + boss], "goal")


## Extra passages between rooms of the same region three or more hops apart.
func _loops(members: Array) -> void:
	for list: Array in members:
		var want := roundi(loops * list.size() / 3.0)
		var tries_left := want * 6
		while want > 0 and tries_left > 0:
			tries_left -= 1
			var a: int = list[_rng.randi_range(0, list.size() - 1)]
			var b: int = list[_rng.randi_range(0, list.size() - 1)]
			if a == b or degree(a) >= MAX_DEGREE or degree(b) >= MAX_DEGREE:
				continue
			if int(hops_from([a]).get(b, 0)) < 3:
				continue
			_add_edge(a, b, [], "loop")
			want -= 1


## One-way passages from the far end of a region back to the region it was entered from.
func _shortcuts(members: Array) -> void:
	for r in range(1, members.size()):
		if _rng.randf() >= shortcuts:
			continue
		var list: Array = members[r]
		var from_entry := hops_from([list[0]])
		var far: int = list[0]
		for id: int in list:
			if int(from_entry.get(id, 0)) > int(from_entry.get(far, 0)) and degree(id) < MAX_DEGREE:
				far = id
		var back: Array = nodes.filter(func(n: Dictionary) -> bool: return n.region == region_from[r] and n.role in ["normal", "entrance"] and degree(n.id) < MAX_DEGREE)
		if back.is_empty() or far == list[0] or degree(far) >= MAX_DEGREE:
			continue
		var to: int = back[_rng.randi_range(0, back.size() - 1)].id
		_add_edge(far, to, [], "shortcut", true)


func _secrets() -> void:
	for k in maxi(0, secrets):
		var cands: Array = nodes.filter(func(n: Dictionary) -> bool: return n.role in ["normal", "entrance"] and degree(n.id) < MAX_DEGREE)
		if cands.is_empty():
			return
		var pick: Dictionary = cands[_rng.randi_range(0, cands.size() - 1)]
		var room := _add_node("secret", pick.area, pick.region)
		_add_edge(pick.id, room, [], "secret")


## Hubs, corridors and shops among the normal rooms.
func _roles() -> void:
	var n_areas := _area_list().size()
	for area in n_areas:
		var best := -1
		for n: Dictionary in nodes:
			if n.area == area and n.role == "normal" and degree(n.id) >= 3 and (best < 0 or degree(n.id) > degree(best)):
				best = n.id
		if best >= 0:
			nodes[best].role = "hub"
	for n: Dictionary in nodes:
		if n.role == "normal" and degree(n.id) == 2 and _rng.randf() < corridor_share:
			n.role = "corridor"
	for k in maxi(0, shops):
		var cands: Array = nodes.filter(func(n: Dictionary) -> bool: return n.role == "normal" and n.region <= 1 and degree(n.id) >= 2)
		if cands.is_empty():
			break
		cands[_rng.randi_range(0, cands.size() - 1)].role = "shop"


## Saves so no room is more than [member saves_every] hops from one, and one next to the boss.
func _saves() -> void:
	var saves: Array = [entrance]
	var adj := adjacency()
	for guard in nodes.size():
		var dist := hops_from(saves)
		var far := -1
		for id: int in dist:
			if int(dist[id]) > saves_every and (far < 0 or int(dist[id]) > int(dist[far])):
				far = id
		if far < 0:
			break
		# Walk back toward the saves to a room that can hold one.
		var at := far
		while at >= 0 and not nodes[at].role in ["normal", "corridor", "hub"]:
			var next := -1
			for n: int in adj[at]:
				if int(dist.get(n, 1 << 30)) < int(dist.get(at, 0)):
					next = n
					break
			at = next
		if at < 0:
			break
		nodes[at].role = "save"
		saves.append(at)
	if not boss.is_empty():
		for e: Dictionary in edges:
			if e.kind == "boss":
				var before: int = e.a
				if int(hops_from(saves).get(before, 0)) > 1 and nodes[before].role in ["normal", "corridor"]:
					nodes[before].role = "save"
