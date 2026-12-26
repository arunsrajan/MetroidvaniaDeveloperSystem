@tool
class_name MDSRoomCheck
extends RefCounted
## Physics-level checks of a room's real geometry: whether the player actually gets through.
## The room graph can say a door exists while rock closes it; these catch that.
##
## The room's collision (tile layers, solid freeform shapes, static bodies) is copied into a
## physics proxy under a host node (ideally a [SubViewport], which has a physics space of its
## own), and then:
## - [b]passages[/b]: every gate is open at its edge of the room, wide enough for the player;
## - [b]platforms[/b]: every platform is landed on at its top, with headroom above it;
## - [b]standing objects[/b] (save points, shops, NPCs...): ground under them, not buried;
## - [b]climbs[/b]: a player-sized body jumps from floor to floor, and every exit up out of the
##   room is reached from where the player comes in. The floors it reaches make the
##   reachability overlay of the Room view. Platform nodes count where they can be stood on
##   ([code]room_check_floors()[/code]: a moving platform along its route, an elevator at its stops
##   and between them), and a spring ([code]room_check_launch()[/code]) is an extra jump.
## The player is described by the world's [code]settings.player[/code] (size, jump velocity,
## gravity, run speed, head clearance), see [constant PLAYER_DEFAULTS].
##
## [codeblock]
## var check := MDSRoomCheck.new(world.get_setting("player", {}))
## check.passages = MDSRoomCheck.passages_from_world(world, room_id)
## check.room_rects = world.get_local_rects(room_id)
## check.build_from_scene(scene_instance, host)   # host: a node in the tree
## var issues := check.run()                        # [{kind, message, pos}]
## check.free_proxy()
## [/codeblock]

const GROUND := 1
const PLATFORM := 2
const DT := 1.0 / 60.0
## Player defaults: 32 x 64 body, a 700 px/s jump under 900 px/s² gravity (272 px high).
const PLAYER_DEFAULTS := {"size": [32.0, 64.0], "jump_velocity": 700.0, "gravity": 900.0, "run_speed": 300.0, "head_clearance": 90.0}
## Gates are tested this far (px) either side of their position along the room's edge.
const GATE_WINDOW := 256.0
## The most physics steps a climb may try, per room.
const MAX_JUMPS := 500
# l10n: text
const KINDS := {"passage": "Passage blocked", "headroom": "No headroom", "landing": "Platform can't be landed on", "floating": "Floating", "buried": "Buried", "climb": "Exit out of reach", "route": "No way through", "unreachable": "Out of reach", "pit": "Dead end"}
## The most jumps the route check ([member check_routes]) may try, per room.
const MAX_ROUTE_JUMPS := 6000

var player_size := Vector2(32, 64)
var jump_velocity := 700.0
var gravity := 900.0
var run_speed := 300.0
var head_clearance := 90.0

## The room's shape (scene-local rectangles).
var room_rects: Array[Rect2] = []
## Ways in and out: [{name, pos (scene-local), side ("left", "right", "top", "bot", "door"),
## requires (abilities it needs, optional)}].
var passages: Array = []
## Found by [method run]: [{kind, message, pos}].
var issues: Array = []
## Floors found by [method run]: [{points: PackedVector2Array, reachable: bool}]; with
## [member check_routes], those reached from a way in also have round_trip (the player gets back
## out of the room from there).
var surfaces: Array = []
## Platforms of the room: [{name, outline (scene-local)}].
var platforms: Array = []
## Objects that stand on the floor: [{name, feet}].
var standing: Array = []
## Springs: [{feet (scene-local), height}], extra jumps from where they stand.
var launchers: Array = []
## Straight shafts between two walls climbed with wall jump (scene-local Rect2s, from the room
## root's [constant MDSRoomPainter.WALL_SHAFTS_META]): the floors at a shaft's foot and at its
## top count as joined, and a ceiling passage at its top as reached from its foot.
var wall_shafts: Array = []
## Also check the routes through the room ([method run]): from where the player comes in through
## each passage, every other passage is reached and gone out through, every standing object is
## reached and left again, and no floor the player can get to (falling into a pit) leaves them
## with no way back to a passage. The way the player moves (walking, jumping, falling, at the
## size and jump set here) is all that counts: no abilities, so a passage that needs one
## ([code]requires[/code]) isn't checked as one the player gets out through, nor as one they
## come in through.
var check_routes := false

var proxy: Node2D
## Nodes (keys) whose bodies are left out of the physics copy (the dressing tools leave out the
## objects' own bodies, so an object never stands on itself).
var skip_nodes: Dictionary = {}
var _ground: StaticBody2D
var _platforms: StaticBody2D
var _probe: CharacterBody2D
var _space: PhysicsDirectSpaceState2D
var _jumps := 0
## What the physics copy has already answered, kept until the copy is built again (or the room's
## outline or the player changes), so a jump tried twice, in one run or in the next, is worked out
## once: [from, target, ...] -> the result of [method simulate_jump] or [method simulate_side],
## and x -> the floors of [method _floors_in_column].
var _jump_cache: Dictionary = {}
var _side_cache: Dictionary = {}
var _floor_cache: Dictionary = {}
var _cache_key: Array = []

func _init(settings: Dictionary = {}) -> void:
	configure(settings)

## Reads the player description ([code]settings.player[/code] of a world).
func configure(s: Dictionary) -> void:
	var d := PLAYER_DEFAULTS.duplicate()
	d.merge(s, true)
	var size: Variant = d.size
	player_size = Vector2(float(size[0]), float(size[1])) if size is Array and size.size() == 2 else Vector2(32, 64)
	jump_velocity = absf(float(d.jump_velocity))
	gravity = maxf(1.0, float(d.gravity))
	run_speed = maxf(1.0, float(d.run_speed))
	head_clearance = float(d.head_clearance)

## How high a jump reaches: v² / 2g.
static func max_jump_height(velocity: float, grav: float) -> float:
	return velocity * velocity / (2.0 * maxf(grav, 1.0))

func get_max_jump_height() -> float:
	return max_jump_height(jump_velocity, gravity)

## The player description (see [constant PLAYER_DEFAULTS]) of a player that moves by
## [param movement] ([MDSMovementConfig]) with a body of [param body] px: one jump speed and
## gravity that rise as high as its full jump ([method MDSMovementConfig.jump_height]) and stay in
## the air as long (its rise and fall, the heavier fall gravity included), its run speed, and the
## headroom its ceiling check needs. With no [param movement]: an [MDSPlayer] as it comes.
static func player_from_movement(movement: MDSMovementConfig = null, body := Vector2(28, 60)) -> Dictionary:
	var m := movement if movement else MDSMovementConfig.new()
	var height := maxf(1.0, m.jump_height())
	var air := maxf(0.05, m.rise_time() + m.fall_time())
	# H = v² / 2g and T = 2v / g give v = 4H / T and g = 8H / T².
	var v := 4.0 * height / air
	var g := 8.0 * height / (air * air)
	return {"size": [body.x, body.y], "jump_velocity": v, "gravity": g, "run_speed": m.max_run_speed, "head_clearance": body.y + 30.0}

