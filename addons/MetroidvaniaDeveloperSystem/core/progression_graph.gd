@tool
class_name MDSProgressionGraph
extends RefCounted
## The plan of an area before it has rooms: which places there are (nodes), how they join
## (edges), what each edge needs to pass and what each place gives. The procedural dungeon
## generator writes one ([MDSProgressionGenerator]) and then lays it out as rooms
## ([MDSDungeonGenerator]); you can also build one by hand and lay it out.
##
## A node is a Dictionary: {id, kind, grants (Array of grant strings: "dash", "item:key_1",
## "flag:lever_2"), optional (bool), segment (int: how many locks lie before it on the main
## path), tags (Array)}. Kinds: start, path, hub, save, boss, branch, reward (an empty item
## spot), item (a spot that holds a grant), loop, secret.
##
## An edge is a Dictionary: {a, b, requires (Array, the gate requirement strings of
## [MDSAnalysis.requirement_met]), one_way (bool: passable only from a to b), kind (path,
## branch, loop, shortcut)}.
##
## Plain data, no editor needed.
## [codeblock]
## var g := MDSProgressionGraph.new()
## g.add_node("start", "start")
## g.add_node("cliff", "path")
## g.add_node("dash_tree", "item", ["dash"])
## g.add_edge("start", "dash_tree")
## g.add_edge("start", "cliff", ["dash"])
## print(g.check().ok) # true: dash is found before the cliff needs it
## [/codeblock]

const KINDS: PackedStringArray = ["start", "path", "hub", "save", "boss", "branch", "reward", "item", "loop", "secret"]

var nodes: Dictionary = {} ## id -> node Dictionary
var edges: Array = [] ## edge Dictionaries
var start := ""
## Facts about how the plan was made (seed, style, locks); kept with it.
var meta: Dictionary = {}
var _order: Array[String] = [] ## node ids in the order they were added (stable output)
var _adj: Dictionary = {} ## id -> Array of {to, edge}; rebuilt when edges change
var _adj_edges := -1

func add_node(id: String, kind := "path", grants: Array = [], optional := false, segment := 0) -> Dictionary:
	var node := {"id": id, "kind": kind, "grants": grants.duplicate(), "optional": optional, "segment": segment, "tags": []}
	if not nodes.has(id):
		_order.append(id)
	nodes[id] = node
	if kind == "start" or start.is_empty() and _order.size() == 1:
		start = id
	return node

func has_node(id: String) -> bool:
	return nodes.has(id)

func get_node(id: String) -> Dictionary:
	return nodes.get(id, {})

func get_node_ids() -> Array[String]:
	return _order.duplicate()

func add_edge(a: String, b: String, requires: Array = [], one_way := false, kind := "path") -> Dictionary:
	var e := {"a": a, "b": b, "requires": requires.duplicate(), "one_way": one_way, "kind": kind}
	edges.append(e)
	_adj_edges = -1
	return e

func get_edge(a: String, b: String) -> Dictionary:
	for e: Dictionary in edges:
		if (e.a == a and e.b == b) or (e.a == b and e.b == a):
			return e
	return {}

func remove_edge(e: Dictionary) -> void:
	edges.erase(e)
	_adj_edges = -1

## The nodes joined to [param id]: Array of {to, edge}.
func neighbors(id: String) -> Array:
	if _adj_edges != edges.size():
		_adj.clear()
		for e: Dictionary in edges:
			if not _adj.has(e.a):
				_adj[e.a] = []
			if not _adj.has(e.b):
				_adj[e.b] = []
			_adj[e.a].append({"to": e.b, "edge": e})
			_adj[e.b].append({"to": e.a, "edge": e})
		_adj_edges = edges.size()
	return _adj.get(id, [])

func degree(id: String) -> int:
	return neighbors(id).size()

## Whether edge [param e] can be passed from node [param from] holding [param have]
## (grant -> count).
static func can_pass(e: Dictionary, from: String, have: Dictionary) -> bool:
	if e.get("one_way", false) and e.a != from:
		return false
	for r in e.get("requires", []):
		if not MDSAnalysis.requirement_met(str(r), have):
			return false
	return true

## The nodes reachable from the start holding [param have] (grant -> count), ignoring what
## the nodes give. id -> true.
func reachable(have: Dictionary, from := "") -> Dictionary:
	var root := from if not from.is_empty() else start
	var seen: Dictionary = {}
	if not nodes.has(root):
		return seen
	seen[root] = true
	var todo: Array[String] = [root]
	while not todo.is_empty():
		var id: String = todo.pop_back()
		for n: Dictionary in neighbors(id):
			if not seen.has(n.to) and can_pass(n.edge, id, have):
				seen[n.to] = true
				todo.append(n.to)
	return seen

