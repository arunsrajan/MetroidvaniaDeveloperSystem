@tool
class_name MDSDungeonGenerator
extends RefCounted
## The procedural dungeon generator: makes a whole area of the world map for a style
## ([MDSStyleProfile.flowing], [MDSStyleProfile.interlocked] or your own). First the plan
## ([MDSProgressionGenerator]): the main route, its locks, what opens them, saves, loops,
## branches and shortcuts, checked to be finishable. Then the rooms: an area outline is cut
## into candidate rooms ([MDSAreaGenerator]) and the plan is laid onto them, each place of
## the plan on a room touching the rooms it joins (rooms the plan doesn't use are left out,
## so the plan carves the area). Last, the rooms are written into the world as one undo step:
## rooms with their types (save, hub, boss, treasure), grants (abilities, keys, levers), doors
## with their requirements and one-way shortcuts, and a [code]gen[/code] value saying which
## place of the plan each room is. The laid-out area is played again
## ([method MDSProgressionGraph.check]) and the attempt kept only when it can be finished.
##
## Plain data, no editor needed.
## [codeblock]
## var gen := MDSDungeonGenerator.new()
## gen.profile = MDSStyleProfile.flowing()
## gen.seed_value = 12
## var report := gen.generate(world, "The Ashen Depths", Vector2i(0, 0))
## print(report.ok, " ", report.rooms.size(), " rooms")
## [/codeblock]

const VERSION := 1

var profile: MDSStyleProfile = MDSStyleProfile.new()
## Abilities that can be found in the area, in the order they are handed out.
var abilities: PackedStringArray = ["dash", "wall_jump", "double_jump", "grapple"]
## Abilities the player already has on arrival.
var held: PackedStringArray = []
## Hand out every ability in [member abilities] (see [member MDSProgressionGenerator.give_all]).
var give_all := false
var seed_value := 0
## Exactly this many rooms (0: the profile's range).
var room_count := 0
var layer := 0
## Layouts tried before giving up; each gets a bit more room.
var attempts := 12
## Make the area's start room the world's start when the world has none.
var set_start := true
## Make the area's start room the world's start even when the world starts elsewhere, so the
## game starts here with [member held] (Already has).
var move_start := false
## The new area's color; TRANSPARENT picks a free one (a hue far from the world's other areas).
var area_color := Color.TRANSPARENT
## Write the area as its own undo step. [MDSWorldGenerator] turns it off to make several areas
## one step.
var own_undo_step := true
## Paint cells the area's start room has to touch (empty: anywhere the style likes). The world
## generator ([MDSWorldGenerator]) passes the rooms of the area a new one opens off, so the door
## between them leads into the new area's start.
var entrance_near: Dictionary = {}

var _rng := RandomNumberGenerator.new()

## Plans an area and lays it out in [param world] with its top-left paint cell at
## [param at]. See [method layout] for the report.
func generate(world: MDSWorld, area := "", at := Vector2i.ZERO) -> Dictionary:
	if area.is_empty():
		var namer := MDSAreaGenerator.new()
		namer.seed_value = seed_value
		area = namer.random_name(world)
	return layout(world, make_plan(area), area, at)

