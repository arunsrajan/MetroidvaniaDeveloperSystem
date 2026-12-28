extends "res://tests/test_case.gd"
## MDS 2.5D's room kit (MDS25DRoomKit), dressing the rooms built from collision:
## - the presets and the built-in stone and rock textures;
## - sandstone borders along the ground's edges (floors' tops the whole depth), none against other ground;
## - deep one-way platforms, held up by pillars at their edges, with room to walk under and above them;
## - its rules (MDS25DRule): the built-in ones run when it has none, a list of its own runs in order;
## - what the rules share (MDS25DBuildContext): the room's edges found once, results, reserved places;
## - a seed for each rule (separate_seeds), and the shared one without it;
## - the builder: cave rock inside the ground, stone on the platforms, the kit's pieces and its haze.

## What the ruins of a kit with seed 1 and separate_seeds pick with.
const RUINS_SEED := 676149687951548328

func _run() -> void:
	_presets_and_textures()
	_borders()
	_frames()
	_builder()
	_rules()
	_context()
	_seeds()

## A test room: a floor, a wall on the right, a one-way platform over the floor and a second one
## stacked over it.
static func _room() -> Node2D:
	var room := Node2D.new()
	for r: Array in [[Rect2(0, 640, 1920, 440), false], [Rect2(1500, 380, 420, 260), false],
			[Rect2(400, 430, 520, 24), true], [Rect2(440, 230, 300, 24), true], [Rect2(1000, 250, 360, 24), true]]:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = (r[0] as Rect2).size
		cs.shape = shape
		cs.position = (r[0] as Rect2).get_center()
		cs.one_way_collision = r[1]
		body.add_child(cs)
		room.add_child(body)
	return room

func _presets_and_textures() -> void:
	check(MDS25DRoomKit.PRESETS == ["sandstone", "castle", "temple"], "three built-in looks")
	var sand := MDS25DRoomKit.preset("sandstone")
	var castle := MDS25DRoomKit.preset("castle")
	var temple := MDS25DRoomKit.preset("temple")
	check(sand.stone_color.r > sand.stone_color.b and castle.stone_color.r < castle.stone_color.b + 0.05, "sandstone is warm, castle stone grey")
	check(temple.band_color.a > 0.0 and sand.band_color.a == 0.0, "the temple's ledges carry blue bands; sandstone's none")
	check(sand.cave_inside and sand.deep_platforms and sand.supports and sand.pillars_above, "a kit dresses with cave rock, deep platforms and pillars by default")
	var stone := MDS25DRoomKit.builtin_stone()
	var rock := MDS25DRoomKit.builtin_rock()
	check(stone and stone.get_width() == 256 and rock and rock.get_width() == 256, "built-in stone and rock textures")
	check(MDS25DRoomKit.builtin_rock() == rock, "...the rock made once")
	var img := rock.get_image()
	if img.is_compressed():
		img.decompress()
	var seam := 0.0
	for y in range(0, 256, 8):
		seam += absf(img.get_pixel(0, y).get_luminance() - img.get_pixel(255, y).get_luminance())
	check(seam / 32.0 < 0.12, "the rock tiles without a seam (%.3f)" % (seam / 32.0))
	var style := MDS25DRoomStyle.new()
	style.kit = sand
	check(sand.rock_material(style).albedo_texture == rock and sand.material(style).albedo_texture == stone, "the rock material for the cave, the stone one for the rest")
	check(sand.material(style).vertex_color_is_srgb, "the colors are read as on screen")

