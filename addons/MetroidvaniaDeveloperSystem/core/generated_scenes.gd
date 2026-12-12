@tool
class_name MDSGeneratedScenes
extends RefCounted
## Turns generated rooms into rooms that can be played: each room gets a scene, a cave painted
## through it ([method MDSWorldSceneTools.generate_area_caves]) and the gameplay objects its place
## in the plan calls for, read from the map:
## - a save room ([code]type[/code] save) gets an [MDSBench];
## - an ability it grants gets an [MDSAbilityPickup], a key ([code]item:<id>[/code]) an
##   [MDSPickup] of a key item, a lever ([code]flag:<id>[/code]) an [MDSSwitch];
## - a boss room gets an [MDSBossArena] across its floor with an [MDSBoss] in it;
## - a door with requirements gets an [MDSGateBarrier] just inside it, under its [MDSGate].
## Objects stand on floors the player reaches from the doors ([MDSRoomCheck]'s reachability),
## away from the doors and from each other. Then each room is checked ([method MDSRoomCheck.run]):
## what blocks a passage, an exit out of reach or an object with no ground is reported, as the
## Issues tab's Geometry check reports it.
##
## Objects it places carry [constant META] (their kind), so building again replaces them and keeps
## what was placed by hand. Plain data, no editor needed.
## [codeblock]
## var gen := MDSDungeonGenerator.new()
## var report := gen.generate(world, "The Ashen Depths")
## var built := MDSGeneratedScenes.build(world, report.rooms, func(id: String) -> String: return "res://rooms/%s.tscn" % id)
## print(built.placed, built.issues)
## [/codeblock]

## Metadata on the objects it places: what kind ("bench", "ability", "key", "lever", "boss",
## "barrier").
const META := &"mds_generated_object"
## How far (px) objects keep from the doors.
const DOOR_GAP := 160.0
## The space an object needs above its feet.
const OBJECT_SIZE := Vector2(64, 96)
## How far inside its door a barrier stands.
const BARRIER_INSET := 40.0
const BARRIER_THICKNESS := 32.0

## Makes and paints a scene for each room of [param ids] that lacks one ([param path_for]: id ->
## scene path), in the cave style of its place in the plan ([method room_fills]); see
## [method MDSWorldSceneTools.generate_area_caves] for [param fills],
## [param tiles] and [param seed_value]), then places its objects ([method place_objects]) and
## checks it. [param host]: a node in the tree for the physics checks (empty: one is made under
## the tree's root). Returns {made, generated (room ids), failed (id -> why), placed (id ->
## [{kind, name, pos}]), issues (id -> [{kind, message, pos}])}.
static func build(world: MDSWorld, ids: Array[String], path_for: Callable, fills: Dictionary = {}, tiles: TileSet = null, seed_value := 0, host: Node = null) -> Dictionary:
	var caves := {"made": [], "generated": [], "failed": {}}
	for id in ids:
		var one: Array[String] = [id]
		var r := MDSWorldSceneTools.generate_area_caves(world, one, path_for, room_fills(world, id, fills), tiles, false, seed_value)
		caves.made.append_array(r.made)
		caves.generated.append_array(r.generated)
		caves.failed.merge(r.failed)
	var report := {"made": caves.made, "generated": caves.generated, "failed": caves.failed, "placed": {}, "issues": {}}
	var own_host := host == null
	if own_host:
		host = _make_host()
	for id: String in caves.generated:
		var r := place_objects(world, id, tiles, host)
		if r.has("error"):
			report.failed[id] = r.error
			continue
		report.placed[id] = r.placed
		if not r.issues.is_empty():
			report.issues[id] = r.issues
	if own_host:
		host.queue_free()
	return report

