@tool
class_name MDSProgressionGenerator
extends RefCounted
## Writes the plan of an area ([MDSProgressionGraph]) for a style ([MDSStyleProfile]): a
## main route split by locks (abilities, keys, levers), saves before hard runs and the boss,
## parallel routes and loops (some only open with an ability found later, to come back for),
## side branches ending in reward spots, one-way shortcuts back to saves, and an escape run
## at the end when the style has one. What opens each lock is then put in a reward spot by
## an assumed fill (Johnson et al. 2021): each item goes somewhere reachable while every item
## not yet placed is assumed held, so the area can always be finished. [method generate]
## checks the result by playing it ([method MDSProgressionGraph.check]).
##
## Plain data, no editor needed.
## [codeblock]
## var gen := MDSProgressionGenerator.new()
## gen.profile = MDSStyleProfile.interlocked()
## gen.abilities = ["dash", "wall_jump"]
## gen.seed_value = 4
## var plan := gen.generate()
## print(plan.nodes.size(), " ", plan.check().ok)
## [/codeblock]

## Bump when a change makes the same seed give a different plan.
const VERSION := 1

var profile: MDSStyleProfile = MDSStyleProfile.new()
## Abilities that can be found in this area, in the order they are handed out.
var abilities: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple"]
## Abilities the player already has on arrival: never handed out again, but loops may need them.
var held: PackedStringArray = []
## When true, every ability in [member abilities] gets a lock while there are locks left for
## it (a world needs its area to hand out what the next area's door asks for); when false, the
## profile's ability_share decides each lock.
var give_all := false
## Put in front of key and lever names ("item:<prefix>key_1"), so areas don't share keys.
var prefix := ""
var seed_value := 0
## Exactly this many rooms (0: a number between the profile's rooms_min and rooms_max).
var room_count := 0

var _rng := RandomNumberGenerator.new()
var _g: MDSProgressionGraph
var _counts: Dictionary = {}
var _spine: Array[String] = []
var _lock_reqs: Array[String] = [] ## lock i (1-based segment i) -> requirement
var _lock_entry: Array[String] = [] ## lock i -> the spine node in front of its gate
var _ability_locks: Dictionary = {} ## lock index -> true when it needs an ability

## Makes a plan; tries the next seeds when one fails its check (it shouldn't).
func generate() -> MDSProgressionGraph:
	var plan: MDSProgressionGraph = null
	for attempt in 8:
		plan = _generate_once(seed_value + attempt * 7919)
		if plan.check().ok:
			break
	return plan

func _new_id(kind: String) -> String:
	_counts[kind] = int(_counts.get(kind, 0)) + 1
	return "%s_%d" % [kind, _counts[kind]]

func _add(kind: String, segment: int, optional := false, grants: Array = []) -> String:
	var id := "start" if kind == "start" else _new_id(kind)
	_g.add_node(id, kind, grants, optional, segment)
	return id

## The lock requirements a player holds in segment [param s].
func _held_at(s: int) -> Array:
	var out: Array = []
	for i in mini(s, _lock_reqs.size()):
		out.append(_lock_reqs[i])
	return out

func _minus(a: Array, b: Array) -> Array:
	var out: Array = []
	for x in a:
		if not x in b and not x in out:
			out.append(x)
	return out