func _borders() -> void:
	var kit := MDS25DRoomKit.preset("sandstone")
	var room := _room()
	var solids := MDS25DRoomBuilder.collect(room)
	var strips := kit.borders(solids)
	check(not strips.is_empty(), "the ground gets stone borders (%d)" % strips.size())
	check(strips.any(func(s: Dictionary) -> bool: return s.top) and strips.any(func(s: Dictionary) -> bool: return not s.top), "...along floors' tops and the other edges")
	# The floor and the wall touch at x 1500..1920, y 640: no border runs along where they meet.
	var along_join := strips.filter(func(s: Dictionary) -> bool:
		var r := MDS25DRoomBuilder._rect(s.polygon)
		return r.position.x >= 1500.0 and r.end.y <= 640.0 + kit.border_width + 2.0 and r.position.y >= 640.0 - 2.0)
	check(along_join.is_empty(), "no border where the floor meets the wall (%d)" % along_join.size())
	for s: Dictionary in strips:
		var r := MDS25DRoomBuilder._rect(s.polygon)
		if minf(r.size.x, r.size.y) > kit.border_width + 3.0:
			check(false, "a border is no wider than border_width (%s)" % r)
			break
	kit.border_width = 0.0
	var dressed := kit.dress(solids, Rect2(0, 0, 1920, 1080), MDS25DRoomStyle.new(), MDS25DMapping.new(64.0))
	check(not dressed.get_meta(&"mds25d_kit").has("borders"), "border_width 0: no borders")
	dressed.free()
	room.free()

func _frames() -> void:
	var kit := MDS25DRoomKit.preset("sandstone")
	var style := MDS25DRoomStyle.new()
	style.kit = kit
	var room := _room()
	var solids := MDS25DRoomBuilder.collect(room)
	var frames := kit.frames(solids, style)
	check(frames.size() == 3, "every one-way platform is held up (%d)" % frames.size())
	var low: Dictionary = frames.filter(func(f: Dictionary) -> bool: return is_equal_approx((f.rect as Rect2).position.x, 400.0))[0]
	var high: Dictionary = frames.filter(func(f: Dictionary) -> bool: return is_equal_approx((f.rect as Rect2).position.x, 440.0))[0]
	var lone: Dictionary = frames.filter(func(f: Dictionary) -> bool: return is_equal_approx((f.rect as Rect2).position.x, 1000.0))[0]
	var xs: PackedFloat64Array = low.xs
	check(xs.size() >= 2 and xs[0] < 400.0 + kit.support_width and xs[xs.size() - 1] > 920.0 - kit.support_width, "pillars stand at the platform's left and right edges (%s)" % xs)
	check(is_equal_approx(low.bottoms[0], 640.0), "...down to the floor")
	check(is_equal_approx(high.bottoms[0], 430.0), "a stacked platform's pillars stand on the platform under it (%s)" % high.bottoms)
	check(low.top == -INF, "no frame above a platform with another lying over it")
	check(is_equal_approx(lone.top, 250.0 - kit.above_height), "a frame stands above a platform with nothing over it")
	check(Array(lone.bottoms).all(func(b: float) -> bool: return is_equal_approx(b, 640.0)), "...a lone platform's pillars reach the floor (%s)" % lone.bottoms)
	kit.support_max = 100.0
	var short: Dictionary = kit.frames(solids, style).filter(func(f: Dictionary) -> bool: return is_equal_approx((f.rect as Rect2).position.x, 1000.0))[0]
	check(Array(short.bottoms).all(func(b: float) -> bool: return b == -INF), "no ground within support_max: no pillar down to it (%s)" % short.bottoms)
	kit.support_max = 720.0
	kit.pillars_above = false
	check(kit.frames(solids, style).all(func(f: Dictionary) -> bool: return f.top == -INF), "pillars_above off: no frames above")
	var z := kit.pillar_depths(style)
	check(z.y <= -kit.walk_room + 0.001 and z.x < -kit.platform_depth * 0.5, "the pillars stand behind the play plane, leaving room to walk (%s)" % z)
	room.free()

