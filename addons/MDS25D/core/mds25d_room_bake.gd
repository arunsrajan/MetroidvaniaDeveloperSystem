@tool
class_name MDS25DRoomBake
extends RefCounted
## Bakes a room: the 3D that [MDS25DRoomBuilder] makes from its collision, kept as a scene
## ([MDS25DBakedRoom]) that the game loads instead of building it. For the 2.5D dock's [b]Bake[/b] and the
## [code]mds25d_room_bake[/code] MCP tool.
## [br][br]
## The scene is in the room's own space, where [method MDS25DView.room_scene] puts it: without the camera's tilt,
## which the view adds, and with the room's depth path or ring in it. The view shows it only where it
## fits ([method fits]) and builds the room anew elsewhere. Props, objects, lights and water aren't in it: the
## view adds those to every room. The back wall is, and the view leaves it out behind a 3D background.

## Goes up when rooms are built another way, so older bakes are told to be out of date.
const VERSION := 1

## Pixels per metre, as [param world] sets them.
static func ppm_of(world: MDSWorld) -> float:
	var p := float(world.get_setting(MDS25DView.SETTING_PPM, MDS25DSpace.DEFAULT_PPM))
	return p if p > 0.0 else MDS25DSpace.DEFAULT_PPM

static func _origin(room: Node2D) -> Vector2:
	return room.global_position if room.is_inside_tree() else room.position

## The bounds of room [param id] in [param world] (px), where [param room] stands now.
static func bounds_of(world: MDSWorld, id: String, room: Node2D) -> Rect2:
	var r := world.get_room_bounds(id)
	r.position += _origin(room) - world.get_origin(id)
	return r

## Where room [param id] is drawn in 3D when it is the one played: along its depth path or its area's
## ring, without a tilt.
static func mapping_of(world: MDSWorld, id: String, room: Node2D) -> MDS25DMapping:
	var map := MDS25DMapping.new(ppm_of(world))
	var path := MDS25DPath.find_in(room)
	if path:
		var x := MDS25DRoomBuilder._xf(path, room).origin.x
		var bends: Array = []
		for b in path.bends:
			bends.append(Vector3(x + b.x, b.y, b.z))
		map.set_bends(bends)
		return map
	var area := world.get_room_area(id)
	var ring := world.get_area_ring(area) if not area.is_empty() else Vector2.ZERO
	if ring.y > 0.0:
		map.set_ring(ring.x + _origin(room).x - world.get_origin(id).x, ring.y)
	return map

## How the room in [param span] (px, from its origin at [param origin]) bends in 3D: points along it and
## behind it, from its origin (m), the tilt left out.
static func shape_of(map: MDS25DMapping, origin: Vector2, span: Rect2) -> PackedVector3Array:
	var back := map.place_at(origin).affine_inverse()
	var out := PackedVector3Array()
	for i in 17:
		var x := origin.x + lerpf(span.position.x, span.end.x, i / 16.0)
		for z: float in [0.0, -4.0]:
			out.append(back * map.to_world(Vector2(x, origin.y), z))
	return out

## Whether [param baked] shows the room right where its origin is [param origin] (px), drawn through
## [param map]: with the metres and the bends it was baked with.
static func fits(baked: MDS25DBakedRoom, map: MDS25DMapping, origin: Vector2) -> bool:
	if not is_equal_approx(baked.ppm, map.ppm):
		return false
	var now := shape_of(map, origin, baked.span)
	if now.size() != baked.shape.size():
		return false
	for i in now.size():
		if now[i].distance_to(baked.shape[i]) > 0.02:
			return false
	return true

