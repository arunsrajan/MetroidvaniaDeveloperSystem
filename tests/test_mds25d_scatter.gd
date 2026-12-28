extends "res://tests/test_case.gd"
## MDS 2.5D's scattered pieces (MDS25DScatterRule, MDS25DScatterPiece):
## - floors, walls, ceilings and behind the room; how many, how far apart, how deep; weights;
## - out of the player's way: behind where they walk, off doors, benches, hazards, pickups, pillars,
##   not into other ground;
## - 500 pieces alike are few nodes, split by chunk_size; pieces with scripts or lights stay nodes;
## - the tilt, bends and rings of the mapping; the art style; the same seed, the same room;
## - a kit without the rule, and the other rules' picks, are as they were.

## Shows a rule's context after the rules before it.
class NoteRule extends MDS25DRule:
	var ctx: MDS25DBuildContext
	func apply(c: MDS25DBuildContext) -> void:
		ctx = c

func _run() -> void:
	_floor()
	_out_of_the_way()
	_other_surfaces()
	_many()
	_own_scenes()
	_bent()
	_leaves_others()

func _body(room: Node2D, r: Rect2, one_way := false) -> void:
	var body := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	cs.one_way_collision = one_way
	body.add_child(cs)
	room.add_child(body)

## A floor 4000 px long with a wall standing on it, a ceiling and a one-way platform.
func _room() -> Node2D:
	var room := Node2D.new()
	_body(room, Rect2(0, 640, 4000, 400))
	_body(room, Rect2(3000, 300, 300, 340))
	_body(room, Rect2(0, -200, 4000, 200))
	_body(room, Rect2(800, 420, 600, 24), true)
	return room

func _rule(prop := "rock", size := 0.5) -> MDS25DScatterRule:
	var rule := MDS25DScatterRule.new()
	var piece := MDS25DScatterPiece.new()
	piece.prop = prop
	piece.size = size
	rule.pieces = [piece]
	rule.density = 20.0
	return rule

## Builds [param room] with a kit running [param rules]: {root, list (what was scattered), ctx}.
func _build(room: Node2D, rules: Array, mapping: MDS25DMapping = null, chunk := 2048.0) -> Dictionary:
	var style := MDS25DRoomStyle.new()
	style.chunk_size = chunk
	style.kit = MDS25DRoomKit.preset("sandstone")
	var note := NoteRule.new()
	style.kit.rules.assign(rules + [note])
	var root := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(0, 0, 4000, 1040), mapping)
	return {"root": root, "list": note.ctx.result(&"scatter", []), "ctx": note.ctx}

