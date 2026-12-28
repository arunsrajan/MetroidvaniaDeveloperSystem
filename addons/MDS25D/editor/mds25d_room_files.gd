@tool
class_name MDS25DRoomFiles
extends RefCounted
## The files of one room's 3D, for the 2.5D dock and the MCP tools: the changes made by hand to its
## pieces ([MDS25DRoomEdits], in a [code]pieces[/code] folder beside the world) and its bake
## ([MDS25DRoomBake], in [code]baked[/code]). Each change returns a step for [method MDS25DBiomePlaces.run],
## which takes it back; the caller saves the world.

const EDITS := MDS25DView.ROOM_EDITS_KEY
const SCENE := MDS25DView.ROOM_SCENE_KEY

static func _free_file(world: MDSWorld, folder: String, id: String, ending: String, ours: Callable) -> String:
	var stem := world.path.get_file().trim_suffix(".json").trim_suffix(".mdsworld")
	var n := 1
	while true:
		var path := world.path.get_base_dir().path_join(folder).path_join("%s_%s%s.%s" % [stem, id.validate_filename().to_snake_case(), "" if n == 1 else "_%d" % n, ending])
		if not FileAccess.file_exists(path) or ours.call(path):
			return path
		n += 1
	return ""

static func _users(world: MDSWorld, key: String, path: String) -> int:
	return Array(world.get_room_ids()).filter(func(id: String) -> bool: return str(world.get_room_value(id, key, "")) == path).size()

## The file the changes to room [param id]'s pieces are written to: its own, or a new one while another
## room (a copy of it) names that too.
static func edits_file(world: MDSWorld, id: String) -> String:
	var now := str(world.get_room_value(id, EDITS, ""))
	if not now.is_empty() and MDS25DView.edits_in(world, id) and _users(world, EDITS, now) == 1:
		return now
	return _free_file(world, "pieces", id, "tres", func(_p: String) -> bool: return false)

## Gives room [param id] the changes [param edits]. Returns the step ({}: the file could not be saved).
static func give_edits(world: MDSWorld, id: String, edits: MDS25DRoomEdits) -> Dictionary:
	var file := edits_file(world, id)
	return _give(world, id, EDITS, file, func() -> Error: return ResourceSaver.save(edits.copy(), file))

## The file room [param id] is baked to: the bake it had, unless somebody has edited that since. A file that
## isn't a bake, or isn't as it was baked, is never written.
static func bake_file(world: MDSWorld, id: String) -> String:
	var ours := func(path: String) -> bool: return MDS25DRoomBake.is_untouched(path)
	var now := str(world.get_room_value(id, SCENE, ""))
	if not now.is_empty() and ours.call(now) and _users(world, SCENE, now) == 1:
		return now
	return _free_file(world, "baked", id, "tscn", func(path: String) -> bool: return ours.call(path) and _users(world, SCENE, path) == 0)

## Bakes room [param id] ([param room]: its 2D scene) and shows it so. Ask [method MDS25DRoomBake.refusal]
## first. Returns the step ({}: the file could not be saved).
static func bake(world: MDSWorld, id: String, room: Node2D) -> Dictionary:
	var file := bake_file(world, id)
	return _give(world, id, SCENE, file, func() -> Error:
		var made := MDS25DRoomBake.make(world, id, room)
		var err := MDS25DRoomBake.save(made, file)
		made.free()
		return err)

## Shows room [param id] as it is built again; the baked file stays. Returns the step ({}: it isn't baked).
static func unbake(world: MDSWorld, id: String) -> Dictionary:
	if not MDS25DRoomBake.is_baked(str(world.get_room_value(id, SCENE, ""))):
		return {}
	return MDS25DBiomePlaces.put(world, MDS25DBiomePlaces.room(id), null, SCENE)

static func _give(world: MDSWorld, id: String, key: String, file: String, save: Callable) -> Dictionary:
	var place := MDS25DBiomePlaces.room(id)
	var step := {"world": world.path, "place": place, "key": key, "old": MDS25DBiomePlaces.value(world, place, key), "new": file, "file": file, "before": MDS25DBiomePlaces._text(file)}
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	if save.call() != OK:
		return {}
	MDS25DBiomePlaces._written(file)
	step.after = MDS25DBiomePlaces._text(file)
	MDS25DBiomePlaces.set_value(world, place, file, key)
	return step

## Room [param id]'s pieces as it is built now ([param room]: its 2D scene): the book with
## [member MDS25DPieceBook.pieces] and [member MDS25DPieceBook.orphans].
static func book_of(world: MDSWorld, id: String, room: Node2D) -> MDS25DPieceBook:
	var book := MDS25DPieceBook.new(MDS25DView.edits_in(world, id))
	book.listing = true
	var map := MDS25DRoomBake.mapping_of(world, id, room)
	MDS25DRoomBuilder.build(room, MDS25DView.place_style(world, id), map.ppm, MDS25DRoomBake.bounds_of(world, id, room), map, book).free()
	return book

## Locks the piece of [param edit]: keeps how it is made now. False when it isn't made any more.
static func lock(world: MDSWorld, id: String, room: Node2D, edit: MDS25DPieceEdit, edits: MDS25DRoomEdits) -> bool:
	var map := MDS25DRoomBake.mapping_of(world, id, room)
	edit.kept = MDS25DPieceBook.snapshot(edit.id, room, MDS25DView.place_style(world, id), MDS25DRoomBake.bounds_of(world, id, room), map, edits)
	edit.locked = edit.kept != null
	edit.kept_key = str(Time.get_unix_time_from_system()) if edit.locked else ""
	return edit.locked