## Why room [param id] can't be baked, in plain words ("": it can).
static func refusal(world: MDSWorld, id: String, room: Node) -> String:
	if not room is Node2D:
		return "Open a room of the world to bake it."
	if not world or not world.has_room(id):
		return "The room isn't in the world, so nothing would show the bake."
	var own := str(world.get_room_value(id, MDS25DView.ROOM_SCENE_KEY, ""))
	if not own.is_empty() and not is_baked(own):
		return "This room has a 3D scene of its own (%s), which a bake would take the place of. Take that away first." % own.get_file()
	if not MDS25DView.place_style(world, id):
		return "Give this room, its area or the world a biome first: without one the game may build the room another way than this."
	if MDS25DRoomBuilder.collect(room).is_empty():
		return "This room has no ground yet, so there is nothing to bake."
	if not world.get_room_bounds(id).has_area():
		return "This room has no size in the world, so its walls and arches can't be placed. Give it a shape on the map."
	return ""

## Room [param id] of [param world] ([param room]: its 2D scene) in 3D, ready to be saved.
static func make(world: MDSWorld, id: String, room: Node2D) -> MDS25DBakedRoom:
	var style := MDS25DView.place_style(world, id)
	var bounds := bounds_of(world, id, room)
	var map := mapping_of(world, id, room)
	var built := MDS25DRoomBuilder.build(room, style, map.ppm, bounds, map, MDS25DPieceBook.new(MDS25DView.edits_in(world, id)))
	var out := MDS25DBakedRoom.new()
	out.name = "Room3D"
	for key in built.get_meta_list():
		out.set_meta(key, built.get_meta(key))
	# From the 2D world's space into the room's.
	var back := map.place_at(_origin(room)).affine_inverse()
	for c in built.get_children():
		built.remove_child(c)
		(c as Node3D).transform = back * (c as Node3D).transform
		out.add_child(c)
	built.free()
	for n: MultiMeshInstance3D in out.find_children("*", "MultiMeshInstance3D", true, false):
		n.multimesh.resource_local_to_scene = true # an art style changes its mesh
	MDS25DBakedRoom.take_textures(out)
	MDS25DBakedRoom.own_all(out)
	out.ppm = map.ppm
	out.span = Rect2(bounds.position - _origin(room), bounds.size)
	out.shape = shape_of(map, _origin(room), out.span)
	out.inputs = inputs(world, id, room)
	return out

static var _known := {} ## path -> [modified time, {baked, inputs}]

## Reads the file at [param path] anew next time: two bakes in one second can be told apart no other way.
static func forget(path: String) -> void:
	_known.erase(path)

static func _facts(path: String) -> Dictionary:
	if path.get_extension() != "tscn" or not ResourceLoader.exists(path):
		return {}
	var time := FileAccess.get_modified_time(path)
	var size := FileAccess.get_size(path)
	if _known.has(path) and _known[path][0] == [time, size]:
		return _known[path][1]
	var out := {}
	var scene := load(path) as PackedScene
	var state := scene.get_state() if scene else null
	if state and state.get_node_count() > 0:
		var props := {}
		for i in state.get_node_property_count(0):
			props[state.get_node_property_name(0, i)] = state.get_node_property_value(0, i)
		var script := props.get(&"script") as Script
		if script and script.get_global_name() == &"MDS25DBakedRoom":
			out = {"inputs": str(props.get(&"inputs", "")), "content": str(props.get(&"content", ""))}
	_known[path] = [[time, size], out]
	return out

## Whether the scene at [param path] is a baked room.
static func is_baked(path: String) -> bool:
	return not _facts(path).is_empty()

## Whether the baked room at [param path] is as it was saved: nobody has edited the file since.
static func is_untouched(path: String) -> bool:
	var facts := _facts(path)
	if facts.is_empty() or str(facts.content).length() != 32:
		return false
	return FileAccess.get_file_as_string(path).replace(facts.content, _BLANK).md5_text() == facts.content

const _BLANK := "00000000000000000000000000000000"