## The plan this generator would make for [param area] (its keys and levers are named after it).
func make_plan(area: String) -> MDSProgressionGraph:
	var planner := MDSProgressionGenerator.new()
	planner.profile = profile
	# A Hybrid area's shafts are bare, climbed with cling grip: when the player hasn't it yet, the
	# area's first room hands it out, and the rest of its abilities are shared out as usual.
	var climb := MDSHybridRooms.profile_wanted(profile) and not MDSHybridRooms.CLIMB_ABILITY in held
	var others := PackedStringArray()
	for a in abilities:
		if not (climb and a == MDSHybridRooms.CLIMB_ABILITY):
			others.append(a)
	planner.abilities = others
	planner.held = held
	planner.give_all = give_all
	planner.seed_value = seed_value
	planner.room_count = room_count
	planner.prefix = key_prefix(area)
	var plan := planner.generate()
	if profile.one_row:
		_in_a_row(plan)
	if climb and plan.nodes.has(plan.start):
		var grants: Array = plan.nodes[plan.start].grants
		grants.push_front(MDSHybridRooms.CLIMB_ABILITY)
	# An area with no locks to hand abilities out at (a world's starter area, which hands out
	# cling grip): an ability it must hand out goes in the room farthest from its start that
	# can be reached with what the player has.
	if give_all and plan.nodes.has(plan.start):
		var have := {}
		for h in held:
			have[h] = true
		var open := plan.reachable(have)
		var dist := plan.distances([plan.start])
		var far := plan.start
		for id in plan.get_node_ids():
			if open.has(id) and dist.has(id) and int(dist[id]) > int(dist[far]):
				far = id
		for a in others:
			if not a in held and plan.sources_of(a).is_empty():
				(plan.nodes[far].grants as Array).append(a)
	return plan

## Strings [param plan]'s rooms one after another from its start (depth first, so each branch
## is walked before the next), for an area laid out in one row ([member MDSStyleProfile.one_row]).
## Only for a plan without locks: the edges' requirements are dropped.
static func _in_a_row(plan: MDSProgressionGraph) -> void:
	if not plan.nodes.has(plan.start):
		return
	var order: Array[String] = []
	var seen := {plan.start: true}
	var todo: Array[String] = [plan.start]
	while not todo.is_empty():
		var id: String = todo.pop_back()
		order.append(id)
		var next: Array[String] = []
		for n: Dictionary in plan.neighbors(id):
			if not seen.has(n.to):
				seen[n.to] = true
				next.append(n.to)
		next.reverse()
		todo.append_array(next)
	for e: Dictionary in plan.edges.duplicate():
		plan.remove_edge(e)
	for i in range(1, order.size()):
		plan.add_edge(order[i - 1], order[i])

## What [method generate] would lay out, without writing anything: {} when no layout fits;
## else {rooms (cell sets, in paint cells of [param world]), assign (plan node -> index in
## rooms), plan (the laid-out [MDSProgressionGraph], with any corridors and shortcuts),
## dropped, check, cover, outline}. The same settings make the same rooms as Generate.
func preview(world: MDSWorld, area: String, at := Vector2i.ZERO) -> Dictionary:
	return best_layout(world, make_plan(area), at)

## The best of [member attempts] layouts of [param plan] (fewest edges left out), unwritten;
## {} when none fits. See [method preview].
func best_layout(world: MDSWorld, plan: MDSProgressionGraph, at := Vector2i.ZERO) -> Dictionary:
	var best: Dictionary = {}
	for attempt in attempts:
		var tried := _try(world, plan, at, attempt)
		if tried.is_empty():
			continue
		tried["attempts"] = attempt + 1
		if best.is_empty() or tried.dropped.size() < best.dropped.size():
			best = tried
		if best.dropped.is_empty():
			break
	return best

## The start of the names of an area's keys and levers ("moss_grotto_" for "The Moss Grotto").
static func key_prefix(area: String) -> String:
	return MDSGameplay.normalize_id(MDSAreaGenerator.room_base(area).trim_suffix("_01")) + "_"

## A requirement in words: "dash" -> "Dash", "item:moss_grotto_key_2" -> "Key 2",
## "flag:moss_grotto_lever_1" -> "Lever 1".
static func requirement_label(req: String) -> String:
	if req.begins_with("item:") or req.begins_with("flag:"):
		var parts := req.substr(5).rsplit("_", true, 2)
		if parts.size() == 3 and parts[1] in ["key", "lever"]:
			return "%s %s" % [parts[1].capitalize(), parts[2]]
		return req.substr(5).capitalize()
	return req.capitalize()

