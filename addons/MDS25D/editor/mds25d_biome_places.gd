@tool
class_name MDS25DBiomePlaces
extends RefCounted
## Gives biomes ([MDS25DBiome]) to the places of a world: a room, an area or the whole world, for the
## 2.5D dock and the [code]mds25d_biome[/code] MCP tool. Each place gets a file of its own, in a
## [code]biomes[/code] folder beside the world's, so changing one changes no other. Only files made
## here are written: a room style of your own stays as it is, and a change to it goes to a copy.
## [br][br]
## A place is {kind: [code]room[/code], [code]area[/code] or [code]world[/code], id}. Each change
## returns a step, which [method run] takes back or does again.

static func room(id: String) -> Dictionary:
	return {"kind": "room", "id": id}

static func area(id: String) -> Dictionary:
	return {"kind": "area", "id": id}

static func whole_world() -> Dictionary:
	return {"kind": "world", "id": ""}

## What [param place] itself has under [param key] (null: nothing).
static func value(world: MDSWorld, place: Dictionary, key := MDS25DView.ROOM_STYLE_KEY) -> Variant:
	match place.kind:
		"room":
			return world.get_room_value(place.id, key, null)
		"area":
			return (world.get_areas().get(place.id, {}) as Dictionary).get(key)
	return world.get_setting(key, null)

static func set_value(world: MDSWorld, place: Dictionary, v: Variant, key := MDS25DView.ROOM_STYLE_KEY) -> void:
	match place.kind:
		"room":
			world.set_room_value(place.id, key, v)
		"area":
			world.set_area_value(place.id, key, v)
		_:
			world.set_setting(key, v)
			if v == null:
				(world.data.settings as Dictionary).erase(key)

## The style [param place] names itself, or null.
static func own_style(world: MDSWorld, place: Dictionary) -> MDS25DRoomStyle:
	var path := str(value(world, place)) if value(world, place) != null else ""
	return load(path) as MDS25DRoomStyle if not path.is_empty() and ResourceLoader.exists(path) else null

## The style that counts for [param place]: its own, else that of the place it is in.
static func style_at(world: MDSWorld, place: Dictionary) -> MDS25DRoomStyle:
	var own := own_style(world, place)
	if own:
		return own
	match place.kind:
		"room":
			return MDS25DView.place_style(world, place.id)
		"area":
			return own_style(world, whole_world())
	return null

## The place whose style room [param id] shows: itself, its area or the world ({}: none has one).
static func shown_from(world: MDSWorld, id: String) -> Dictionary:
	for p: Dictionary in [room(id), area(world.get_room_area(id)), whole_world()]:
		if own_style(world, p):
			return p
	return {}

## The file a change to [param place]'s biome is written to: its own, when it was made here and no
## other place names it, else a new one.
static func file_for(world: MDSWorld, place: Dictionary) -> String:
	var now := own_style(world, place)
	if now and now.has_meta(MDS25DBiome.META) and _users(world, str(value(world, place))) == 1:
		return str(value(world, place))
	var stem: String = "world" if place.kind == "world" else "%s_%s" % [place.kind, str(place.id).validate_filename().to_snake_case()]
	var dir := world.path.get_base_dir().path_join("biomes")
	var world_stem := world.path.get_file().trim_suffix(".json").trim_suffix(".mdsworld")
	var n := 1
	while true:
		var path := dir.path_join("%s_%s%s.tres" % [world_stem, stem, "" if n == 1 else "_%d" % n])
		if not FileAccess.file_exists(path):
			return path
		n += 1
	return ""

## How many places of [param world] name [param path].
static func _users(world: MDSWorld, path: String) -> int:
	var n := 1 if str(world.get_setting(MDS25DView.ROOM_STYLE_KEY, "")) == path else 0
	for a: String in world.get_areas():
		if str((world.get_areas()[a] as Dictionary).get(MDS25DView.ROOM_STYLE_KEY, "")) == path:
			n += 1
	for id in world.get_room_ids():
		if str(world.get_room_value(id, MDS25DView.ROOM_STYLE_KEY, "")) == path:
			n += 1
	return n

