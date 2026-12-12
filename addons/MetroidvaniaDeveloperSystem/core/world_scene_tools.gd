@tool
class_name MDSWorldSceneTools
extends RefCounted
## Keeps rooms on the world map and their scenes in sync (non-linear mode).
##
## - [method place_scene]: a scene dropped on the map becomes a room of the paint cells its
##   terrain covers ([method footprint]), with its gate nodes as map gates
##   ([method join_placed] connects them to the rooms it touches).
## - [method create_scene_for_room]: a room drawn on the map becomes a new scene with
##   bounds guides and one [MDSGate] per map gate.
## - [method import_gates] / [method write_gates]: sync gates in either direction.
## - [method ensure_gate_nodes]: add the MDSGate nodes a scene lacks (the panel calls it
##   whenever gates are added or connected on the map).
## - [method fit_room_to_scene]: resize the room to the scene's actual content.

const GATE_SIZE_ALONG := 128.0
const GATE_SIZE_ACROSS := 48.0

## Adds a room for [param scene_path], the paint cells of its [method footprint], the top-left
## one at [param world_pos] (to the nearest paint cell). [param meta] is the scanner result for
## the scene. With [param free_spot], it goes to the nearest place no room on [param layer] is
## in. With [param exact], it goes where [param world_pos] says to the pixel (the Full view,
## which showed it there), else on the paint cells. Returns the new room id.
static func place_scene(world: MDSWorld, scene_path: String, meta: Dictionary, world_pos: Vector2, layer: int, area := "", free_spot := false, exact := false) -> String:
	var s := world.get_paint_cell()
	var cells := footprint(world, meta)
	var first := footprint_corner(cells)
	var local := footprint_rects(cells, s)
	if exact:
		var exact_origin := (world_pos - Vector2(first) * s).round()
		if not free_spot or MDSAreaTools.rects_fit(local, layer_rects(world, layer), exact_origin):
			var made := world.add_room(scene_path.get_file().get_basename(), Rect2(exact_origin + Vector2(first) * s, s), layer, area, scene_path, exact_origin)
			var rects: Array = []
			for r in local:
				rects.append([r.position.x, r.position.y, r.size.x, r.size.y])
			world.data.rooms[made].rects = rects
			world._touch()
			import_gates(world, made, meta)
			return made
	# The scene's origin on a paint cell's corner, so its cells are the map's.
	var at := Vector2i((world_pos / s - Vector2(first)).round())
	if free_spot:
		at = nearest_free(cells, MDSAreaTools.occupied(world, layer), at)
	var origin := Vector2(at) * s
	var id := world.add_room(scene_path.get_file().get_basename(), Rect2(origin + Vector2(first) * s, s), layer, area, scene_path, origin)
	var placed: Dictionary = {}
	for c: Vector2i in cells:
		placed[c + at] = true
	world.set_room_cells(id, placed)
	import_gates(world, id, meta)
	return id

## [param cells] (paint cells of size [param s], scene-local) as rectangles (scene px): rows of
## cells, rows alike merged.
static func footprint_rects(cells: Dictionary, s: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for run in MDSWorld.cells_to_runs(cells):
		out.append(Rect2(Vector2(run[0], run[2]) * s, Vector2(run[1] - run[0] + 1, run[3] - run[2] + 1) * s))
	return out

## The rectangles (world px) of every room on [param layer] but [param except].
static func layer_rects(world: MDSWorld, layer: int, except: Array[String] = []) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id in world.get_room_ids():
		if world.get_room_layer(id) == layer and not except.has(id):
			out.append_array(world.get_world_rects(id))
	return out

## The paint cells a scene's room covers on the map, scene-local (cell (0, 0) starts at the
## scene's (0, 0)), from what [MDSSceneScanner] found in it ([param meta]): the rectangles it
## was made with (its MapBounds guides); else the cells its terrain is in and those it closes in
## (a cave's hollow), not the empty corners of its box, so an L or a T stays one; else what its
## pictures cover; else the world's default room size.
static func footprint(world: MDSWorld, meta: Dictionary) -> Dictionary:
	var s := world.get_paint_cell()
	var out: Dictionary = {}
	for r: Rect2 in meta.get("map_bounds", []):
		_cells_of_rect(r, s, out)
	if not out.is_empty():
		return out
	var content: Rect2 = meta.get("content_rect", Rect2())
	var img: Image = meta.get("silhouette") as Image
	var sil: Rect2 = meta.get("silhouette_rect", Rect2())
	if content.has_area() and img and sil.has_area():
		var filled: Dictionary = {}
		var px := sil.size.x / float(img.get_width())
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).r > 0.5:
					filled[Vector2i(((sil.position + (Vector2(x, y) + Vector2(0.5, 0.5)) * px) / s).floor())] = true
		var c0 := Vector2i((content.position / s).floor())
		var c1 := Vector2i((content.end / s).ceil()) - Vector2i.ONE
		# The empty cells the box's edge reaches through empty cells are outside the room.
		var outside: Dictionary = {}
		var todo: Array[Vector2i] = []
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				var c := Vector2i(x, y)
				if (x == c0.x or x == c1.x or y == c0.y or y == c1.y) and not filled.has(c):
					outside[c] = true
					todo.append(c)
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			for d in MDSAreaTools.DIRS:
				var n: Vector2i = c + d
				if n.x >= c0.x and n.x <= c1.x and n.y >= c0.y and n.y <= c1.y and not filled.has(n) and not outside.has(n):
					outside[n] = true
					todo.append(n)
		for y in range(c0.y, c1.y + 1):
			for x in range(c0.x, c1.x + 1):
				if not outside.has(Vector2i(x, y)):
					out[Vector2i(x, y)] = true
		if not out.is_empty():
			return out
	var art: Rect2 = meta.get("visual_rect", Rect2())
	_cells_of_rect(art if art.has_area() else Rect2(Vector2.ZERO, world.get_default_room_size()), s, out)
	return out