func _generate_once(seed_used: int) -> MDSProgressionGraph:
	_rng.seed = hash("mds_progression:%d:%d" % [VERSION, seed_used])
	_g = MDSProgressionGraph.new()
	_counts.clear()
	_spine.clear()
	_lock_reqs.clear()
	_lock_entry.clear()
	_ability_locks.clear()
	var p := profile
	var total := room_count if room_count > 0 else _rng.randi_range(p.rooms_min, maxi(p.rooms_min, p.rooms_max))
	_plan_locks()
	var k := _lock_reqs.size()
	var escape := p.escape_rooms if p.escape_run else 0
	var min_spine := k + 2 + (1 if p.boss else 0) + escape
	# Rooms off the main route: the optional share, and at least enough for the loops and
	# routes the style wants and the reward spots the locks need.
	var side := maxi(int(round(total * p.optional_share)), p.loops_min + (p.routes - 1) * 2 + k)
	var spine_len := maxi(min_spine, total - side)
	_build_spine(spine_len, escape)
	var budget := maxi(p.loops_min + k, total - _g.nodes.size())
	# Keep room for the reward spots the locks' items go in.
	var spots := mini(budget, k)
	budget = _add_routes(budget - spots)
	budget = _add_loops(budget)
	_add_branches(budget + spots, total)
	_add_shortcuts()
	_place_saves()
	_fill_items()
	_name_hubs()
	_g.meta = {"seed": seed_value, "seed_used": seed_used, "version": VERSION, "style": p.style_name, "locks": _lock_reqs.duplicate(), "rooms": _g.nodes.size()}
	return _g

## What each lock on the main route needs: abilities in order (by the profile's share),
## keys and levers for the rest.
func _plan_locks() -> void:
	var next_ability := 0
	var keys := 0
	var levers := 0
	var giveable: PackedStringArray = []
	for a in abilities:
		if not a in held:
			giveable.append(a)
	for i in profile.locks:
		var roll := _rng.randf()
		var left := giveable.size() - next_ability
		var must := give_all and left >= profile.locks - i
		var use_ability := next_ability < giveable.size() and (roll < profile.ability_share or must)
		if use_ability:
			_lock_reqs.append(giveable[next_ability])
			_ability_locks[i] = true
			next_ability += 1
		elif _rng.randf() < 0.5:
			keys += 1
			_lock_reqs.append("item:%skey_%d" % [prefix, keys])
		else:
			levers += 1
			_lock_reqs.append("flag:%slever_%d" % [prefix, levers])

## The main route: start, path rooms split into segments by the locks, the boss, the escape.
func _build_spine(length: int, escape: int) -> void:
	var k := _lock_reqs.size()
	var main := length - escape - (1 if profile.boss else 0)
	# Where each segment starts on the main route (segment 0 starts at the start).
	var starts: Array[int] = [0]
	for i in k:
		starts.append(int(round(float(main) * float(i + 1) / float(k + 1))))
	var seg := 0
	for i in main:
		while seg < k and i >= starts[seg + 1]:
			seg += 1
		var id := _add("start" if i == 0 else "path", seg)
		if i > 0:
			var reqs: Array = []
			if seg > 0 and i == starts[seg]:
				reqs = [_lock_reqs[seg - 1]]
				_lock_entry.append(_spine[-1])
			_g.add_edge(_spine[-1], id, reqs, false, "path")
		_spine.append(id)
	if profile.boss:
		var b := _add("boss", k)
		_g.add_edge(_spine[-1], b, [], false, "path")
		_spine.append(b)
	for i in escape:
		var id := _add("path", k)
		_g.get_node(id).tags.append("escape")
		_g.add_edge(_spine[-1], id, [], true, "path")
		_spine.append(id)

func _is_escape(id: String) -> bool:
	return "escape" in _g.get_node(id).get("tags", [])

## Main-route nodes a side room may hang from (not the boss, not the escape).
func _anchors() -> Array[String]:
	var out: Array[String] = []
	for id in _g.get_node_ids():
		var n := _g.get_node(id)
		if n.kind in ["boss", "reward", "item"] or _is_escape(id):
			continue
		out.append(id)
	# Spread side rooms out: leave rooms that already have four ways alone when others are free.
	var open: Array[String] = []
	for id in out:
		if _g.degree(id) < 4:
			open.append(id)
	return open if not open.is_empty() else out

