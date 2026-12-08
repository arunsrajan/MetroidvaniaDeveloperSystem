extends "res://tests/test_case.gd"
## Stamps along a path (MDSPathStamps), colliding stamps (MDSStampCollision), refreshing placed
## stamps from their set, freeform wall edges, and the Stamps tool's Path mode:
## - pieces go end to end along the stroke, standing on it (or hanging from it with stand under),
##   turned with it on a slope, never more than max_tilt, upright with align 0;
## - by_slope picks ledge pieces on the flat and (turned) on slopes, cliffs on walls, where pieces
##   stand upright, mirrored to face out, stacked by their height; ramps only when named;
## - a stroke drawn either way makes the same ground; the same seed the same pieces; random off:
##   only the sprite picked (each category's first when none is), unflipped, at the scale;
## - a solid stamp has a body traced from its pixels, a platform one is one-way, and both survive
##   undo and saving; none takes it away; thin wisps (leaves, roots) are left out of the shape, every
##   part of a real sheet's sprites makes shapes Godot can use, and a body dropped on stamps laid
##   along a path and saved lands on them;
## - placed stamps take their sprite again from their set's file after it changed;
## - freeform styles draw a strip on walls (cliff faces), running with the outside on their left;
## - the Room view: a drag in Path mode lays the pieces on release, one undo step.

const SET_PATH := TMP + "/path_pieces.stamps.tres"
const TILES := TMP + "/path_tiles.tres"
const ROOM := TMP + "/path_room.tscn"
## ledge 100 x 40, ramp 80 x 40, cliff 40 x 120: all of each region opaque.
const MOSSGROVE := "res://asset_packs/mossgrove/freeform/mossgrove.stamps.tres"
const SIZES := {"ledge": Vector2(100, 40), "ramp": Vector2(80, 40), "cliff": Vector2(40, 120)}

var pieces: MDSStampSet

func _run() -> void:
	pieces = _make_set()
	_straight()
	_slope()
	_wall()
	_sides_and_seeds()
	_hanging()
	_picked()
	_collision()
	_clean_outlines()
	await _landing()
	_refresh()
	_walls_of_freeform()
	await _path_mode()

