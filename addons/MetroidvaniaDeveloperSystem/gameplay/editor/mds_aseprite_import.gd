@tool
class_name MDSAsepriteImport
extends RefCounted
## Reads what Aseprite exports (File > Export Sprite Sheet, or its command line): a picture and a
## .json with each frame's place and length and the tags. Each tag becomes an animation. A
## .aseprite file is exported first by Aseprite itself ([method export_file]), when it is installed.
##
## Both layouts of the .json work (Hash and Array), trimmed frames keep their place, and a tag's
## direction (forward, reverse, ping-pong) and repeat are kept.

const SETTING := "metroidvania_developer_system/aseprite/path"
const ASEPRITE_FILES := "*.json, *.aseprite, *.ase ; Aseprite"

## Reads the .json at [param path]: [code]{image, size, frames, tags}[/code]. Each frame is
## [code]{region, trim, duration}[/code] (duration in ms), each tag [code]{name, from, to,
## direction, repeat}[/code]. Empty with [code]error[/code] when it isn't one.
static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "There is no %s." % path.get_file()}
	return parse(FileAccess.get_file_as_string(path), path.get_base_dir())

## Reads the text of an export; [param dir] is where its picture is.
static func parse(text: String, dir := "") -> Dictionary:
	var json := JSON.new()
	var data: Variant = json.data if json.parse(text) == OK else null
	if not data is Dictionary or not (data as Dictionary).has("frames"):
		return {"error": "It is not an Aseprite export."}
	var raw: Variant = data["frames"]
	var list: Array = []
	if raw is Array:
		list = raw
	elif raw is Dictionary:
		for k: Variant in raw:
			list.append(raw[k])
	var frames: Array[Dictionary] = []
	for f: Variant in list:
		if not f is Dictionary or not (f as Dictionary).has("frame"):
			continue
		var r := _rect(f["frame"])
		var trim := Rect2i()
		if bool(f.get("trimmed", false)) and f.has("spriteSourceSize") and f.has("sourceSize"):
			var placed := _rect(f["spriteSourceSize"])
			var whole := Vector2i(int(f["sourceSize"].get("w", r.size.x)), int(f["sourceSize"].get("h", r.size.y)))
			trim = Rect2i(placed.position, whole - r.size)
		if bool(f.get("rotated", false)):
			continue # Rotated packing isn't drawn by Godot's atlas.
		frames.append({"region": r, "trim": trim, "duration": maxi(1, int(f.get("duration", 100)))})
	var meta: Dictionary = data.get("meta", {}) if data.get("meta", {}) is Dictionary else {}
	var tags: Array[Dictionary] = []
	for t: Variant in meta.get("frameTags", []):
		if t is Dictionary:
			tags.append({
				"name": str(t.get("name", "")),
				"from": clampi(int(t.get("from", 0)), 0, maxi(0, frames.size() - 1)),
				"to": clampi(int(t.get("to", 0)), 0, maxi(0, frames.size() - 1)),
				"direction": str(t.get("direction", "forward")),
				"repeat": int(str(t.get("repeat", "0"))),
			})
	var image := str(meta.get("image", ""))
	return {
		"image": dir.path_join(image.get_file()) if not image.is_empty() and not dir.is_empty() else image,
		"frames": frames,
		"tags": tags,
	}

static func _rect(d: Variant) -> Rect2i:
	if not d is Dictionary:
		return Rect2i()
	return Rect2i(int(d.get("x", 0)), int(d.get("y", 0)), int(d.get("w", 0)), int(d.get("h", 0)))

## A spritesheet that cuts [param texture] into exactly these frames, when they lie on a grid of one
## size with nothing trimmed (null: they don't). Then [code]indices[/code] of the result maps each
## frame to its cell.
static func grid_of(texture: Texture2D, frames: Array[Dictionary]) -> Dictionary:
	if not texture or frames.is_empty():
		return {}
	var cell: Vector2i = frames[0]["region"].size
	var first: Vector2i = frames[0]["region"].position
	var step := cell
	for f in frames:
		if f["trim"] != Rect2i() or f["region"].size != cell:
			return {}
	# The gap between frames: from the nearest one to the right and the nearest one below.
	var gap := Vector2i(-1, -1)
	for f in frames:
		var p: Vector2i = f["region"].position
		if p.y == first.y and p.x > first.x and (gap.x < 0 or p.x - first.x - cell.x < gap.x):
			gap.x = p.x - first.x - cell.x
		if p.x == first.x and p.y > first.y and (gap.y < 0 or p.y - first.y - cell.y < gap.y):
			gap.y = p.y - first.y - cell.y
	var sheet := MDSSpriteSheet.make(texture, cell, first, gap.max(Vector2i.ZERO))
	var at := {}
	for i in sheet.frame_count():
		at[sheet.region(i)] = i
	var indices := PackedInt32Array()
	for f in frames:
		if not at.has(f["region"]):
			return {}
		indices.append(at[f["region"]])
	return {"sheet": sheet, "indices": indices}