# --- Passages ------------------------------------------------------------------------------------

## The gates of a world room as passages.
static func passages_from_world(world: MDSWorld, id: String) -> Array:
	var out: Array = []
	for g in world.get_gates(id):
		out.append({"name": g, "pos": world.get_gate_local_pos(id, g), "side": world.get_gate_side(id, g), "requires": world.get_gate(id, g).get("requires", [])})
	return out

## The passages of a MetSys room, in its scene's coordinates.
static func passages_from_metsys(model: MDSMapModel, room: MDSMapModel.Room, cell_size: Vector2) -> Array:
	var out: Array = []
	var sides := ["right", "bot", "left", "top"]
	for door: MDSMapModel.Door in model.doors.values():
		for end in [[door.a_room, door.a_cell, door.a_dir], [door.b_room, door.b_cell, (door.a_dir + 2) % 4]]:
			if end[0] != room:
				continue
			var cell: Vector3i = end[1]
			var local := Vector2(cell.x - room.min_cell.x, cell.y - room.min_cell.y)
			var pos := (local + Vector2(0.5, 0.5) + Vector2(MDSMapModel.FWD[end[2]]) * 0.5) * cell_size
			out.append({"name": "%s (%d,%d)" % [sides[end[2]], cell.x, cell.y], "pos": pos, "side": sides[end[2]]})
	return out

## A MetSys room's cells as scene-local rectangles.
static func rects_from_metsys(room: MDSMapModel.Room, cell_size: Vector2) -> Array[Rect2]:
	var cells: Dictionary = {}
	for c in room.cells:
		cells[Vector2i(c.x, c.y) - room.min_cell] = true
	return MDSGeometry.cells_to_rects(cells, cell_size)

# --- Proxy ---------------------------------------------------------------------------------------

## Builds the physics copy of a room scene instance (in the tree or not) under
## [param host], which must be in the tree.
func build_from_scene(root: Node, host: Node) -> void:
	_begin()
	wall_shafts = root.get_meta(MDSRoomPainter.WALL_SHAFTS_META, [])
	_add_node(root, root, false)
	_collect_standing(root)
	_finish(host)

## Builds the physics copy of the room the Room view is editing: its edited tile layers and
## shapes, and the rest of its scene.
func build_from_painter(painter: MDSRoomPainter, host: Node) -> void:
	_begin()
	wall_shafts = painter.root.get_meta(MDSRoomPainter.WALL_SHAFTS_META, [])
	for n in MDSRoomPainter.LAYER_ORDER:
		_add_tile_layer(painter.layers[n], painter.layers[n].transform)
	# Free tile pieces collide like their layer's tiles, wherever they were moved or turned.
	for piece in painter.tile_pieces():
		_add_tile_layer(piece, MDSRoomObjects.local_transform(piece, painter.items_root))
	for f in MDSFreeform.shapes_in(painter.items_root):
		_add_freeform(f, MDSRoomObjects.local_transform(f, painter.items_root))
	_add_node(painter.root, painter.root, true, painter)
	_collect_standing(painter.root, painter)
	_finish(host)

## The solid collision of the scene under [param root] (tile layers, solid freeform shapes, static
## bodies; one-way platforms left out), as outlines local to [param root]: what the check copies,
## without the physics copy. [MDSRoomNavigation] builds a room's navigation from it.
func solid_polygons(root: Node) -> Array[PackedVector2Array]:
	_begin()
	_add_node(root, root, false)
	var out: Array[PackedVector2Array] = []
	for c in _ground.get_children():
		if c is CollisionPolygon2D:
			var cp := c as CollisionPolygon2D
			if cp.build_mode == CollisionPolygon2D.BUILD_SOLIDS and cp.polygon.size() >= 3:
				out.append(cp.polygon)
		elif c is CollisionShape2D:
			var cs := c as CollisionShape2D
			if cs.shape is CircleShape2D or cs.shape is CapsuleShape2D or cs.shape is RectangleShape2D or cs.shape is ConvexPolygonShape2D:
				out.append(cs.transform * _shape_outline(cs.shape))
	free_proxy()
	return out

static func _shape_outline(shape: Shape2D) -> PackedVector2Array:
	if shape is ConvexPolygonShape2D:
		return (shape as ConvexPolygonShape2D).points
	if shape is CircleShape2D:
		var r := (shape as CircleShape2D).radius
		var pts := PackedVector2Array()
		for i in 12:
			pts.append(Vector2.from_angle(TAU * i / 12.0) * r)
		return pts
	return MDSGeometry.rect_polygon(shape.get_rect())

func free_proxy() -> void:
	if is_instance_valid(proxy):
		if proxy.get_parent():
			proxy.get_parent().remove_child(proxy)
		proxy.free()
	proxy = null
	_space = null

func _begin() -> void:
	free_proxy()
	_clear_cache()
	platforms.clear()
	standing.clear()
	launchers.clear()
	proxy = Node2D.new()
	proxy.name = "MDSRoomCheckProxy"
	_ground = StaticBody2D.new()
	_ground.collision_layer = GROUND
	_ground.collision_mask = 0
	proxy.add_child(_ground)
	_platforms = StaticBody2D.new()
	_platforms.collision_layer = PLATFORM
	_platforms.collision_mask = 0
	proxy.add_child(_platforms)

func _finish(host: Node) -> void:
	_probe = CharacterBody2D.new()
	_probe.collision_layer = 0
	_probe.collision_mask = GROUND | PLATFORM
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = player_size
	cs.shape = rect
	_probe.add_child(cs)
	_probe.position = Vector2(-1e6, -1e6)
	proxy.add_child(_probe)
	host.add_child(proxy)
	# A motion test makes the physics server take in the new shapes now, even where it isn't
	# stepping (the editor).
	_probe.test_move(_probe.global_transform, Vector2(0, 1))
	_space = proxy.get_world_2d().direct_space_state

## Whether a node of the painter's scene was hidden or removed in the Room view.
static func _gone(node: Node, painter: MDSRoomPainter) -> bool:
	return painter != null and painter.is_scene_node_hidden(node)