## The offset nearest [param at] (in cells) where [param cells] land on none of [param taken]
## ([param at] itself when it is free; searched up to [param radius] cells away).
static func nearest_free(cells: Dictionary, taken: Dictionary, at: Vector2i, radius := 40) -> Vector2i:
	if MDSAreaTools.fits(cells, at, taken):
		return at
	for r in range(1, radius + 1):
		var best := Vector2i(1 << 30, 0)
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var d := Vector2i(dx, dy)
				if MDSAreaTools.fits(cells, at + d, taken) and (best.x == 1 << 30 or d.length_squared() < best.length_squared()):
					best = d
		if best.x != 1 << 30:
			return at + best
	return at

## The top-left corner of [param cells] (the smallest x and y).
static func footprint_corner(cells: Dictionary) -> Vector2i:
	var first := Vector2i(1 << 30, 1 << 30)
	for c: Vector2i in cells:
		first = Vector2i(mini(first.x, c.x), mini(first.y, c.y))
	return first if not cells.is_empty() else Vector2i.ZERO

## The paint cells (of size [param s]) rectangle [param r] covers more than a sliver of, into
## [param out].
static func _cells_of_rect(r: Rect2, s: Vector2, out: Dictionary) -> void:
	var c0 := Vector2i(((r.position + s * 0.25) / s).floor())
	var c1 := Vector2i(((r.end - s * 0.25) / s).ceil()) - Vector2i.ONE
	for y in range(c0.y, maxi(c0.y, c1.y) + 1):
		for x in range(c0.x, maxi(c0.x, c1.x) + 1):
			out[Vector2i(x, y)] = true

## A room just placed ([param id]) joined to the rooms it touches: each of its gates not connected
## yet to the nearest one facing it within a paint cell (a room it touches, there). Returns
## {connected: [[gate, room, gate], ...], apart: [rooms it touches with no door to them]}.
static func join_placed(world: MDSWorld, id: String) -> Dictionary:
	var s := world.get_paint_cell()
	var opposite := {"left": "right", "right": "left", "top": "bot", "bot": "top"}
	var layer := world.get_room_layer(id)
	var connected: Array = []
	for g in world.get_gates(id).keys():
		if not str(world.get_gate(id, g).get("to", "")).is_empty():
			continue
		var at := world.get_gate_world_pos(id, g)
		var best: Array = []
		var best_d := s.x
		for other in world.get_room_ids():
			if other == id or world.get_room_layer(other) != layer:
				continue
			for h in world.get_gates(other).keys():
				if not str(world.get_gate(other, h).get("to", "")).is_empty() or opposite.get(world.get_gate_side(id, g), "") != world.get_gate_side(other, h):
					continue
				var d := at.distance_to(world.get_gate_world_pos(other, h))
				if d <= best_d:
					best_d = d
					best = [other, h]
		if not best.is_empty():
			world.connect_gates(id, g, best[0], best[1])
			connected.append([g, best[0], best[1]])
	var one: Array[String] = [id]
	var apart: Array[String] = []
	for pair in MDSAreaTools.contacts(MDSAreaTools.cells_of(world, one), MDSAreaTools.occupied(world, layer, one)):
		if not apart.has(pair[1]) and not MDSAreaTools.rooms_connected(world, id, pair[1]):
			apart.append(pair[1])
	return {"connected": connected, "apart": apart}

## Scene content rounded outwards to the grid, in scene-local pixels. Falls back to the
## world's default room size when the scene has no terrain yet.
static func _content_rect(world: MDSWorld, meta: Dictionary) -> Rect2:
	var content: Rect2 = meta.get("content_rect", Rect2())
	if not content.has_area():
		return Rect2(Vector2.ZERO, world.get_default_room_size())
	var g := world.get_grid()
	var start := (content.position / g).floor() * g
	var end := (content.end / g).ceil() * g
	return Rect2(start, end - start)

## Replaces the room's shape with the scene's content bounds (one rectangle), keeping the
## scene where it is on the map.
static func fit_room_to_scene(world: MDSWorld, id: String, meta: Dictionary) -> bool:
	var content: Rect2 = meta.get("content_rect", Rect2())
	if not content.has_area() or not world.has_room(id):
		return false
	var local := _content_rect(world, meta)
	world.data.rooms[id].rects = [[local.position.x, local.position.y, local.size.x, local.size.y]]
	world._touch()
	return true

## Adds/updates map gates from the scene's gate nodes. Connections stored as node
## metadata (mds_to_room / mds_to_gate) are applied to unconnected gates.
## Returns the number of gates added or moved.
static func import_gates(world: MDSWorld, id: String, meta: Dictionary) -> int:
	var count := 0
	for t in meta.get("transitions", []):
		var gates := world.get_gates(id)
		var pos: Vector2 = t.position
		if gates.has(t.name):
			gates[t.name].pos = [pos.x, pos.y]
			gates[t.name].side = t.side
		else:
			gates[t.name] = {"pos": [pos.x, pos.y], "side": t.side}
		count += 1
		var to_room: String = t.get("to_room", "")
		var to_gate: String = t.get("to_gate", "")
		if not to_room.is_empty() and str(gates[t.name].get("to", "")).is_empty():
			gates[t.name].to = to_room
			gates[t.name].to_gate = to_gate
			if world.has_gate(to_room, to_gate) and str(world.get_gate(to_room, to_gate).get("to", "")).is_empty():
				world.connect_gates(id, t.name, to_room, to_gate)
	world._touch()
	return count