## Lays [param plan] out as rooms of [param area] in [param world], from paint cell
## [param at]. Returns {ok, area, rooms (ids), room_of (plan node -> room id), dropped (plan
## edges no two touching rooms could hold), plan (the plan as a Dictionary), check (the laid
## out plan played: see [method MDSProgressionGraph.check]), attempts, issues (text)}.
## Nothing is written when no attempt works (ok false).
func layout(world: MDSWorld, plan: MDSProgressionGraph, area: String, at := Vector2i.ZERO) -> Dictionary:
	var report := {"ok": false, "area": area, "rooms": [], "room_of": {}, "dropped": [], "plan": plan.to_dict(), "check": {}, "attempts": attempts, "issues": []}
	var best := best_layout(world, plan, at)
	if best.is_empty():
		report.issues.append("No layout fits the plan (%d nodes) in %d attempts." % [plan.nodes.size(), attempts])
		return report
	report.attempts = best.attempts
	if own_undo_step:
		world.checkpoint()
	var written := _write(world, best.plan, area, best)
	report.ok = true
	report.rooms = written.rooms
	report.room_of = written.room_of
	report.dropped = best.dropped
	report.check = best.check
	report.plan = best.plan.to_dict()
	for e: Dictionary in best.dropped:
		if e.a.is_empty():
			report.issues.append("A shortcut was left out: no deep room touches an earlier one.")
		else:
			report.issues.append("The %s between %s and %s was left out: their rooms don't touch." % [e.kind, e.a, e.b])
	return report

# --- Laying out ----------------------------------------------------------------------------------

## One layout attempt: candidate rooms, the plan placed on them. {} when it fails; else
## {rooms (cell sets), cover, outline, assign (node -> room index), dropped, check}.
func _try(world: MDSWorld, plan: MDSProgressionGraph, at: Vector2i, attempt: int) -> Dictionary:
	_rng.seed = hash("mds_dungeon:%d:%d:%d" % [VERSION, seed_value, attempt])
	var gen := MDSAreaGenerator.new()
	profile.apply_to(gen, world)
	gen.seed_value = int(_rng.randi() & 0x7fffffff)
	gen.loops = 0.0
	var lo := gen.room_min
	var hi := gen.room_max
	var avg := float(lo.x + hi.x) * float(lo.y + hi.y) / 4.0
	var slack := 2.6 + attempt * 0.35
	var cells_wanted := plan.nodes.size() * avg * slack
	var w := maxi(hi.x * 2, int(ceil(sqrt(cells_wanted * 1.6))))
	var h := maxi(hi.y * 2, int(ceil(cells_wanted / float(w))))
	if profile.one_row:
		# One room tall: every room spans the band, side by side. Rooms are cut on the world's
		# screen grid, so the band starts on a screen's top row (or it would be cut in two). Beside
		# an earlier area, each attempt tries another row of screens its rooms reach.
		var per := screen_cells(world)
		var rows: Array[int] = []
		for c: Vector2i in entrance_near:
			var row := floori(float(c.y) / per.y)
			if not row in rows:
				rows.append(row)
		rows.sort()
		if rows.is_empty():
			at.y = floori(float(at.y) / per.y) * per.y
		else:
			at.y = rows[attempt % rows.size()] * per.y
		h = hi.y
		w = maxi(hi.x * 2, int(ceil(cells_wanted / float(h))))
	var size := Vector2i(w, h)
	var poly := gen.outline(size)
	var local_cover := MDSAreaGenerator.coverage(poly, Rect2i(Vector2i.ZERO, size))
	var taken := MDSAreaTools.occupied(world, layer)
	var cover: Dictionary = {}
	var cells: Dictionary = {}
	for c: Vector2i in MDSAreaGenerator.shape_cells_of(local_cover, size):
		var p := c + at
		cover[p] = local_cover.get(c, 0.0)
		if not taken.has(p):
			cells[p] = true
	cells = MDSAreaGenerator.largest_component(cells)
	if cells.is_empty():
		return {}
	# Rooms cut from these cells can only take the start beside entrance_near where the cells
	# touch it: when they don't, the attempt fails before the (slow) cutting into rooms. Rooms of
	# whole screens may reach past the cells, so those are always cut.
	if not entrance_near.is_empty() and not profile.screen_rooms and not _touches(cells, entrance_near):
		return {}
	var rooms: Array
	if profile.screen_rooms:
		# Rooms of whole screens on the world's screen grid (see MDSAreaGenerator.partition_screens).
		var all: Dictionary = {}
		for c: Vector2i in MDSAreaGenerator.shape_cells_of(local_cover, size):
			all[c + at] = true
		rooms = gen.partition_screens(all, screen_cells(world), taken)
	else:
		rooms = gen.partition(cells, cover)
	if rooms.size() < plan.nodes.size():
		return {}
	var adj: Array = []
	for i in rooms.size():
		adj.append({})
	for key: Vector2i in MDSAreaGenerator.neighbours(rooms):
		adj[key.x][key.y] = true
		adj[key.y][key.x] = true
	var assign := _embed(plan, rooms, adj, attempt < attempts / 2)
	if not assign.is_empty():
		_repair(plan, assign, adj)
	if assign.is_empty():
		return {}
	var dropped: Array = []
	var realized := MDSProgressionGraph.from_dict(plan.to_dict())
	var lost_shortcuts := 0
	for e: Dictionary in plan.edges:
		if not adj[assign[e.a]].has(assign[e.b]):
			realized.remove_edge(realized.get_edge(e.a, e.b))
			if e.kind == "shortcut":
				lost_shortcuts += 1
			elif not _corridor(realized, e, assign, adj):
				dropped.append(e)
	# Shortcuts follow the map: deep rooms that happen to touch an earlier room open onto it.
	var added := _shortcuts_from_layout(realized, assign, adj, lost_shortcuts)
	for i in lost_shortcuts - added:
		dropped.append({"a": "", "b": "", "kind": "shortcut", "requires": [], "one_way": true})
	var check := realized.check()
	if not check.ok:
		return {}
	var world_poly := PackedVector2Array()
	var s := world.get_paint_cell()
	for p in poly:
		world_poly.append((p + Vector2(at)) * s)
	return {"rooms": rooms, "cover": cover, "outline": world_poly, "assign": assign, "dropped": dropped, "check": check, "plan": realized}