## The cave fills for room [param id]: [param fills] with the cave style its area's
## [MDSStyleProfile] gives its place in the plan ([method MDSStyleProfile.cave_fills]: the path,
## hub or boss interior). A room the dungeon generator didn't make gets [param fills] as they are.
static func room_fills(world: MDSWorld, id: String, fills: Dictionary = {}) -> Dictionary:
	var out := fills.duplicate(true)
	var gen: Dictionary = world.get_room_value(id, "gen", {})
	var area: String = world.get_room_area(id)
	var area_gen: Dictionary = world.data.areas.get(area, {}).get("gen", {}) if world.data.areas.has(area) else {}
	if gen.is_empty() or not area_gen.has("profile"):
		return out
	var profile := MDSStyleProfile.from_dict(area_gen.profile)
	var cave: Dictionary = (out.get("cave", {}) as Dictionary).duplicate()
	cave.merge(profile.cave_fills(str(gen.get("kind", ""))).cave, true)
	out["cave"] = cave
	return out

## What a room's place in the plan calls for: [{kind, value}], kind "boss", "bench", "ability"
## (value: its id), "key" (value: the item id), "lever" (value: the flag), in the order they are
## placed. Doors are not listed ([method barriers_for]).
static func objects_for(world: MDSWorld, id: String) -> Array:
	var out: Array = []
	var type := str(world.get_room_value(id, "type", ""))
	if type == "boss":
		out.append({"kind": "boss", "value": str(world.get_room_value(id, "boss", ""))})
	if type == "save":
		out.append({"kind": "bench", "value": ""})
	for g in world.get_room_value(id, "grants", []):
		var grant := str(g)
		if grant.begins_with("item:"):
			out.append({"kind": "key", "value": grant.substr(5)})
		elif grant.begins_with("flag:"):
			out.append({"kind": "lever", "value": grant.substr(5)})
		elif not grant.contains(":") and not grant.is_empty():
			out.append({"kind": "ability", "value": grant})
	return out

## The doors of room [param id] that need a barrier: [{gate, requires}] for each gate with
## requirements on the map.
static func barriers_for(world: MDSWorld, id: String) -> Array:
	var out: Array = []
	var gates := world.get_gates(id)
	for g: String in gates:
		var req: Array = world.get_gate(id, g).get("requires", [])
		if not req.is_empty():
			out.append({"gate": g, "requires": PackedStringArray(req)})
	return out

## Places room [param id]'s objects in its scene and saves it, replacing objects placed before
## (those with [constant META]). Returns {placed: [{kind, name, pos}], issues: the room check's
## [{kind, message, pos}]} or {error}.
static func place_objects(world: MDSWorld, id: String, tiles: TileSet = null, host: Node = null) -> Dictionary:
	var path := world.get_scene_path(id)
	if path.is_empty():
		return {"error": "it has no scene"}
	var packed := MDSWorldSceneTools.load_fresh(path)
	var painter := MDSRoomPainter.open_packed(packed, path, tiles) if packed else null
	if not painter:
		return {"error": "could not open %s" % path}
	var own_host := host == null
	if own_host:
		host = _make_host()
	_remove_placed(painter.root)
	var rects := world.get_local_rects(id)
	var passages := MDSRoomCheck.passages_from_world(world, id)
	var check := MDSRoomCheck.new(world.get_setting("player", {}))
	check.room_rects = rects
	check.passages = passages
	check.build_from_painter(painter, host)
	check.run()
	var spots := _spots(check, passages)
	var placed: Array = []
	var taken: Array[Vector2] = []
	var no_room: Array = []
	for want: Dictionary in objects_for(world, id):
		var at := _pick(spots, taken, check)
		if is_nan(at.x):
			no_room.append(want.kind)
			continue
		taken.append(at)
		var node := _make(world, id, want, at, check)
		_add(painter.root, node, str(want.kind))
		placed.append({"kind": want.kind, "name": String(node.name), "pos": node.position})
	for b: Dictionary in barriers_for(world, id):
		var node := _barrier(painter.root, world, id, b, check)
		if node:
			placed.append({"kind": "barrier", "name": String(node.name), "pos": MDSRoomObjects.local_transform(node, painter.root).origin})
	check.free_proxy()
	painter.dirty = true
	var err := painter.save()
	painter.free_instance()
	var issues: Array = []
	for kind in no_room:
		issues.append({"kind": "placement", "message": "%s: no floor the player reaches has room for the %s" % [id, kind], "pos": Vector2.ZERO})
	issues.append_array(check_room(world, id, host))
	if own_host:
		host.queue_free()
	if err != OK:
		return {"error": "could not save %s (error %d)" % [path, err]}
	return {"placed": placed, "issues": issues}