## Hops from [param sources] to every node, ignoring requirements and one-way edges.
func distances(sources: Array) -> Dictionary:
	var dist: Dictionary = {}
	var queue: Array = []
	for s in sources:
		if nodes.has(s):
			dist[s] = 0
			queue.append(s)
	while not queue.is_empty():
		var id: String = queue.pop_front()
		for n: Dictionary in neighbors(id):
			if not dist.has(n.to):
				dist[n.to] = dist[id] + 1
				queue.append(n.to)
	return dist

## Plays the plan from the start, picking up everything reachable, round after round (the
## spheres of [MDSAnalysis]). Returns {ok (every node reached and every requirement met),
## spheres (Array of {index, nodes, gained}), unreached (node ids), missing (requirements no
## node grants), have (grant -> count at the end)}.
func check() -> Dictionary:
	var have: Dictionary = {}
	var taken: Dictionary = {}
	var spheres: Array = []
	var reached: Dictionary = {}
	var index := 0
	while true:
		var now := reachable(have)
		var new_nodes: Array[String] = []
		var gained: PackedStringArray = []
		for id in _order:
			if now.has(id) and not reached.has(id):
				reached[id] = true
				new_nodes.append(id)
		for id in _order:
			if not now.has(id) or taken.has(id):
				continue
			taken[id] = true
			for g in nodes[id].get("grants", []):
				have[g] = int(have.get(g, 0)) + 1
				gained.append(g)
		if new_nodes.is_empty() and gained.is_empty():
			break
		spheres.append({"index": index, "nodes": new_nodes, "gained": gained})
		index += 1
		if gained.is_empty():
			break
	var unreached: Array[String] = []
	for id in _order:
		if not reached.has(id):
			unreached.append(id)
	var missing: PackedStringArray = []
	for e: Dictionary in edges:
		for r in e.get("requires", []):
			if not MDSAnalysis.requirement_met(str(r), have) and not str(r) in missing:
				missing.append(str(r))
	return {"ok": unreached.is_empty() and missing.is_empty(), "spheres": spheres, "unreached": unreached, "missing": missing, "have": have}

## Node ids with one neighbour (dead ends), the start left out.
func dead_ends() -> Array[String]:
	var out: Array[String] = []
	for id in _order:
		if id != start and degree(id) == 1:
			out.append(id)
	return out

## How many independent loops the plan has (edges beyond a spanning tree).
func loop_count() -> int:
	var parent: Dictionary = {}
	for id in _order:
		parent[id] = id
	var loops := 0
	for e: Dictionary in edges:
		var a := _find(parent, e.a)
		var b := _find(parent, e.b)
		if a == b:
			loops += 1
		else:
			parent[a] = b
	return loops

static func _find(parent: Dictionary, id: String) -> String:
	while parent[id] != id:
		parent[id] = parent[parent[id]]
		id = parent[id]
	return id

## Every requirement the edges use, in order of first use.
func requirements() -> PackedStringArray:
	var out: PackedStringArray = []
	for e: Dictionary in edges:
		for r in e.get("requires", []):
			if not str(r) in out:
				out.append(str(r))
	return out

## Node ids whose grants include [param grant].
func sources_of(grant: String) -> Array[String]:
	var out: Array[String] = []
	for id in _order:
		if grant in nodes[id].get("grants", []):
			out.append(id)
	return out

func to_dict() -> Dictionary:
	var list: Array = []
	for id in _order:
		list.append(nodes[id].duplicate(true))
	return {"start": start, "nodes": list, "edges": edges.duplicate(true), "meta": meta.duplicate(true)}

static func from_dict(d: Dictionary) -> MDSProgressionGraph:
	var g := MDSProgressionGraph.new()
	for n: Dictionary in d.get("nodes", []):
		var node := g.add_node(str(n.get("id", "")), str(n.get("kind", "path")), n.get("grants", []), bool(n.get("optional", false)), int(n.get("segment", 0)))
		node.tags = n.get("tags", []).duplicate()
	for e: Dictionary in d.get("edges", []):
		g.add_edge(str(e.get("a", "")), str(e.get("b", "")), e.get("requires", []), bool(e.get("one_way", false)), str(e.get("kind", "path")))
	g.start = str(d.get("start", g.start))
	g.meta = d.get("meta", {}).duplicate(true)
	return g