## Creates a new scene for a room drawn on the map: a Node2D (or the world's
## "scene_template") with a MapBounds guide per rectangle and an MDSGate per map gate. With
## the world setting "notch_fill_style" (a .freeform.tres), an irregular room's notches are
## filled with that style (see [MDSNotchFill]).
static func create_scene_for_room(world: MDSWorld, id: String, scene_path: String) -> Error:
	last_error = ""
	var root: Node
	var template_scene: PackedScene = null
	var template: String = world.get_setting("scene_template", "")
	if not template.is_empty() and ResourceLoader.exists(template):
		template_scene = load(template) as PackedScene
		root = template_scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN_INHERITED)
	else:
		root = Node2D.new()
		var terrain := TileMapLayer.new()
		terrain.name = "Terrain"
		root.add_child(terrain)
		terrain.owner = root
	root.name = id.to_pascal_case() if not id.to_pascal_case().is_empty() else "Room"
	var bounds := Node2D.new()
	bounds.name = "MapBounds"
	bounds.set_meta(&"_edit_lock_", true)
	root.add_child(bounds)
	bounds.owner = root
	var rects := world.get_local_rects(id)
	for i in rects.size():
		var guide := ReferenceRect.new()
		guide.name = "Rect%d" % (i + 1)
		guide.editor_only = true
		guide.border_color = Color(0.3, 0.9, 1.0)
		guide.border_width = 4.0
		guide.position = rects[i].position
		guide.size = rects[i].size
		guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bounds.add_child(guide)
		guide.owner = root
	apply_gate_nodes(world, id, root)
	# Irregular rooms: the notches of their box drawn as deep ground (Fill outside shape).
	var fill_path := str(world.get_setting("notch_fill_style", ""))
	if not fill_path.is_empty() and ResourceLoader.exists(fill_path):
		var fill_style := load(fill_path) as MDSFreeformStyle
		if fill_style:
			MDSNotchFill.add_to_scene(root, rects, fill_style, MDSNotchFill.MARGIN, world.get_local_shape(id))
	DirAccess.make_dir_recursive_absolute(scene_path.get_base_dir())
	var err := repack_safely(root, template_scene, scene_path)
	root.free()
	if err == OK:
		world.set_room_scene(id, scene_path)
	return err

## Generates a cave in each room of [param ids] (see [method MDSRoomPainter.generate_cave], with
## [param fills]) and saves it, making a scene first for rooms that have none ([param path_for]:
## id -> scene path). Every room joins its gates both ways (unless fills.paths is false), and the
## doors between the rooms line up, so the whole area can be crossed and backtracked. With
## [param skip_painted], rooms whose scene has terrain tiles already are left alone.
## [param tiles]: the tileset scenes without one paint with. Returns {made, generated, skipped:
## room ids; failed: id -> why}.
static func generate_area_caves(world: MDSWorld, ids: Array[String], path_for: Callable, fills: Dictionary = {}, tiles: TileSet = null, skip_painted := false, seed_value := 0) -> Dictionary:
	var made: Array[String] = []
	var generated: Array[String] = []
	var skipped: Array[String] = []
	var failed: Dictionary = {}
	for id in ids:
		if not world.has_room(id):
			continue
		var path := world.get_scene_path(id)
		if path.is_empty():
			path = str(path_for.call(id))
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var err := create_scene_for_room(world, id, path)
			if err != OK:
				failed[id] = last_error if not last_error.is_empty() else "could not create %s (error %d)" % [path, err]
				continue
			made.append(id)
		var painter := MDSRoomPainter.open(path, tiles)
		if not painter:
			failed[id] = "could not open %s" % path
			continue
		if skip_painted and not made.has(id) and not painter.layers.Terrain.get_used_cells().is_empty():
			skipped.append(id)
			painter.free_instance()
			continue
		var room_fills := fills.duplicate()
		var rock: Dictionary = room_fills.get("terrain", {})
		if rock.is_empty() or str(rock.get("type", "")) == "terrain":
			if not painter.has_terrains():
				failed[id] = "its tileset has no terrains"
				painter.free_instance()
				continue
			var first: Array = painter.get_terrains()[0]
			if rock.is_empty():
				room_fills.terrain = {"type": "terrain", "set": first[0], "terrain": first[1]}
		painter.generate_cave(world, id, hash([seed_value, id]), int(room_fills.terrain.get("set", 0)), int(room_fills.terrain.get("terrain", 0)), {}, room_fills)
		var save_err := painter.save()
		painter.free_instance()
		if save_err != OK:
			failed[id] = last_error if not last_error.is_empty() else "could not save %s (error %d)" % [path, save_err]
		else:
			generated.append(id)
	return {"made": made, "generated": generated, "skipped": skipped, "failed": failed}

## After rooms were merged into [param id] (see [method MDSWorld.merge_rooms]): its scene's map
## guides (MapBounds) follow its new rectangles, the gate nodes of [param drop_gates] (gates it
## had between the merged rooms) go, and its gates from the other rooms get nodes, where the map
## has them. Does nothing for a room without a scene. Returns OK, or the save's error (see
## [member last_error]).
static func prepare_merged_scene(world: MDSWorld, id: String, drop_gates: PackedStringArray = PackedStringArray()) -> Error:
	last_error = ""
	var path := world.get_scene_path(id)
	if path.is_empty():
		return OK
	var packed := load_fresh(path)
	if not packed:
		last_error = "could not open %s" % path
		return ERR_CANT_OPEN
	var root := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	remove_gate_nodes(root, drop_gates)
	rebuild_map_bounds(world, id, root)
	apply_gate_nodes(world, id, root, true)
	var err := repack_safely(root, packed, path)
	root.free()
	return err