func _make_set() -> MDSStampSet:
	var img := Image.create(300, 130, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var st := MDSStampSet.new()
	st.texture = ImageTexture.create_from_image(img)
	var x := 0
	for c: String in SIZES:
		var size: Vector2 = SIZES[c]
		img.fill_rect(Rect2i(x, 0, int(size.x), int(size.y)), Color(0.4, 0.3, 0.2))
		st.regions.append(Rect2(x, 0, size.x, size.y))
		st.categories.append(c)
		st.anchors.append(Vector2(0.5, 1.0))
		x += int(size.x) + 10
	st.texture = ImageTexture.create_from_image(img)
	check(ResourceSaver.save(st, SET_PATH) == OK, "the test set is saved")
	return load_fresh(SET_PATH)

func _straight() -> void:
	var placed := MDSPathStamps.place(PackedVector2Array([Vector2(0, 100), Vector2(1000, 100)]), pieces, {"category": "ledge", "random": false, "overlap": 0.0})
	check(placed.size() == 10, "1000 px of 100 px pieces end to end: 10 (%d)" % placed.size())
	if placed.is_empty():
		return
	check_near(placed[0].position.x, 50.0, 0.5, "the first starts at the stroke's start")
	check_near(placed[1].position.x - placed[0].position.x, 100.0, 0.5, "each next to the last")
	check_near(placed[0].position.y, 108.0, 0.5, "standing on the stroke, sunk 8 px into it")
	check(placed.all(func(p: Dictionary) -> bool: return absf(p.rotation) < 0.001 and p.kind == "flat" and p.index == 0), "level, flat, ledge pieces")
	var spaced := MDSPathStamps.place(PackedVector2Array([Vector2(0, 100), Vector2(1000, 100)]), pieces, {"category": "ledge", "random": false, "spacing": 250.0})
	check(spaced.size() == 5, "every 250 px: 5 (%d)" % spaced.size())
	var overlapped := MDSPathStamps.place(PackedVector2Array([Vector2(0, 100), Vector2(1000, 100)]), pieces, {"category": "ledge", "random": false, "overlap": 0.5})
	check(overlapped.size() > placed.size(), "overlapping: more pieces (%d)" % overlapped.size())

func _slope() -> void:
	var up30 := PackedVector2Array([Vector2(0, 0), Vector2(1000, -1000 * tan(deg_to_rad(30.0)))])
	var placed := MDSPathStamps.place(up30, pieces, {"by_slope": true, "random": false})
	check(not placed.is_empty(), "pieces on a slope")
	if placed.is_empty():
		return
	check_near(rad_to_deg(placed[0].rotation), -30.0, 0.5, "leaning with a slope that rises 30 degrees")
	check(placed.all(func(p: Dictionary) -> bool: return p.kind == "slope" and pieces.categories[p.index] == "ledge"), "by_slope: the flat pieces on the slope, turned (a ramp drawn sloped would lean twice)")
	var ramps := MDSPathStamps.place(up30, pieces, {"by_slope": true, "slope": "ramp", "random": false})
	check(ramps.all(func(p: Dictionary) -> bool: return pieces.categories[p.index] == "ramp"), "ramps when named for slopes")
	var level := MDSPathStamps.place(up30, pieces, {"by_slope": true, "random": false, "align": 0.0})
	check(level.all(func(p: Dictionary) -> bool: return absf(p.rotation) < 0.001), "align 0: upright")
	var little := MDSPathStamps.place(up30, pieces, {"random": false, "max_tilt": 10.0})
	check(little.all(func(p: Dictionary) -> bool: return absf(rad_to_deg(p.rotation)) <= 10.01), "never more than max_tilt")
	check(MDSPathStamps.match_category(pieces, "flat") == "ledge" and MDSPathStamps.match_category(pieces, "wall") == "cliff", "categories matched by name")
	var steep := MDSPathStamps.place(up30, pieces, {"by_slope": true, "random": false, "slope_angle": 40.0})
	check(steep.all(func(p: Dictionary) -> bool: return p.kind == "flat"), "slope_angle says what is a slope")

func _wall() -> void:
	# Up a wall that faces left: open to the left.
	var placed := MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(0, -600)]), pieces, {"by_slope": true, "random": false, "overlap": 0.0})
	check(placed.size() == 5, "600 px of wall in 120 px cliff pieces: 5 (%d)" % placed.size())
	if placed.is_empty():
		return
	check(placed.all(func(p: Dictionary) -> bool: return p.kind == "wall" and pieces.categories[p.index] == "cliff"), "cliffs on the wall")
	check(placed.all(func(p: Dictionary) -> bool: return absf(p.rotation) < 0.001), "standing upright")
	check(placed.all(func(p: Dictionary) -> bool: return p.scale.x < 0.0), "mirrored to face out of the wall (left)")
	check_near(placed[1].position.y - placed[0].position.y, -120.0, 0.5, "stacked by their height")
	check_near(placed[0].position.x, -12.0, 0.5, "out of the wall by half their width, less the sink")
	var turned := MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(0, -600)]), pieces, {"by_slope": true, "random": false, "upright_walls": false})
	check(absf(rad_to_deg(turned[0].rotation)) > 60.0 - 0.01 and absf(rad_to_deg(turned[0].rotation)) <= 70.01, "upright_walls off: turned, up to max_tilt")

func _sides_and_seeds() -> void:
	var ltr := MDSPathStamps.place(PackedVector2Array([Vector2(0, 100), Vector2(500, 100)]), pieces, {"category": "ledge", "random": false})
	var rtl := MDSPathStamps.place(PackedVector2Array([Vector2(500, 100), Vector2(0, 100)]), pieces, {"category": "ledge", "random": false})
	check(ltr.size() == rtl.size() and rtl.all(func(p: Dictionary) -> bool: return absf(p.rotation) < 0.001 and absf(p.position.y - 108.0) < 0.5), "drawn right to left: the same ground")
	var under := MDSPathStamps.place(PackedVector2Array([Vector2(0, 100), Vector2(500, 100)]), pieces, {"category": "ledge", "random": false, "side": "right"})
	check(under.all(func(p: Dictionary) -> bool: return absf(p.rotation) < 0.001), "side right (up is below the stroke): upright, not tipped to max_tilt")
	var a := MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(400, -50), Vector2(800, 0)]), pieces, {"seed": 4})
	var b := MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(400, -50), Vector2(800, 0)]), pieces, {"seed": 4})
	check(str(a) == str(b), "the same seed: the same pieces")
	var c := MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(400, -50), Vector2(800, 0)]), pieces, {"seed": 5})
	check(str(a) != str(c), "another seed: others")
	check(MDSPathStamps.place(PackedVector2Array([Vector2(0, 0)]), pieces).is_empty(), "one point: nothing")
	check(MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(100, 0)]), MDSStampSet.new()).is_empty(), "an empty set: nothing")
	var counts := MDSPathStamps.describe(MDSPathStamps.place(PackedVector2Array([Vector2(0, 0), Vector2(400, 0), Vector2(400, -400)]), pieces, {"by_slope": true, "smooth": false}))
	check(counts.flat > 0 and counts.wall > 0, "a floor turning up a wall has both: %s" % counts)