func _add_node(node: Node, root: Node, skip_painted: bool, painter: MDSRoomPainter = null) -> void:
	if MDSLegacy.has_meta_key(node, &"mds_blockout") or _gone(node, painter) or skip_nodes.has(node):
		return
	if node is MDSGateBarrier:
		return # a locked door: the check asks whether the way is there once it opens
	if node is TileMapLayer:
		if not skip_painted:
			_add_tile_layer(node, MDSRoomObjects.local_transform(node, root))
		return
	if node is MDSFreeform:
		if not skip_painted:
			_add_freeform(node, MDSRoomObjects.local_transform(node, root))
		return
	if node.has_method(&"room_check_floors") and node.process_mode != Node.PROCESS_MODE_DISABLED:
		var xf := MDSRoomObjects.local_transform(node, root)
		for f: Dictionary in _spaced_floors(node.room_check_floors(), xf):
			_add_polygon(f.outline, bool(f.get("one_way", true)))
		if not node.has_method(&"room_check_launch"):
			return
	if node.has_method(&"room_check_launch") and node.process_mode != Node.PROCESS_MODE_DISABLED:
		var l: Dictionary = node.room_check_launch()
		launchers.append({"feet": MDSRoomObjects.local_transform(node, root) * (l.feet as Vector2), "height": float(l.height)})
		return
	if (node is StaticBody2D or node is AnimatableBody2D) and node.process_mode != Node.PROCESS_MODE_DISABLED:
		for c in node.get_children():
			if c is CollisionShape2D or c is CollisionPolygon2D:
				_add_shape(c, MDSRoomObjects.local_transform(c, root), String(node.name))
	for c in node.get_children():
		_add_node(c, root, skip_painted, painter)

## A platform node's floors (scene-local), dropping the ones stacked closer than the player's
## height over another (a moving platform's route upward), which would leave no room to stand on
## either; the ends of the route are kept first.
func _spaced_floors(floors: Array, xf: Transform2D) -> Array:
	var order: Array = []
	if floors.size() > 2:
		order = [floors[0], floors[floors.size() - 1]] + floors.slice(1, floors.size() - 1)
	else:
		order = floors
	var kept: Array = []
	var boxes: Array[Rect2] = []
	for f: Dictionary in order:
		var poly: PackedVector2Array = xf * (f.outline as PackedVector2Array)
		var b := MDSGeometry.bounds(poly)
		var crowded := false
		for k in boxes:
			var dy := absf(k.position.y - b.position.y)
			if dy >= 4.0 and dy < player_size.y + 8.0 and b.position.x < k.end.x and k.position.x < b.end.x:
				crowded = true
				break
		if not crowded:
			boxes.append(b)
			kept.append({"outline": poly, "one_way": f.get("one_way", true)})
	return kept

func _add_polygon(poly: PackedVector2Array, one_way: bool, solids := true) -> void:
	var cp := CollisionPolygon2D.new()
	cp.build_mode = CollisionPolygon2D.BUILD_SOLIDS if solids else CollisionPolygon2D.BUILD_SEGMENTS
	cp.polygon = poly
	cp.one_way_collision = one_way
	(_platforms if one_way else _ground).add_child(cp)

func _add_tile_layer(layer: TileMapLayer, xform: Transform2D) -> void:
	if not layer.enabled or not layer.collision_enabled or not layer.tile_set or layer.tile_set.get_physics_layers_count() == 0:
		return
	var ts := layer.tile_set
	var half := Vector2(ts.tile_size) / 2.0
	var full: Dictionary = {}
	var one_way_full: Dictionary = {}
	for cell in layer.get_used_cells():
		if not MDSRoomPainter.is_cell_valid(layer, cell):
			continue # a tile the tileset no longer has (its source or the tile itself is gone)
		var td := layer.get_cell_tile_data(cell)
		if not td:
			continue
		var center := layer.map_to_local(cell)
		# A turned or flipped tile (alternative-tile flags) collides turned too.
		var alt := layer.get_cell_alternative_tile(cell)
		var turn := MDSRoomPainter.flags_basis(alt) if alt & MDSRoomPainter.TRANSFORM_FLAGS else Transform2D.IDENTITY
		for pl in ts.get_physics_layers_count():
			for pi in td.get_collision_polygons_count(pl):
				var pts := td.get_collision_polygon_points(pl, pi)
				var one_way := td.is_collision_polygon_one_way(pl, pi)
				if pts.size() == 4 and MDSGeometry.bounds(pts).is_equal_approx(Rect2(-half, half * 2.0)) and ts.tile_shape == TileSet.TILE_SHAPE_SQUARE and (not one_way or turn == Transform2D.IDENTITY):
					(one_way_full if one_way else full)[cell] = true
				elif pts.size() >= 3:
					var poly := PackedVector2Array()
					for p in pts:
						poly.append(xform * (center + turn * p))
					_add_polygon(poly, one_way)
	# Full tiles merged into rectangles (cell (x, y) covers (x, y) * tile_size).
	for cells in [full, one_way_full]:
		for r in MDSGeometry.cells_to_rects(cells, Vector2(ts.tile_size), layer.map_to_local(Vector2i.ZERO) - half):
			var poly := xform * MDSGeometry.rect_polygon(r)
			_add_polygon(poly, cells == one_way_full)
			if cells == one_way_full:
				platforms.append({"name": "%s tiles" % layer.name, "outline": poly})

func _add_freeform(f: MDSFreeform, xform: Transform2D) -> void:
	if not f.is_collider() or f.points.size() < 3:
		return
	var outline := f.get_outline()
	if not MDSGeometry.is_simple(outline):
		return # it collides with nothing in the game either
	var poly := xform * outline
	_add_polygon(poly, f.is_one_way())
	if f.is_platform() or f.is_one_way():
		platforms.append({"name": String(f.name), "outline": poly})

func _add_shape(c: Node2D, xform: Transform2D, body_name: String) -> void:
	if c is CollisionShape2D:
		var cs := c as CollisionShape2D
		if cs.disabled or not cs.shape:
			return
		var copy := CollisionShape2D.new()
		copy.shape = cs.shape
		copy.transform = xform
		copy.one_way_collision = cs.one_way_collision
		(_platforms if cs.one_way_collision else _ground).add_child(copy)
		if cs.one_way_collision:
			platforms.append({"name": body_name, "outline": xform * MDSGeometry.rect_polygon(cs.shape.get_rect())})
	else:
		var cp := c as CollisionPolygon2D
		if cp.disabled or cp.polygon.size() < 3:
			return
		var poly := xform * cp.polygon
		if cp.build_mode == CollisionPolygon2D.BUILD_SOLIDS and not MDSGeometry.is_simple(poly):
			return
		_add_polygon(poly, cp.one_way_collision, cp.build_mode == CollisionPolygon2D.BUILD_SOLIDS)
		if cp.one_way_collision:
			platforms.append({"name": body_name, "outline": poly})

func _collect_standing(root: Node, painter: MDSRoomPainter = null) -> void:
	for o in MDSRoomObjects.objects(root):
		if MDSRoomObjects.stands(o) and not _gone(o, painter):
			var feet := MDSRoomObjects.feet(o, root) + (painter.scene_offset(o) if painter else Vector2.ZERO)
			standing.append({"name": String(root.get_path_to(o)), "feet": feet})

# --- Queries -------------------------------------------------------------------------------------

func solid_at(p: Vector2, mask := GROUND) -> bool:
	var q := PhysicsPointQueryParameters2D.new()
	q.position = p
	q.collision_mask = mask
	return not _space.intersect_point(q, 1).is_empty()