## Takes the gate nodes named [param names] (the scene's own, not ones inside an instanced
## scene) out of the scene instance [param root]. Returns how many went.
static func remove_gate_nodes(root: Node, names: PackedStringArray) -> int:
	if names.is_empty():
		return 0
	var existing: Dictionary = {}
	_collect_gate_nodes(root, root, existing)
	var n := 0
	for gate_name in names:
		var node: Node = existing.get(gate_name)
		if node and is_instance_valid(node) and node.owner == root:
			node.get_parent().remove_child(node)
			node.free()
			n += 1
	return n

## Makes the scene's map guides (the MapBounds node's rectangles, made with the scene) follow
## room [param id]'s rectangles. Scenes without them are left alone.
static func rebuild_map_bounds(world: MDSWorld, id: String, root: Node) -> void:
	var bounds := root.get_node_or_null(^"MapBounds")
	if not bounds:
		return
	for c in bounds.get_children():
		if c is ReferenceRect:
			bounds.remove_child(c)
			c.free()
	var rects := world.get_local_rects(id)
	for i in rects.size():
		var guide := ReferenceRect.new()
		guide.name = "Rect%d" % (i + 1)
		guide.editor_only = true
		guide.border_color = Color(0.3, 0.9, 1.0)
		guide.border_width = 4.0
		guide.position = rects[i].position - (bounds as Node2D).position if bounds is Node2D else rects[i].position
		guide.size = rects[i].size
		guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bounds.add_child(guide)
		guide.owner = root

## A scene loaded again from its file (not the copy cached from before a tool re-saved it).
static func load_fresh(path: String) -> PackedScene:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene

## Brings what was painted and placed in the scenes of rooms merged into [param id] into its
## scene, where each was on the map ([param sources]: [method MDSWorld.merge_rooms]'s
## "sources", {id, origin, scene_path, rects (world)}): their tiles (only those inside their own
## room, the walls where they meet re-connected), their freeform shapes, stamps, effects, tile
## pieces and pictures, and the rest of their nodes (enemies, pickups, instanced scenes...).
## Their gate nodes and map guides are not brought (see [method prepare_merged_scene]). Tiles
## of another tileset or tile size, or off the merged room's grid, come as free tile pieces
## where they were. The room needs a scene ([param tiles]: the tileset for one without).
## Returns {error, tiles, pieces, items, nodes: counts brought; skipped: room ids without a
## scene}.
static func combine_room_scenes(world: MDSWorld, id: String, sources: Array, tiles: TileSet = null) -> Dictionary:
	last_error = ""
	var out := {"error": OK, "tiles": 0, "pieces": 0, "items": 0, "nodes": 0, "skipped": []}
	var path := world.get_scene_path(id)
	var packed := load_fresh(path)
	var target: MDSRoomPainter = MDSRoomPainter.open_packed(packed, path, tiles) if packed else null
	if not target:
		last_error = "room %s has no scene to bring the others into" % id
		out.error = ERR_CANT_OPEN
		return out
	var origin := world.get_origin(id)
	var seams: Dictionary = {} # layer name -> cells to re-connect
	for src: Dictionary in sources:
		var src_path := str(src.get("scene_path", ""))
		var src_packed := load_fresh(src_path) if src_path != path else null
		var p: MDSRoomPainter = MDSRoomPainter.open_packed(src_packed, src_path, tiles) if src_packed else null
		if not p:
			out.skipped.append(str(src.get("id", "")))
			continue
		var src_origin: Vector2 = src.get("origin", Vector2.ZERO)
		var off := src_origin - origin
		var own: Array[Rect2] = []
		for r: Rect2 in src.get("rects", []):
			own.append(Rect2(r.position - src_origin, r.size))
		_combine_tiles(target, p, off, own, seams, out)
		_combine_items(target, p, off, out)
		_combine_nodes(target, p, off, out)
		p.free_instance()
	# The walls where the rooms meet are drawn as one again.
	for n: String in seams:
		var l: TileMapLayer = target.layers[n]
		var by_terrain: Dictionary = {}
		for c: Vector2i in seams[n]:
			var td := MDSRoomPainter.cell_tile_data(l, c)
			if td and td.terrain_set >= 0 and td.terrain >= 0:
				var key := Vector2i(td.terrain_set, td.terrain)
				if not by_terrain.has(key):
					by_terrain[key] = []
				by_terrain[key].append(c)
		for key: Vector2i in by_terrain:
			var cells: Array[Vector2i] = []
			cells.assign(by_terrain[key])
			l.set_cells_terrain_connect(cells, key.x, key.y)
	target.dirty = true
	out.error = target.save()
	target.free_instance()
	return out

