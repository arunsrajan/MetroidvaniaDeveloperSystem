@tool
class_name MDSDungeonPopulate
extends RefCounted
## The dungeon generator's population step (see docs/plans/procedural_dungeon_generator_plan.md,
## 3.7): the objects of a generated room, from what its mission room is and holds.
##
## - what the room grants: an [MDSAbilityPickup] for an ability (the Gameplay Kit's ability data
##   when there is one of that id, else a new one), an [MDSPickup] for a key ([code]item:<id>[/code])
## - its role: an [MDSBoss] in an [MDSBossArena] in the boss room, an [MDSBench] in save rooms, an
##   [MDSShop] in shops, a health fragment or coins in treasure rooms without a grant, enemies in
##   normal, hub and challenge rooms (more in later spheres and larger rooms)
## - its gates: an [MDSGateBarrier] across the doorway of every gate with [code]requires[/code], and
##   an [MDSBreakable] wall across the doorway into a secret room.
##
## Objects stand on floors the player reaches: the room check's surfaces ([MDSRoomCheck]), away
## from the gates and the hazards. Pickups go as far from the gates as they can, benches and shops
## near the middle. Everything it places is marked ([constant META]), so populating again (Reroll
## contents) replaces it and leaves what a designer added.

const META := &"mds_dungeon_placed"
const ABILITY_DATA := "res://addons/MetroidvaniaDeveloperSystem/gameplay/data/%s.tres"
## Enemy templates by how far into the game a room is: the early ones first.
const ENEMIES := ["walker", "flyer", "charger", "turret", "ambusher"]
## Roles with enemies.
const FIGHT_ROLES: PackedStringArray = ["normal", "hub", "challenge", "corridor"]
## Nothing stands this close (px) to a gate, nor to a hazard.
const GATE_CLEAR := 112.0
const HAZARD_CLEAR := 48.0
## Never this close (px) to a gate.
const DOORSTEP := 56.0
## How thick (px) a barrier or a breakable wall across a doorway is.
const BAR := 24.0

var seed_value := 0


## The scene's objects for generated room [param id] of [param world], open in [param painter]
## (saved by the caller). [param host]: a node in the tree for the room check. Returns
## {placed: {kind: count}, issues}.
func populate(world: MDSWorld, id: String, painter: MDSRoomPainter, host: Node) -> Dictionary:
	var out := {"placed": {}, "issues": []}
	clear(painter)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, id, "populate"])
	var record: Dictionary = world.get_room_value(id, "generated", {})
	var role := str(record.get("role", "normal"))
	var t := float(record.get("sphere", 0)) / maxf(1.0, float(record.get("last_sphere", 1)))
	var spots := floor_spots(world, id, painter, host)
	var gates := _gate_points(world, id)
	var taken: Array[Vector2] = []

	# Locked doors and secret walls first: they don't need floors.
	for g: String in world.get_gates(id):
		var gate := world.get_gate(id, g)
		var requires: Array = gate.get("requires", [])
		var bar := doorway_rect(world, id, g, painter)
		if bar.size == Vector2.ZERO:
			continue
		if not requires.is_empty():
			var barrier := MDSGateBarrier.new()
			barrier.name = "Barrier_%s" % g
			barrier.requires = PackedStringArray(requires.map(func(r: Variant) -> String: return str(r)))
			_box(barrier, bar)
			_add(painter, barrier, out, "barrier")
		var to := str(gate.get("to", ""))
		if not to.is_empty() and world.has_room(to) and str(world.get_room_value(to, "type", "")) == "secret" and role != "secret":
			var wall := MDSBreakable.new()
			wall.name = "SecretWall_%s" % g
			wall.kind = "wall"
			wall.size = bar.size
			wall.position = bar.get_center()
			_add(painter, wall, out, "secret_wall")

	# What the room holds: abilities and keys, as far from the gates as there is floor.
	for grant: String in world.get_room_value(id, "grants", []):
		var spot := _pick(spots, gates, taken, "far", rng)
		if spot == Vector2.INF:
			out.issues.append("%s: no floor for %s" % [id, grant])
			continue
		taken.append(spot)
		var c := MDSAnnotations.parse_condition(grant)
		if c[0] == "item":
			var key := MDSPickup.new()
			var data := MDSItemData.new()
			data.id = str(c[1])
			data.display_name = str(c[1]).capitalize()
			data.category = MDSItemData.Category.KEY
			key.item = data
			key.persistent = true
			key.name = "Key_%s" % data.id
			key.position = spot + Vector2(0, -20)
			_add(painter, key, out, "key")
		elif c[0] == "ability":
			var pickup := MDSAbilityPickup.new()
			pickup.ability = ability_data(str(c[1]))
			pickup.name = "Ability_%s" % pickup.ability.id
			pickup.position = spot + Vector2(0, -24)
			_add(painter, pickup, out, "ability")

	match role:
		"boss":
			_boss(world, id, painter, spots, gates, taken, out, rng)
		"save", "entrance":
			var spot := _pick(spots, gates, taken, "middle", rng)
			if spot != Vector2.INF:
				taken.append(spot)
				var bench := MDSBench.new()
				bench.name = "Bench"
				bench.position = spot
				_add(painter, bench, out, "bench")
		"shop":
			var spot := _pick(spots, gates, taken, "middle", rng)
			if spot != Vector2.INF:
				taken.append(spot)
				var shop := MDSShop.new()
				shop.name = "Shop"
				shop.position = spot
				_add(painter, shop, out, "shop")
		"treasure", "secret":
			if (world.get_room_value(id, "grants", []) as Array).is_empty():
				var spot := _pick(spots, gates, taken, "far", rng)
				if spot != Vector2.INF:
					taken.append(spot)
					var prize: MDSPickup = MDSHealthUpgrade.new() if rng.randf() < 0.5 else MDSCurrencyPickup.new()
					prize.name = "Treasure"
					prize.position = spot + Vector2(0, -20)
					_add(painter, prize, out, "treasure")
	if role in FIGHT_ROLES:
		var area := world.get_room_bounds(id).get_area() / (576.0 * 324.0)
		var n := clampi(roundi(area * lerpf(0.4, 1.2, t) + (2.0 if role == "challenge" else 0.0)), 0 if t < 0.2 else 1, 6)
		var kinds := ENEMIES.slice(0, clampi(2 + roundi(t * (ENEMIES.size() - 2)), 2, ENEMIES.size()))
		for i in n:
			var spot := _pick(spots, gates, taken, "any", rng, 160.0)
			if spot == Vector2.INF:
				break
			taken.append(spot)
			var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
			var enemy := MDSRoomObjects.gameplay_object("enemy_" + kind, spot, spot.y)
			if enemy:
				enemy.name = "%s%d" % [kind.capitalize(), i + 1]
				_add(painter, enemy, out, "enemy")
	return out