## Joins [param u] and [param v] by a path of [param inner] new rooms, needing what a player
## at the far end holds plus [param extra]. Returns the new ids.
func _join(u: String, v: String, inner: int, kind: String, extra: Array = []) -> Array[String]:
	var su: int = _g.get_node(u).segment
	var sv: int = _g.get_node(v).segment
	var need: Array = _held_at(maxi(su, sv)) + extra
	var ids: Array[String] = []
	var prev := u
	for i in inner:
		var id := _add(kind, maxi(su, sv), true)
		if not extra.is_empty():
			_g.get_node(id).tags.append("backtrack")
		_g.add_edge(prev, id, _minus(need, _held_at(su)) if prev == u else [], false, kind)
		ids.append(id)
		prev = id
	_g.add_edge(prev, v, _minus(need, _held_at(sv)), false, kind)
	return ids

## Parallel routes: leave the main route and join it again a few rooms on.
func _add_routes(budget: int) -> int:
	var main: Array[String] = []
	for id in _spine:
		if not _is_escape(id) and _g.get_node(id).kind != "boss":
			main.append(id)
	for r in profile.routes - 1:
		if budget <= 0 or main.size() < 5:
			break
		var i := _rng.randi_range(0, main.size() - 4)
		var j := mini(main.size() - 1, i + _rng.randi_range(3, 5))
		var inner := clampi(j - i - 1, 1, mini(3, budget))
		_join(main[i], main[j], inner, "path")
		budget -= inner
	return budget

## Loops between rooms a few hops apart; in later styles some need an ability found further on.
func _add_loops(budget: int) -> int:
	var count := _rng.randi_range(profile.loops_min, maxi(profile.loops_min, profile.loops_max))
	for l in count:
		if budget <= 0:
			break
		var anchors := _anchors()
		var u: String = anchors[_rng.randi() % anchors.size()]
		var dist := _g.distances([u])
		var options: Array[String] = []
		for v in anchors:
			var d: int = dist.get(v, 0)
			if d >= 2 and d <= 4:
				options.append(v)
		if options.is_empty():
			continue
		var v: String = options[_rng.randi() % options.size()]
		var extra: Array = []
		var top: int = maxi(_g.get_node(u).segment, _g.get_node(v).segment)
		# A loop to come back to: needs an ability that opens a later lock.
		if profile.locks > 1 and _rng.randf() < (1.0 - profile.ability_share) * 0.8 + 0.1:
			var later: Array = []
			for i in range(top, _lock_reqs.size()):
				if _ability_locks.has(i):
					later.append(_lock_reqs[i])
			if not later.is_empty():
				extra = [later[_rng.randi() % later.size()]]
		# As many rooms round the far side as on the near one: a ring a map can hold.
		var inner := clampi(int(dist[v]) - 1, 1, mini(3, budget))
		var ids := _join(u, v, inner, "loop", extra)
		if not extra.is_empty() and not ids.is_empty():
			# Something worth coming back for.
			if budget - inner > 0:
				var r := _add("reward", top, true)
				_g.get_node(r).tags.append("backtrack")
				_g.add_edge(ids[0], r, [], false, "branch")
				budget -= 1
		budget -= inner
	return budget

## Side branches ending in reward spots, at most the profile's share of dead ends.
func _add_branches(budget: int, total: int) -> void:
	var max_ends := maxi(1, int(ceil(total * profile.dead_end_share)))
	var longest := 2 if profile.is_flowing() else 3
	var need_spots := _lock_reqs.size() + 1
	while budget > 0:
		var anchors := _anchors()
		var ends := _g.dead_ends().size()
		var length := 1
		if ends >= max_ends and _count_spots() >= need_spots:
			# No more dead ends: make the branch a little loop instead when there is room.
			if budget >= 2:
				var u: String = anchors[_rng.randi() % anchors.size()]
				var dist := _g.distances([u])
				var options: Array[String] = []
				for v in anchors:
					if int(dist.get(v, 0)) == 2:
						options.append(v)
				if not options.is_empty():
					_join(u, options[_rng.randi() % options.size()], 1, "branch")
					budget -= 1
					continue
			length = mini(budget, longest)
			var host := _deepest_branch()
			if not host.is_empty():
				# Lengthen a branch rather than adding a dead end.
				var prev := host
				for i in length:
					var id := _add("branch", _g.get_node(host).segment, true)
					_g.add_edge(prev, id, [], false, "branch")
					prev = id
				_swap_kind(host, prev)
				budget -= length
				continue
		length = mini(budget, _rng.randi_range(1, longest))
		var at: String = anchors[_rng.randi() % anchors.size()]
		var seg: int = _g.get_node(at).segment
		var prev := at
		for i in length:
			var kind := "reward" if i == length - 1 else "branch"
			var id := _add(kind, seg, true)
			_g.add_edge(prev, id, [], false, "branch")
			prev = id
		budget -= length