## Holds plan edge [param e], whose rooms don't touch, with a corridor of up to five free
## rooms between them: new path nodes in [param plan] (tagged corridor), the edge's
## requirements on both ends. Returns whether it found one.
func _corridor(plan: MDSProgressionGraph, e: Dictionary, assign: Dictionary, adj: Array) -> bool:
	var used: Dictionary = {}
	for id in assign:
		used[assign[id]] = true
	var from: int = assign[e.a]
	var to: int = assign[e.b]
	var came: Dictionary = {from: -1}
	var depth: Dictionary = {from: 0}
	var queue: Array[int] = [from]
	var found := false
	while not queue.is_empty() and not found:
		var r: int = queue.pop_front()
		for q: int in adj[r]:
			if q == to and r != from:
				came[to] = r
				found = true
				break
			if came.has(q) or used.has(q) or depth[r] >= 5:
				continue
			came[q] = r
			depth[q] = depth[r] + 1
			queue.append(q)
	if not found:
		return false
	var path: Array[int] = []
	var at: int = came[to]
	while at != from:
		path.push_front(at)
		at = came[at]
	var seg := maxi(int(plan.get_node(e.a).segment), int(plan.get_node(e.b).segment))
	var prev: String = e.a
	for i in path.size():
		var id := "corridor_%d" % (plan.nodes.size() + 1)
		while plan.has_node(id):
			id += "_b"
		var node := plan.add_node(id, "path", [], true, seg)
		node.tags.append("corridor")
		assign[id] = path[i]
		plan.add_edge(prev, id, e.requires if i == 0 else [], e.one_way, e.kind)
		prev = id
	plan.add_edge(prev, e.b, e.requires, e.one_way, e.kind)
	return true