func _floor() -> void:
	var room := _room()
	var got := _build(room, [_rule()])
	var list: Array = got.list
	check(list.size() > 60 and list.size() <= 93, "pieces stand on the floors, about 20 to 1000 px (%d)" % list.size())
	check(list.all(func(p: Dictionary) -> bool: return p.at.y in [640.0, 300.0, 420.0]), "...on their tops")
	check(not list.any(func(p: Dictionary) -> bool: return p.at.y == 640.0 and p.at.x > 3000.0 and p.at.x < 3300.0), "...none on the floor inside the wall that stands on it")
	check([640.0, 300.0, 420.0].all(func(y: float) -> bool: return list.any(func(p: Dictionary) -> bool: return p.at.y == y)), "...on each of them")
	check(list.all(func(p: Dictionary) -> bool: return p.depth.y <= -0.35 + 0.001 and p.depth.x >= -3.0 - 1.0), "all behind where the player walks, on the ground")
	check(got.root.get_node(^"Kit").get_meta(&"mds25d_kit").scatter == list.size(), "their number is with the kit's others")
	var near := false
	for i in list.size():
		for k in i:
			if list[i].at.y == list[k].at.y:
				var d := Vector3(list[i].at.x - list[k].at.x, 0, (list[i].transform.origin.z - list[k].transform.origin.z) * 64.0)
				near = near or d.length() < 24.0
	check(not near, "none nearer to another than the spacing")
	var again := _build(room, [_rule()])
	check(again.list.map(_at) == list.map(_at), "the same seed strews them alike")
	var other := _rule()
	other.seed_offset = 1
	var moved := _build(room, [other])
	check(moved.list.map(_at) != list.map(_at), "...another seed_offset not")
	var wide := _rule()
	wide.edge_distance = 200.0
	var in_from := _build(room, [wide])
	check(in_from.list.all(func(p: Dictionary) -> bool: return p.at.y != 420.0 or (p.at.x > 1000.0 and p.at.x < 1200.0)) and not in_from.list.any(func(p: Dictionary) -> bool: return p.at.y == 300.0), "edge_distance keeps them from the ends, and off a top too short for it")
	# Weights.
	var both := _rule()
	both.density = 40.0
	both.spacing = 0.0
	var rare := MDS25DScatterPiece.new()
	rare.prop = "crystal"
	rare.size = 0.5
	rare.weight = 0.25
	var never := MDS25DScatterPiece.new()
	never.weight = 0.0
	both.pieces.append_array([rare, never])
	var mixed := _build(room, [both])
	var few: int = mixed.list.filter(func(p: Dictionary) -> bool: return p.piece == rare).size()
	check(few > 0 and few < mixed.list.size() * 0.4 and not mixed.list.any(func(p: Dictionary) -> bool: return p.piece == never), "pieces come by their weight (%d of %d)" % [few, mixed.list.size()])
	var none := _build(room, [MDS25DScatterRule.new()])
	check(none.list.is_empty() and none.root.get_node_or_null(^"Kit/Scatter") == null, "a rule without pieces builds nothing")
	for g: Dictionary in [got, again, moved, in_from, mixed, none]:
		g.root.free()
	room.free()

func _at(p: Dictionary) -> Transform3D:
	return p.transform

func _out_of_the_way() -> void:
	var room := _room()
	var bench := MDSBench.new()
	bench.position = Vector2(400, 640)
	room.add_child(bench)
	var spikes := MDSHazard.new()
	spikes.size = Vector2(200, 40)
	spikes.position = Vector2(1800, 620)
	spikes.travel = Vector2(400, 0)
	room.add_child(spikes)
	var gate := MDSGate.new()
	gate.position = Vector2(2700, 560)
	var cs := CollisionShape2D.new()
	cs.shape = RectangleShape2D.new()
	(cs.shape as RectangleShape2D).size = Vector2(60, 160)
	gate.add_child(cs)
	room.add_child(gate)
	var gem := MDSPickup.new()
	gem.position = Vector2(2400, 600)
	room.add_child(gem)
	var rule := _rule()
	rule.density = 60.0
	rule.spacing = 4.0
	rule.keep_place = true
	var got := _build(room, MDS25DRoomKit.built_in_rules() + [rule])
	var ctx: MDS25DBuildContext = got.ctx
	check(ctx.objects().size() == 4, "the room's bench, hazard, door and pickup are known (%s)" % [ctx.objects()])
	check(ctx.objects().any(func(r: Rect2) -> bool: return r.position.x == 1700.0 and r.end.x == 2300.0), "...the hazard's place with where it travels")
	check(got.list.size() > 50 and got.list.all(func(p: Dictionary) -> bool: return ctx.objects().all(func(r: Rect2) -> bool: return not r.grow(24.0).intersects(p.rect))), "nothing stands by them (%d pieces)" % got.list.size())
	var pillars: Array = ctx.result(&"pillars")
	check(got.list.all(func(p: Dictionary) -> bool: return pillars.all(func(c: Dictionary) -> bool: return not (c.rect as Rect2).intersects(p.rect) or c.depth.x >= p.depth.y or p.depth.x >= c.depth.y)), "...nor in the kit's pillars")
	check(not ctx.is_free(got.list[0].rect, got.list[0].depth), "keep_place keeps their places from later rules")
	rule.keep_clear = -1.0
	var close := _build(room, [rule])
	check(close.list.any(func(p: Dictionary) -> bool: return ctx.objects().any(func(r: Rect2) -> bool: return r.intersects(p.rect))), "keep_clear below 0 doesn't look")
	# Tall ones don't stand up through what is over them.
	var tall := _rule("tree", 5.0)
	tall.scale_min = 1.0
	var trees := _build(room, [tall])
	check(not trees.list.is_empty() and trees.list.all(func(p: Dictionary) -> bool: return p.at.y == 640.0 and (p.rect.end.x < 800.0 or p.rect.position.x > 1400.0)), "a tree 5 m tall stands clear of the platform (%d)" % trees.list.size())
	var front := _rule("grass", 0.3)
	front.in_front = true
	front.depth_near = -0.5
	front.depth_far = 0.0
	var grass := _build(room, [front])
	check(not grass.list.is_empty() and grass.list.all(func(p: Dictionary) -> bool: return p.transform.origin.z >= 0.0 and p.transform.origin.z <= 0.6), "in_front: up to the front of the ground")
	front.in_front = false
	var held := _build(room, [front])
	check(held.list.is_empty(), "...without it, none there")
	for g: Dictionary in [got, close, trees, grass, held]:
		g.root.free()
	room.free()

