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
## Objects stand on floors the player reaches from the doors and gets back out from
## ([MDSRoomCheck]'s routes), away from the doors and from each other. Then each room is checked
## ([method MDSRoomCheck.run], routes included) for the player of [method player_for]: what blocks
## a passage, an exit out of reach, a door the player can't get to from another, a floor they
## drop onto and can't leave, an object out of reach or with no ground. A room that fails is
## painted again with more room for the player (taller tunnels, shorter climbs:
## [constant MDSRoomPainter.MARGIN_KEY]), up to [constant MAX_MARGIN], and the best kept.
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
## The most extra room (tiles) a room's cave is painted again with when the route check finds
## fault with it.
const MAX_MARGIN := 2
## The room check's kinds that stop the player getting through a room (see [method build]).
const BLOCKING: PackedStringArray = ["passage", "climb", "route", "unreachable", "pit", "placement"]

## The player generated rooms are made and checked for: the world's [code]settings.player[/code]
## when it has one, else an [MDSPlayer] as it comes ([method MDSRoomCheck.player_from_movement]:
## a 28 x 60 body that jumps about 90 px).
static func player_for(world: MDSWorld) -> Dictionary:
	var p: Dictionary = world.get_setting("player", {})
	return p if not p.is_empty() else MDSRoomCheck.player_from_movement()

## How many of [param issues] stop the player getting through ([constant BLOCKING]).
static func blocking_count(issues: Array) -> int:
	var n := 0
	for i: Dictionary in issues:
		if str(i.kind) in BLOCKING:
			n += 1
	return n

## Makes and paints a scene for each room of [param ids] that lacks one ([param path_for]: id ->
## scene path), in the cave style of its place in the plan ([method room_fills]); see
## [method MDSWorldSceneTools.generate_area_caves] for [param fills],
## [param tiles] and [param seed_value]), then places its objects ([method place_objects]) and
## checks it, painting it again with more room for the player where the check finds a way
## blocked (see the class description). [param host]: a node in the tree for the physics checks
## (empty: one is made under the tree's root). Returns {made, generated (room ids), failed (id ->
## why), placed (id -> [{kind, name, pos}]), issues (id -> [{kind, message, pos}]), margins (id ->
## the extra room its cave was painted with)}.
static func build(world: MDSWorld, ids: Array[String], path_for: Callable, fills: Dictionary = {}, tiles: TileSet = null, seed_value := 0, host: Node = null) -> Dictionary:
	var report := {"made": [], "generated": [], "failed": {}, "placed": {}, "issues": {}, "margins": {}}
	var own_host := host == null
	if own_host:
		host = _make_host()
	var player := player_for(world)
	for id in ids:
		var one: Array[String] = [id]
		var room := room_fills(world, id, fills)
		room["player"] = player
		# A new scene of a room whose area has its own tileset paints with it.
		var room_tiles := tiles
		var tiles_path := str(room.get(MDSRoomLooks.TILESET_KEY, ""))
		if not tiles_path.is_empty() and ResourceLoader.exists(tiles_path):
			var own := load(tiles_path) as TileSet
			if own:
				room_tiles = own
		# Solid on: the tiles of the room's looks, accent and frame collide.
		if room.get(MDSRoomLooks.SOLID_KEY, false) and room_tiles:
			if MDSRoomLooks.make_solid(room_tiles, MDSRoomLooks.rock_terrains(room)) > 0 and not room_tiles.resource_path.is_empty() and not room_tiles.resource_path.contains("::"):
				ResourceSaver.save(room_tiles, room_tiles.resource_path)
		# Tries: the cave as it comes, then with ledges put up where the check found the player
		# stuck (twice), then with more room, and ledges again.
		var tries := [[0, false], [0, true], [0, true], [1, false], [1, true], [MAX_MARGIN, false], [MAX_MARGIN, true]]
		var best_try := -1
		var best_count := 1 << 30
		var best_room: Dictionary = {}
		var last: Dictionary = {}
		var hints: Dictionary = {}
		var made_counted := false
		var tried := 0
		for t in tries.size():
			var margin: int = tries[t][0]
			if margin > MAX_MARGIN or (tries[t][1] and hints.get("stuck", []).is_empty()):
				continue
			room[MDSRoomPainter.MARGIN_KEY] = margin
			room[MDSRoomPainter.HINTS_KEY] = hints if tries[t][1] else {}
			var r := MDSWorldSceneTools.generate_area_caves(world, one, path_for, room, room_tiles, false, seed_value)
			if not made_counted:
				report.made.append_array(r.made)
				made_counted = true
			if not r.failed.is_empty():
				report.failed.merge(r.failed)
				last = {}
				break
			last = place_objects(world, id, room_tiles, host)
			tried = t
			if last.has("error"):
				break
			var count := blocking_count(last.issues)
			if count < best_count:
				best_count = count
				best_try = t
				best_room = room.duplicate()
			if count == 0:
				break
			# Stuck floors of this margin's cave so far (the same seed paints the same cave, so
			# the earlier ones still stand); none carried over to another margin.
			var next_margin: int = tries[t + 1][0] if t + 1 < tries.size() else -1
			if next_margin == margin:
				var all_stuck: Array = hints.get("stuck", []).duplicate()
				all_stuck.append_array(last.stuck)
				hints = {"stuck": all_stuck, "good": last.good}
			else:
				hints = {"stuck": last.stuck, "good": last.good}
		if last.is_empty():
			continue
		report.generated.append(id)
		if last.has("error"):
			report.failed[id] = last.error
			continue
		# The best try wasn't the last: painted again as it was.
		if best_try >= 0 and best_try != tried:
			room = best_room
			MDSWorldSceneTools.generate_area_caves(world, one, path_for, room, room_tiles, false, seed_value)
			last = place_objects(world, id, room_tiles, host)
		report.margins[id] = int(tries[maxi(0, best_try)][0])
		report.placed[id] = last.placed
		if not last.issues.is_empty():
			report.issues[id] = last.issues
	if own_host:
		host.queue_free()
	return report