func ray(a: Vector2, b: Vector2, mask := GROUND | PLATFORM) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(a, b, mask)
	return _space.intersect_ray(q)

func box_free(center: Vector2, size: Vector2, mask := GROUND) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	q.shape = r
	q.transform = Transform2D(0.0, center)
	q.collision_mask = mask
	return _space.intersect_shape(q, 1).is_empty()

func room_bounds() -> Rect2:
	if room_rects.is_empty():
		return Rect2()
	var b := room_rects[0]
	for r in room_rects:
		b = b.merge(r)
	return b

func in_room(p: Vector2) -> bool:
	for r in room_rects:
		if r.grow(1.0).has_point(p):
			return true
	return room_rects.is_empty()

# --- Checks --------------------------------------------------------------------------------------

## Runs every check on the built proxy. [param room_name] prefixes the messages.
func run(room_name := "") -> Array:
	issues.clear()
	surfaces.clear()
	_jumps = 0
	if not _space:
		return issues
	var key := [room_bounds(), player_size, jump_velocity, gravity, run_speed]
	if key != _cache_key:
		_clear_cache()
		_cache_key = key
	var prefix := room_name + ": " if not room_name.is_empty() else ""
	for p in passages:
		_check_passage(p, prefix)
	for pl in platforms:
		_check_platform(pl, prefix)
	for s in standing:
		_check_standing(s, prefix)
	if not room_rects.is_empty():
		_reachability(prefix)
		if check_routes:
			_routes(prefix)
	return issues

func _clear_cache() -> void:
	_jump_cache.clear()
	_side_cache.clear()
	_floor_cache.clear()
	_cache_key = []

## Runs the checks again after objects were added under [param root] (the scene or the painter's
## root the copy was built from, with [param painter] for the Room view) that bring no collision of
## their own ([method adds_collision]): their standing places are taken again, and every jump
## the last run tried is answered from what it found. Returns what [method run] returns.
func run_again_with_objects(root: Node, room_name := "", painter: MDSRoomPainter = null) -> Array:
	standing.clear()
	_collect_standing(root, painter)
	return run(room_name)

## Whether [param node] or a node under it gives the room something the check stands on, bumps
## into or is thrown by (as [method build_from_scene] takes them in): a body with collision, tiles,
## a freeform shape, a platform or a spring. A locked door's barrier doesn't count.
static func adds_collision(node: Node) -> bool:
	if node is MDSGateBarrier:
		return false
	if node is TileMapLayer or node is MDSFreeform or node.has_method(&"room_check_floors") or node.has_method(&"room_check_launch"):
		return true
	if node is StaticBody2D or node is AnimatableBody2D:
		for c in node.get_children():
			if c is CollisionShape2D or c is CollisionPolygon2D:
				return true
	for c in node.get_children():
		if adds_collision(c):
			return true
	return false

func _issue(kind: String, message: String, pos: Vector2) -> void:
	issues.append({"kind": kind, "message": message, "pos": pos})

const INWARD := {"left": Vector2.RIGHT, "right": Vector2.LEFT, "top": Vector2.DOWN, "bot": Vector2.UP}

func _check_passage(p: Dictionary, prefix: String) -> void:
	var pos: Vector2 = p.pos
	var side: String = p.side
	if not INWARD.has(side):
		var lifted := pos + Vector2(0, -player_size.y / 2.0 - 2.0)
		if not box_free(lifted, player_size * 0.9) and not box_free(pos, player_size * 0.9):
			_issue("passage", "%sdoor %s is inside terrain: the player can't stand in it" % [prefix, p.name], pos)
		return
	var along_x := side == "top" or side == "bot"
	var inward: Vector2 = INWARD[side]
	var lo := (pos.x if along_x else pos.y) - GATE_WINDOW
	var hi := (pos.x if along_x else pos.y) + GATE_WINDOW
	# Only along the room's own edge there.
	for r in room_rects:
		var on_edge := false
		match side:
			"left": on_edge = absf(r.position.x - pos.x) < 2.0 and pos.y >= r.position.y - 2.0 and pos.y <= r.end.y + 2.0
			"right": on_edge = absf(r.end.x - pos.x) < 2.0 and pos.y >= r.position.y - 2.0 and pos.y <= r.end.y + 2.0
			"top": on_edge = absf(r.position.y - pos.y) < 2.0 and pos.x >= r.position.x - 2.0 and pos.x <= r.end.x + 2.0
			"bot": on_edge = absf(r.end.y - pos.y) < 2.0 and pos.x >= r.position.x - 2.0 and pos.x <= r.end.x + 2.0
		if on_edge:
			lo = maxf(lo, r.position.x if along_x else r.position.y)
			hi = minf(hi, r.end.x if along_x else r.end.y)
			break
	var need := player_size.x + 16.0 if along_x else player_size.y + 8.0
	var best := 0.0
	var run_len := 0.0
	var t := lo + 2.0
	while t <= hi - 2.0:
		var probe := (Vector2(t, pos.y) if along_x else Vector2(pos.x, t)) + inward * 8.0
		if solid_at(probe):
			run_len = 0.0
		else:
			run_len += 4.0
			best = maxf(best, run_len)
		t += 4.0
	if best < need:
		_issue("passage", "%sgate %s is blocked by terrain: the widest opening along the %s edge near it is %d px, the player needs %d" % [prefix, p.name, side, int(best), int(need)], pos)

## The top of [param outline] at [param x] (going down), or INF.
static func _top_at(outline: PackedVector2Array, x: float) -> float:
	var b := MDSGeometry.bounds(outline)
	var y := MDSGeometry.solid_from(outline, x, b.position.y - 2.0, b.end.y + 1.0)
	return y if y < b.end.y else INF

func _check_platform(pl: Dictionary, prefix: String) -> void:
	var outline: PackedVector2Array = pl.outline
	var b := MDSGeometry.bounds(outline)
	var x := b.get_center().x
	var top := _top_at(outline, x)
	if top == INF:
		return
	var hit := ray(Vector2(x, top - 40.0), Vector2(x, top + 40.0))
	if hit.is_empty() or absf(hit.position.y - top) > 3.0:
		_issue("landing", "%splatform %s can't be landed on at its top (something covers it)" % [prefix, pl.name], Vector2(x, top))
		return
	var blocked := 0
	var center_blocked := false
	var least := head_clearance
	for k in 3:
		var xx: float = [x, lerpf(b.position.x, b.end.x, 0.25), lerpf(b.position.x, b.end.x, 0.75)][k]
		var t := _top_at(outline, xx)
		if t == INF:
			continue
		var up := ray(Vector2(xx, t - 3.0), Vector2(xx, t - head_clearance), GROUND)
		if not up.is_empty():
			blocked += 1
			center_blocked = center_blocked or k == 0
			least = minf(least, t - up.position.y)
	if center_blocked or blocked >= 2:
		_issue("headroom", "%splatform %s has %d px of headroom; the player needs %d" % [prefix, pl.name, int(least), int(head_clearance)], Vector2(x, top))