## Adds up to [param count] one-way shortcuts to [param plan]: from a main-route room deep in a
## segment to an earlier main-route room (start, save, hub or path) whose room it touches,
## three or more steps back. Returns how many were added.
func _shortcuts_from_layout(plan: MDSProgressionGraph, assign: Dictionary, adj: Array, count: int) -> int:
	if count <= 0:
		return 0
	var main: Array[String] = []
	for id in plan.get_node_ids():
		var n := plan.get_node(id)
		if n.kind in ["start", "path", "save", "hub"] and not n.optional and not "escape" in n.tags:
			main.append(id)
	var options: Array = []
	for deep in main:
		var dist := plan.distances([deep])
		for back in main:
			if back == deep or int(dist.get(back, 0)) < 3:
				continue
			if plan.get_node(back).segment > plan.get_node(deep).segment:
				continue
			if not adj[assign[deep]].has(assign[back]) or not plan.get_edge(deep, back).is_empty():
				continue
			options.append([deep, back])
	_shuffle(options)
	var used: Dictionary = {}
	var added := 0
	for pair: Array in options:
		if added >= count or used.has(pair[0]) or used.has(pair[1]):
			continue
		# It leads back to a room reached no later, so it never opens a lock early.
		var e := plan.add_edge(pair[0], pair[1], [], true, "shortcut")
		if not plan.check().ok:
			plan.remove_edge(e)
			continue
		used[pair[0]] = true
		used[pair[1]] = true
		added += 1
	return added

## Moves plan nodes to free rooms touching all their neighbours' rooms, so edges the first
## placement couldn't hold (mostly loops) get held. A few passes.
func _repair(plan: MDSProgressionGraph, assign: Dictionary, adj: Array) -> void:
	for pass_i in 4:
		var used: Dictionary = {}
		for id in assign:
			used[assign[id]] = true
		var moved := false
		for e: Dictionary in plan.edges:
			if adj[assign[e.a]].has(assign[e.b]):
				continue
			for id: String in [e.b, e.a]:
				if id == plan.start:
					continue
				var around: Array[int] = []
				for n: Dictionary in plan.neighbors(id):
					around.append(assign[n.to])
				var options: Array[int] = []
				for r: int in adj[around[0]]:
					if used.has(r):
						continue
					if around.all(func(q: int) -> bool: return adj[r].has(q)):
						options.append(r)
				if options.is_empty():
					continue
				used.erase(assign[id])
				assign[id] = options[_rng.randi() % options.size()]
				used[assign[id]] = true
				moved = true
				break
		if not moved:
			return

static func _center(cells: Dictionary) -> Vector2:
	var sum := Vector2.ZERO
	for c: Vector2i in cells:
		sum += Vector2(c)
	return sum / maxf(1.0, cells.size())

## Places every plan node on a candidate room so each node touches the node it was reached
## from (a breadth-first tree of the plan), and as many of its other neighbours as can be.
## node -> room index, or {} when it can't.
func _embed(plan: MDSProgressionGraph, rooms: Array, adj: Array, strict := false) -> Dictionary:
	# A tree of the cheapest ways in (Prim's): open main-route doors before branches, loops
	# and shortcuts, gated doors last, so each room is laid next to the room a player first
	# reaches it from. Its order is the order rooms are placed in.
	var order: Array[String] = [plan.start]
	var parent: Dictionary = {plan.start: ""}
	var frontier: Array = []
	var push := func(id: String) -> void:
		for n: Dictionary in plan.neighbors(id):
			if not parent.has(n.to):
				frontier.append([_edge_cost(n.edge, id), n.to, id])
	push.call(plan.start)
	while not frontier.is_empty():
		var best := 0
		for k in frontier.size():
			if frontier[k][0] < frontier[best][0]:
				best = k
		var pick: Array = frontier[best]
		frontier.remove_at(best)
		if parent.has(pick[1]):
			continue
		parent[pick[1]] = pick[2]
		order.append(pick[1])
		push.call(pick[1])
	if order.size() != plan.nodes.size():
		return {}
	var centers: Array = []
	for r: Dictionary in rooms:
		centers.append(_center(r))
	# The entrance: the leftmost room for a flowing style, else a room on the edge.
	var starts: Array = range(rooms.size())
	if not entrance_near.is_empty():
		starts = starts.filter(func(r: int) -> bool: return _touches(rooms[r], entrance_near))
		if starts.is_empty():
			return {}
	elif profile.is_flowing():
		starts.sort_custom(func(a: int, b: int) -> bool: return centers[a].x < centers[b].x)
		starts = starts.slice(0, mini(4, starts.size()))
	else:
		starts = starts.filter(func(r: int) -> bool: return adj[r].size() >= mini(3, plan.degree(plan.start)) and adj[r].size() <= 4)
		if starts.is_empty():
			starts = range(rooms.size())
	_shuffle(starts)
	for root: int in starts.slice(0, mini(4, starts.size())):
		var state := {"assign": {plan.start: root}, "used": {root: true}, "budget": 4000, "strict": strict}
		if _place(plan, order, parent, 1, rooms, adj, centers, root, state):
			return state.assign
	return {}