## Copies [param p]'s tiles inside [param own] (its room, scene-local) into [param target],
## [param off] further.
static func _combine_tiles(target: MDSRoomPainter, p: MDSRoomPainter, off: Vector2, own: Array[Rect2], seams: Dictionary, out: Dictionary) -> void:
	var inside := func(at: Vector2) -> bool:
		for r in own:
			if r.has_point(at):
				return true
		return own.is_empty()
	for n in MDSRoomPainter.LAYER_ORDER:
		var src: TileMapLayer = p.layers[n]
		var dst: TileMapLayer = target.layers[n]
		var cells: Array[Vector2i] = []
		for c in src.get_used_cells():
			if inside.call(src.transform * src.map_to_local(c)):
				cells.append(c)
		if cells.is_empty():
			continue
		var at := src.transform * src.map_to_local(cells[0]) + off
		var same_grid: bool = p.tile_size() == target.tile_size() and _same_tile_set(src.tile_set, dst.tile_set) \
			and target.cell_rect(n, target.cell_at(n, at)).get_center().distance_to(at) < 0.5 \
			and src.transform.get_rotation() == dst.transform.get_rotation() and src.transform.get_scale() == dst.transform.get_scale()
		if same_grid:
			var seam: Dictionary = seams.get(n, {})
			for c in cells:
				var local := src.transform * src.map_to_local(c)
				var d := target.cell_at(n, local + off)
				dst.set_cell(d, src.get_cell_source_id(c), src.get_cell_atlas_coords(c), src.get_cell_alternative_tile(c))
				out.tiles += 1
				# On its room's edge: re-connected with what is beyond.
				var edge := false
				for k in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if not inside.call(src.transform * src.map_to_local(c + k)):
						edge = true
						break
				if edge:
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							seam[d + Vector2i(dx, dy)] = true
			seams[n] = seam
		else:
			var piece := TileMapLayer.new()
			piece.name = "%s%s" % [n, "Piece"]
			piece.tile_set = src.tile_set
			for c in cells:
				piece.set_cell(c, src.get_cell_source_id(c), src.get_cell_atlas_coords(c), src.get_cell_alternative_tile(c))
			piece.transform = Transform2D(0.0, off) * src.transform
			piece.z_index = MDSRoomPainter.LAYER_Z[n]
			piece.set_meta(MDSRoomPainter.PIECE_META, n)
			target.add_item(piece, MDSRoomPainter.TILES_GROUP)
			out.pieces += 1
	# Hidden tiles too, where they line up.
	for n: String in p.blockout:
		var src: TileMapLayer = p.blockout[n]
		if src.get_used_cells().is_empty() or not _same_tile_set(src.tile_set, target.layers[n].tile_set) or p.tile_size() != target.tile_size():
			continue
		var dst := target.blockout_layer(n)
		for c in src.get_used_cells():
			var local := src.transform * src.map_to_local(c)
			if inside.call(local):
				dst.set_cell(target.cell_at(n, local + off), src.get_cell_source_id(c), src.get_cell_atlas_coords(c), src.get_cell_alternative_tile(c))

static func _same_tile_set(a: TileSet, b: TileSet) -> bool:
	if a == b:
		return true
	return a != null and b != null and not a.resource_path.is_empty() and a.resource_path == b.resource_path

## Copies [param p]'s items (freeform shapes, stamps, effects, tile pieces, pictures) into
## [param target], [param off] further. Outside-shape fills are left: they are made again for
## the merged room's shape.
static func _combine_items(target: MDSRoomPainter, p: MDSRoomPainter, off: Vector2, out: Dictionary) -> void:
	for g in MDSRoomPainter.ITEM_GROUPS:
		for node: Node in p.items(g):
			if node.has_meta(MDSNotchFill.META):
				continue
			var d := MDSRoomPainter._item_data(node)
			if d.has("position"):
				d.position = (d.position as Vector2) + off
			elif d.has("transform"):
				d.transform = Transform2D(0.0, off) * (d.transform as Transform2D)
			target.add_item(MDSRoomPainter._item_from(d), g)
			out.items += 1

## Copies the rest of [param p]'s scene (what isn't tiles, items, gates or map guides) into
## [param target]'s, [param off] further.
static func _combine_nodes(target: MDSRoomPainter, p: MDSRoomPainter, off: Vector2, out: Dictionary) -> void:
	var painted: Array[Node] = []
	for key: String in p._source_paths:
		var node := p.root.get_node_or_null(p._source_paths[key])
		if node:
			painted.append(node)
	for child in p.root.get_children():
		if child.owner != p.root or MDSRoomPainter.is_item(child, p.root) or MDSRoomPainter.ITEM_GROUPS.has(String(child.name)):
			continue
		if String(child.name) in ["MapBounds", "Gates"] or child is MDSGate or child.has_meta(MDSNotchFill.META):
			continue
		var gates: Dictionary = {}
		_collect_gate_nodes(child, child, gates)
		if child is Node2D and MDSSceneScanner._gate_name_re.search(String(child.name).to_lower()):
			continue
		var holds_painted := false
		for node in painted:
			if node == child or child.is_ancestor_of(node):
				holds_painted = true
				break
		if holds_painted:
			continue
		var copy := child.duplicate()
		if copy is Node2D:
			(copy as Node2D).position += off
		elif copy is Control:
			(copy as Control).position += off
		# Scene-unique names (%Name) the merged scene has already stay plain names.
		for n: Node in [copy] + copy.find_children("*", "", true, false):
			if n.unique_name_in_owner and target.root.get_node_or_null(NodePath("%" + String(n.name))):
				n.unique_name_in_owner = false
		for gate_name: String in gates:
			var g: Node = copy.get_node_or_null(child.get_path_to(gates[gate_name]))
			if g and g != copy:
				g.get_parent().remove_child(g)
				g.free()
		target.root.add_child(copy, true)
		copy.owner = target.root
		if copy.scene_file_path.is_empty():
			MDSRoomPainter._own(copy, target.root)
		out.nodes += 1