## Checks room [param id]'s saved scene as the Issues tab does ([method MDSRoomCheck.run]): its
## passages, its standing objects and its climbs. Returns [{kind, message, pos}].
static func check_room(world: MDSWorld, id: String, host: Node = null) -> Array:
	var path := world.get_scene_path(id)
	if path.is_empty() or not ResourceLoader.exists(path):
		return []
	var own_host := host == null
	if own_host:
		host = _make_host()
	var packed := MDSWorldSceneTools.load_fresh(path)
	var issues: Array = []
	if packed:
		var scene := packed.instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
		scene.set_meta(&"fake_map", true)
		var c := MDSRoomCheck.new(world.get_setting("player", {}))
		c.room_rects = world.get_local_rects(id)
		c.passages = MDSRoomCheck.passages_from_world(world, id)
		c.build_from_scene(scene, host)
		issues = c.run(id)
		c.free_proxy()
		scene.free()
	if own_host:
		host.queue_free()
	return issues

static func _make_host() -> Node:
	var host := SubViewport.new()
	host.disable_3d = true
	host.size = Vector2i(4, 4)
	host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	return host

static func _remove_placed(root: Node) -> void:
	var gone: Array[Node] = []
	_find_placed(root, gone)
	for n in gone:
		n.get_parent().remove_child(n)
		n.free()

static func _find_placed(node: Node, out: Array[Node]) -> void:
	for c in node.get_children():
		if c.has_meta(META):
			out.append(c)
		else:
			_find_placed(c, out)

## Floor points the player reaches with room above them, away from the doors, the widest floors
## first; floors it doesn't reach when it reaches none.
static func _spots(check: MDSRoomCheck, passages: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for reach in [true, false]:
		var floors := check.surfaces.filter(func(s: Dictionary) -> bool: return s.reachable == reach)
		floors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.points.size() > b.points.size())
		for s: Dictionary in floors:
			for q: Vector2 in s.points:
				if not check.in_room(q + Vector2(0, -8)):
					continue
				var near := false
				for p: Dictionary in passages:
					if q.distance_to(p.pos) < DOOR_GAP:
						near = true
						break
				if near or not check.box_free(q + Vector2(0, -OBJECT_SIZE.y * 0.5 - 2.0), OBJECT_SIZE):
					continue
				out.append(q)
		if not out.is_empty():
			break
	return out

## The spot farthest from those taken (the first, widest floor's middle when none is).
static func _pick(spots: Array[Vector2], taken: Array[Vector2], _check: MDSRoomCheck) -> Vector2:
	if spots.is_empty():
		return Vector2(NAN, NAN)
	if taken.is_empty():
		return spots[spots.size() / 2] if spots.size() < 8 else spots[mini(spots.size() - 1, _middle_of_first(spots))]
	var best := Vector2(NAN, NAN)
	var best_d := -1.0
	for q in spots:
		var d := INF
		for t in taken:
			d = minf(d, q.distance_to(t))
		if d > best_d:
			best_d = d
			best = q
	return best

## The middle point of the first run of spots on one floor (consecutive, 16 px apart).
static func _middle_of_first(spots: Array[Vector2]) -> int:
	var end := 0
	while end + 1 < spots.size() and spots[end + 1].distance_to(spots[end]) <= 24.0:
		end += 1
	return end / 2

static func _add(root: Node, node: Node, kind: String) -> void:
	node.set_meta(META, kind)
	root.add_child(node, true)
	node.owner = root
	_own(node, root)

static func _own(node: Node, root: Node) -> void:
	for c in node.get_children():
		c.owner = root
		_own(c, root)