func _hanging() -> void:
	var placed := MDSPathStamps.place(PackedVector2Array([Vector2(0, 100), Vector2(500, 100)]), pieces, {"category": "ledge", "random": false, "stand": "under"})
	# Anchor at the bottom: its top is 40 px above the position.
	check_near(placed[0].position.y - 40.0, 92.0, 0.5, "stand under: the piece's top on the stroke, sink px above it")

## The Mossgrove category with the most sprites, and its sprites.
func _big_category(st: MDSStampSet) -> Array:
	var best := ""
	for c in st.get_categories():
		if st.indices(c).size() > st.indices(best).size() or best.is_empty():
			best = c
	return [best, st.indices(best)]

func _picked() -> void:
	var moss: MDSStampSet = load(MOSSGROVE)
	var big := _big_category(moss)
	var picks: Array[int] = big[1]
	check(picks.size() >= 3, "a category of several sprites (%s: %d)" % [big[0], picks.size()])
	var stroke := PackedVector2Array([Vector2(0, 0), Vector2(600, -100), Vector2(1200, 0)])
	var one := MDSPathStamps.place(stroke, moss, {"category": big[0], "random": false, "pick": picks[2], "scale": 0.8})
	check(one.size() > 3 and one.all(func(p: Dictionary) -> bool: return p.index == picks[2]), "random off: only the sprite picked (%d pieces)" % one.size())
	check(one.all(func(p: Dictionary) -> bool: return p.scale == Vector2(0.8, 0.8)), "unflipped, at the scale")
	var first := MDSPathStamps.place(stroke, moss, {"category": big[0], "random": false})
	check(first.all(func(p: Dictionary) -> bool: return p.index == picks[0]), "no sprite picked: the category's first")
	var other := MDSPathStamps.place(stroke, moss, {"category": big[0], "random": false, "pick": 99999})
	check(other.all(func(p: Dictionary) -> bool: return p.index == picks[0]), "a pick not in the category: its first")
	var mixed := MDSPathStamps.place(stroke, moss, {"category": big[0], "seed": 1})
	var kinds := {}
	for p in mixed:
		kinds[p.index] = true
	check(kinds.size() > 1, "random on: several sprites (%d)" % kinds.size())

func _painter() -> MDSRoomPainter:
	var root := Node2D.new()
	root.name = "PathRoom"
	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = MDSTilesetFactory.get_or_create(TILES)
	root.add_child(terrain)
	save_scene(root, ROOM)
	root.free()
	return MDSRoomPainter.open_packed(load_fresh(ROOM), ROOM)