## The rooms of [param area] on [param layer] in the order a player meets them: from its
## top-left room through its doors, then any it doesn't reach.
static func area_room_order(world: MDSWorld, area: String, layer: int) -> Array[String]:
	var ids := MDSAreaTools.group_rooms(world, area, layer)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var pa := world.get_room_bounds(a).position
		var pb := world.get_room_bounds(b).position
		return pa.y < pb.y or (pa.y == pb.y and pa.x < pb.x))
	var out: Array[String] = []
	var seen: Dictionary = {}
	for start in ids:
		if seen.has(start):
			continue
		var queue: Array[String] = [start]
		seen[start] = true
		while not queue.is_empty():
			var id: String = queue.pop_front()
			out.append(id)
			var next: Array[String] = []
			for g in world.get_gates(id).values():
				var to := str(g.get("to", ""))
				if ids.has(to) and not seen.has(to):
					seen[to] = true
					next.append(to)
			next.sort()
			queue.append_array(next)
	return out

## Adds MDSGate nodes for map gates missing from the room's scene, turns plain gate nodes
## into MDSGates, and moves existing ones to their map position. Never deletes nodes.
## Returns the number of gates in the scene that match the map, or -1 on error.
static func write_gates(world: MDSWorld, id: String) -> int:
	last_error = ""
	var path := world.get_scene_path(id)
	if path.is_empty():
		return -1
	var packed := load(path) as PackedScene
	if not packed:
		return -1
	var root := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	apply_gate_nodes(world, id, root, true)
	var count := 0
	var existing: Dictionary = {}
	_collect_gate_nodes(root, root, existing)
	for g in world.get_gates(id):
		if existing.has(g):
			count += 1
	var err := repack_safely(root, packed, path)
	root.free()
	return count if err == OK else -1

## Adds the MDSGate nodes the room's saved scene lacks (and converts plain gate nodes),
## without moving anything already there. Saves only when something changed. Returns the
## gate names added or converted.
static func ensure_gate_nodes(world: MDSWorld, id: String) -> PackedStringArray:
	last_error = ""
	var path := world.get_scene_path(id)
	var packed: PackedScene = load(path) as PackedScene if not path.is_empty() and ResourceLoader.exists(path) else null
	if not packed:
		return PackedStringArray()
	var root := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var changed := apply_gate_nodes(world, id, root, false)
	if not changed.is_empty() and repack_safely(root, packed, path) != OK:
		changed = PackedStringArray()
	root.free()
	return changed

## What the scene needs for its map gates: {"add": gate names without a node, "convert":
## gate nodes of this scene that are plain nodes (no script, not an instanced scene)}.
static func gate_node_changes(world: MDSWorld, id: String, root: Node) -> Dictionary:
	var existing: Dictionary = {}
	_collect_gate_nodes(root, root, existing)
	var add: PackedStringArray = []
	var convert: Array[Node2D] = []
	for gate_name in world.get_gates(id):
		if not existing.has(gate_name):
			add.append(gate_name)
			continue
		var node: Node2D = existing[gate_name]
		if not node is MDSGate and node.get_script() == null and node.scene_file_path.is_empty() and node.owner == root:
			convert.append(node)
	return {"add": add, "convert": convert}

## A new MDSGate for a map gate, with a collision shape across the doorway (the shape is
## not owned yet).
static func new_gate_node(world: MDSWorld, id: String, gate_name: String) -> MDSGate:
	var gate := MDSGate.new()
	gate.name = gate_name
	gate.collision_layer = 0
	var shape := CollisionShape2D.new()
	shape.name = "Shape"
	var rect := RectangleShape2D.new()
	var side := world.get_gate_side(id, gate_name)
	rect.size = Vector2(GATE_SIZE_ACROSS, GATE_SIZE_ALONG) if side in ["left", "right"] else Vector2(GATE_SIZE_ALONG, GATE_SIZE_ACROSS)
	shape.shape = rect
	gate.add_child(shape)
	return gate

## Position for a gate node under [param parent] so it sits at the map gate.
static func gate_position(world: MDSWorld, id: String, gate_name: String, parent: Node, root: Node) -> Vector2:
	return _local_transform(parent, root).affine_inverse() * world.get_gate_local_pos(id, gate_name)

## Converts a plain gate node into an MDSGate: an Area2D gets the MDSGate script, any
## other Node2D is replaced by a new MDSGate keeping its name, transform and children.
static func convert_gate_node(world: MDSWorld, id: String, node: Node2D, root: Node) -> Node2D:
	if node is Area2D:
		node.set_script(MDSGate)
		if node.find_children("*", "CollisionShape2D", false, false).is_empty() and node.find_children("*", "CollisionPolygon2D", false, false).is_empty():
			var tmp := new_gate_node(world, id, String(node.name))
			var shape: Node = tmp.get_child(0)
			tmp.remove_child(shape)
			tmp.free()
			node.add_child(shape)
			shape.owner = root
		return node
	var gate := new_gate_node(world, id, String(node.name))
	gate.transform = node.transform
	node.replace_by(gate, true)
	gate.owner = root
	for c in gate.get_children():
		if not c.owner:
			c.owner = root
	node.free()
	return gate

## Adds and converts gate nodes on a scene instance. With [param move_existing], gates
## already in the scene move to their map position. Returns the gate names added or
## converted.
static func apply_gate_nodes(world: MDSWorld, id: String, root: Node, move_existing := false) -> PackedStringArray:
	var changes := gate_node_changes(world, id, root)
	var done: PackedStringArray = []
	for node: Node2D in changes.convert:
		done.append(String(node.name))
		convert_gate_node(world, id, node, root)
	var container: Node = root.get_node_or_null(^"Gates")
	for gate_name in changes.add:
		if not container:
			container = Node2D.new()
			container.name = "Gates"
			root.add_child(container)
			container.owner = root
		var gate := new_gate_node(world, id, gate_name)
		gate.position = gate_position(world, id, gate_name, container, root)
		container.add_child(gate)
		gate.owner = root
		for c in gate.get_children():
			c.owner = root
		done.append(gate_name)
	if move_existing:
		var existing: Dictionary = {}
		_collect_gate_nodes(root, root, existing)
		for gate_name in world.get_gates(id):
			if existing.has(gate_name) and not gate_name in changes.add:
				var node: Node2D = existing[gate_name]
				node.position = gate_position(world, id, gate_name, node.get_parent(), root)
	return done