## The cave fills for room [param id]: [param fills] with the cave style its area's
## [MDSStyleProfile] gives its place in the plan ([method MDSStyleProfile.cave_fills]: the path,
## hub or boss interior), and the look its area's Tiles pick for it ([method MDSRoomLooks.fills_for]:
## its terrain, accent and frame, and the area's tileset). A room the dungeon generator didn't make
## gets [param fills] as they are.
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
	# The room's look of its area's Tiles (see MDSRoomLooks), over the terrain it was given.
	out.merge(MDSRoomLooks.fills_for(world, id, profile), true)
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
	var check := MDSRoomCheck.new(player_for(world))
	check.check_routes = true
	check.room_rects = rects
	check.passages = passages
	check.build_from_painter(painter, host)
	check.run()
	# Where the player gets stuck and where not, for painting the cave again (see build).
	var stuck: Array = []
	var good: Array = []
	for f: Dictionary in check.surfaces:
		if f.get("round_trip", false):
			good.append_array(f.points)
		elif f.reachable:
			stuck.append_array(f.points)
	var spots := _spots(check, passages)
	var placed: Array = []
	var added: Array[Node] = []
	var taken: Array[Vector2] = []
	var no_room: Array = []
	var hybrid := MDSHybridRooms.wanted(room_fills(world, id, {}).get("cave", {}))
	for want: Dictionary in objects_for(world, id):
		# Cling grip in a Hybrid room: by where the player comes in, on that floor, as its shafts
		# are only climbed with it (see MDSHybridRooms.CLIMB_ABILITY).
		var climb := hybrid and str(want.kind) == "ability" and str(want.value) == MDSHybridRooms.CLIMB_ABILITY
		var at := _entry_spot(spots, taken, _entry_point(world, id, placed)) if climb else _pick(spots, taken, check)
		if is_nan(at.x):
			no_room.append(want.kind)
			continue
		taken.append(at)
		var node := _make(world, id, want, at, check)
		_add(painter.root, node, str(want.kind))
		added.append(node)
		placed.append({"kind": want.kind, "name": String(node.name), "pos": node.position})
	for b: Dictionary in barriers_for(world, id):
		var node := _barrier(painter.root, world, id, b, check)
		if node:
			added.append(node)
			placed.append({"kind": "barrier", "name": String(node.name), "pos": MDSRoomObjects.local_transform(node, painter.root).origin})
	# Rings to grapple where the cave was cut for them (see MDSRoomPainter.HOOKS_META).
	for at: Vector2 in painter.root.get_meta(MDSRoomPainter.HOOKS_META, PackedVector2Array()):
		var ring := MDSGrapplePoint.new()
		ring.name = "GrapplePoint"
		ring.position = at
		_add(painter.root, ring, "grapple_point")
		added.append(ring)
		placed.append({"kind": "grapple_point", "name": String(ring.name), "pos": at})
	# Checked again as the Issues tab does, with the objects standing in it. Where they bring no
	# collision of their own, the room's floors and walls are as the check found them, so it runs
	# again on its copy, with every jump it already tried answered from the first run.
	var again := added.all(func(n: Node) -> bool: return not MDSRoomCheck.adds_collision(n))
	var checked: Array = check.run_again_with_objects(painter.root, id, painter).duplicate() if again else []
	check.free_proxy()
	painter.dirty = true
	var err := painter.save()
	painter.free_instance()
	var issues: Array = []
	for kind in no_room:
		issues.append({"kind": "placement", "message": "%s: no floor the player reaches has room for the %s" % [id, kind], "pos": Vector2.ZERO})
	issues.append_array(checked if again else check_room(world, id, host))
	if own_host:
		host.queue_free()
	if err != OK:
		return {"error": "could not save %s (error %d)" % [path, err]}
	return {"placed": placed, "issues": issues, "stuck": stuck, "good": good}