func _check_standing(s: Dictionary, prefix: String) -> void:
	var f: Vector2 = s.feet
	if solid_at(f + Vector2(0, -12.0)) and solid_at(f + Vector2(0, -player_size.y * 0.5)):
		_issue("buried", "%s%s is buried in terrain" % [prefix, s.name], f)
		return
	if ray(f + Vector2(0, -24.0), f + Vector2(0, 48.0)).is_empty():
		_issue("floating", "%s%s floats: no ground within 48 px under it" % [prefix, s.name], f)

# --- Reachability and climbs ----------------------------------------------------------------------

## Floors in a column: where solid starts with room for the player above, going down.
func _floors_in_column(x: float, b: Rect2) -> PackedFloat32Array:
	if _floor_cache.has(x):
		return _floor_cache[x]
	var out := PackedFloat32Array()
	var y := b.position.y + 2.0
	var was_solid := solid_at(Vector2(x + 0.31, y), GROUND | PLATFORM)
	while y < b.end.y + 48.0:
		y += 4.0
		var solid := solid_at(Vector2(x + 0.31, y), GROUND | PLATFORM)
		if solid and not was_solid:
			var hit := ray(Vector2(x + 0.31, y - 5.0), Vector2(x + 0.31, y + 1.0))
			var top: float = hit.position.y if not hit.is_empty() else y
			# A floor a little under the room's outline counts while the body stands in the room.
			if (in_room(Vector2(x, top - 4.0)) or in_room(Vector2(x, top - player_size.y * 0.5))) and box_free(Vector2(x, top - player_size.y / 2.0 - 1.5), Vector2(player_size.x * 0.6, player_size.y - 2.0)):
				out.append(top)
		was_solid = solid
	_floor_cache[x] = out
	return out

## Groups column floors into surfaces (runs of floor the player can walk along).
func _build_surfaces() -> void:
	var b := room_bounds()
	var step := 16.0
	var open: Array = [] # surfaces of the previous column
	var x := b.position.x + maxf(8.0, player_size.x * 0.5)
	while x <= b.end.x - maxf(8.0, player_size.x * 0.5):
		var next: Array = []
		for y in _floors_in_column(x, b):
			var joined: Dictionary = {}
			for s in open:
				var last: Vector2 = s.points[s.points.size() - 1]
				if absf(last.y - y) <= 12.0:
					joined = s
					break
			if joined.is_empty():
				joined = {"points": PackedVector2Array(), "reachable": false}
				surfaces.append(joined)
			else:
				open.erase(joined)
			var pts: PackedVector2Array = joined.points
			pts.append(Vector2(x, y))
			joined.points = pts
			next.append(joined)
		open = next
		x += step