func _other_surfaces() -> void:
	var room := _room()
	var rule := _rule("stalagmite", 0.6)
	rule.surface = MDS25DScatterRule.Surface.CEILING
	var hung := _build(room, [rule])
	check(hung.list.any(func(p: Dictionary) -> bool: return p.at.y == 0.0) and hung.list.all(func(p: Dictionary) -> bool: return (p.transform.basis.y as Vector3).normalized().is_equal_approx(Vector3.DOWN)), "they hang from ceilings (%d)" % hung.list.size())
	rule.surface = MDS25DScatterRule.Surface.WALL
	rule.density = 60.0
	var on_wall := _build(room, [rule])
	var left: Array = on_wall.list.filter(func(p: Dictionary) -> bool: return p.at.x == 3000.0)
	check(not left.is_empty() and left.all(func(p: Dictionary) -> bool: return (p.transform.basis.y as Vector3).normalized().is_equal_approx(Vector3.LEFT) and p.at.y > 300.0 and p.at.y < 640.0), "...and stand out from walls (%d)" % left.size())
	check(hung.list.all(func(p: Dictionary) -> bool: return p.at.y < 1040.0), "...none under the lowest ground, outside the room")
	check(on_wall.list.all(func(p: Dictionary) -> bool: return (p.transform.basis as Basis).determinant() > 0.0) and hung.list.all(func(p: Dictionary) -> bool: return (p.transform.basis as Basis).determinant() > 0.0), "none inside out")
	rule = _rule("pine", 3.0)
	rule.surface = MDS25DScatterRule.Surface.BACKGROUND
	rule.depth_near = 1.0
	rule.depth_far = 4.0
	var behind := _build(room, [rule])
	check(behind.list.size() > 60 and behind.list.all(func(p: Dictionary) -> bool: return p.depth.y <= -4.0 + 0.001 and p.depth.y >= -7.0 - 0.001), "BACKGROUND: behind the ground (%d)" % behind.list.size())
	# A slope: straight up, or straight out from it.
	var hill := Node2D.new()
	var body := StaticBody2D.new()
	var cp := CollisionPolygon2D.new()
	cp.polygon = PackedVector2Array([Vector2(0, 600), Vector2(1200, 200), Vector2(1200, 800), Vector2(0, 800)])
	body.add_child(cp)
	hill.add_child(body)
	rule = _rule()
	var up := _build(hill, [rule])
	check(up.list.size() > 10 and up.list.all(func(p: Dictionary) -> bool: return (p.transform.basis.y as Vector3).normalized().is_equal_approx(Vector3.UP) and absf(p.at.y - (600.0 - p.at.x / 3.0)) < 0.1), "on a slope they stand straight (%d)" % up.list.size())
	rule.follow_slope = true
	var out := _build(hill, [rule])
	check(out.list.size() > 10 and out.list.all(func(p: Dictionary) -> bool: return (p.transform.basis.y as Vector3).normalized().is_equal_approx(Vector3(-1, 3, 0).normalized())), "...or out from it")
	for g: Dictionary in [hung, on_wall, behind, up, out]:
		g.root.free()
	hill.free()
	room.free()