## Gives [param place] the look [param style], saved in its file. Returns the step ({}: the file could
## not be saved). The caller saves the world.
static func give(world: MDSWorld, place: Dictionary, style: MDS25DRoomStyle) -> Dictionary:
	var file := file_for(world, place)
	var step := {"world": world.path, "place": place, "key": MDS25DView.ROOM_STYLE_KEY, "old": value(world, place), "new": file, "file": file, "before": _text(file)}
	var out := MDS25DBiome.copy(style)
	if not out.has_meta(MDS25DBiome.META):
		out.set_meta(MDS25DBiome.META, "")
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	if ResourceSaver.save(out, file) != OK:
		return {}
	_written(file)
	step.after = _text(file)
	set_value(world, place, file)
	return step

## Sets a plain value of [param place] ([param v] null: takes it away), with no file. Returns the step.
static func put(world: MDSWorld, place: Dictionary, v: Variant, key := MDS25DView.ROOM_STYLE_KEY) -> Dictionary:
	var step := {"world": world.path, "place": place, "key": key, "old": value(world, place), "new": v, "file": ""}
	set_value(world, place, v, key)
	return step

const _RUNTIME := preload("res://addons/MDS25D/mds25d_runtime.gd")
const _VIEW := "res://addons/MDS25D/nodes/mds25d_view.gd"

## Makes the game show [param world] in 3D however it is started, or flat. Returns the step.
static func put_play_3d(world: MDSWorld, on: bool) -> Dictionary:
	var v: Variant = true if on else null
	var step := put(world, whole_world(), v, MDS25DView.SETTING)
	step.more = put(world, whole_world(), v, _RUNTIME.FROM_START)
	return step

## Whether [method put_play_3d] is on.
static func is_play_3d(world: MDSWorld) -> bool:
	return bool(world.get_setting(MDS25DView.SETTING, false)) and bool(world.get_setting(_RUNTIME.FROM_START, false))

## Whether the game shows [param world] in 3D: that, or its game scene has a view of its own.
static func plays_3d(world: MDSWorld) -> bool:
	if is_play_3d(world):
		return true
	var game := str(world.get_setting("play_scene", ""))
	return ResourceLoader.exists(game) and Array(ResourceLoader.get_dependencies(game)).any(func(d: String) -> bool: return d.contains(_VIEW))

## Takes [param step] back, or does it again ([param forward]). A file changed by something else
## since is left as it is. Returns what to tell of that ("" when all is well).
static func run(world: MDSWorld, step: Dictionary, forward: bool) -> String:
	var note := ""
	var file: String = step.file
	if not file.is_empty():
		var from: Variant = step.before if forward else step.after
		var to: Variant = step.after if forward else step.before
		if _text(file) != from:
			note = "%s was changed since, so it stays as it is." % file.get_file()
		elif to == null:
			DirAccess.remove_absolute(file)
			_written(file)
		else:
			DirAccess.make_dir_recursive_absolute(file.get_base_dir())
			var f := FileAccess.open(file, FileAccess.WRITE)
			if f:
				f.store_string(to)
				f.close()
				_written(file)
			else:
				note = "Could not write %s." % file.get_file()
	set_value(world, step.place, step.new if forward else step.old, step.key)
	if step.has("more"):
		run(world, step.more, forward)
	return note

## The text of [param file] (null: there is none).
static func _text(file: String) -> Variant:
	return FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else null

## [param file] was written or removed: what is loaded from now on is what it says, and the editor
## knows of it.
static func _written(file: String) -> void:
	MDS25DRoomBake.forget(file)
	if FileAccess.file_exists(file):
		# A new resource, not the loaded one read again: that would keep what the file leaves out.
		var fresh := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
		if fresh:
			# It has its path already, though it isn't the one load() gives: taking it over needs a new start.
			fresh.resource_path = ""
			fresh.take_over_path(file)
			_held[file] = fresh
	else:
		_held.erase(file)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(file)

static var _held := {} ## path -> the style loaded from it, kept so load() gives it