## Checks room [param id]'s saved scene as the Issues tab does ([method MDSRoomCheck.run]): its
## passages, its standing objects and its climbs, and its routes ([member MDSRoomCheck.check_routes])
## for the player of [method player_for]. Returns [{kind, message, pos}].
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
		var c := MDSRoomCheck.new(player_for(world))
		c.check_routes = true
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
## first: those the player gets back out of the room from ([member MDSRoomCheck.check_routes]),
## else those reached, else floors it doesn't reach.
static func _spots(check: MDSRoomCheck, passages: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	# Floors the player gets to and back out from first, then those only reached, then the rest.
	for pass_i in 3:
		var floors := check.surfaces.filter(func(s: Dictionary) -> bool:
			match pass_i:
				0: return s.get("round_trip", false)
				1: return s.reachable and not s.get("round_trip", false)
			return not s.reachable)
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

## Where the player comes into room [param id] (scene-local): through its door from another area;
## in the game's start room, at its bench among [param placed] (where the game starts them), else
## the room's label; else its first door.
static func _entry_point(world: MDSWorld, id: String, placed: Array) -> Vector2:
	var area := world.get_room_area(id)
	var gates := world.get_gates(id)
	for g: String in gates:
		var to := str(gates[g].get("to", ""))
		if not to.is_empty() and world.has_room(to) and world.get_room_area(to) != area:
			return world.get_gate_local_pos(id, g)
	if world.get_start_room() == id:
		for p: Dictionary in placed:
			if str(p.kind) == "bench":
				return p.pos
		return world.get_room_label_pos(id) - world.get_origin(id)
	for g: String in gates:
		return world.get_gate_local_pos(id, g)
	return Vector2(NAN, NAN)

## The spot nearest [param entry] on its floor (within three tiles up or down), else nearest it,
## not one taken.
static func _entry_spot(spots: Array[Vector2], taken: Array[Vector2], entry: Vector2) -> Vector2:
	if is_nan(entry.x):
		return _pick(spots, taken, null)
	var best := Vector2(NAN, NAN)
	var best_d := INF
	for q in spots:
		if q in taken:
			continue
		var d := absf(q.x - entry.x) + maxf(0.0, absf(q.y - entry.y) - 96.0) * 8.0
		if d < best_d:
			best_d = d
			best = q
	return best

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