static func _make(world: MDSWorld, id: String, want: Dictionary, at: Vector2, check: MDSRoomCheck) -> Node2D:
	var value := str(want.value)
	match str(want.kind):
		"bench":
			var bench := MDSBench.new()
			bench.name = "Bench"
			bench.position = at
			return bench
		"ability":
			var pickup := MDSRoomObjects.gameplay_object("ability_pickup", at, at.y) as MDSAbilityPickup
			var path := MDSGameplay.DATA_DIR + "%s.tres" % value
			if ResourceLoader.exists(path):
				pickup.ability = load(path) as MDSAbilityData
			else:
				var data := MDSAbilityData.new()
				data.id = value
				data.display_name = value.capitalize()
				pickup.ability = data
			pickup.name = "Ability%s" % value.to_pascal_case()
			return pickup
		"key":
			var pickup := MDSRoomObjects.gameplay_object("item_pickup", at, at.y) as MDSPickup
			var item := MDSItemData.new()
			item.id = value
			item.display_name = MDSDungeonGenerator.requirement_label("item:" + value)
			item.category = MDSItemData.Category.KEY
			item.max_stack = 1
			pickup.item = item
			pickup.name = "Key%s" % value.to_pascal_case()
			return pickup
		"lever":
			var lever := MDSRoomObjects.gameplay_object("switch", at, at.y) as MDSSwitch
			lever.flag = value
			lever.name = "Lever%s" % value.to_pascal_case()
			return lever
		"boss":
			var arena := MDSRoomObjects.gameplay_object("boss_arena", at, at.y) as MDSBossArena
			var b := check.room_bounds()
			var margin := 96.0
			arena.size = Vector2(maxf(320.0, b.size.x - margin * 2.0), minf(arena.size.y, maxf(240.0, at.y - b.position.y - 32.0)))
			arena.position = Vector2(clampf(at.x, b.position.x + arena.size.x * 0.5, b.end.x - arena.size.x * 0.5), at.y - arena.size.y * 0.5)
			var boss := MDSBoss.new()
			var area := world.get_room_area(id)
			boss.boss_name = value if not value.is_empty() else ("%s Guardian" % area.trim_prefix("The ") if not area.is_empty() else "%s Guardian" % id.capitalize())
			boss.name = "Boss"
			boss.position = Vector2(arena.size.x * 0.25, arena.size.y * 0.5 - boss.body_size.y * 0.5)
			arena.add_child(boss, true)
			arena.boss = boss
			arena.name = "BossArena"
			return arena
	return null

## A barrier just inside door [param b] of the room, under its gate node, standing on the floor
## there (a bar across a door in the floor or ceiling).
static func _barrier(root: Node, world: MDSWorld, id: String, b: Dictionary, check: MDSRoomCheck) -> MDSGateBarrier:
	var gate := _gate_node(root, str(b.gate))
	var pos := world.get_gate_local_pos(id, b.gate)
	var side := world.get_gate_side(id, b.gate)
	var inward: Vector2 = MDSRoomCheck.INWARD.get(side, Vector2.ZERO)
	var barrier := MDSGateBarrier.new()
	barrier.name = "Barrier"
	var size := Vector2(BARRIER_THICKNESS, check.player_size.y + check.head_clearance)
	var center := pos + inward * BARRIER_INSET
	if side == "top" or side == "bot":
		size = Vector2(check.player_size.x * 4.0, BARRIER_THICKNESS)
		center = pos + inward * (BARRIER_THICKNESS * 0.5)
	else:
		var floor_y := MDSRoomDressing.floor_under(check, center + Vector2(0, size.y * 0.25))
		if not is_nan(floor_y):
			center.y = floor_y - size.y * 0.5
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	barrier.add_child(shape)
	if gate:
		barrier.position = MDSRoomObjects.local_transform(gate, root).affine_inverse() * center
		barrier.set_meta(META, "barrier")
		gate.add_child(barrier, true)
		barrier.owner = root
		_own(barrier, root)
	else:
		barrier.requires = b.requires
		barrier.position = center
		_add(root, barrier, "barrier")
	return barrier

static func _gate_node(node: Node, gate_name: String) -> MDSGate:
	for c in node.get_children():
		if c is MDSGate and (c as MDSGate).get_gate_name() == gate_name:
			return c
		var found := _gate_node(c, gate_name)
		if found:
			return found
	return null