## Takes out what an earlier populate placed (marked [constant META]).
static func clear(painter: MDSRoomPainter) -> void:
	var placed: Array[Node] = []
	for n in painter.root.find_children("*", "", true, false):
		if n.has_meta(META):
			placed.append(n)
	for n in placed:
		if is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.free()
	painter.dirty = true


## The Gameplay Kit's data of ability [param id] when there is one, else a new one of that id.
static func ability_data(id: String) -> MDSAbilityData:
	var path := ABILITY_DATA % id
	if ResourceLoader.exists(path):
		var res := load(path) as MDSAbilityData
		if res:
			return res
	var made := MDSAbilityData.new()
	made.id = id
	made.display_name = id.capitalize()
	return made


## Floor points (scene px, at the feet) the player reaches in room [param id], as the room check
## finds them, away from the hazards.
static func floor_spots(world: MDSWorld, id: String, painter: MDSRoomPainter, host: Node) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var check := MDSRoomCheck.new(world.get_setting("player", {}))
	check.passages = MDSRoomCheck.passages_from_world(world, id)
	check.room_rects.assign(world.get_local_rects(id))
	check.build_from_painter(painter, host)
	check.run(id)
	var hazards: Array[Rect2] = []
	for n in painter.root.find_children("*", "", true, false):
		if n is MDSHazard:
			var h := n as MDSHazard
			hazards.append(Rect2(h.position - h.size * 0.5, h.size).grow(HAZARD_CLEAR))
	for s: Dictionary in check.surfaces:
		if not s.reachable:
			continue
		for p: Vector2 in s.points:
			if not hazards.any(func(r: Rect2) -> bool: return r.has_point(p)):
				out.append(p)
	check.free_proxy()
	return out


## The open run of the doorway of gate [param gate] of room [param id] a tile into the room, as
## a rect (scene px) [constant BAR] thick: where a barrier or a breakable wall shuts it. Zero
## when the doorway is rock.
static func doorway_rect(world: MDSWorld, id: String, gate: String, painter: MDSRoomPainter) -> Rect2:
	var side := world.get_gate_side(id, gate)
	var pos := world.get_gate_local_pos(id, gate)
	var ts := painter.tile_size()
	var layer: TileMapLayer = painter.layers.Terrain
	var inward := {"left": Vector2(1, 0), "right": Vector2(-1, 0), "top": Vector2(0, 1), "bot": Vector2(0, -1)}
	if not inward.has(side):
		return Rect2()
	var into: Vector2 = inward[side]
	var c := painter.cell_at("Terrain", pos + into * ts * 1.5)
	var along := Vector2i(0, 1) if side in ["left", "right"] else Vector2i(1, 0)
	if layer.get_cell_source_id(c) >= 0:
		# The gate's middle may be off its opening: look a little along it.
		var found := false
		for d in [1, -1, 2, -2, 3, -3]:
			if layer.get_cell_source_id(c + along * d) < 0:
				c += along * d
				found = true
				break
		if not found:
			return Rect2()
	# The run of open cells along the doorway, inside the room's bounds.
	var cells := Rect2i(Vector2i.ZERO, Vector2i((world.get_room_bounds(id).size / ts).ceil()))
	var open := func(cell: Vector2i) -> bool: return cells.has_point(cell) and layer.get_cell_source_id(cell) < 0
	var a := c
	var b := c
	while open.call(a - along) and (a - c).length() < 8:
		a -= along
	while open.call(b + along) and (b - c).length() < 8:
		b += along
	var lo := layer.transform * layer.map_to_local(a) - ts * 0.5
	var hi := layer.transform * layer.map_to_local(b) + ts * 0.5
	var r := Rect2(lo, hi - lo)
	if side in ["left", "right"]:
		return Rect2(Vector2(r.get_center().x - BAR * 0.5, r.position.y), Vector2(BAR, r.size.y))
	return Rect2(Vector2(r.position.x, r.get_center().y - BAR * 0.5), Vector2(r.size.x, BAR))