func _builder() -> void:
	var room := _room()
	var plain := MDS25DRoomStyle.new()
	check(is_equal_approx(MDS25DRoomBuilder.platform_depth(plain), plain.platform_depth) and is_equal_approx(MDS25DRoomBuilder.platform_thickness(plain), plain.platform_thickness), "no kit: the style's platforms")
	var style := MDS25DRoomStyle.new()
	style.kit = MDS25DRoomKit.preset("temple")
	check(is_equal_approx(MDS25DRoomBuilder.platform_depth(style), style.kit.platform_depth) and is_equal_approx(MDS25DRoomBuilder.platform_thickness(style), style.kit.platform_height), "a kit's deep platforms")
	style.kit.deep_platforms = false
	check(is_equal_approx(MDS25DRoomBuilder.platform_depth(style), style.platform_depth), "deep_platforms off: the style's again")
	style.kit.deep_platforms = true
	var built := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(0, 0, 1920, 1080))
	var kit_node := built.get_node_or_null(^"Kit")
	check(kit_node != null, "the room is dressed")
	var counts: Dictionary = kit_node.get_meta(&"mds25d_kit") if kit_node else {}
	check(int(counts.get("borders", 0)) > 0 and int(counts.get("ledges", 0)) > 0 and int(counts.get("supports", 0)) >= 6 and int(counts.get("arches", 0)) > 0 and int(counts.get("ruins", 0)) > 0, "...with borders, ledges, pillars, an arcade and ruins (%s)" % counts)
	for n in ["Borders", "Ledges", "Supports", "InnerWalls", "Arcade", "Ruins"]:
		check(kit_node and kit_node.get_node_or_null(NodePath(n)) is MeshInstance3D, "...%s built as one mesh" % n)
	var rock_ground := false
	var stone_platform: MeshInstance3D = null
	for c in built.get_children():
		if not (c is MeshInstance3D and c.name.begins_with("Ground")):
			continue
		var tex := (c.material_override as StandardMaterial3D).albedo_texture
		rock_ground = rock_ground or tex == MDS25DRoomKit.builtin_rock()
		if tex == MDS25DRoomKit.builtin_stone():
			stone_platform = c
	check(rock_ground, "the ground inside is carved cave rock")
	check(stone_platform != null, "the platforms are stone")
	if stone_platform:
		var aabb := stone_platform.mesh.get_aabb()
		check(aabb.size.z > style.kit.platform_depth - 0.01, "the platforms are deep slabs (%.2f m)" % aabb.size.z)
	style.kit.cave_inside = false
	var plain_built := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(0, 0, 1920, 1080))
	var no_cave: Dictionary = plain_built.get_node(^"Kit").get_meta(&"mds25d_kit")
	check(not no_cave.has("borders"), "cave_inside off: plain stone, no borders")
	built.free()
	plain_built.free()
	room.free()

## A rule that writes down what it was given, and builds one piece.
class NoteRule extends MDS25DRule:
	var seen: Array = []
	func apply(ctx: MDS25DBuildContext) -> void:
		seen.append(ctx)
		ctx.root.add_child(Marker3D.new())
		ctx.add_count(&"notes", 1)

## A kit whose script replaces one step and adds to another, as a game's own could before rules.
class OldKit extends MDS25DRoomKit:
	var ledge_calls := 0
	func _ledges(_root: Node3D, _solids: Array, _style: MDS25DRoomStyle, _mapping: MDS25DMapping, _cuts: PackedFloat64Array, _mat: Material, _rng: RandomNumberGenerator) -> int:
		ledge_calls += 1
		return 99
	func _arcade(root: Node3D, bounds: Rect2, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material) -> int:
		return super(root, bounds, style, mapping, cuts, mat) + 1000

func _dress(kit: MDS25DRoomKit, room: Node2D) -> Node3D:
	var style := MDS25DRoomStyle.new()
	style.kit = kit
	return kit.dress(MDS25DRoomBuilder.collect(room), Rect2(0, 0, 1920, 1080), style, MDS25DMapping.new(64.0))

static func _names(dressed: Node3D) -> Array:
	return dressed.get_children().map(func(c: Node) -> String: return String(c.name))

