@tool
class_name MDS25DRoomChecks
extends RefCounted
## What to know about a room's 3D look, in plain words: why its platforms have no pillars, which
## model is too heavy, why its biome doesn't show. The 2.5D dock lists them under the biome, and the
## [code]mds25d_biome[/code] MCP tool replies with them.

## More pieces than this in one room, strewn by the kit, are worth a word.
const MANY_PIECES := 3000

static var _models := {} ## path -> [modified time, triangles]

## What to know about [param room] (its 2D scene) built as [param style] says. [param world] and
## [param id]: the world it is a room of, where it is one. [param pieces]: how many pieces the kit
## strewed, where it is built.
static func check(room: Node, style: MDS25DRoomStyle, world: Object = null, id := "", pieces := 0) -> PackedStringArray:
	var out := PackedStringArray()
	if world and not id.is_empty():
		var bad: Array = []
		MDS25DView.place_style(world, id, bad)
		for path: String in bad:
			out.append("The file %s is missing or isn't a room style, so the next one that is set is used." % path.get_file())
		var own := str(world.call(&"get_room_value", id, MDS25DView.ROOM_SCENE_KEY, ""))
		var baked := MDS25DRoomBake.status(world as MDSWorld, id, room) if world is MDSWorld else {"baked": false}
		if baked.baked:
			if baked.old:
				out.append("This room was baked before it was last changed, so the game shows it as it was then. Bake it again, or unbake it.")
		elif not own.is_empty():
			out.append("This room has a 3D scene of its own (%s), so its biome doesn't show." % own.get_file())
			return out
	if not style:
		style = MDS25DRoomStyle.new()
	var solids := MDS25DRoomBuilder.collect(room, style)
	if solids.is_empty():
		out.append("This room has no ground yet. Paint some in the Room view and save it: the 3D is built from it.")
	var kit := style.kit
	if kit:
		if kit.supports and _runs(kit, "supports"):
			_pillars(kit, solids, style, out)
		var scenes := {}
		for s: PackedScene in [kit.ledge_scene, kit.support_scene, kit.arch_scene] + kit.ruin_scenes:
			if s:
				scenes[s] = true
		for r in kit.rules:
			if r is MDS25DScatterRule and r.enabled:
				for p in (r as MDS25DScatterRule).pieces:
					if p and p.scene:
						scenes[p.scene] = true
		for s: PackedScene in scenes:
			_heavy(s, out)
	var seen := {}
	for n in room.find_children("*", "", true, false):
		var s: PackedScene = n.model if n is MDS25DModel else n.scene if n is MDS25DProp else n.scene if n is MDS25DObject else null
		if s and not seen.has(s):
			seen[s] = true
			_heavy(s, out)
	if pieces > MANY_PIECES:
		out.append("%d pieces are strewn about this room, which may be slow. Turn the density down." % pieces)
	return out

static func _runs(kit: MDS25DRoomKit, rule: String) -> bool:
	return kit.rules.is_empty() or kit.rules.any(func(r: MDS25DRule) -> bool: return r and r.enabled and r.get_id() == rule)

static func _pillars(kit: MDS25DRoomKit, solids: Array, style: MDS25DRoomStyle, out: PackedStringArray) -> void:
	var frames := kit.frames(solids, style)
	var high := 0
	for f: Dictionary in frames:
		if Array(f.bottoms).all(func(y: float) -> bool: return y == -INF):
			high += 1
	if high > 0:
		out.append("This room has %s with no ground within %d px below, so %s no pillars." % ["1 platform" if high == 1 else "%d platforms" % high, roundi(kit.support_max), "it has" if high == 1 else "they have"])
	var platforms := solids.filter(func(s: Dictionary) -> bool: return s.kind == MDS25DRoomBuilder.PLATFORM).size()
	var narrow := platforms - frames.size()
	if narrow > 0:
		out.append("%s too narrow for pillars." % ("1 platform is" if narrow == 1 else "%d platforms are" % narrow))

## A line when [param scene] has more triangles than suit something drawn this small.
static func _heavy(scene: PackedScene, out: PackedStringArray) -> void:
	var path := scene.resource_path
	var time := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	if path.is_empty() or not _models.has(path) or _models[path][0] != time:
		_models[path] = [time, _triangles(scene)]
	var tris: int = _models[path][1]
	if tris > MDS25DModelCheck.MANY_TRIANGLES:
		out.append("The model %s is too heavy: %d triangles. Under %d draws well." % [path.get_file(), tris, MDS25DModelCheck.MANY_TRIANGLES])

static func _triangles(scene: PackedScene) -> int:
	return int(MDS25DModelCheck.check_scene(scene).triangles)
