@tool
class_name MDSDungeonLocks
extends RefCounted
## Where a mission's keys and abilities are found, and whether the mission can be finished.
##
## [method place] puts each lock's key or ability ([member MDSDungeonMission.locks], in the
## order they open regions) in a new treasure room off a room the player can reach with the
## locks before it: never behind its own door, so the mission can always be finished. It goes
## in the region the lock before it opened (so each lock is a stage of its own), far from the
## entrance, so the player explores before being rewarded.
##
## [method verify] checks a mission with the same analysis the Progress and Issues tabs use
## ([MDSAnalysis] on an [MDSGraph]), plus what that can't see:
## - every room is reached, the goal among them,
## - no softlock: from every room, with what the player has when they first get there, the
##   goal can still be reached (one-way passages can't strand them),
## - every lock matters: the region it opens can't be reached without it, whatever else the
##   player holds (no passage skips its door),
## - each key opens exactly one door, and is found before it,
## - no room is more than [member MDSDungeonMission.saves_every] hops from a save,
## and scores the backtracking (see [method verify]).

## Room types ([constant MDSAnnotations.ROOM_TYPES]) for each mission role.
const ROLE_TYPES := {
	"entrance": "save", "normal": "normal", "corridor": "corridor", "hub": "hub", "save": "save",
	"shop": "shop", "treasure": "treasure", "secret": "secret", "boss": "boss", "goal": "transition",
}


## Places the key or ability of every lock of [param m] (see the class description).
static func place(m: MDSDungeonMission, rng: RandomNumberGenerator) -> void:
	var have := Array(m.start_abilities)
	for i in m.locks.size():
		var lock := m.locks[i]
		var reach := reachable(m, [m.entrance], have)
		var dist := m.hops_from([m.entrance])
		var newest := 0
		for id: int in reach:
			newest = maxi(newest, int(m.nodes[id].region))
		# In the region the last lock opened, so each lock is a stage of its own (a sphere).
		var cands: Array = []
		for only_newest in [true, false]:
			for id: int in reach:
				var n: Dictionary = m.nodes[id]
				if (not only_newest or int(n.region) == newest) and n.role in ["normal", "entrance"] and m.degree(id) < MDSDungeonMission.MAX_DEGREE:
					cands.append(id)
			if not cands.is_empty():
				break
		if cands.is_empty():
			cands = reach.keys()
		cands.sort_custom(func(a: int, b: int) -> bool:
			var sa := int(dist.get(a, 0))
			var sb := int(dist.get(b, 0))
			return sa > sb if sa != sb else a < b)
		var at: int = cands[rng.randi_range(0, mini(2, cands.size() - 1))]
		var room := m._add_node("treasure", m.nodes[at].area, m.nodes[at].region)
		m.nodes[room].grants = [lock]
		m._add_edge(at, room, [], "holder")
		m.holders[lock] = room
		have.append(lock)


## The rooms reached from [param sources] with [param have] (grants), passing only doors whose
## requirements are met and one-way passages the right way: id -> true.
## [param out] is [method passages] of [param m], when the caller has it already.
static func reachable(m: MDSDungeonMission, sources: Array, have: Array, out: Dictionary = {}) -> Dictionary:
	if out.is_empty():
		out = passages(m)
	var held: Dictionary = {}
	for h in have:
		held[h] = 1
	var seen: Dictionary = {}
	var queue: Array = []
	for s in sources:
		seen[s] = true
		queue.append(s)
	while not queue.is_empty():
		var id: int = queue.pop_front()
		for step: Array in out.get(id, []):
			var to: int = step[0]
			if seen.has(to):
				continue
			var ok := true
			for r in step[1]:
				if not MDSAnalysis.requirement_met(str(r), held):
					ok = false
					break
			if ok:
				seen[to] = true
				queue.append(to)
	return seen


## The ways out of each room of [param m]: id -> [[to, requires]], one-way passages only from
## their start.
static func passages(m: MDSDungeonMission) -> Dictionary:
	var out: Dictionary = {}
	for n: Dictionary in m.nodes:
		out[n.id] = []
	for e: Dictionary in m.edges:
		out[e.a].append([e.b, e.requires])
		if not e.one_way:
			out[e.b].append([e.a, e.requires])
	return out


## Whether the goal of [param m] can be reached from [param from] with [param have], picking up
## everything found on the way.
static func finishable(m: MDSDungeonMission, from: int, have: Array, out: Dictionary = {}) -> bool:
	if out.is_empty():
		out = passages(m)
	var held := have.duplicate()
	while true:
		var reach := reachable(m, [from], held, out)
		if reach.has(m.goal):
			return true
		var more := false
		for id: int in reach:
			for g in m.nodes[id].grants:
				if not g in held:
					held.append(g)
					more = true
		if not more:
			return false
	return false


## [param m] as an [MDSGraph] with its [MDSAnnotations] (rooms "R<id>", doors "E<index>"), the
## form [MDSAnalysis] reads.
static func to_graph(m: MDSDungeonMission) -> Array:
	var g := MDSGraph.new()
	var ann := MDSAnnotations.new()
	var area_names: Array = m.to_dict().areas
	for n: Dictionary in m.nodes:
		var id := "R%d" % n.id
		var area := str(area_names[n.area]) if int(n.area) < area_names.size() else ""
		if area.is_empty():
			area = "Area %d" % (int(n.area) + 1)
		g.add_room(id, id, "", true, 0, Vector2(n.id, 0), PackedStringArray([area]))
		ann.set_room_value(id, "type", ROLE_TYPES.get(n.role, "normal"))
		ann.set_room_value(id, "area", area)
		var grants: Array = n.grants.filter(func(x: String) -> bool: return not x.begins_with("boss:"))
		ann.set_room_value(id, "grants", grants)
		ann.set_room_value(id, "boss", n.boss)
	for i in m.edges.size():
		var e: Dictionary = m.edges[i]
		var edge := g.add_edge("E%d" % i, "R%d" % e.a, "R%d" % e.b)
		edge.requires = PackedStringArray(e.requires)
		if e.one_way:
			edge.one_way_from = "R%d" % e.a
	ann.set_start_room("R%d" % m.entrance)
	return [g, ann]