## The vertices of every mesh of [param dressed], by name.
static func _vertices(dressed: Node3D) -> Dictionary:
	var out := {}
	for c in dressed.get_children():
		out[String(c.name)] = (c as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return out

func _rules() -> void:
	var room := _room()
	var kit := MDS25DRoomKit.preset("temple")
	check(kit.rules.is_empty(), "a kit has no rules of its own by default")
	var plain := _dress(kit, room)
	check(_names(plain) == ["Borders", "Ledges", "Supports", "InnerWalls", "Arcade", "Ruins"], "...and runs the built-in ones in order (%s)" % [_names(plain)])
	kit.rules = MDS25DRoomKit.built_in_rules()
	check(kit.rules.size() == MDS25DRoomKit.BUILT_IN_RULES.size() and not kit.rules.has(null), "every built-in rule by name")
	var listed := _dress(kit, room)
	check(_vertices(listed) == _vertices(plain) and listed.get_meta(&"mds25d_kit") == plain.get_meta(&"mds25d_kit"), "the built-in rules listed build the very same room")
	listed.free()

	kit.rules[1].enabled = false
	listed = _dress(kit, room)
	check(not _names(listed).has("Ledges") and _names(listed).size() == 5, "a rule that is off is skipped")
	listed.free()
	kit.rules[1].enabled = true
	kit.arcade = false
	listed = _dress(kit, room)
	check(not _names(listed).has("Arcade") and _names(listed).has("Ledges"), "a step switched off on the kit stays off in its rules")
	listed.free()
	kit.arcade = true

	var note := NoteRule.new()
	kit.rules = [MDS25DRoomKit.built_in_rule("ruins"), null, note, MDS25DRoomKit.built_in_rule("borders")] as Array[MDS25DRule]
	listed = _dress(kit, room)
	check(listed.get_child_count() == 3 and listed.get_child(0).name == &"Ruins" and listed.get_child(1) is Marker3D and listed.get_child(2).name == &"Borders", "a kit's own rules run in their order, an empty place skipped (%s)" % [_names(listed)])
	check(int(listed.get_meta(&"mds25d_kit").get("notes", 0)) == 1, "...and are counted")
	var ctx: MDS25DBuildContext = note.seen[0]
	check(ctx.kit == kit and ctx.root == listed and ctx.solids.size() == 5 and ctx.bounds == Rect2(0, 0, 1920, 1080), "a rule sees the room it dresses")
	listed.free()

	var path := TMP + "/kit_rules.tres"
	kit.rules = MDS25DRoomKit.built_in_rules()
	kit.rules[4].seed_offset = 7
	check(ResourceSaver.save(kit, path) == OK, "a kit with rules saves")
	var again := load_fresh(path) as MDS25DRoomKit
	check(again.rules.size() == 5 and again.rules[4] is MDS25DRuinsRule and again.rules[4].seed_offset == 7, "...and loads")

	var old := OldKit.new()
	listed = _dress(old, room)
	var counts: Dictionary = listed.get_meta(&"mds25d_kit")
	check(old.ledge_calls == 1 and counts.ledges == 99, "a kit's script that replaces a step is still called")
	check(counts.arches > 1000 and _names(listed).has("Arcade"), "...and one that adds to it")
	listed.free()
	plain.free()
	room.free()

## A kit that counts how often the room is looked through.
class CountKit extends MDS25DRoomKit:
	var looks := {"borders": 0, "frames": 0}
	func borders(solids: Array) -> Array:
		looks.borders += 1
		return super(solids)
	func frames(solids: Array, style: MDS25DRoomStyle) -> Array:
		looks.frames += 1
		return super(solids, style)

## A kit whose script gives a step less ground than there is, and takes the steps in its own hands.
class PickyKit extends MDS25DRoomKit:
	func _ledges(root: Node3D, solids: Array, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material, rng: RandomNumberGenerator) -> int:
		return super(root, solids.slice(0, 1), style, mapping, cuts, mat, rng)

func _context() -> void:
	var room := _room()
	var solids := MDS25DRoomBuilder.collect(room)
	var style := MDS25DRoomStyle.new()
	style.kit = MDS25DRoomKit.preset("sandstone")
	var ctx := MDS25DBuildContext.new()
	ctx.kit = style.kit
	ctx.style = style
	ctx.solids = solids
	check(ctx.top_edges() == MDS25DRoomKit.top_edges(solids, style) and is_same(ctx.top_edges(), ctx.top_edges()), "the tops of the floors, found once")
	# The wall (1500..1920, y 380..640) stands on the floor (0..1920, y 640..1080).
	var solid := func(e: Dictionary) -> bool: return e.kind == MDS25DRoomBuilder.SOLID
	var walls := ctx.wall_edges().filter(solid)
	check(walls.size() == 4, "the ground's four sides (%d)" % walls.size())
	check(walls.any(func(e: Dictionary) -> bool: return is_equal_approx(e.a.x, 1500.0) and e.out.is_equal_approx(Vector2.LEFT) and is_equal_approx(absf(e.b.y - e.a.y), 260.0)), "...each facing out of the ground (%s)" % [walls])
	var under := ctx.ceiling_edges().filter(solid)
	check(under.size() == 1 and is_equal_approx(under[0].a.y, 1080.0) and under[0].out.is_equal_approx(Vector2.DOWN), "only the floor's underside is open: the wall stands on it (%s)" % [under])
	var slabs := ctx.ceiling_edges().filter(func(e: Dictionary) -> bool: return e.kind == MDS25DRoomBuilder.PLATFORM)
	check(slabs.size() == 3 and slabs.all(func(e: Dictionary) -> bool: return is_equal_approx(e.z, style.kit.platform_depth * 0.5)), "each platform has an underside, as deep as it is built")
	var open := ctx.open_parts(Vector2(0, 640), Vector2(1920, 640), Vector2.UP)
	check(open.size() == 1 and open[0][0].is_equal_approx(Vector2(0, 640)) and open[0][1].is_equal_approx(Vector2(1500, 640)), "a floor is open up to the wall on it (%s)" % [open])
	open = ctx.open_parts(Vector2(1920, 640), Vector2(0, 640), Vector2.UP)
	check(open.size() == 1 and open[0][0].is_equal_approx(Vector2(1500, 640)), "...in the order it is asked for (%s)" % [open])

	check(ctx.result(&"lamps") == null and ctx.result(&"lamps", []) == [], "nothing published")
	ctx.publish(&"lamps", [1, 2])
	check(ctx.result(&"lamps") == [1, 2], "...then a rule publishes")
	ctx.reserve(Rect2(100, 100, 50, 50), Vector2(-2.0, -1.0))
	check(not ctx.is_free(Rect2(120, 120, 5, 5)) and ctx.is_free(Rect2(150, 100, 20, 20)), "a reserved place is taken, the one beside it free")
	check(ctx.is_free(Rect2(120, 120, 5, 5), Vector2(-12.0, -9.0)) and not ctx.is_free(Rect2(120, 120, 5, 5), Vector2(-1.5, 0.0)), "...only at its depth")

	# In a room being dressed.
	var kit := CountKit.new()
	var note := NoteRule.new()
	kit.rules = MDS25DRoomKit.built_in_rules()
	kit.rules.append(note)
	var dressed := _dress(kit, room)
	ctx = note.seen[0]
	ctx.borders()
	ctx.frames()
	check(kit.looks == {"borders": 1, "frames": 1}, "the room is looked through once for all rules (%s)" % kit.looks)
	var pillars: Array = ctx.result(&"pillars", [])
	check(pillars.size() == int(dressed.get_meta(&"mds25d_kit").supports) and not pillars.is_empty(), "the supports publish their pillars (%d)" % pillars.size())
	check(pillars.all(func(p: Dictionary) -> bool: return not ctx.is_free(p.rect, p.depth) and p.rect.size.y > 0.0), "...and reserve their places")
	check(ctx.is_free(Rect2(0, 0, 1920, 1080), Vector2(-20.0, -9.0)), "...but not the far distance")
	dressed.free()

	# A step called with other things than the room's own builds from those.
	dressed = _dress(PickyKit.new(), room)
	check(int(dressed.get_meta(&"mds25d_kit").ledges) == 1, "a script that gives a step less ground gets less (%s)" % [dressed.get_meta(&"mds25d_kit")])
	dressed.free()
	var alone := Node3D.new()
	check(kit._ledges(alone, solids, style, MDS25DMapping.new(64.0), PackedFloat64Array(), null, RandomNumberGenerator.new()) == 5 and alone.get_child_count() == 1, "a step runs outside dress() too")
	alone.free()
	room.free()

func _seeds() -> void:
	var room := _room()
	var picks := func(kit: MDS25DRoomKit) -> Dictionary:
		var dressed := _dress(kit, room)
		var v := _vertices(dressed)
		dressed.free()
		return v
	var kit := MDS25DRoomKit.preset("sandstone")
	check(not kit.separate_seeds, "the rules share one generator by default")
	var shared: Dictionary = picks.call(kit)
	kit.ledges = false
	check(picks.call(kit).Ruins != shared.Ruins, "...so a kit without ledges has its ruins elsewhere, as ever")
	kit.ledges = true
	kit.rules = MDS25DRoomKit.built_in_rules()
	kit.rules[4].seed_offset = 5
	check(picks.call(kit) == shared, "...and seed_offset counts for nothing")

	kit.rules = [] as Array[MDS25DRule]
	kit.separate_seeds = true
	var own: Dictionary = picks.call(kit)
	check(picks.call(kit) == own, "separate_seeds: the same seed gives the same room twice")
	check(own.Ruins != shared.Ruins and own.Ledges != shared.Ledges, "...other than the shared one")
	kit.ledges = false
	check(picks.call(kit).Ruins == own.Ruins, "turning the ledges off leaves the ruins where they were")
	kit.ledges = true
	kit.ledge_height = 30.0
	check(picks.call(kit).Ruins == own.Ruins, "...and so does changing them")
	kit.ledge_height = 14.0
	kit.rules = MDS25DRoomKit.built_in_rules()
	kit.rules.reverse()
	check(picks.call(kit) == own, "the order of the rules makes no difference")
	kit.rules.append(NoteRule.new())
	kit.rules[0].seed_offset = 5
	var dressed := _dress(kit, room)
	var note: NoteRule = kit.rules[5]
	check((dressed.get_node(^"Ruins") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != own.Ruins, "a rule's seed_offset shuffles it")
	check((dressed.get_node(^"Ledges") as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == own.Ledges, "...alone")
	check(note.seen[0].rng.seed == note.make_rng(kit.seed).seed, "a rule of your own gets its generator too")
	dressed.free()
	kit.rules = [] as Array[MDS25DRule]
	kit.seed = 2
	check(picks.call(kit).Ruins != own.Ruins and picks.call(kit).Ledges != own.Ledges, "the kit's seed shuffles them all")

	var seeds := {}
	for rule in MDS25DRoomKit.built_in_rules():
		check(rule.get_id() == MDS25DRoomKit.BUILT_IN_RULES[seeds.size()], "rule %s is known by its name" % rule.get_id())
		seeds[rule.make_rng(1).seed] = true
	check(seeds.size() == 5, "each rule has a seed of its own")
	# Written down, so no change (or Godot version) moves the pieces of rooms already made.
	check(MDS25DRuinsRule.new().make_rng(1).seed == RUINS_SEED, "the ruins' seed stays what it was (%d)" % MDS25DRuinsRule.new().make_rng(1).seed)
	room.free()