## Why the last [method repack_safely] failed, for the panel's status line ("" after a
## success).
static var last_error := ""

## Saves [param root], an instance of [param packed] (made with
## [code]PackedScene.GEN_EDIT_STATE_INSTANCE[/code]) that was edited, back to [param path]
## without losing anything silently:
## - properties the scene sets on nodes inside an instanced scene are kept (packing drops
##   them unless the instance is marked as having editable children, so it is marked);
## - a node whose script did not load (a compile error, or an autoload it needs missing)
##   would be saved with [code]script = null[/code]: the scene is not saved, and
##   [member last_error] names the node;
## - the UID stays the same;
## - erased tiles are not saved (see [method drop_erased_cells]).
## Every place MDS writes a room scene goes through here.
static func repack_safely(root: Node, packed: PackedScene, path: String) -> Error:
	last_error = ""
	if packed:
		keep_child_overrides(root, packed)
		var lost := lost_scripts(root, packed)
		if not lost.is_empty():
			last_error = "%s was not saved: %s lost %s script (it failed to load or compile, for example because an autoload it uses is missing). Fix the script, then reopen the scene." % [path.get_file(), ", ".join(lost), "its" if lost.size() == 1 else "their"]
			push_error("Metroidvania Developer System: " + last_error)
			return ERR_SCRIPT_FAILED
	drop_erased_cells(root)
	var out := PackedScene.new()
	var err := out.pack(root)
	if err == OK:
		err = save_keeping_uid(out, path)
	if err != OK:
		last_error = "Could not save %s (error %d)." % [path.get_file(), err]
	return err

## Takes the tiles erased from [param root]'s tile layers out of their data. A TileMapLayer
## keeps an erased cell (and every cell its tile_map_data replaced) as an empty entry until
## its next update, which a layer outside the tree only gets when asked; saved like that, the
## scene would keep every tile it ever had.
static func drop_erased_cells(root: Node) -> void:
	var all := root.find_children("*", "TileMapLayer", true, false)
	all.append(root)
	for l in all:
		if l is TileMapLayer:
			(l as TileMapLayer).update_internals()

## Marks every instanced scene that [param packed] sets properties inside as having
## editable children, so packing [param root] again keeps those properties.
static func keep_child_overrides(root: Node, packed: PackedScene) -> void:
	var state := packed.get_state()
	for i in state.get_node_count():
		# A node with no type and no instance of its own is a node of an instanced scene
		# that this scene overrides.
		if not state.get_node_type(i).is_empty() or state.get_node_instance(i) != null or state.get_node_path(i) == NodePath("."):
			continue
		var n := root.get_node_or_null(state.get_node_path(i, true))
		while n and n != root and n.scene_file_path.is_empty():
			n = n.get_parent()
		if n and n != root and not root.is_editable_instance(n):
			root.set_editable_instance(n, true)

## Nodes of [param root] whose scene ([param packed], or a scene it instances) gives them a
## script they no longer have: the script failed to load. Paths relative to [param root].
static func lost_scripts(root: Node, packed: PackedScene) -> PackedStringArray:
	var expected: Dictionary = {}
	_scripted_paths(packed.get_state(), "", expected, 0)
	var out: PackedStringArray = []
	for p: String in expected:
		var n := root.get_node_or_null(NodePath(p if not p.is_empty() else "."))
		if n and n.get_script() == null:
			out.append(String(n.name) if n == root else p)
	return out

static func _scripted_paths(state: SceneState, prefix: String, out: Dictionary, depth: int) -> void:
	if depth > 8:
		return
	for i in state.get_node_count():
		var p := String(state.get_node_path(i)).trim_prefix("./")
		var full := prefix if p == "." else (p if prefix.is_empty() else prefix + "/" + p)
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i, j) == &"script":
				out[full] = true
		var inst := state.get_node_instance(i)
		if inst:
			_scripted_paths(inst.get_state(), full, out, depth + 1)

## Re-saves an existing scene without changing its UID. Maps (MetSys and worlds) point at
## rooms by UID, and some Godot versions drop it when a scene is re-saved from a script.
static func save_keeping_uid(packed: PackedScene, path: String) -> Error:
	var uid := file_uid(path)
	var err := ResourceSaver.save(packed, path)
	if err == OK and uid != ResourceUID.INVALID_ID:
		err = ResourceSaver.set_uid(path, uid)
	return err

static var _uid_re := RegEx.create_from_string("uid=\"(uid://[^\"]+)\"")

## The UID of the resource file at [param path]. A text file's header is read first: outside
## the editor (tools, CI) Godot's UID cache can be missing files saved since the project was
## imported, or hold the UID a file had before.
static func file_uid(path: String) -> int:
	if not FileAccess.file_exists(path):
		return ResourceUID.INVALID_ID
	if path.ends_with(".tscn") or path.ends_with(".tres"):
		var f := FileAccess.open(path, FileAccess.READ)
		var m := _uid_re.search(f.get_line()) if f else null
		if m and ResourceUID.text_to_id(m.get_string(1)) != ResourceUID.INVALID_ID:
			return ResourceUID.text_to_id(m.get_string(1))
	return ResourceLoader.get_resource_uid(path)