func _collision() -> void:
	var polys := MDSStampCollision.polygons(pieces.texture, pieces.regions[0])
	check(polys.size() == 1, "a solid region traces to one outline (%d)" % polys.size())
	if polys.size() == 1:
		var box := Rect2(polys[0][0], Vector2.ZERO)
		for p in polys[0]:
			box = box.expand(p)
		check(box.size.x >= 96.0 and box.size.y >= 36.0 and box.position.x >= -1.0, "around the region: %s" % box)
	var painter := _painter()
	add_child(painter.items_root)
	var s := painter.add_stamp(pieces, 0, Vector2(200, 300), Vector2.ONE)
	check(s.get_meta(MDSStampSet.SET_META, "") == SET_PATH, "a stamp knows its set's file")
	MDSStampCollision.set_mode(s, "solid")
	check(s is MDSSolidStamp and MDSStampCollision.mode_of(s) == "solid", "solid: a colliding stamp")
	var body := MDSStampCollision.body_of(s)
	check(body != null and body.get_child_count() == 1, "with a body")
	if body:
		var col := body.get_child(0) as CollisionPolygon2D
		check(not col.one_way_collision, "not one-way")
		var box := Rect2(col.polygon[0], Vector2.ZERO)
		for p in col.polygon:
			box = box.expand(p)
		check(absf(box.end.y) < 3.0 and absf(box.position.x + 50.0) < 3.0, "where the sprite draws (anchored bottom middle): %s" % box)
	check(s.get_meta(&"mds_stamp", -1) == 0, "still a stamp")
	MDSStampCollision.set_mode(s, "platform")
	body = MDSStampCollision.body_of(s)
	check(body and (body.get_child(0) as CollisionPolygon2D).one_way_collision, "platform: one-way")
	# Undo copies and saving.
	var copy := MDSRoomPainter._item_from(MDSRoomPainter._item_data(s))
	check(copy is MDSSolidStamp and MDSStampCollision.mode_of(copy) == "platform", "copied (undo) it still collides")
	add_child(copy)
	check(MDSStampCollision.body_of(copy) != null, "its body built when it enters the tree")
	copy.free()
	painter.items_root.get_parent().remove_child(painter.items_root)
	check(painter.save() == OK, "the room saves")
	var saved := (load_fresh(ROOM) as PackedScene).instantiate()
	var placed := saved.get_node_or_null("StampsFront/Stamp1")
	check(placed is MDSSolidStamp and MDSStampCollision.mode_of(placed) == "platform", "saved as a colliding stamp")
	add_child(saved)
	check(placed and MDSStampCollision.body_of(placed) != null, "which collides in the game")
	saved.free()
	painter.free_instance()
	painter = MDSRoomPainter.open_packed(load_fresh(ROOM), ROOM)
	var again: Sprite2D = painter.items("StampsFront")[0]
	MDSStampCollision.set_mode(again, "none")
	check(not again is MDSSolidStamp and not again.has_meta(MDSStampCollision.META) and MDSStampCollision.body_of(again) == null, "none: a plain stamp again")
	check(again.get_meta(&"mds_stamp", -1) == 0 and again.region_rect == pieces.regions[0], "the same sprite")
	painter.free_instance()