func _boss(world: MDSWorld, id: String, painter: MDSRoomPainter, spots: Array[Vector2], gates: Array[Vector2], taken: Array[Vector2], out: Dictionary, rng: RandomNumberGenerator) -> void:
	var name := str(world.get_room_value(id, "boss", ""))
	if name.is_empty():
		return
	var spot := _pick(spots, gates, taken, "middle", rng, 160.0)
	if spot == Vector2.INF:
		out.issues.append("%s: no floor for the boss" % id)
		return
	taken.append(spot)
	var boss := MDSBoss.new()
	boss.name = name.to_pascal_case() if not name.to_pascal_case().is_empty() else "Boss"
	boss.boss_name = name
	var data := MDSEnemyData.new()
	data.id = name.to_snake_case()
	data.display_name = name
	var record: Dictionary = world.get_room_value(id, "generated", {})
	data.stats = MDSCombatStats.make(12 + 4 * int(record.get("sphere", 0)), 0, 1)
	data.currency_drop = Vector2i(30, 50)
	boss.data = data
	boss.attack_damage = 1
	boss.position = spot + Vector2(0, -boss.body_size.y * 0.5)
	_add(painter, boss, out, "boss")
	var arena := MDSBossArena.new()
	arena.name = "BossArena"
	var bounds := Rect2(Vector2.ZERO, world.get_room_bounds(id).size)
	arena.position = bounds.get_center()
	arena.size = bounds.size - Vector2(GATE_CLEAR, GATE_CLEAR) * 2.0
	_add(painter, arena, out, "arena")
	arena.boss = boss


## A spot of [param spots] not near a gate nor another placed object: "far" from the gates,
## "middle" of the room, or "any". In a room whose only floor is near its gates (a landing by a
## hole), as far from them as that floor goes, but not on the doorstep ([constant DOORSTEP]).
func _pick(spots: Array[Vector2], gates: Array[Vector2], taken: Array[Vector2], how: String, rng: RandomNumberGenerator, apart := 96.0) -> Vector2:
	var strict := _pick_clear(spots, gates, taken, how, rng, apart, GATE_CLEAR)
	if strict != Vector2.INF or how == "any":
		return strict
	return _pick_clear(spots, gates, taken, "far", rng, apart * 0.5, DOORSTEP)


func _pick_clear(spots: Array[Vector2], gates: Array[Vector2], taken: Array[Vector2], how: String, rng: RandomNumberGenerator, apart: float, clear: float) -> Vector2:
	var best := Vector2.INF
	var best_score := -INF
	var middle := Vector2.ZERO
	for s in spots:
		middle += s
	if not spots.is_empty():
		middle /= spots.size()
	for s in spots:
		var to_gate := INF
		for g in gates:
			to_gate = minf(to_gate, s.distance_to(g))
		if to_gate < clear or taken.any(func(o: Vector2) -> bool: return o.distance_to(s) < apart):
			continue
		var score := 0.0
		match how:
			"far":
				score = to_gate
			"middle":
				score = -s.distance_to(middle)
			_:
				score = rng.randf()
		if score > best_score:
			best_score = score
			best = s
	return best


static func _gate_points(world: MDSWorld, id: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for g in world.get_gates(id):
		out.append(world.get_gate_local_pos(id, g))
	return out


## A collision box of [param r] (scene px) on [param body], placed at its middle.
static func _box(body: Node2D, r: Rect2) -> void:
	body.position = r.get_center()
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = r.size
	shape.shape = rect
	body.add_child(shape)


func _add(painter: MDSRoomPainter, node: Node2D, out: Dictionary, kind: String) -> void:
	node.set_meta(META, kind)
	painter.root.add_child(node, true)
	_own(node, painter.root)
	painter.dirty = true
	out.placed[kind] = int(out.placed.get(kind, 0)) + 1


static func _own(node: Node, root: Node) -> void:
	node.owner = root
	if not node.scene_file_path.is_empty():
		return
	for c in node.get_children():
		_own(c, root)