## Which of [param keys] tag [param tag] is for: the same name, else the longest key in it, else the
## tag's own name in snake_case.
static func key_of_tag(tag: String, keys: Array[StringName]) -> StringName:
	var name := tag.strip_edges().to_snake_case().replace("-", "_").replace(" ", "_")
	if StringName(name) in keys:
		return StringName(name)
	var found := MDSCharacterAnimationDocument.key_of_file(name + ".png", keys)
	return found if found != &"" else StringName(name)

## The clips of export [param data] (from [method read]) over [param texture]: one per tag, or one
## for all frames when there is no tag (named [param untagged]). Returns
## [code]{clips: Array[MDSAnimationClip], sheet: MDSSpriteSheet or null}[/code].
static func make_clips(data: Dictionary, texture: Texture2D, keys: Array[StringName], untagged: StringName, source_path := "") -> Dictionary:
	var frames: Array[Dictionary] = []
	frames.assign(data.get("frames", []))
	var clips: Array[MDSAnimationClip] = []
	if frames.is_empty() or not texture:
		return {"clips": clips, "sheet": null}
	var grid := grid_of(texture, frames)
	var sheet: MDSSpriteSheet = grid.get("sheet")
	var tags: Array[Dictionary] = []
	tags.assign(data.get("tags", []))
	if tags.is_empty():
		tags.append({"name": String(untagged), "from": 0, "to": frames.size() - 1, "direction": "forward", "repeat": 0, "key": untagged})
	var seen := {}
	for t in tags:
		var key: StringName = t.get("key", key_of_tag(t["name"], keys))
		if key == &"" or seen.has(key):
			continue
		seen[key] = true
		var span := range(mini(t["from"], t["to"]), maxi(t["from"], t["to"]) + 1)
		var base := _common(span.map(func(i: int) -> int: return frames[i]["duration"]))
		var list: Array[MDSAnimationFrame] = []
		for i: int in span:
			var f := frames[i]
			var length := float(f["duration"]) / base
			var frame: MDSAnimationFrame
			if sheet:
				frame = MDSAnimationFrame.of_sheet(sheet, grid["indices"][i], length)
			else:
				frame = MDSAnimationFrame.of_texture(texture, f["region"], length)
				frame.trim = f["trim"]
			list.append(frame)
		var dir: String = t["direction"]
		if dir.begins_with("pingpong_reverse") or dir == "reverse":
			list.reverse()
		var clip := MDSAnimationClip.make(key, null, PackedInt32Array(), 1000.0 / base, int(t["repeat"]) <= 0 and not MDSAnimationKeys.is_one_shot(key))
		clip.custom_frames = list
		clip.direction = MDSAnimationClip.Direction.PING_PONG if dir.begins_with("pingpong") else MDSAnimationClip.Direction.FORWARD
		clip.source = "%s#%s" % [source_path, t["name"]] if not source_path.is_empty() else ""
		clips.append(clip)
	return {"clips": clips, "sheet": sheet}

## The length most of [param durations] have (ms).
static func _common(durations: Array) -> int:
	var count := {}
	var best := 100
	var most := 0
	for d: int in durations:
		count[d] = count.get(d, 0) + 1
		if count[d] > most or (count[d] == most and d < best):
			most = count[d]
			best = d
	return maxi(1, best)

## The picture of an export: the imported texture when the project knows it, else read from the
## file (then it is kept inside the resource that uses it).
static func load_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var image := Image.load_from_file(ProjectSettings.globalize_path(path)) if FileAccess.file_exists(path) else null
	return ImageTexture.create_from_image(image) if image else null

# --- Aseprite's command line ----------------------------------------------------------------------