func _count_spots() -> int:
	var n := 0
	for id in _g.get_node_ids():
		if _g.get_node(id).kind == "reward":
			n += 1
	return n

## A reward spot at the end of a branch (to lengthen it), or "".
func _deepest_branch() -> String:
	for id in _g.dead_ends():
		var n := _g.get_node(id)
		if n.kind == "reward" and not "backtrack" in n.tags:
			return id
	return ""

## Moves the reward spot from [param from] to [param to] (a branch made longer).
func _swap_kind(from: String, to: String) -> void:
	_g.get_node(from).kind = "branch"
	_g.get_node(to).kind = "reward"

## One-way doors from deep in a segment back to an earlier room on the main route.
func _add_shortcuts() -> void:
	var count := _rng.randi_range(profile.shortcuts_min, maxi(profile.shortcuts_min, profile.shortcuts_max))
	var main: Array[String] = []
	for id in _spine:
		if not _is_escape(id) and _g.get_node(id).kind != "boss":
			main.append(id)
	var used: Dictionary = {}
	for s in count:
		var options: Array = []
		for i in range(3, main.size()):
			for j in range(0, i - 2):
				var deep := main[i]
				var back := main[j]
				if used.has(deep) or used.has(back) or not _g.get_edge(deep, back).is_empty():
					continue
				var d: int = _g.distances([back]).get(deep, 0)
				if d >= 3:
					options.append([deep, back])
		if options.is_empty():
			break
		var pick: Array = options[_rng.randi() % options.size()]
		_g.add_edge(pick[0], pick[1], [], true, "shortcut")
		used[pick[0]] = true
		used[pick[1]] = true

## Saves before locks (hard runs), every few rooms, and close before the boss.
func _place_saves() -> void:
	var main: Array[String] = []
	for id in _spine:
		if not _is_escape(id):
			main.append(id)
	var make_save := func(id: String) -> void:
		if _g.get_node(id).kind == "path":
			_g.get_node(id).kind = "save"
	if profile.save_before_locks:
		for id in _lock_entry:
			make_save.call(id)
	if profile.save_every > 0:
		# Every room within about half the spacing of a save: saves at the rooms farthest from
		# one, until none is too far (main-route rooms and hubs first).
		var radius := int(ceil(profile.save_every / 2.0))
		var most := maxi(1, _g.nodes.size() / maxi(1, profile.save_every - 1))
		for i in most:
			var saves: Array = []
			for id in _g.get_node_ids():
				if _g.get_node(id).kind in ["save", "start"]:
					saves.append(id)
			var dist := _g.distances(saves)
			var far := ""
			for id in _g.get_node_ids():
				if not _is_escape(id) and (far.is_empty() or int(dist.get(id, 0)) > int(dist.get(far, 0))):
					far = id
			if far.is_empty() or int(dist.get(far, 0)) <= radius:
				break
			# The room nearest the far one, on its way back to a save, that can hold a save.
			var back := _g.distances([far])
			var best := ""
			for id in _g.get_node_ids():
				var n := _g.get_node(id)
				if not n.kind in ["path", "hub"] or _is_escape(id) or int(back.get(id, 999)) > radius:
					continue
				if best.is_empty() or int(dist.get(id, 0)) > int(dist.get(best, 0)) or (int(dist.get(id, 0)) == int(dist.get(best, 0)) and not n.optional):
					best = id
			if best.is_empty():
				break
			_g.get_node(best).kind = "save"
	if profile.boss:
		var b := main.find(_spine_boss())
		if b > 0:
			var near := false
			for i in range(maxi(0, b - profile.boss_save_within), b):
				if _g.get_node(main[i]).kind in ["save", "start"]:
					near = true
			if not near:
				for i in range(b - 1, 0, -1):
					if _g.get_node(main[i]).kind == "path":
						make_save.call(main[i])
						break