## The world's name as game files are named after it (its save and exploration files in
## user://): snake_case, "world" without a name.
static func file_stem(world: MDSWorld) -> String:
	return world.get_world_name().to_snake_case().validate_filename() if not world.get_world_name().is_empty() else "world"

## Creates a ready-to-run game scene for the world: an MDSWorldGame root, a placeholder
## player (CharacterBody2D in the "player" group) with a following camera, a room camera with a
## camera director, area music, and a UI with a minimap (MDSWorldMapView following the player)
## in the top-right corner, area titles and objective banners. The game saves at benches and
## keeps the explored map in user:// files named after the world, so a restarted game continues
## from the last bench with the map as far as the player got. When [param include_gameplay_kit] is true,
## the player is the kit's MDSPlayer with movement and abilities, MDSGameplay is added,
## enforce_requirements is turned on, and the kit's UI is installed.
static func create_game_scene(world: MDSWorld, scene_path: String, include_gameplay_kit := true) -> Error:
	var game := MDSWorldGame.new()
	game.name = world.get_world_name().to_pascal_case() + "Game" if not world.get_world_name().is_empty() else "WorldGame"
	game.world_file = world.path
	game.starting_room = world.get_start_room()
	var stem := file_stem(world)
	game.save_file = "user://%s_save.json" % stem
	game.exploration_file = "user://%s_exploration.json" % stem

	var player: CharacterBody2D
	var camera: Camera2D

	if include_gameplay_kit:
		game.enforce_requirements = true
		const PLAYER_SCENE := "res://addons/MetroidvaniaDeveloperSystem/gameplay/player/mds_player.tscn"
		if ResourceLoader.exists(PLAYER_SCENE):
			var ps := load(PLAYER_SCENE) as PackedScene
			player = ps.instantiate() as CharacterBody2D
		else:
			player = MDSPlayer.build()
		player.name = "Player"
		game.add_child(player)
		player.owner = game
		_own_all_descendants(player, game)
		camera = player.get_node_or_null("Camera2D") as Camera2D
		if not camera:
			camera = Camera2D.new()
			camera.name = "Camera2D"
			player.add_child(camera)
			camera.owner = game
		var gameplay := MDSGameplay.new()
		gameplay.name = "Gameplay"
		game.add_child(gameplay)
		gameplay.owner = game
	else:
		player = CharacterBody2D.new()
		player.name = "Player"
		player.add_to_group(&"player", true)
		game.add_child(player)
		player.owner = game
		var shape := CollisionShape2D.new()
		shape.name = "Shape"
		var capsule := CapsuleShape2D.new()
		capsule.radius = 16
		capsule.height = 64
		shape.shape = capsule
		player.add_child(shape)
		shape.owner = game
		camera = Camera2D.new()
		camera.name = "Camera2D"
		player.add_child(camera)
		camera.owner = game

	# Irregular-room camera zones and room transitions (settings: World settings > Camera).
	var room_camera := MDSRoomCamera.new()
	room_camera.name = "RoomCamera"
	game.add_child(room_camera)
	room_camera.owner = game
	room_camera.camera = camera
	room_camera.target = player
	game.room_camera = room_camera
	var director := MDSCameraDirector.new()
	director.name = "Director"
	room_camera.add_child(director)
	director.owner = game
	var music := MDSMusic.new()
	music.name = "Music"
	game.add_child(music)
	music.owner = game
	# Sound effects: silent default events until the game's sound bank gives them streams.
	var sfx := MDSSfx.new()
	sfx.name = "Sfx"
	game.add_child(sfx)
	sfx.owner = game
	var ui := CanvasLayer.new()
	ui.name = "UI"
	game.add_child(ui)
	ui.owner = game
	var map := MDSWorldMapView.new()
	map.name = "Map"
	map.world_file = world.path
	map.follow_player = true
	# Items still to find show on the map (the pause menu's map follows it).
	map.show_item_marks = true
	map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	map.offset_left = -320
	map.offset_bottom = 220
	map.offset_top = 12
	map.offset_right = -12
	ui.add_child(map)
	map.owner = game
	var title := MDSAreaTitle.new()
	title.name = "AreaTitle"
	ui.add_child(title)
	title.owner = game
	var banner := MDSObjectiveBanner.new()
	banner.name = "ObjectiveBanner"
	ui.add_child(banner)
	banner.owner = game

	if include_gameplay_kit:
		MDSGameplayUi.add_to(ui, game)

	game.player = player
	game.camera = camera
	game.map_view = map
	var packed := PackedScene.new()
	var err := packed.pack(game)
	game.free()
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(scene_path.get_base_dir())
	return ResourceSaver.save(packed, scene_path)

static func _own_all_descendants(n: Node, new_owner: Node) -> void:
	for c in n.get_children():
		c.owner = new_owner
		_own_all_descendants(c, new_owner)

static func _collect_gate_nodes(node: Node, root: Node, out: Dictionary) -> void:
	if node != root and node is Node2D:
		var n := String(node.name)
		if node is MDSGate:
			n = node.get_gate_name()
		if node is MDSGate or MDSLegacy.in_group(node, &"mds_gate") or MDSSceneScanner._gate_name_re.search(n.to_lower()):
			out[n] = node
	for child in node.get_children():
		_collect_gate_nodes(child, root, out)

static func _local_transform(node: Node, root: Node) -> Transform2D:
	var xform := Transform2D.IDENTITY
	var n := node
	while n and n != root:
		if n is Node2D:
			xform = (n as Node2D).transform * xform
		n = n.get_parent()
	return xform
