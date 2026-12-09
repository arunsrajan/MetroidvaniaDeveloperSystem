@tool
class_name MDSDungeonLayout
extends RefCounted
## Lays a mission ([MDSDungeonMission]) out on the world map's paint grid: each room becomes a
## rectangle of paint cells inside a box, each passage a door between two rooms that touch. The
## second stage of the dungeon generator (see docs/plans/procedural_dungeon_generator_plan.md).
##
## - **Sizes by role**: boss rooms and hubs are large, corridors long and low (or tall and
##   narrow, as shafts), saves, shops, treasure and secrets small.
## - **The tree first**: the mission's own tree passages are placed room by room, breadth-first,
##   each room against the one it is entered from, on a free side. A room with no place sends
##   the search back to that room, which moves (within [member budget] steps).
## - **Loops as it goes**: a passage that closes a loop (loops, shortcuts, links between areas)
##   is a door where its two rooms touch, else a corridor reserved through free cells as soon as
##   both rooms are placed, straight where it can be and split into straight corridor rooms (a
##   shaft where it climbs). A place that leaves a loop no way through counts as no place. The
##   lock and one-way go on the corridor's last door, into the room it leads to, and the
##   corridor belongs to the room it starts from, so it can't skip a lock.
## - **Directions**: doors that need a climbing ability lead up or down, the boss room lies
##   level with the room before it, rooms move away from the entrance, rooms are drawn toward
##   the rooms their loops lead to, and with several areas each area keeps to its share.
##
## A layout that doesn't fit is made again from the next seed, [member tries] times; the one
## with the fewest passages left without a door is kept. A loop passage that still finds no
## way may be left out ([member max_dropped]): it is listed in the result's dropped.
## Plain data, no editor needed:
## [codeblock]
## var mission := MDSDungeonMission.new()
## mission.abilities = ["dash", "double_jump"]
## var m: Dictionary = mission.generate().mission
## var result := MDSDungeonLayout.new().layout(m, Rect2i(0, 0, 40, 24))
## # {ok, rooms: {node id: Rect2i}, doors: [{a, b, cell_a, cell_b, side, requires, one_way, kind, edge}], ...}
## [/codeblock]

## The algorithm's version: bump it when a change would alter the layout a seed gives, and
## keep the old branch.
const VERSION := 1
## Abilities whose doors lead up or down: the player climbs through them.
const VERTICAL: PackedStringArray = ["double_jump", "wall_jump", "climb", "grapple", "ledge_grab", "glide", "ground_pound"]
## Room sizes by role, [min, max] in paint cells.
const SIZES := {
	"entrance": [Vector2i(2, 2), Vector2i(3, 2)],
	"normal": [Vector2i(2, 2), Vector2i(5, 3)],
	"corridor": [Vector2i(3, 1), Vector2i(5, 1)],
	"hub": [Vector2i(4, 3), Vector2i(5, 4)],
	"save": [Vector2i(2, 1), Vector2i(2, 2)],
	"shop": [Vector2i(2, 2), Vector2i(3, 2)],
	"treasure": [Vector2i(1, 1), Vector2i(2, 2)],
	"secret": [Vector2i(1, 1), Vector2i(2, 1)],
	"boss": [Vector2i(4, 3), Vector2i(6, 3)],
	"goal": [Vector2i(2, 2), Vector2i(2, 2)],
}
## The smallest a boss room gets.
const BOSS_LEAST := Vector2i(3, 2)
const SIDES := {Vector2i(1, 0): "right", Vector2i(-1, 0): "left", Vector2i(0, 1): "bot", Vector2i(0, -1): "top"}

var seed_value := 0
## Layouts made from derived seeds to find one where every passage has a door.
var tries := 8
## Placement steps one layout may take, backtracking included.
var budget := 6000
## Placements tried for a room before the rooms before it move.
var candidates_per_room := 10
## Longest corridor routed for a loop, in cells; 0: a third of the box's width and height
## together, at least 24.
var max_corridor := 0
## How strongly rooms keep to their area's share of the box (0: not at all).
var area_pull := 12.0
## How strongly a branch that leads into a later area heads for that area's share (per cell).
var onward_pull := 0.6
## Loop passages (loops, shortcuts, extra links between areas) a layout may leave out when
## they find no way through after every try; they are listed in the result's dropped.
var max_dropped := 1
## How far a corridor may stray outside the box round its two rooms, in cells.
var corridor_margin := 8
## How strongly a branch bends towards the rooms its loops lead back to (0: not at all).
var branch_pull := 0.5
## With several areas, how much more room than its rooms take the map is spread over.
var spread := 4.0
## How strongly rooms keep a cell apart from rooms they have no passage to (0: not at all).
var crowding := 0.6