## Checks [param m] (see the class description). Returns {ok, issues (strings), score, spheres
## (rooms per sphere), payoff (ability -> doors it opens on ground reached before it was found),
## revisits (areas the player is in during more than one sphere), critical_path (rooms from the
## entrance to the goal), save_max (the most hops from a room to a save), rooms, softlocks,
## sphere_of (node id -> sphere)}.
static func verify(m: MDSDungeonMission) -> Dictionary:
	var issues: PackedStringArray = []
	var pair := to_graph(m)
	var analysis := MDSAnalysis.new(pair[0], pair[1], {}).run()
	if not analysis.disconnected.is_empty():
		issues.append("rooms not joined to the entrance: %s" % ", ".join(analysis.disconnected))
	if not analysis.locked.is_empty():
		issues.append("rooms never opened: %s" % ", ".join(analysis.locked))
	var goal_id := "R%d" % m.goal
	if m.goal < 0 or not analysis.sphere_of.has(goal_id):
		issues.append("the goal is never reached")

	# What the player holds when they first reach each sphere: everything gained before it.
	var have_at: Array = []
	var have := Array(m.start_abilities)
	for s: Dictionary in analysis.spheres:
		have_at.append(have.duplicate())
		for g in s.gained:
			if not g in have:
				have.append(g)
	var softlocks: PackedStringArray = []
	if m.goal >= 0:
		var out := passages(m)
		for id: String in analysis.sphere_of:
			var s := int(analysis.sphere_of[id])
			if not finishable(m, int(id.substr(1)), have_at[s], out):
				softlocks.append(id)
	if not softlocks.is_empty():
		issues.append("the goal can't be reached from: %s" % ", ".join(softlocks))

	# Every lock matters: its region can't be reached without it, whatever else is held.
	var all_grants: Array = Array(m.start_abilities)
	for n: Dictionary in m.nodes:
		for g in n.grants:
			if not g in all_grants:
				all_grants.append(g)
	var out_all := passages(m)
	for r in range(1, m.region_locks.size()):
		var lock := m.region_locks[r]
		if lock.is_empty():
			continue
		var without := all_grants.filter(func(g: String) -> bool: return g != lock)
		for id: int in reachable(m, [m.entrance], without, out_all):
			if int(m.nodes[id].region) == r:
				issues.append("region %d is reached without %s (through R%d)" % [r, lock, id])
				break

	# Keys: one door each, found before it.
	for lock in m.locks:
		if not lock.begins_with("item:"):
			continue
		var doors := 0
		for e: Dictionary in m.edges:
			if lock in e.requires:
				doors += 1
		if doors != 1:
			issues.append("%s opens %d doors (one wanted)" % [lock, doors])
		if not m.holders.has(lock):
			issues.append("%s is never found" % lock)

	var save_max := 0
	for id: String in analysis.save_distance:
		var d := int(analysis.save_distance[id])
		if d < 0:
			issues.append("no save can be reached from %s" % id)
			break
		save_max = maxi(save_max, d)
	if save_max > m.saves_every:
		issues.append("a room is %d rooms from a save (at most %d wanted)" % [save_max, m.saves_every])

	# Backtracking: doors an ability opens on ground reached no later than where it was found.
	var payoff: Dictionary = {}
	for a in m.abilities:
		if a in m.start_abilities:
			continue
		var found_in := -1
		for s: Dictionary in analysis.spheres:
			if a in s.gained:
				found_in = int(s.index)
				break
		var n := 0
		for e: Dictionary in m.edges:
			if not a in e.requires:
				continue
			var sa := int(analysis.sphere_of.get("R%d" % e.a, 1 << 30))
			var sb := int(analysis.sphere_of.get("R%d" % e.b, 1 << 30))
			if found_in >= 0 and mini(sa, sb) <= found_in:
				n += 1
		payoff[a] = n
		if n < m.min_payoff:
			issues.append("%s opens %d earlier doors (at least %d wanted)" % [a, n, m.min_payoff])
	var area_spheres: Dictionary = {}
	for id: String in analysis.sphere_of:
		var area: int = m.nodes[int(id.substr(1))].area
		if not area_spheres.has(area):
			area_spheres[area] = {}
		area_spheres[area][int(analysis.sphere_of[id])] = true
	var revisits := 0
	for area in area_spheres:
		if area_spheres[area].size() > 1:
			revisits += 1

	var path_len := 0
	if m.goal >= 0:
		path_len = analysis.find_path("R%d" % m.entrance, goal_id).size()
	var spheres: Array = []
	for s: Dictionary in analysis.spheres:
		spheres.append(s.rooms.size())
	var sphere_of: Dictionary = {}
	for id: String in analysis.sphere_of:
		sphere_of[int(id.substr(1))] = int(analysis.sphere_of[id])
	var payoff_total := 0
	for a in payoff:
		payoff_total += int(payoff[a])
	return {
		"ok": issues.is_empty(), "issues": issues, "score": payoff_total * 2 + revisits,
		"spheres": spheres, "payoff": payoff, "revisits": revisits, "critical_path": path_len,
		"save_max": save_max, "rooms": m.nodes.size(), "softlocks": softlocks, "sphere_of": sphere_of,
	}