## Whether a cell of [param cells] is next to one of [param others].
static func _touches(cells: Dictionary, others: Dictionary) -> bool:
	for c: Vector2i in cells:
		if others.has(c + Vector2i.LEFT) or others.has(c + Vector2i.RIGHT) or others.has(c + Vector2i.UP) or others.has(c + Vector2i.DOWN):
			return true
	return false

## How much a layout wants edge [param e], walked from [param from], in its tree (lower first).
static func _edge_cost(e: Dictionary, from: String) -> float:
	var cost := 3.0
	match str(e.get("kind", "")):
		"path":
			cost = 0.0
		"branch":
			cost = 1.0
		"loop":
			cost = 2.0
	cost += 20.0 * e.get("requires", []).size()
	if e.get("one_way", false) and e.a != from:
		cost += 100.0
	return cost

func _place(plan: MDSProgressionGraph, order: Array[String], parent: Dictionary, idx: int, rooms: Array, adj: Array, centers: Array, root: int, state: Dictionary) -> bool:
	if idx >= order.size():
		return true
	state.budget -= 1
	if state.budget <= 0:
		return false
	var id := order[idx]
	var assign: Dictionary = state.assign
	var used: Dictionary = state.used
	var from: int = assign[parent[id]]
	var node := plan.get_node(id)
	var waiting := 0
	var placed_near: Array[int] = []
	var pulls: Array[int] = [] ## rooms of placed nodes two steps away through an unplaced one
	for n: Dictionary in plan.neighbors(id):
		if assign.has(n.to):
			if n.to != parent[id]:
				placed_near.append(assign[n.to])
		else:
			waiting += 1
			for m: Dictionary in plan.neighbors(n.to):
				if m.to != id and assign.has(m.to):
					pulls.append(assign[m.to])
	var options: Array = []
	for r: int in adj[from]:
		if used.has(r):
			continue
		var free := 0
		for q: int in adj[r]:
			if not used.has(q):
				free += 1
		if free < waiting:
			continue
		var score := 0.0
		var closes := 0
		for q in placed_near:
			if adj[r].has(q):
				score += 10.0
				closes += 1
		# Strict layouts close every loop or back up and try another way.
		if state.strict and closes < placed_near.size():
			continue
		score += mini(free - waiting, 2) * 1.5
		for q in pulls:
			score -= centers[r].distance_to(centers[q]) * 0.35
		score += centers[r].distance_to(centers[root]) * 0.08
		if profile.is_flowing() and not node.get("optional", false):
			score += (centers[r].x - centers[from].x) * 0.25
		score += _rng.randf() * 2.0
		options.append([score, r])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for k in mini(3, options.size()):
		var r: int = options[k][1]
		assign[id] = r
		used[r] = true
		if _place(plan, order, parent, idx + 1, rooms, adj, centers, root, state):
			return true
		assign.erase(id)
		used.erase(r)
		if state.budget <= 0:
			return false
	return false