## Where Aseprite is: the editor setting, the ASEPRITE environment variable, or where it is usually
## installed (empty: not found).
static func find_executable() -> String:
	var candidates := PackedStringArray()
	if Engine.is_editor_hint():
		var es := EditorInterface.get_editor_settings()
		if es.has_setting(SETTING):
			candidates.append(str(es.get_setting(SETTING)))
	candidates.append(OS.get_environment("ASEPRITE"))
	match OS.get_name():
		"Windows":
			for root in [OS.get_environment("ProgramFiles"), OS.get_environment("ProgramFiles(x86)")]:
				if not root.is_empty():
					candidates.append(root.path_join("Aseprite/Aseprite.exe"))
					candidates.append(root.path_join("Steam/steamapps/common/Aseprite/Aseprite.exe"))
		"macOS":
			candidates.append("/Applications/Aseprite.app/Contents/MacOS/aseprite")
			candidates.append(OS.get_environment("HOME").path_join("Library/Application Support/Steam/steamapps/common/Aseprite/Aseprite.app/Contents/MacOS/aseprite"))
		_:
			candidates.append("/usr/bin/aseprite")
			candidates.append("/usr/local/bin/aseprite")
			candidates.append(OS.get_environment("HOME").path_join(".steam/steam/steamapps/common/Aseprite/aseprite"))
	for c in candidates:
		if not c.strip_edges().is_empty() and FileAccess.file_exists(c.strip_edges()):
			return c.strip_edges()
	return ""

## Adds the editor setting for where Aseprite is.
static func register_setting() -> void:
	if not Engine.is_editor_hint():
		return
	var es := EditorInterface.get_editor_settings()
	if not es.has_setting(SETTING):
		es.set_setting(SETTING, "")
	es.set_initial_value(SETTING, "", false)
	es.add_property_info({"name": SETTING, "type": TYPE_STRING, "hint": PROPERTY_HINT_GLOBAL_FILE})

## The arguments that make Aseprite export [param source] as [param png] and [param json].
static func export_arguments(source: String, png: String, json: String) -> PackedStringArray:
	return PackedStringArray(["-b", source, "--sheet", png, "--data", json, "--format", "json-array",
		"--sheet-type", "packed", "--list-tags", "--list-slices"])

## Has Aseprite export .aseprite file [param source] (a path of the computer) into folder
## [param dir] of the project. Returns the .json's path, or [code]error[/code].
static func export_file(source: String, dir: String, executable := "") -> Dictionary:
	var exe := executable if not executable.is_empty() else find_executable()
	if exe.is_empty():
		return {"error": "Aseprite was not found. Set its place in Editor Settings (%s), or export a sprite sheet with a .json from Aseprite." % SETTING}
	var base := source.get_file().get_basename()
	var png := _free_name(dir, base, "png")
	var json := png.get_basename() + ".json"
	var out := []
	var code := OS.execute(exe, export_arguments(source, ProjectSettings.globalize_path(png), ProjectSettings.globalize_path(json)), out, true)
	if code != 0 or not FileAccess.file_exists(json):
		return {"error": "Aseprite could not export %s: %s" % [source.get_file(), "\n".join(out).strip_edges()]}
	return {"json": json, "image": png}

## Copies an export's .json and its picture into folder [param dir] of the project (never over a
## file), the .json pointing at the copied picture. Returns its path, or [code]error[/code].
static func copy_export(json: String, dir: String) -> Dictionary:
	var data := read(json)
	if data.has("error"):
		return data
	var image: String = data["image"]
	if not FileAccess.file_exists(image):
		return {"error": "The picture of %s (%s) is missing." % [json.get_file(), image.get_file()]}
	var png := _free_name(dir, image.get_file().get_basename(), image.get_extension())
	if DirAccess.copy_absolute(image, ProjectSettings.globalize_path(png)) != OK:
		return {"error": "%s could not be copied." % image.get_file()}
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(json))
	if parsed.get("meta") is Dictionary:
		parsed["meta"]["image"] = png.get_file()
	var to := _free_name(dir, png.get_file().get_basename(), "json")
	var f := FileAccess.open(to, FileAccess.WRITE)
	if not f:
		return {"error": "%s could not be written." % to.get_file()}
	f.store_string(JSON.stringify(parsed, "\t"))
	f.close()
	return {"json": to, "image": png}

static func _free_name(dir: String, base: String, ext: String) -> String:
	var to := dir.path_join("%s.%s" % [base, ext])
	var n := 2
	while FileAccess.file_exists(to):
		to = dir.path_join("%s_%d.%s" % [base, n, ext])
		n += 1
	return to