func _surface_near(p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 40.0
	for s in surfaces:
		for q in s.points:
			var d: float = q.distance_to(p)
			if d < best_d:
				best_d = d
				best = s
	return best

## Where the player stands after coming in through a passage: down from just inside it.
func _arrival(p: Dictionary) -> Dictionary:
	var side: String = p.side
	var inward: Vector2 = INWARD.get(side, Vector2.ZERO)
	var start: Vector2 = p.pos + inward * maxf(48.0, player_size.x)
	if side == "bot":
		start = p.pos + Vector2(0, -player_size.y * 2.0)
	var hit := ray(start, start + Vector2(0, room_bounds().size.y + 200.0))
	if hit.is_empty() and side == "bot":
		# Up a floor doorway that is a straight shaft (climbed up its walls): onto the floor at
		# its top.
		for r: Rect2 in wall_shafts:
			if p.pos.x >= r.position.x - 4.0 and p.pos.x <= r.end.x + 4.0 and p.pos.y >= r.end.y - 48.0:
				for t in surfaces:
					if _at_shaft(t, r, r.position.y):
						return t
	return _surface_near(hit.position) if not hit.is_empty() else {}

func _reachability(prefix: String) -> void:
	_build_surfaces()
	if surfaces.is_empty():
		return
	var queue: Array = []
	for p in passages:
		var s := _arrival(p)
		if not s.is_empty() and not s.reachable:
			s.reachable = true
			queue.append(s)
	if queue.is_empty():
		var lowest: Dictionary = surfaces[0]
		for s in surfaces:
			if s.points[0].y > lowest.points[0].y:
				lowest = s
		lowest.reachable = true
		queue.append(lowest)
	var h := get_max_jump_height()
	while not queue.is_empty() and _jumps < MAX_JUMPS:
		var s: Dictionary = queue.pop_front()
		var springs := _launchers_on(s)
		for t in surfaces:
			if t.reachable:
				continue
			if (_may_reach(s, t, h) and _jump_between(s, t)) or _launch_to(springs, t):
				t.reachable = true
				queue.append(t)
		# Up a straight shaft's walls, from its foot to its top.
		for t in _shaft_tops(s):
			if not t.reachable:
				t.reachable = true
				queue.append(t)
	# Exits up out of the room.
	for p in passages:
		# A door that needs an ability (wall jump up a bare shaft) isn't climbed to without it.
		if p.side != "top" or not p.get("requires", []).is_empty():
			continue
		var out := false
		for s in surfaces:
			if s.reachable and _shaft_exit(s, p):
				out = true
				break
			if s.reachable and ((_may_exit(s, p, h) and _jump_out(s, p)) or _launch_out(_launchers_on(s), p)):
				out = true
				break
		if not out:
			var highest := INF
			for s in surfaces:
				if s.reachable:
					for q in s.points:
						highest = minf(highest, q.y)
			_issue("climb", "%sthe exit %s can't be reached by jumping (the highest floor the player reaches is %d px below it; a jump rises %d px)" % [prefix, p.name, int(highest - p.pos.y) if highest != INF else 0, int(h)], p.pos)

## The floors a player on [param s] climbs to up a straight shaft's walls ([member wall_shafts]):
## [param s] is at a shaft's foot (it runs under the shaft, near its bottom), and they are the
## floors beside or across the shaft's top.
func _shaft_tops(s: Dictionary) -> Array:
	var out: Array = []
	for r: Rect2 in wall_shafts:
		if not _at_shaft(s, r, r.end.y):
			continue
		for t in surfaces:
			if t != s and _top(t) < _top(s) and _at_shaft(t, r, r.position.y):
				out.append(t)
	return out

## Whether ceiling passage [param p] is at the top of a straight shaft whose foot is [param s].
func _shaft_exit(s: Dictionary, p: Dictionary) -> bool:
	for r: Rect2 in wall_shafts:
		if p.pos.x >= r.position.x - 4.0 and p.pos.x <= r.end.x + 4.0 and p.pos.y <= r.position.y + 48.0 and _at_shaft(s, r, r.end.y):
			return true
	return false

## Whether surface [param s] reaches within a few tiles of shaft [param r]'s columns, with its
## top near height [param y].
func _at_shaft(s: Dictionary, r: Rect2, y: float) -> bool:
	var a := _span(s)
	var near := r.size.x
	return a.y >= r.position.x - near and a.x <= r.end.x + near and absf(_top(s) - y) <= near

func _span(s: Dictionary) -> Vector2:
	return Vector2(s.points[0].x, s.points[s.points.size() - 1].x)

func _top(s: Dictionary) -> float:
	var y := INF
	for q in s.points:
		y = minf(y, q.y)
	return y

## Rough reach of a jump from [param s] to [param t]: not too high, not too far.
func _may_reach(s: Dictionary, t: Dictionary, h: float) -> bool:
	var rise := _top(s) - _top(t) # > 0: t is higher
	if rise > h - 4.0:
		return false
	var a := _span(s)
	var b := _span(t)
	var gap := maxf(0.0, maxf(b.x - a.y, a.x - b.y))
	var air := (jump_velocity + sqrt(maxf(0.0, jump_velocity * jump_velocity - 2.0 * gravity * rise))) / gravity
	return gap <= run_speed * air + player_size.x

func _may_exit(s: Dictionary, p: Dictionary, h: float) -> bool:
	var rise: float = _top(s) - p.pos.y
	if rise > h + player_size.y * 0.5:
		return false
	var a := _span(s)
	var gap := maxf(0.0, maxf(p.pos.x - a.y, a.x - p.pos.x))
	return gap <= run_speed * (2.0 * jump_velocity / gravity) + player_size.x

## The point of [param s] nearest x, kept a little inside its ends.
func _point_toward(s: Dictionary, x: float) -> Vector2:
	var best: Vector2 = s.points[0]
	for q in s.points:
		if absf(q.x - x) < absf(best.x - x):
			best = q
	return best

func _jump_between(s: Dictionary, t: Dictionary) -> bool:
	var tb := _span(t)
	var from_mid := (_span(s).x + _span(s).y) / 2.0
	for tries in 2:
		var tx := clampf(from_mid, tb.x + 8.0, tb.y - 8.0) if tb.y - tb.x > 16.0 else (tb.x + tb.y) / 2.0
		var from := _point_toward(s, tx) if tries == 0 else _point_toward(s, from_mid)
		var r := simulate_jump(from, tx)
		if r.landed and r.pos.x >= tb.x - 12.0 and r.pos.x <= tb.y + 12.0:
			var ty := _point_toward(t, r.pos.x).y
			if absf(r.pos.y - ty) <= 14.0:
				return true
	return false

## The springs that stand on surface [param s].
func _launchers_on(s: Dictionary) -> Array:
	var out: Array = []
	if launchers.is_empty():
		return out
	var a := _span(s)
	for l in launchers:
		var f: Vector2 = l.feet
		if f.x >= a.x - 16.0 and f.x <= a.y + 16.0 and absf(_point_toward(s, f.x).y - f.y) <= 20.0:
			out.append(l)
	return out

## Whether a spring of [param springs] launches the player onto surface [param t].
func _launch_to(springs: Array, t: Dictionary) -> bool:
	var tb := _span(t)
	for l in springs:
		var f: Vector2 = l.feet
		if f.y - _top(t) > float(l.height) + player_size.y * 0.5:
			continue
		var tx := clampf(f.x, tb.x + 8.0, tb.y - 8.0) if tb.y - tb.x > 16.0 else (tb.x + tb.y) / 2.0
		var r := simulate_jump(_point_toward_y(f), tx, -INF, sqrt(2.0 * gravity * float(l.height)))
		if r.landed and r.pos.x >= tb.x - 12.0 and r.pos.x <= tb.y + 12.0 and absf(r.pos.y - _point_toward(t, r.pos.x).y) <= 14.0:
			return true
	return false

## Whether a spring of [param springs] launches the player out through exit [param p].
func _launch_out(springs: Array, p: Dictionary) -> bool:
	for l in springs:
		if simulate_jump(_point_toward_y(l.feet), p.pos.x, p.pos.y, sqrt(2.0 * gravity * float(l.height))).exited:
			return true
	return false

## A spring's feet, just above the floor it stands on (so the jump starts clear of it).
func _point_toward_y(f: Vector2) -> Vector2:
	return f + Vector2(0, -0.5)

func _jump_out(s: Dictionary, p: Dictionary) -> bool:
	var from := _point_toward(s, p.pos.x)
	return simulate_jump(from, p.pos.x, p.pos.y).exited

## Jumps a player-sized body from a floor point toward [param target_x], steering in the
## air, at [param up] px/s (default: the jump velocity); with [param steer_above], straight up
## until the feet rise above that height. Returns {landed, exited (passed above [param exit_y]),
## pos (feet), peak (highest feet y)}.
func simulate_jump(from: Vector2, target_x: float, exit_y := -INF, up := -1.0, steer_above := INF) -> Dictionary:
	_jumps += 1
	var key := [from, target_x, exit_y, up, steer_above]
	if _jump_cache.has(key):
		return _jump_cache[key]
	var result := _simulate_jump(from, target_x, exit_y, up, steer_above)
	_jump_cache[key] = result
	return result

func _simulate_jump(from: Vector2, target_x: float, exit_y: float, up: float, steer_above: float) -> Dictionary:
	var half := player_size.y / 2.0
	_probe.global_position = from + Vector2(0, -half - 1.0)
	var vel := Vector2(0, -(jump_velocity if up < 0.0 else up))
	var peak := from.y
	var floor_y := room_bounds().end.y + 400.0
	var steering := steer_above == INF
	for i in 300:
		# With [param steer_above]: straight up until the feet are above it (or the jump tops out).
		if not steering and (_probe.global_position.y + half < steer_above - 2.0 or vel.y >= 0.0):
			steering = true
		vel.x = clampf((target_x - _probe.global_position.x) * 6.0, -run_speed, run_speed) if steering else 0.0
		vel.y = minf(vel.y + gravity * DT, 2000.0)
		var motion := vel * DT
		for k in 3:
			var col := _probe.move_and_collide(motion)
			if not col:
				break
			var n := col.get_normal()
			if n.y < -0.65 and vel.y >= 0.0 and i > 2:
				return {"landed": true, "exited": false, "pos": _probe.global_position + Vector2(0, half), "peak": peak}
			if n.y > 0.65:
				vel.y = maxf(vel.y, 0.0)
			motion = col.get_remainder().slide(n)
			vel = vel.slide(n)
		var feet := _probe.global_position.y + half
		peak = minf(peak, feet)
		if _probe.global_position.y < exit_y:
			return {"landed": false, "exited": true, "pos": _probe.global_position + Vector2(0, half), "peak": peak}
		if feet > floor_y:
			break
	return {"landed": false, "exited": false, "pos": _probe.global_position + Vector2(0, half), "peak": peak}

# --- Routes ---------------------------------------------------------------------------------------

## What [method run] found of the routes ([member check_routes]): {from (passage name -> the
## passage names gone out through from where it comes in), objects (standing object name ->
## {reached, back})}.
var routes: Dictionary = {}
var _edges: Dictionary = {} ## surface index -> [surface index] jumped or fallen to
var _route_jumps := 0

func _routes(prefix: String) -> void:
	routes = {"from": {}, "objects": {}}
	_edges.clear()
	_route_jumps = 0
	if surfaces.is_empty():
		return
	var h := get_max_jump_height()
	var arrive: Dictionary = {} ## passage name -> surface index
	for p in passages:
		var s := _arrival(p)
		if not s.is_empty():
			arrive[p.name] = surfaces.find(s)
	# The surfaces each passage is gone out through from.
	var exits: Dictionary = {} ## passage name -> {surface index: true}
	var any_exit: Dictionary = {}
	for p in passages:
		exits[p.name] = {}
		for i in surfaces.size():
			if _exit_from(surfaces[i], p, h):
				exits[p.name][i] = true
				any_exit[i] = true
	# Every passage to every other.
	var reached: Dictionary = {} ## every surface reached from a way in
	for p in passages:
		var gone: PackedStringArray = []
		routes.from[p.name] = gone
		if not arrive.has(p.name):
			_issue("route", "%sthe player coming in through %s has no floor to land on" % [prefix, p.name], p.pos)
			continue
		var reach := _reach_from([arrive[p.name]], h)
		reached.merge(reach)
		for q in passages:
			if q.name == p.name:
				continue
			var out := false
			for i: int in exits[q.name]:
				if reach.has(i):
					out = true
					break
			if out:
				gone.append(q.name)
			elif q.get("requires", []).is_empty() and p.get("requires", []).is_empty():
				# A door that needs an ability is got to and from with it.
				_issue("route", "%sno way from %s to %s: walking, jumping and falling, the player coming in through %s never gets out through %s" % [prefix, p.name, q.name, p.name, q.name], q.pos)
		routes.from[p.name] = gone
	# Pits: a floor reached with no way back out of the room from it. Each surface reached is
	# marked round_trip when the player gets back out from it.
	for i: int in reached:
		var back := passages.is_empty()
		if not back:
			for j: int in _reach_from([i], h):
				if any_exit.has(j):
					back = true
					break
		surfaces[i]["round_trip"] = back
		if not back:
			var at := _point_toward(surfaces[i], (_span(surfaces[i]).x + _span(surfaces[i]).y) / 2.0)
			if not _has_issue_near("pit", at):
				_issue("pit", "%sthe player can drop onto the floor at (%d, %d) and not get back out of the room from there" % [prefix, int(at.x), int(at.y)], at)
	# Standing objects: reached from a passage, and left again.
	for o in standing:
		var f: Vector2 = o.feet
		var hit := ray(f + Vector2(0, -24.0), f + Vector2(0, 64.0))
		var s := _surface_near(hit.position) if not hit.is_empty() else {}
		var idx := surfaces.find(s) if not s.is_empty() else -1
		var got := idx >= 0 and reached.has(idx)
		var back: bool = got and surfaces[idx].get("round_trip", false)
		routes.objects[o.name] = {"reached": got, "back": back}
		if not got and not arrive.is_empty():
			_issue("unreachable", "%s%s can't be reached from any way into the room" % [prefix, o.name], f)
		elif got and not back:
			_issue("pit", "%sthe player who reaches %s can't get back out of the room" % [prefix, o.name], f)

func _has_issue_near(kind: String, at: Vector2) -> bool:
	for i in issues:
		if i.kind == kind and (i.pos as Vector2).distance_to(at) < 64.0:
			return true
	return false

## Surfaces jumped or fallen to from surface [param i] (worked out once each).
func _edges_of(i: int, h: float) -> Array:
	if _edges.has(i):
		return _edges[i]
	var out: Array = []
	var s: Dictionary = surfaces[i]
	var springs := _launchers_on(s)
	for j in surfaces.size():
		if j == i or _route_jumps >= MAX_ROUTE_JUMPS:
			continue
		var t: Dictionary = surfaces[j]
		if _may_reach(s, t, h) or not springs.is_empty():
			_route_jumps += 1
			if (_may_reach(s, t, h) and (_walk_off(s, t) or _jump_between(s, t) or _jump_around(s, t))) or _launch_to(springs, t):
				out.append(j)
	for j in _drops_through(s):
		if j != i and not out.has(j):
			out.append(j)
	for t in _shaft_tops(s):
		var j := surfaces.find(t)
		if j != i and not out.has(j):
			out.append(j)
	_edges[i] = out
	return out

## The surfaces the player lands on dropping through [param s] where it is a one-way platform
## (down and jump, as [method MDSPlayer.try_drop_through] does): straight down from a few points
## of it, the body's width clear.
func _drops_through(s: Dictionary) -> Array:
	var out: Array = []
	var pts: PackedVector2Array = s.points
	if pts.is_empty():
		return out
	var picks: Array[Vector2] = [pts[pts.size() / 2]]
	if pts.size() > 2:
		picks.append_array([pts[1], pts[pts.size() - 2]])
	var b := room_bounds()
	for q in picks:
		var below := q + Vector2(0, 3)
		if not solid_at(below, PLATFORM) or solid_at(below, GROUND):
			continue
		# Through the platform (no thicker than the player is tall) to the next floor down.
		var land := INF
		for dx in [-player_size.x * 0.5 + 2.0, 0.0, player_size.x * 0.5 - 2.0]:
			var y := q.y + 3.0
			while y < q.y + player_size.y and solid_at(Vector2(q.x + dx, y), PLATFORM):
				y += 2.0
			var hit := ray(Vector2(q.x + dx, y + 1.0), Vector2(q.x + dx, b.end.y + 200.0))
			if hit.is_empty():
				land = INF
				break
			land = minf(land, hit.position.y)
		if land == INF or not box_free(Vector2(q.x, land - player_size.y * 0.5 - 1.0), player_size - Vector2(4, 4)):
			continue
		var t := _surface_near(Vector2(q.x, land))
		var j := surfaces.find(t)
		if j >= 0 and not out.has(j):
			out.append(j)
	return out

## Every surface reached from [param from] (surface indices), as a set.
func _reach_from(from: Array, h: float) -> Dictionary:
	var seen: Dictionary = {}
	var queue: Array = []
	for i: int in from:
		if i >= 0 and not seen.has(i):
			seen[i] = true
			queue.append(i)
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for j: int in _edges_of(i, h):
			if not seen.has(j):
				seen[j] = true
				queue.append(j)
	return seen

## A wider search for a jump from [param s] onto [param t] than [method _jump_between] tries:
## taking off from either end of [param s] and from beside either end of [param t] (so a ledge
## overhead is jumped past, not into), aiming at either end of [param t] or its middle, and
## jumping straight up first and steering only once above it.
func _jump_around(s: Dictionary, t: Dictionary) -> bool:
	var a := _span(s)
	var b := _span(t)
	# Take-off points every 16 px along the part of [param s] under and beside [param t], nearest
	# first, then the ends.
	var reach := player_size.x * 4.0 + 64.0
	var takeoffs: Array[float] = []
	var x := maxf(a.x, b.x - reach)
	while x <= minf(a.y, b.y + reach):
		takeoffs.append(x)
		x += 16.0
	var mid := (b.x + b.y) / 2.0
	takeoffs.sort_custom(func(p: float, q: float) -> bool: return absf(p - mid) < absf(q - mid))
	takeoffs.append_array([a.x, a.y])
	var aims: Array[float] = [mid]
	if b.y - b.x > 16.0:
		aims.append_array([b.x + 8.0, b.y - 8.0])
	var tried: Dictionary = {}
	var budget := 48
	for x0 in takeoffs:
		var from := _point_toward(s, x0)
		for tx in aims:
			for hold in [true, false]:
				var key := Vector3(from.x, tx, 1.0 if hold else 0.0)
				if tried.has(key):
					continue
				tried[key] = true
				budget -= 1
				if budget < 0:
					return false
				var r := simulate_jump(from, tx, -INF, -1.0, _top(t) if hold else INF)
				if r.landed and r.pos.x >= b.x - 12.0 and r.pos.x <= b.y + 12.0 and absf(r.pos.y - _point_toward(t, r.pos.x).y) <= 14.0:
					return true
	return false

## Whether walking off an end of [param s] (no jump) lands on [param t], below it.
func _walk_off(s: Dictionary, t: Dictionary) -> bool:
	if _top(t) <= _top(s):
		return false
	var a := _span(s)
	var b := _span(t)
	for end in [[a.x, -1.0], [a.y, 1.0]]:
		var x: float = end[0]
		var dir: float = end[1]
		var target := x + dir * maxf(player_size.x * 2.0, 48.0)
		if (dir < 0.0 and b.x > x) or (dir > 0.0 and b.y < x):
			continue
		var r := simulate_jump(_point_toward(s, x), clampf(target, b.x, b.y) if b.y - b.x > 1.0 else target, -INF, 0.01)
		if r.landed and r.pos.x >= b.x - 12.0 and r.pos.x <= b.y + 12.0 and absf(r.pos.y - _point_toward(t, r.pos.x).y) <= 14.0:
			return true
	return false

## Whether the player standing on [param s] gets out through passage [param p]: up through a top
## exit, sideways through a left or right one, down through a bottom one, or into a door.
func _exit_from(s: Dictionary, p: Dictionary, h: float) -> bool:
	var pos: Vector2 = p.pos
	var a := _span(s)
	match str(p.side):
		"top":
			return _shaft_exit(s, p) or (_may_exit(s, p, h) and _jump_out(s, p)) or _launch_out(_launchers_on(s), p)
		"left", "right":
			var out_dir := -1.0 if p.side == "left" else 1.0
			var gap := maxf(0.0, maxf(pos.x - a.y, a.x - pos.x))
			if gap > run_speed * (2.0 * jump_velocity / gravity) + player_size.x * 2.0:
				return false
			if pos.y < _top(s) - get_max_jump_height() - player_size.y:
				return false
			var from := _point_toward(s, pos.x)
			# Out once the body is in the gate's box across the doorway (the game moves the
			# player on from there), even where rock lies beyond the room's outline.
			var edge := pos.x - out_dir * (MDSWorldSceneTools.GATE_SIZE_ACROSS * 0.5 + player_size.x * 0.5 - 2.0)
			for up in [0.01, -1.0]:
				var r := simulate_side(from, pos.x + out_dir * player_size.x * 2.0, edge, out_dir, up)
				if r:
					return true
			return false
		"bot":
			var gap := maxf(0.0, maxf(pos.x - a.y, a.x - pos.x))
			if gap > run_speed * (2.0 * jump_velocity / gravity) + player_size.x * 2.0 or _top(s) > pos.y + 8.0:
				return false
			var from := _point_toward(s, pos.x)
			var r := simulate_jump(from, pos.x, -INF, 0.01)
			if not r.landed and r.pos.y > pos.y:
				return true
			# Walked off the floor's edge beside a wide opening, the body may still catch the edge
			# in the first steps: again from half a body further over it.
			if r.landed and absf(r.pos.y - from.y) < 4.0 and absf(pos.x - from.x) > player_size.x * 0.5:
				r = simulate_jump(from + Vector2(signf(pos.x - from.x) * player_size.x * 0.5, 0.0), pos.x, -INF, 0.01)
				if not r.landed and r.pos.y > pos.y:
					return true
			# Down through a one-way floor over the opening (down and jump).
			var q := _point_toward(s, pos.x)
			if absf(q.x - pos.x) > maxf(player_size.x, 32.0) or not solid_at(q + Vector2(0, 3), PLATFORM) or solid_at(q + Vector2(0, 3), GROUND):
				return false
			var y := q.y + 3.0
			while y < q.y + player_size.y and solid_at(Vector2(q.x, y), PLATFORM):
				y += 2.0
			var hit := ray(Vector2(q.x, y + 1.0), Vector2(q.x, pos.y + player_size.y))
			return hit.is_empty()
		_:
			for q in s.points:
				if absf(q.x - pos.x) <= maxf(player_size.x, 32.0) and absf(q.y - pos.y) <= player_size.y + 8.0:
					return true
			return false

## Jumps (at [param up] px/s; -1: a full jump) or walks off from [param from] toward
## [param target_x]; true once the body's middle passes [param edge_x] going [param dir].
func simulate_side(from: Vector2, target_x: float, edge_x: float, dir: float, up := -1.0) -> bool:
	_jumps += 1
	var key := [from, target_x, edge_x, dir, up]
	if _side_cache.has(key):
		return _side_cache[key]
	var result := _simulate_side(from, target_x, edge_x, dir, up)
	_side_cache[key] = result
	return result

func _simulate_side(from: Vector2, target_x: float, edge_x: float, dir: float, up: float) -> bool:
	var bottom := room_bounds().end.y + 200.0
	var half := player_size.y / 2.0
	_probe.global_position = from + Vector2(0, -half - 1.0)
	var vel := Vector2(0, -(jump_velocity if up < 0.0 else up))
	for i in 300:
		vel.x = clampf((target_x - _probe.global_position.x) * 6.0, -run_speed, run_speed)
		vel.y = minf(vel.y + gravity * DT, 2000.0)
		var motion := vel * DT
		for k in 3:
			var col := _probe.move_and_collide(motion)
			if not col:
				break
			var n := col.get_normal()
			if n.y < -0.65:
				vel.y = minf(vel.y, 0.0)
			elif n.y > 0.65:
				vel.y = maxf(vel.y, 0.0)
			motion = col.get_remainder().slide(n)
			vel = vel.slide(n)
		if (_probe.global_position.x - edge_x) * dir > 0.0:
			return true
		if _probe.global_position.y > bottom:
			break
	return false