## Saves [param baked] at [param path].
static func save(baked: MDS25DBakedRoom, path: String) -> Error:
	baked.content = _BLANK
	var packed := PackedScene.new()
	var err := packed.pack(baked)
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	err = ResourceSaver.save(packed, path)
	if err != OK:
		return err
	var text := FileAccess.get_file_as_string(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(text.replace(_BLANK, text.md5_text()))
	f.close()
	return OK

## How room [param id] stands: {baked (it shows a bake), path, old (what it is built from has changed since)}.
static func status(world: MDSWorld, id: String, room: Node) -> Dictionary:
	var path := str(world.get_room_value(id, MDS25DView.ROOM_SCENE_KEY, "")) if world else ""
	var facts := _facts(path) if not path.is_empty() else {}
	if facts.is_empty():
		return {"baked": false, "path": "", "old": false}
	return {"baked": true, "path": path, "old": room is Node2D and facts.inputs != inputs(world, id, room)}

# --- What a room is built from ------------------------------------------------------------------------

## A short text that changes when anything room [param id] is built from does: its ground, its shape and place
## in a ring, its style and kit with their files, and the changes made by hand.
static func inputs(world: MDSWorld, id: String, room: Node2D) -> String:
	var style := MDS25DView.place_style(world, id)
	var bounds := bounds_of(world, id, room)
	var origin := _origin(room)
	var map := mapping_of(world, id, room)
	var span := Rect2(bounds.position - origin, bounds.size)
	var parts: Array = [VERSION, map.ppm, _px(span.position), _px(span.size)]
	for p in shape_of(map, origin, span):
		parts.append((p * 100.0).round())
	for s: Dictionary in MDS25DRoomBuilder.collect(room, style):
		parts.append_array([s.kind, str(room.get_path_to(s.node)), (s.side as Color).to_html(), (s.top as Color).to_html()])
		if not style or not style.kit:
			parts.append(_dump(s.texture))
		for p: Vector2 in s.polygon:
			parts.append(_px(p - origin))
	# What scattered pieces keep off.
	if style and style.kit and not style.kit.rules.is_empty():
		for n: Node2D in room.find_children("*", "Node2D", true, false):
			var kind := MDS25DObject.kind_of(n)
			if not kind.is_empty() or n is MDSGate or n is MDSHazard:
				parts.append_array([kind, _px(MDS25DRoomBuilder._xf(n, room).origin - origin), str(n.get(&"size"))])
	parts.append(_dump(style))
	parts.append(_dump(MDS25DView.edits_in(world, id)))
	return "\n".join(parts.map(func(v: Variant) -> String: return str(v))).md5_text()

static func _px(p: Vector2) -> Vector2i:
	return Vector2i((p * 10.0).round())

static var _files := {} ## path -> [modified time, md5]

static func _file(path: String) -> String:
	var own := path.get_slice("::", 0)
	if not FileAccess.file_exists(own):
		return path
	var time := FileAccess.get_modified_time(own)
	if not _files.has(own) or _files[own][0] != time:
		_files[own] = [time, FileAccess.get_md5(own)]
	return "%s %s" % [path, _files[own][1]]

static func _dump(v: Variant) -> String:
	if v is Array:
		return "[%s]" % ",".join((v as Array).map(_dump))
	if not v is Object:
		return var_to_str(v)
	var r := v as Resource
	if not r:
		return "-"
	if not (r is MDS25DRoomStyle or r is MDS25DRoomKit or r is MDS25DRule or r is MDS25DScatterPiece or r is MDS25DRoomEdits or r is MDS25DPieceEdit):
		if not r.resource_path.is_empty():
			return _file(r.resource_path)
		return (r as Texture2D).get_image().get_data().hex_encode().md5_text() if r is Texture2D and (r as Texture2D).get_image() else r.get_class()
	var out: PackedStringArray = []
	var script := r.get_script() as Script
	# A script of your own may build another way after an edit.
	if not script.resource_path.begins_with("res://addons/MDS25D/"):
		out.append(_file(script.resource_path))
	for p: Dictionary in r.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name != "kept":
			out.append("%s=%s" % [p.name, _dump(r.get(p.name))])
	return "{%s}" % ";".join(out)