func _nodes(root: Node, type: String) -> Array:
	return root.get_node(^"Kit/Scatter").find_children("*", type, true, false)

func _many() -> void:
	var room := Node2D.new()
	_body(room, Rect2(0, 640, 4000, 400))
	var rule := _rule()
	rule.density = 125.0
	rule.spacing = 4.0
	var got := _build(room, [rule])
	var many := _nodes(got.root, "MultiMeshInstance3D")
	check(got.list.size() >= 490, "about 500 pieces (%d)" % got.list.size())
	check(many.size() == 6 and _nodes(got.root, "MeshInstance3D").is_empty(), "...are 6 nodes: 3 shapes in 2 chunks (%d)" % many.size())
	var total := 0
	var out_of_chunk := false
	for m: MultiMeshInstance3D in many:
		total += m.multimesh.instance_count
		var xs: Array = range(m.multimesh.instance_count).map(func(i: int) -> int: return floori(m.multimesh.buffer[i * 12 + 3] * 64.0 / 2048.0))
		out_of_chunk = out_of_chunk or xs.min() != xs.max()
	check(total == got.list.size() and not out_of_chunk, "...with every piece, each in its own chunk")
	check(many.all(func(m: MultiMeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "they cast shadows")
	rule.shadows = false
	var one := _build(room, [rule], null, 0.0)
	check(_nodes(one.root, "MultiMeshInstance3D").size() == 3, "chunk_size 0: one for each shape")
	check((_nodes(one.root, "MultiMeshInstance3D")[0] as MultiMeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "...without shadows when they are off")
	# A prop of several parts: a surface for each material.
	rule = _rule("tree", 1.0)
	rule.pieces[0].variants = 1
	var trees := _build(room, [rule], null, 0.0)
	var tree := _nodes(trees.root, "MultiMeshInstance3D")
	check(tree.size() == 1 and (tree[0] as MultiMeshInstance3D).multimesh.mesh.get_surface_count() == 2, "a tree of four parts is one mesh: its trunk and its leaves")
	var colors := [0, 1].map(func(i: int) -> Color: return ((tree[0] as MultiMeshInstance3D).multimesh.mesh.surface_get_material(i) as StandardMaterial3D).albedo_color)
	check(colors.has(Color("#5b4030")) and colors.has(Color("#4f7a3a")) and (tree[0] as MultiMeshInstance3D).material_override == null, "...each in its own color")
	MDS25DArtStyle.new().apply(trees.root, true)
	check((tree[0] as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) is ShaderMaterial, "the art style goes for them")
	for g: Dictionary in [got, one, trees]:
		g.root.free()
	# A MultiMesh that no scatter rule made keeps its look.
	var made := Node3D.new()
	var mine := MultiMeshInstance3D.new()
	mine.multimesh = MultiMesh.new()
	mine.multimesh.mesh = BoxMesh.new()
	made.add_child(mine)
	MDS25DArtStyle.new().apply(made)
	check(mine.multimesh.mesh is BoxMesh and (mine.multimesh.mesh as BoxMesh).material == null, "...and not for a room's own MultiMeshes, as before")
	made.free()
	room.free()

func _scene(root: Node3D) -> PackedScene:
	for c in root.find_children("*", "", true, false):
		c.owner = root
	var p := PackedScene.new()
	p.pack(root)
	root.free()
	return p

func _own_scenes() -> void:
	var room := Node2D.new()
	_body(room, Rect2(0, 640, 2000, 400))
	var red := StandardMaterial3D.new()
	var root := Node3D.new()
	for x in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = BoxMesh.new()
		mi.position = Vector3(x, 0.5, 0)
		mi.set_surface_override_material(0, red if x == 0 else null)
		root.add_child(mi)
	var rule := _rule()
	rule.pieces[0].scene = _scene(root)
	rule.pieces[0].size = 0.5
	rule.scale_min = 1.0
	rule.scale_max = 1.0
	var got := _build(room, [rule])
	var many := _nodes(got.root, "MultiMeshInstance3D")
	check(many.size() == 2 and got.list.size() > 10, "a scene of two meshes: one MultiMesh for each")
	check(many.any(func(m: MultiMeshInstance3D) -> bool: return m.multimesh.mesh.surface_get_material(0) != null), "...in the materials it has there")
	check_near((got.list[0].transform as Transform3D).basis.y.length(), 0.5, 0.001, "...scaled to its size")
	root = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	root.add_child(mi)
	root.add_child(OmniLight3D.new())
	rule.pieces[0].scene = _scene(root)
	var lit := _build(room, [rule])
	check(_nodes(lit.root, "MultiMeshInstance3D").is_empty() and _nodes(lit.root, "OmniLight3D").size() == lit.list.size(), "one with a light stays a node for each piece")
	root = Node3D.new()
	mi = MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	root.add_child(mi)
	root.add_child(AnimationPlayer.new())
	rule.pieces[0].scene = _scene(root)
	var moving := _build(room, [rule])
	check(_nodes(moving.root, "AnimationPlayer").size() == moving.list.size(), "...and so does one with animations")
	for g: Dictionary in [got, lit, moving]:
		g.root.free()
	room.free()

func _bent() -> void:
	var room := Node2D.new()
	_body(room, Rect2(0, 640, 4000, 400))
	var ring := MDS25DMapping.new(64.0)
	ring.set_ring(0.0, 4000.0)
	var bend := MDS25DMapping.new(64.0)
	bend.set_bends([Vector3(2000, 60, 400)])
	for map: MDS25DMapping in [MDS25DMapping.new(64.0, 30.0), bend, ring]:
		var got := _build(room, [_rule()], map)
		var right := true
		for p: Dictionary in got.list:
			var t: Transform3D = p.transform
			var z: float = (p.depth.x + p.depth.y) * 0.5
			right = right and t.origin.is_equal_approx(map.to_world(p.at, z))
			right = right and is_equal_approx(t.basis.y.normalized().dot(Vector3.UP), 1.0)
		check(right and got.list.size() > 40, "pieces go with %s" % ["a tilt", "a bend", "a ring"][0 if map.tilt > 0.0 else 1 if map == bend else 2])
		var flat := _build(room, [_rule()])
		check(flat.list.map(func(p: Dictionary) -> Vector2: return p.at) == got.list.map(func(p: Dictionary) -> Vector2: return p.at), "...at the same places of the 2D room")
		flat.root.free()
		got.root.free()
	room.free()

func _leaves_others() -> void:
	var room := _room()
	var shape := func(rules: Array) -> Array:
		var got := _build(room, rules)
		var kit: Node = got.root.get_node(^"Kit")
		var all := ["Borders", "Ledges", "Supports", "Arcade", "Ruins"].map(func(n: String) -> PackedVector3Array:
			var mi := kit.get_node(NodePath(n)) as MeshInstance3D
			return mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		got.root.free()
		return all
	var without: Array = shape.call(MDS25DRoomKit.built_in_rules())
	check(shape.call(MDS25DRoomKit.built_in_rules() + [_rule()]) == without and shape.call([_rule()] + MDS25DRoomKit.built_in_rules()) == without, "adding the rule, last or first, moves nothing else")
	check(not MDS25DRoomKit.BUILT_IN_RULES.has("scatter") and MDS25DRoomKit.built_in_rule("scatter") is MDS25DScatterRule, "no kit scatters by itself")
	# Saved in a kit's file.
	var kit := MDS25DRoomKit.new()
	kit.rules = [_rule("crystal", 0.7)]
	var path := TMP + "/mds25d_scatter_kit.tres"
	ResourceSaver.save(kit, path)
	var back := (load_fresh(path) as MDS25DRoomKit).rules[0] as MDS25DScatterRule
	check(back and back.pieces.size() == 1 and back.pieces[0].prop == "crystal" and is_equal_approx(back.pieces[0].size, 0.7), "it is saved with its kit")
	room.free()