func _clean_outlines() -> void:
	# A block with a hair and a leaf on a stalk on top: only the block collides.
	var img := Image.create(120, 100, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(10, 50, 100, 40), Color.WHITE)
	img.fill_rect(Rect2i(30, 10, 2, 40), Color.WHITE)
	img.fill_rect(Rect2i(80, 20, 3, 30), Color.WHITE)
	img.fill_rect(Rect2i(72, 12, 18, 10), Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	var polys := MDSStampCollision.polygons(tex, Rect2(0, 0, 120, 100))
	var top := INF
	for poly in polys:
		for p in poly:
			top = minf(top, p.y)
	check(polys.size() == 1 and top >= 46.0, "wisps and what hangs on them are left out: %d parts, top %.0f" % [polys.size(), top])
	# A real sheet: every sprite's parts are simple and split into convex shapes.
	var moss: MDSStampSet = load(MOSSGROVE)
	var bad: Array = []
	for i in moss.regions.size():
		for poly in MDSStampCollision.polygons(moss.texture, moss.regions[i]):
			if not MDSGeometry.is_simple(poly) or Geometry2D.decompose_polygon_in_convex(poly).is_empty():
				bad.append(i)
	check(bad.is_empty(), "every Mossgrove sprite's outline is usable for physics (bad: %s)" % [bad])

## Solid stamps laid along a path, saved and loaded as the game does: a body dropped on each lands.
func _landing() -> void:
	var moss: MDSStampSet = load(MOSSGROVE)
	var painter := _painter()
	var big := _big_category(moss)
	# Random off, one sprite, up a slope; and random sprites (flipped, sized) on the level.
	painter.add_stamps_along(PackedVector2Array([Vector2(100, 400), Vector2(1000, 300)]), moss, {"category": big[0], "random": false, "pick": big[1][1]}, "StampsFront", "solid")
	painter.add_stamps_along(PackedVector2Array([Vector2(100, 700), Vector2(1000, 700)]), moss, {"category": big[0], "seed": 2}, "StampsFront", "solid")
	check(painter.save() == OK, "the room saves")
	painter.free_instance()
	var scene := (load_fresh(ROOM) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var missed: Array = []
	for s: Sprite2D in scene.get_node("StampsFront").get_children():
		var b := CharacterBody2D.new()
		var col := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(16, 32)
		col.shape = box
		b.add_child(col)
		b.collision_layer = 0
		b.collision_mask = MDSStampCollision.MASK
		b.position = s.global_position + Vector2(0, -260)
		scene.add_child(b)
		var landed := false
		for f in 120:
			await get_tree().physics_frame
			b.velocity = Vector2(0, 900)
			b.move_and_slide()
			if b.is_on_floor():
				landed = true
				break
		if not landed or b.position.y > s.global_position.y + 4.0:
			missed.append("%s (flipped %s)" % [s.name, s.transform.determinant() < 0.0])
		b.free()
	check(missed.is_empty(), "a body dropped on each solid stamp lands on it (missed: %s)" % [missed])
	scene.free()

func _refresh() -> void:
	var painter := _painter()
	var s := painter.add_stamp(pieces, 1, Vector2(300, 200), Vector2(-1.5, 1.5), 0.2)
	var old := s.region_rect
	# The set's sheet redrawn: the ramp's region moved and its anchor changed.
	var changed: MDSStampSet = pieces.duplicate(true)
	changed.regions[1] = Rect2(old.position + Vector2(0, 2), old.size - Vector2(0, 4))
	changed.anchors[1] = Vector2(0.5, 0.8)
	check(ResourceSaver.save(changed, SET_PATH) == OK, "the set changed on disk")
	check(painter.refresh_stamps() == 1, "one stamp refreshed from its set's file")
	check(s.region_rect == changed.regions[1] and s.offset.is_equal_approx(-Vector2(0.5, 0.8) * changed.regions[1].size), "its region and anchor are the set's now")
	check(s.position == Vector2(300, 200) and s.scale == Vector2(-1.5, 1.5) and is_equal_approx(s.rotation, 0.2), "where it was, as big, as turned")
	check(painter.refresh_stamps() == 0, "refreshed again: nothing changes")
	var other := MDSStampSet.new()
	other.texture = ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	other.regions = [Rect2(0, 0, 8, 8)]
	check(painter.refresh_stamps(other) == 0, "another set: not its stamps")
	painter.free_instance()
	ResourceSaver.save(pieces, SET_PATH)
	pieces = load_fresh(SET_PATH)

func _walls_of_freeform() -> void:
	var box := PackedVector2Array([Vector2(0, 0), Vector2(200, 0), Vector2(200, 300), Vector2(0, 300)])
	var runs := MDSFreeform.wall_runs(box, MDSFreeform.outward_normals(box), 55.0)
	check(runs.size() == 2, "a box has two walls (%d)" % runs.size())
	for run: PackedVector2Array in runs:
		var outside := MDSFreeform._normal_at(run, 0)
		var x := run[0].x
		check((x < 100.0 and outside.x < -0.9) or (x > 100.0 and outside.x > 0.9), "a wall's left is its outside (at x %d: %s)" % [x, outside])
	var st := MDSFreeformStyle.new()
	st.fill_color = Color.GRAY
	var f := MDSFreeform.new()
	f.style = st
	f.points = box
	add_child(f)
	f.rebuild()
	var lines := _lines(f)
	st.wall_width = 24.0
	f.rebuild()
	check(_lines(f) == lines + 2, "a wall width: a strip on each wall (%d -> %d)" % [lines, _lines(f)])
	f.free()

func _lines(f: Node) -> int:
	var n := 0
	for c in f.get_children(true):
		if c is Line2D and c.has_meta(&"mds_part") and not c.is_queued_for_deletion():
			n += 1
	return n

func _path_mode() -> void:
	var root := Node2D.new()
	root.name = "PathRoom"
	var terrain := TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = MDSTilesetFactory.get_or_create(TILES)
	root.add_child(terrain)
	save_scene(root, ROOM)
	root.free()
	load_fresh(ROOM)
	var world := MDSWorld.new()
	world.path = TMP + "/path.mdsworld.json"
	world.add_room("Hall", Rect2(0, 0, 1152, 648))
	world.set_room_scene("Hall", ROOM)
	var view := MDSRoomView.new()
	view.size = Vector2(1300, 800)
	add_child(view)
	await get_tree().process_frame
	check(view.open_room(world, "Hall").is_empty(), "the Room view opens the room")
	var canvas := view.canvas
	canvas.zoom = 1.0
	canvas.pan = Vector2.ZERO
	canvas._apply_view()
	view.set_tool(MDSRoomCanvas.Tool.STAMP)
	canvas.stamp_set = pieces
	canvas.stamp_category = "ledge"
	check(view.stamp_path_check.visible and not view.stamp_path_check.button_pressed, "the Stamps tool has an Along a path box, unticked")
	check(view.stamp_turn_check.disabled, "its options wait for it")
	view.stamp_path_check.button_pressed = true
	check(canvas.stamp_path and not view.stamp_turn_check.disabled, "ticked: Path mode")
	view.stamp_collision_opt.select(1)
	view.stamp_collision_opt.item_selected.emit(1)
	check(canvas.stamp_collision == "solid", "Collision: Solid")
	var before := canvas.painter.items("StampsFront").size()
	_mouse(canvas, Vector2(100, 400), true)
	for x in range(120, 900, 20):
		_drag(canvas, Vector2(x, 400))
	check(canvas.painter.items("StampsFront").size() == before, "nothing placed while drawing")
	check(canvas.is_busy(), "busy while drawing")
	_mouse(canvas, Vector2(900, 400), false)
	var made := canvas.painter.items("StampsFront").size() - before
	check(made >= 7, "released: pieces along the stroke (%d)" % made)
	check(canvas.selection.size() == made, "and selected")
	check(canvas.painter.items("StampsFront").all(func(s: Node) -> bool: return s is MDSSolidStamp), "solid, as Collision says")
	canvas.painter.undo()
	check(canvas.painter.items("StampsFront").size() == before, "one undo takes them all back")
	_mouse(canvas, Vector2(100, 400), true)
	_mouse(canvas, Vector2(101, 400), false)
	check(canvas.painter.items("StampsFront").size() == before, "a click alone lays nothing")
	# Random off: the sprite picked in the list, every piece.
	var moss: MDSStampSet = load(MOSSGROVE)
	var big := _big_category(moss)
	var picks: Array[int] = big[1]
	canvas.stamp_set = moss
	canvas.stamp_category = big[0]
	view.stamp_random_check.button_pressed = false
	view.stamp_collision_opt.select(0)
	view.stamp_collision_opt.item_selected.emit(0)
	canvas.stamp_pick = picks[2]
	before = canvas.painter.items("StampsFront").size()
	_mouse(canvas, Vector2(100, 400), true)
	for x in range(120, 1000, 20):
		_drag(canvas, Vector2(x, 400 - x * 0.15))
	_mouse(canvas, Vector2(1000, 250), false)
	var laid: Array = canvas.painter.items("StampsFront").slice(before)
	check(laid.size() > 3, "Random off: a stroke lays pieces (%d)" % laid.size())
	check(laid.all(func(s: Sprite2D) -> bool: return s.get_meta(&"mds_stamp") == picks[2] and s.region_rect == moss.regions[picks[2]]), "all of them the sprite picked in the list")
	check(laid.all(func(s: Sprite2D) -> bool: return s.scale.is_equal_approx(Vector2(canvas.stamp_scale, canvas.stamp_scale))), "unflipped, at the Size")
	view.stamp_random_check.button_pressed = true
	view.stamp_path_check.button_pressed = false
	view.queue_free()
	await get_tree().process_frame

func _mouse(canvas: MDSRoomCanvas, p: Vector2, pressed: bool) -> void:
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = pressed
	mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	mb.position = canvas.local_to_screen(p)
	canvas._gui_input(mb)

func _drag(canvas: MDSRoomCanvas, p: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	mm.position = canvas.local_to_screen(p)
	canvas._gui_input(mm)