var _rng := RandomNumberGenerator.new()
var _box := Rect2i()
var _taken: Dictionary = {}
var _grid: Dictionary = {} ## cell -> node id
var _rects: Dictionary = {} ## node id -> Rect2i
var _area_boxes: Array = []
var _nodes: Array = []
var _start := Vector2.ZERO
var _partners: Dictionary = {} ## node id -> the rooms it shares a loop passage with
var _onward: Dictionary = {} ## node id -> the last area its branch reaches
var _degree: Dictionary = {} ## node id -> how many passages it has
var _attract: Dictionary = {} ## node id -> rooms loops out of its branch lead to
var _loops_of: Dictionary = {} ## node id -> the loop passages (edge indices) it is an end of
var _loop_paths: Dictionary = {} ## edge index -> its corridor's cells ([] for a door)
var _made_by: Dictionary = {} ## node id -> the loop passages routed when it was placed

## What a reserved corridor cell holds in the grid until its corridor rooms are made.
const CORRIDOR := -2
## What a bend in a corridor costs, in cells.
const TURN_COST := 3
var _max_corridor := 30


## Lays [param mission] ([method MDSDungeonMission.to_dict]) out in [param box] (paint cells),
## keeping off [param taken] (cell -> anything: other rooms). Returns {ok, rooms (node id ->
## Rect2i), nodes (the mission's, plus the corridor rooms added, id = index), doors, edge_doors
## (mission edge index -> its door indices), unplaced (rooms that found no place), missing
## (passages of the mission's tree left without a door), dropped (loop passages left out),
## area_boxes, attempts, box}. Not ok when a room or a tree passage found no place, or more
## than [member max_dropped] loop passages were left out.
func layout(mission: Dictionary, box: Rect2i, taken: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	for attempt in maxi(1, tries):
		var res := _attempt(mission, box, taken, attempt)
		res.attempts = attempt + 1
		if best.is_empty() or _bad(res) < _bad(best):
			best = res
		if res.ok and res.dropped.is_empty():
			break
	return best


## The layout as a mission again (its rooms and corridors as nodes, its doors as passages), to
## check with [method MDSDungeonLocks.verify] that the layout kept what the mission promised.
static func as_mission(mission: Dictionary, result: Dictionary) -> MDSDungeonMission:
	var m := MDSDungeonMission.from_dict(mission)
	m.nodes = result.nodes.duplicate(true)
	m.edges = []
	for d: Dictionary in result.doors:
		m.edges.append({"a": d.a, "b": d.b, "requires": d.requires.duplicate(), "one_way": d.one_way, "kind": d.kind})
	return m


static func _bad(res: Dictionary) -> int:
	return res.unplaced.size() * 1000 + res.missing.size() * 100 + res.dropped.size()


func _attempt(mission: Dictionary, box: Rect2i, taken: Dictionary, attempt: int) -> Dictionary:
	_rng.seed = hash([seed_value, int(mission.get("seed", 0)), "layout", VERSION, attempt])
	_box = box
	_taken = taken
	_max_corridor = max_corridor if max_corridor > 0 else maxi(24, (box.size.x + box.size.y) / 3)
	_grid.clear()
	_rects.clear()
	_loop_paths.clear()
	_made_by.clear()
	_loops_of.clear()
	_degree.clear()
	for e: Dictionary in mission.edges:
		_degree[e.a] = _degree.get(e.a, 0) + 1
		_degree[e.b] = _degree.get(e.b, 0) + 1
	_nodes = mission.nodes.duplicate(true)
	var edges: Array = mission.edges
	_area_boxes = _split_areas(box, mission)
	var entrance: int = mission.entrance

	# The spanning tree: the mission grew one (paths, gates, area doors, holders, payoff...),
	# then added loops and shortcuts. Edges in that order, loops and shortcuts last, each kept
	# when it joins two parts not yet joined.
	var group: Array = range(_nodes.size())
	var find := func(x: int) -> int:
		while group[x] != x:
			group[x] = group[group[x]]
			x = group[x]
		return x
	var by_kind: Array = range(edges.size())
	by_kind.sort_custom(func(i: int, j: int) -> bool:
		var li := 1 if edges[i].kind in ["loop", "shortcut"] else 0
		var lj := 1 if edges[j].kind in ["loop", "shortcut"] else 0
		return li < lj if li != lj else i < j)
	var tree_set: Dictionary = {}
	var adj: Dictionary = {}
	for n: Dictionary in _nodes:
		adj[n.id] = []
	for i: int in by_kind:
		var ga: int = find.call(edges[i].a)
		var gb: int = find.call(edges[i].b)
		if ga == gb:
			continue
		group[ga] = gb
		tree_set[i] = true
		adj[edges[i].a].append([edges[i].b, i])
		adj[edges[i].b].append([edges[i].a, i])
	# Each room's parent is the room on its tree path to the entrance.
	var tree_children: Dictionary = {}
	var tree_edge: Dictionary = {} ## child -> edge index
	var loops: Array = []
	var seen := {entrance: true}
	var queue: Array = [entrance]
	while not queue.is_empty():
		var id: int = queue.pop_front()
		for step: Array in adj[id]:
			var to: int = step[0]
			if seen.has(to):
				continue
			seen[to] = true
			tree_edge[to] = step[1]
			if not tree_children.has(id):
				tree_children[id] = []
			tree_children[id].append(to)
			queue.append(to)
	_partners.clear()
	for i in edges.size():
		if not tree_set.has(i):
			loops.append(i)
			for end in [edges[i].a, edges[i].b]:
				if not _loops_of.has(end):
					_loops_of[end] = []
				if not i in _loops_of[end]:
					_loops_of[end].append(i)
			for pair in [[edges[i].a, edges[i].b], [edges[i].b, edges[i].a]]:
				if not _partners.has(pair[0]):
					_partners[pair[0]] = []
				_partners[pair[0]].append(pair[1])

	# Each loop pulls the rooms on the way to its ends (below where the two ways meet) towards
	# its other end.
	var parent_of: Dictionary = {}
	for child: int in tree_edge:
		var e: Dictionary = edges[tree_edge[child]]
		parent_of[child] = e.b if e.a == child else e.a
	_attract.clear()
	for i: int in loops:
		var a: int = edges[i].a
		var b: int = edges[i].b
		var up_a: Array = _up(a, parent_of)
		var up_b: Array = _up(b, parent_of)
		for pair in [[up_a, up_b, b], [up_b, up_a, a]]:
			for x: int in pair[0]:
				if x in pair[1]:
					break
				if x == a or x == b:
					continue
				if not _attract.has(x):
					_attract[x] = []
				_attract[x].append(pair[2])

	# Breadth-first, so each room's neighbours take their places around it before any branch
	# grows on and wraps round it; big branches first, so they get room before the small ones.
	var sub := {}
	_subtree_sizes(entrance, tree_children, sub)
	_onward.clear()
	_last_area(entrance, tree_children)
	var order: Array = [entrance]
	var head := 0
	while head < order.size():
		var kids: Array = tree_children.get(order[head], []).duplicate()
		kids.sort_custom(func(a: int, b: int) -> bool: return sub[a] > sub[b] if sub[a] != sub[b] else a < b)
		order.append_array(kids)
		head += 1

	var unplaced := _place_tree(order, tree_edge, edges, entrance)
	# Loops still without a corridor: routed through what is left, else every corridor is
	# routed again with that loop first.
	for i: int in loops:
		if not _loop_paths.has(i) and _rects.has(edges[i].a) and _rects.has(edges[i].b):
			_reroute(i, edges)
	# The corridors reserved become rooms; a loop still without one is dropped.
	var deferred: Array = []
	for i: int in loops:
		if not _loop_paths.has(i):
			deferred.append(i)
		else:
			for c: Vector2i in _loop_paths[i]:
				_grid.erase(c)
	var doors: Array = []
	var edge_doors: Dictionary = {}
	var missing: Array = []
	var dropped: Array = []
	for child: int in tree_edge:
		var i: int = tree_edge[child]
		if not _rects.has(edges[i].a) or not _rects.has(edges[i].b):
			missing.append(i)
			continue
		var d := _door(edges[i].a, edges[i].b, edges[i])
		if d.is_empty():
			missing.append(i)
			continue
		d.edge = i
		edge_doors[i] = [doors.size()]
		doors.append(d)
	for i: int in loops.filter(func(i: int) -> bool: return not i in deferred) + deferred:
		var e: Dictionary = edges[i]
		if not _rects.has(e.a) or not _rects.has(e.b):
			missing.append(i)
			continue
		var made := _loop_doors(e, i, _loop_paths.get(i, null))
		if made.is_empty():
			dropped.append(i)
			continue
		edge_doors[i] = []
		for d: Dictionary in made:
			edge_doors[i].append(doors.size())
			doors.append(d)
	missing.sort()
	dropped.sort()
	return {
		"ok": unplaced.is_empty() and missing.is_empty() and dropped.size() <= max_dropped,
		"rooms": _rects.duplicate(), "nodes": _nodes.duplicate(true),
		"doors": doors, "edge_doors": edge_doors, "unplaced": unplaced, "missing": missing, "dropped": dropped,
		"area_boxes": _area_boxes.duplicate(), "box": box, "attempts": 0, "version": VERSION,
	}


## [param id] and the rooms above it, up to the entrance.
static func _up(id: int, parent_of: Dictionary) -> Array:
	var out: Array = [id]
	while parent_of.has(out[out.size() - 1]):
		out.append(parent_of[out[out.size() - 1]])
	return out


func _last_area(id: int, children: Dictionary) -> int:
	var last := int(_nodes[id].area)
	for c: int in children.get(id, []):
		last = maxi(last, _last_area(c, children))
	_onward[id] = last
	return last


func _subtree_sizes(id: int, children: Dictionary, out: Dictionary) -> int:
	var n := 1
	for c: int in children.get(id, []):
		n += _subtree_sizes(c, children, out)
	out[id] = n
	return n


## Each area's share of the box, side by side along its long side, as wide as its size. With
## several areas the shares split a region in the middle of the box sized to the rooms (about
## [member spread] times the cells they take), so an area's way into the next reaches it.
func _split_areas(box: Rect2i, mission: Dictionary) -> Array:
	var n_areas: int = maxi(1, mission.get("areas", []).size())
	if n_areas > 1:
		var cells := 0.0
		for n: Dictionary in mission.nodes:
			var range_: Array = SIZES.get(n.role, SIZES.normal)
			cells += float((range_[0].x + range_[1].x) * (range_[0].y + range_[1].y)) / 4.0
		var scale := minf(1.0, sqrt(cells * spread / maxf(1.0, float(box.get_area()))))
		var inner_size := Vector2i(maxi(4, roundi(box.size.x * scale)), maxi(4, roundi(box.size.y * scale))).min(box.size)
		box = Rect2i(box.position + (box.size - inner_size) / 2, inner_size)
	var counts: Array = []
	counts.resize(n_areas)
	counts.fill(0)
	for n: Dictionary in mission.nodes:
		counts[clampi(int(n.area), 0, n_areas - 1)] += 1
	var total := 0
	for c: int in counts:
		total += maxi(1, c)
	var out: Array = []
	var horizontal := box.size.x >= box.size.y
	var along := box.size.x if horizontal else box.size.y
	var at := 0
	for i in n_areas:
		var span := along - at if i == n_areas - 1 else roundi(float(along) * maxi(1, counts[i]) / total)
		if horizontal:
			out.append(Rect2i(box.position.x + at, box.position.y, span, box.size.y))
		else:
			out.append(Rect2i(box.position.x, box.position.y + at, box.size.x, span))
		at += span
	return out


# --- Placing the tree --------------------------------------------------------------------------

## Places the rooms of [param order] (breadth-first, the entrance first). A room with no place
## sends the search back to the room it is entered from, which moves, and every room placed
## after that one is placed again. Returns the rooms left without a place.
func _place_tree(order: Array, tree_edge: Dictionary, edges: Array, entrance: int) -> Array:
	var cand_lists: Array = []
	cand_lists.resize(order.size())
	# A room's first place that fit but left a loop without a corridor: taken when no place
	# closes its loops (the loop is routed at the end, if it can be).
	var fallback: Array = []
	fallback.resize(order.size())
	var index_of: Dictionary = {}
	for k in order.size():
		index_of[order[k]] = k
	var steps := 0
	var i := 0
	while i < order.size():
		steps += 1
		if steps > budget:
			break
		var id: int = order[i]
		if cand_lists[i] == null:
			cand_lists[i] = _candidates(id, tree_edge, edges, entrance)
			fallback[i] = null
		# Undo this room's last placement before trying its next one.
		_unplace(id)
		var list: Array = cand_lists[i]
		if list.is_empty() and fallback[i] != null:
			_place(id, fallback[i])
			_made_by[id] = []
			fallback[i] = null
			i += 1
			continue
		if list.is_empty():
			# Nowhere to go: move the room it is entered from, and place the rest again.
			if id == entrance:
				break
			var e: Dictionary = edges[tree_edge[id]]
			var back: int = index_of[e.b if e.a == id else e.a]
			for k in range(back + 1, i + 1):
				_unplace(order[k])
				cand_lists[k] = null
				fallback[k] = null
			i = back
			continue
		var r: Rect2i = list.pop_front()
		_place(id, r)
		if not _close_loops(id, edges):
			if fallback[i] == null:
				fallback[i] = r
			continue
		i += 1
	var unplaced: Array = []
	for id: int in order:
		if not _rects.has(id):
			unplaced.append(id)
	return unplaced


func _place(id: int, r: Rect2i) -> void:
	_rects[id] = r
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			_grid[Vector2i(x, y)] = id


## Reserves a corridor (or finds a door) for each loop passage of [param id] whose other room
## is placed. False, with nothing reserved, when one of them has no way through.
func _close_loops(id: int, edges: Array) -> bool:
	var made: Array = []
	for i: int in _loops_of.get(id, []):
		var e: Dictionary = edges[i]
		var other: int = e.b if e.a == id else e.a
		if other == id or not _rects.has(other) or _loop_paths.has(i):
			continue
		var path: Array = []
		if not _touch(_rects[e.a], _rects[e.b]):
			path = _route(e.a, e.b)
			if path.is_empty():
				for j: int in made:
					_drop_path(j)
				return false
			for c: Vector2i in path:
				_grid[c] = CORRIDOR
		_loop_paths[i] = path
		made.append(i)
	_made_by[id] = made
	return true


## A corridor ([] for a door) for loop passage [param i] through the free cells; null when
## there is none.
func _way(i: int, edges: Array) -> Variant:
	var e: Dictionary = edges[i]
	if _touch(_rects[e.a], _rects[e.b]):
		return []
	var path := _route(e.a, e.b)
	return null if path.is_empty() else path


func _reserve(i: int, path: Array) -> void:
	_loop_paths[i] = path
	for c: Vector2i in path:
		_grid[c] = CORRIDOR


## Finds loop passage [param i] a way, routing the other corridors again after it when it has
## none. Leaves everything as it was when that fails too.
func _reroute(i: int, edges: Array) -> void:
	var way: Variant = _way(i, edges)
	if way != null:
		_reserve(i, way)
		return
	var saved := _loop_paths.duplicate()
	for j: int in saved:
		_drop_path(j)
	var order: Array = [i]
	order.append_array(saved.keys())
	for j: int in order:
		way = _way(j, edges)
		if way == null:
			for k: int in _loop_paths.keys():
				_drop_path(k)
			for k: int in saved:
				_reserve(k, saved[k])
			return
		_reserve(j, way)


func _drop_path(i: int) -> void:
	for c: Vector2i in _loop_paths.get(i, []):
		_grid.erase(c)
	_loop_paths.erase(i)


func _unplace(id: int) -> void:
	for i: int in _made_by.get(id, []):
		_drop_path(i)
	_made_by.erase(id)
	if not _rects.has(id):
		return
	var r: Rect2i = _rects[id]
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			_grid.erase(Vector2i(x, y))
	_rects.erase(id)


## Whether [param r] can take a room: inside the box, a cell in from its edge (corridors keep
## that ring, so a loop can always go round), and off every room and taken cell.
func _free(r: Rect2i) -> bool:
	if not _box.grow(-1).encloses(r):
		return false
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var c := Vector2i(x, y)
			if _grid.has(c) or _taken.has(c):
				return false
	return true


## The size a room of [param role] gets, then smaller fallbacks.
func _sizes(id: int, prefer_vertical: bool) -> Array:
	var role: String = _nodes[id].role
	var range_: Array = SIZES.get(role, SIZES.normal)
	var lo: Vector2i = range_[0]
	var hi: Vector2i = range_[1]
	# Enough wall for its doors: a room with three passages is at least 2x2, with four 3x2.
	var degree: int = _degree.get(id, 0)
	var least := Vector2i.ONE
	if degree >= 4:
		least = Vector2i(3, 2)
	elif degree >= 3:
		least = Vector2i(2, 2)
	# A boss fight needs room: never smaller than this, even as a last resort.
	if role == "boss":
		least = least.max(BOSS_LEAST)
	var s := Vector2i(_rng.randi_range(lo.x, hi.x), _rng.randi_range(lo.y, hi.y)).max(least)
	if role == "corridor" and prefer_vertical:
		s = Vector2i(s.y, s.x)
		least = Vector2i(least.y, least.x)
	var out: Array = [s]
	var smaller := Vector2i(maxi(1, s.x - 1), maxi(1, s.y - 1)).max(least)
	if smaller != s:
		out.append(smaller)
	if not least in out:
		out.append(least)
	return out


## Where room [param id] may go, best first, at most [member candidates_per_room].
func _candidates(id: int, tree_edge: Dictionary, edges: Array, entrance: int) -> Array:
	var area_box: Rect2i = _area_boxes[clampi(int(_nodes[id].area), 0, _area_boxes.size() - 1)]
	if id == entrance:
		# The entrance: in its area's share, near the side the next areas are away from.
		var s: Vector2i = _sizes(id, false)[0]
		var out: Array = []
		for k in 12:
			var p := Vector2i(
				area_box.position.x + _rng.randi_range(2, maxi(2, area_box.size.x / 4)),
				area_box.position.y + area_box.size.y / 2 - s.y / 2 + _rng.randi_range(-2, 2))
			var r := Rect2i(p, s)
			if _free(r) and not r in out:
				out.append(r)
		if not out.is_empty():
			_start = Vector2(out[0].get_center())
		return out
	var e: Dictionary = edges[tree_edge[id]]
	var from: int = e.b if e.a == id else e.a
	if not _rects.has(from):
		return []
	var pr: Rect2i = _rects[from]
	var vertical := false
	for r in e.requires:
		if str(r) in VERTICAL:
			vertical = true
	var horizontal_only: bool = _nodes[id].role == "boss" or _nodes[id].role == "goal"
	# Places inside the room's area share first, then (on a branch into a later area) nearer
	# that area, then the wanted size before smaller ones, then by score.
	var scored: Array = []
	var sizes := _sizes(id, vertical)
	for size_rank in sizes.size():
		var s: Vector2i = sizes[size_rank]
		for dir: Vector2i in SIDES:
			if horizontal_only and dir.y != 0:
				continue
			for r: Rect2i in _beside(pr, s, dir):
				if not _free(r):
					continue
				var c := Vector2(r.get_center())
				var score := c.distance_to(_start) * 0.15
				if vertical and dir.y != 0:
					score += 4.0
				elif vertical:
					score -= 2.0
				elif dir.y == 0:
					score += 1.0
				# Out of its area's share.
				var inside := r.intersection(area_box).get_area()
				var outside_rank := 0 if inside == r.get_area() else 1
				score -= area_pull * float(r.get_area() - inside) / maxi(1, r.get_area())
				# A branch that goes on into a later area heads for it.
				# A branch that goes on into a later area heads for it, before anything else.
				var onward_rank := 0
				var onward: int = _onward.get(id, int(_nodes[id].area))
				if onward != int(_nodes[id].area):
					var to_box: Rect2i = _area_boxes[clampi(onward, 0, _area_boxes.size() - 1)]
					var gap := Vector2i(maxi(0, maxi(to_box.position.x - r.end.x, r.position.x - to_box.end.x)), maxi(0, maxi(to_box.position.y - r.end.y, r.position.y - to_box.end.y)))
					onward_rank = (gap.x + gap.y) / 3
					score -= onward_pull * c.distance_to(Vector2(to_box.get_center()))
				# Next to the rooms it shares a loop with, so the loop is a door, not a corridor.
				for p: int in _partners.get(id, []):
					if _rects.has(p):
						var pr2: Rect2i = _rects[p]
						if _touch(r, pr2):
							score += 8.0
						else:
							score -= 1.0 * c.distance_to(Vector2(pr2.get_center()))
				# Towards the rooms loops out of its branch lead to, so the branch bends back
				# and the loop's corridor stays short.
				for p: int in _attract.get(id, []):
					if _rects.has(p):
						score -= branch_pull * c.distance_to(Vector2(_rects[p].get_center()))
				# Not pressed against other rooms, so corridors find a way between them.
				score -= crowding * _crowding(r, from, id)
				score += _rng.randf() * 1.5
				scored.append([outside_rank, onward_rank, size_rank, score, r])
	scored.sort_custom(func(a: Array, b: Array) -> bool:
		for k in 3:
			if a[k] != b[k]:
				return a[k] < b[k]
		return a[3] > b[3])
	var out: Array = []
	for entry: Array in scored.slice(0, candidates_per_room):
		out.append(entry[4])
	return out


## How many cells around [param r] other rooms take, not counting [param from] (the room it is
## entered from) and the rooms [param id] shares a loop with.
func _crowding(r: Rect2i, from: int, id: int) -> int:
	var friends: Array = _partners.get(id, [])
	var n := 0
	for x in range(r.position.x - 1, r.end.x + 1):
		for y in range(r.position.y - 1, r.end.y + 1):
			var c := Vector2i(x, y)
			if r.has_point(c):
				continue
			var other: int = _grid.get(c, -1)
			if other >= 0 and other != from and not other in friends:
				n += 1
	return n


## Whether [param a] and [param b] share at least one cell of a side.
static func _touch(a: Rect2i, b: Rect2i) -> bool:
	if a.end.x == b.position.x or b.end.x == a.position.x:
		return mini(a.end.y, b.end.y) > maxi(a.position.y, b.position.y)
	if a.end.y == b.position.y or b.end.y == a.position.y:
		return mini(a.end.x, b.end.x) > maxi(a.position.x, b.position.x)
	return false


## Places for a room of size [param s] touching [param pr] on side [param dir], with at least
## one cell of the side shared.
static func _beside(pr: Rect2i, s: Vector2i, dir: Vector2i) -> Array:
	var out: Array = []
	if dir.x != 0:
		var x := pr.end.x if dir.x > 0 else pr.position.x - s.x
		for y in range(pr.position.y - s.y + 1, pr.end.y):
			out.append(Rect2i(Vector2i(x, y), s))
	else:
		var y := pr.end.y if dir.y > 0 else pr.position.y - s.y
		for x in range(pr.position.x - s.x + 1, pr.end.x):
			out.append(Rect2i(Vector2i(x, y), s))
	return out


# --- Doors and corridors -----------------------------------------------------------------------

## A door between rooms [param a] and [param b] where they touch: {a, b, cell_a, cell_b, side
## (of a), requires, one_way, kind}; empty when they don't touch.
func _door(a: int, b: int, e: Dictionary) -> Dictionary:
	var ra: Rect2i = _rects[a]
	var rb: Rect2i = _rects[b]
	var pairs: Array = []
	if ra.end.x == rb.position.x or rb.end.x == ra.position.x:
		var right := ra.end.x == rb.position.x
		for y in range(maxi(ra.position.y, rb.position.y), mini(ra.end.y, rb.end.y)):
			var ca := Vector2i(ra.end.x - 1 if right else ra.position.x, y)
			pairs.append([ca, ca + (Vector2i.RIGHT if right else Vector2i.LEFT)])
	if ra.end.y == rb.position.y or rb.end.y == ra.position.y:
		var down := ra.end.y == rb.position.y
		for x in range(maxi(ra.position.x, rb.position.x), mini(ra.end.x, rb.end.x)):
			var ca := Vector2i(x, ra.end.y - 1 if down else ra.position.y)
			pairs.append([ca, ca + (Vector2i.DOWN if down else Vector2i.UP)])
	if pairs.is_empty():
		return {}
	var pick: Array = pairs[pairs.size() / 2] if pairs.size() < 3 else pairs[_rng.randi_range(1, pairs.size() - 2)]
	return _door_record(a, b, pick[0], pick[1], e.requires, e.one_way, e.kind)


static func _door_record(a: int, b: int, ca: Vector2i, cb: Vector2i, requires: Array, one_way: bool, kind: String) -> Dictionary:
	return {"a": a, "b": b, "cell_a": ca, "cell_b": cb, "side": SIDES[cb - ca], "requires": requires.duplicate(), "one_way": one_way, "kind": kind, "edge": -1}


## The doors of a passage that closes a loop: one door where its rooms touch, else a corridor.
## [param path] is the corridor reserved while placing ([] for a door), null to look now.
func _loop_doors(e: Dictionary, index: int, path: Variant = null) -> Array:
	if path == null or path.is_empty():
		var direct := _door(e.a, e.b, e)
		if not direct.is_empty():
			direct.edge = index
			return [direct]
		if path != null:
			return []
		path = _route(e.a, e.b)
	if path.is_empty():
		return []
	# Straight runs of the path, each a corridor room (a shaft where it runs up or down).
	var runs: Array = [[path[0]]]
	for k in range(1, path.size()):
		var run: Array = runs[runs.size() - 1]
		if run.size() >= 2 and (run[run.size() - 1] - run[run.size() - 2]) != (path[k] - path[k - 1]):
			runs.append([path[k]])
		else:
			run.append(path[k])
	var ids: Array = []
	for run: Array in runs:
		var lo: Vector2i = run[0]
		var hi: Vector2i = run[0]
		for c: Vector2i in run:
			lo = lo.min(c)
			hi = hi.max(c)
		var id := _nodes.size()
		_nodes.append({"id": id, "role": "corridor", "area": _nodes[e.a].area, "region": _nodes[e.a].region, "grants": [], "boss": "", "corridor_for": index})
		_place(id, Rect2i(lo, hi - lo + Vector2i.ONE))
		ids.append(id)
	var doors: Array = []
	var first: Vector2i = path[0]
	doors.append(_door_record(e.a, ids[0], _neighbour_in(first, e.a), first, [], false, "corridor"))
	for k in range(1, ids.size()):
		var prev_run: Array = runs[k - 1]
		doors.append(_door_record(ids[k - 1], ids[k], prev_run[prev_run.size() - 1], runs[k][0], [], false, "corridor"))
	var last: Vector2i = path[path.size() - 1]
	doors.append(_door_record(ids[ids.size() - 1], e.b, last, _neighbour_in(last, e.b), e.requires, e.one_way, e.kind))
	for d: Dictionary in doors:
		d.edge = index
	return doors


func _neighbour_in(c: Vector2i, id: int) -> Vector2i:
	for dir: Vector2i in SIDES:
		if _grid.get(c + dir, -1) == id:
			return c + dir
	return c


## The cheapest path of free cells from beside room [param a] to beside room [param b], at
## most [member max_corridor] cells long; empty when there is none. Each bend costs as much as
## [constant TURN_COST] cells, so corridors run straight (each straight run is a corridor room).
func _route(a: int, b: int) -> Array:
	var goal_cells: Dictionary = {}
	for c in _around(b):
		goal_cells[c] = true
	var dirs: Array = SIDES.keys()
	var ra: Rect2i = _rects[a]
	var rb: Rect2i = _rects[b]
	var gap := Vector2i(maxi(0, maxi(ra.position.x - rb.end.x, rb.position.x - ra.end.x)), maxi(0, maxi(ra.position.y - rb.end.y, rb.position.y - ra.end.y)))
	if gap.x + gap.y > _max_corridor:
		return []
	var area := ra.merge(rb).grow(corridor_margin).intersection(_box)
	# States are (cell, direction it was entered in); costs are whole numbers, so a list of
	# buckets serves as the priority queue.
	var best: Dictionary = {}
	var prev: Dictionary = {}
	var steps: Dictionary = {}
	var buckets: Array = [[]]
	for c: Vector2i in _around(a):
		for d in dirs.size():
			var key := Vector3i(c.x, c.y, d)
			best[key] = 0
			prev[key] = key
			steps[key] = 1
			buckets[0].append(key)
	var cost := 0
	while cost < buckets.size():
		var bucket: Array = buckets[cost]
		var k := 0
		while k < bucket.size():
			var key: Vector3i = bucket[k]
			k += 1
			if best[key] != cost:
				continue
			var c := Vector2i(key.x, key.y)
			if goal_cells.has(c):
				var path: Array = []
				var at := key
				while true:
					path.push_front(Vector2i(at.x, at.y))
					if prev[at] == at:
						break
					at = prev[at]
				return path
			if steps[key] >= _max_corridor:
				continue
			for d in dirs.size():
				var n: Vector2i = c + dirs[d]
				if not area.has_point(n) or _grid.has(n) or _taken.has(n):
					continue
				var nkey := Vector3i(n.x, n.y, d)
				var ncost := cost + 1 + (TURN_COST if d != key.z else 0)
				if ncost >= best.get(nkey, 1 << 30):
					continue
				best[nkey] = ncost
				prev[nkey] = key
				steps[nkey] = steps[key] + 1
				while buckets.size() <= ncost:
					buckets.append([])
				buckets[ncost].append(nkey)
		cost += 1
	return []


## The free cells beside room [param id], in a fixed order.
func _around(id: int) -> Array:
	var r: Rect2i = _rects[id]
	var out: Array = []
	for x in range(r.position.x, r.end.x):
		out.append(Vector2i(x, r.position.y - 1))
		out.append(Vector2i(x, r.end.y))
	for y in range(r.position.y, r.end.y):
		out.append(Vector2i(r.position.x - 1, y))
		out.append(Vector2i(r.end.x, y))
	return out.filter(func(c: Vector2i) -> bool: return _box.has_point(c) and not _grid.has(c) and not _taken.has(c))