func _spine_boss() -> String:
	for id in _spine:
		if _g.get_node(id).kind == "boss":
			return id
	return ""

## The grants of placed items reachable with [param base] held, gathered until nothing new.
func _reach_with(base: Dictionary) -> Dictionary:
	var have := base.duplicate()
	var taken: Dictionary = {}
	while true:
		var seen := _g.reachable(have)
		var grew := false
		for id in seen:
			if taken.has(id):
				continue
			taken[id] = true
			for gr in _g.get_node(id).grants:
				have[gr] = int(have.get(gr, 0)) + 1
				grew = true
		if not grew:
			return seen
	return {}

## Assumed fill: what opens each lock goes in a reward spot reachable while every item not
## yet placed is assumed held. Keys and levers go near their lock (the profile's distances).
func _fill_items() -> void:
	var items: Array = []
	for i in _lock_reqs.size():
		items.append({"grant": MDSAnalysis.grant_key(_lock_reqs[i]), "lock": i})
	# Every requirement loops use is a lock's too, so nothing else needs placing.
	_shuffle(items)
	while not items.is_empty():
		var item: Dictionary = items.pop_back()
		var base: Dictionary = {}
		for h in held:
			base[h] = 1
		for other: Dictionary in items:
			base[other.grant] = int(base.get(other.grant, 0)) + 1
		var seen := _reach_with(base)
		var spots: Array[String] = []
		for id in _g.get_node_ids():
			var n := _g.get_node(id)
			if seen.has(id) and n.kind == "reward" and n.grants.is_empty():
				spots.append(id)
		var lock: int = item.lock
		var is_key := not _ability_locks.has(lock)
		if is_key and not spots.is_empty():
			var range_v := profile.key_distance_early if lock < (_lock_reqs.size() + 1) / 2 else profile.key_distance_late
			var dist := _g.distances([_lock_entry[lock]])
			var near: Array[String] = []
			for id in spots:
				var d: int = dist.get(id, 999)
				if d >= range_v.x and d <= range_v.y + 1:
					near.append(id)
			if not near.is_empty():
				spots = near
		var spot := ""
		if spots.is_empty():
			spot = _new_spot(seen, lock)
		else:
			spot = spots[_rng.randi() % spots.size()]
		var n := _g.get_node(spot)
		n.grants.append(item.grant)
		n.kind = "item"

## A new reward spot hung from a room in [param seen] (for an item with nowhere to go):
## near the lock for keys and levers.
func _new_spot(seen: Dictionary, lock: int) -> String:
	var options: Array[String] = []
	for id in _anchors():
		if seen.has(id):
			options.append(id)
	if options.is_empty():
		options.append(_g.start)
	var at := options[_rng.randi() % options.size()]
	if not _ability_locks.has(lock) and seen.has(_lock_entry[lock]):
		at = _lock_entry[lock]
	var id := _add("reward", _g.get_node(at).segment, true)
	_g.add_edge(at, id, [], false, "branch")
	return id

## Path rooms where three or more ways meet are hubs.
func _name_hubs() -> void:
	for id in _g.get_node_ids():
		var n := _g.get_node(id)
		if n.kind == "path" and _g.degree(id) >= 3 and not _is_escape(id):
			n.kind = "hub"

func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: Variant = list[i]
		list[i] = list[j]
		list[j] = t