func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: Variant = list[i]
		list[i] = list[j]
		list[j] = t

# --- Writing -------------------------------------------------------------------------------------

## The room type a plan node kind is written as ("" leaves it unset: a normal room).
static func room_type(kind: String) -> String:
	match kind:
		"start", "save":
			return "save"
		"hub":
			return "hub"
		"boss":
			return "boss"
		"item", "reward":
			return "treasure"
		"secret":
			return "secret"
	return ""

## Paint cells to a screen (the world's default room size) of [param world].
static func screen_cells(world: MDSWorld) -> Vector2i:
	return Vector2i((world.get_default_room_size() / world.get_paint_cell()).round()).max(Vector2i.ONE)

func _write(world: MDSWorld, plan: MDSProgressionGraph, area: String, laid: Dictionary) -> Dictionary:
	if not area.is_empty() and not world.has_area(area):
		world.add_area(area, area_color if area_color.a > 0.0 else MDSAreaGenerator.free_color(world, seed_value))
	var s := world.get_paint_cell()
	var rooms: Array = laid.rooms
	var cover: Dictionary = laid.cover
	var outline: PackedVector2Array = laid.outline
	var room_of: Dictionary = {}
	var ids: Array[String] = []
	for node_id in plan.get_node_ids():
		var cells: Dictionary = rooms[laid.assign[node_id]]
		var lo := Vector2i(2147483647, 2147483647)
		var hi := -lo
		for c: Vector2i in cells:
			lo = lo.min(c)
			hi = hi.max(c)
		var id := world.add_room(MDSAreaGenerator.room_base(area), Rect2(Vector2(lo) * s, Vector2(hi - lo + Vector2i.ONE) * s), layer, area)
		world.set_room_cells(id, cells)
		if not profile.screen_rooms and outline.size() >= 3 and MDSAreaGenerator._weight(cells, cover) < cells.size() - 0.001:
			world.set_room_shape(id, MDSAreaGenerator.room_outline(cells, outline, s))
		var node := plan.get_node(node_id)
		var type := room_type(str(node.kind))
		if not type.is_empty():
			world.set_room_value(id, "type", type)
		if not node.grants.is_empty():
			world.set_room_value(id, "grants", node.grants.duplicate())
		var gen := {"seed": seed_value, "version": VERSION, "node": node_id, "kind": node.kind, "segment": node.segment, "profile": profile.style_name}
		if not node.tags.is_empty():
			gen["tags"] = node.tags.duplicate()
		world.set_room_value(id, "gen", gen)
		if "escape" in node.tags:
			world.set_room_value(id, "notes", "Escape run: no way back.")
		room_of[node_id] = id
		ids.append(id)
	var share := func(c: Vector2i) -> float: return cover.get(c, 1.0)
	for e: Dictionary in plan.edges:
		var a: String = room_of[e.a]
		var b: String = room_of[e.b]
		var pair := MDSAreaTools.add_screen_door(world, a, b, rooms[laid.assign[e.a]], rooms[laid.assign[e.b]], screen_cells(world)) if profile.screen_rooms else MDSAreaTools.add_door(world, a, b, false, rooms[laid.assign[e.a]], rooms[laid.assign[e.b]], share)
		if pair.is_empty():
			continue
		if not e.requires.is_empty():
			world.set_gate_value(a, pair[0], "requires", e.requires.duplicate())
			world.set_gate_value(b, pair[1], "requires", e.requires.duplicate())
		if e.one_way:
			world.set_gate_value(a, pair[0], "one_way", true)
	if (set_start and world.get_start_room().is_empty()) or move_start:
		world.set_start_room(room_of[plan.start])
	# The game starts in this area: what the player has on arriving is what the game starts with.
	if world.get_start_room() in ids:
		world.set_start_abilities(held)
	if not area.is_empty():
		world.set_area_value(area, "gen", {"seed": seed_value, "version": VERSION, "profile": profile.to_dict(), "plan": plan.to_dict()})
	return {"rooms": ids, "room_of": room_of}
