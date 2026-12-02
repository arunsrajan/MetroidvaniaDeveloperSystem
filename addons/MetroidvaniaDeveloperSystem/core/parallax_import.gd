@tool
class_name MDSParallaxImport
extends RefCounted
## Builds an [MDSParallaxBackground] from a folder of numbered pictures ([code]1.png[/code],
## [code]2.png[/code] ... [code]44.png[/code]): one picture layer per image, the lowest number
## farthest, each moving a little more than the one behind it. Also edits many layers at once
## (the Parallax tester and the MCP tools), and keeps the list of imported backgrounds the Room
## view's Effects list offers ([method library]).
##
## [b]Depth.[/b] With [i]n[/i] pictures, the one at [i]i[/i] (0 the farthest) scrolls by
## [code]far + (near - far) * t^curve[/code] sideways, [code]t = i / (n - 1)[/code], and by
## [code]vertical[/code] times that up and down. A curve above 1 keeps the far layers close
## together and spreads the near ones out. Behind the room the scroll stays from 0 (still, like a
## sky) to 1 (with the room).
##
## [b]In front.[/b] The pictures whose numbers are in [code]foreground[/code] become
## [member MDSParallaxBackground.foreground_layers] instead: drawn over the room and the player,
## scrolling faster than the room, from [code]fg_far[/code] to [code]fg_near[/code] (1 and above;
## [constant FOREGROUND_MAX] at most) along [code]fg_curve[/code], the lowest number farthest. Up
## and down they move [code]1 + (x - 1) * vertical[/code].

## Picture files a numbered folder may hold.
const IMAGE_EXTENSIONS: PackedStringArray = ["png", "webp", "jpg", "jpeg", "svg", "tga", "bmp"]
## The defaults of an import's options (see [method build]).
const DEFAULTS := {"far": 0.02, "near": 0.6, "curve": 1.6, "vertical": 0.5, "sky": true, "blend_add": [],
	"foreground": [], "fg_far": 1.15, "fg_near": 1.5, "fg_curve": 1.0}
## The most a foreground layer scrolls (times the room's movement).
const FOREGROUND_MAX := 4.0
## The project setting listing the imported backgrounds (scene paths).
const LIBRARY_SETTING := "metroidvania_developer_system/parallax/backgrounds"
## Backgrounds that ship with the Painted Parallax pack, listed too when it is installed.
const PACK_DIR := "res://asset_packs/painted_parallax/backgrounds"
## The Effects list id of a background scene: this, then the scene's path.
const SCENE_PREFIX := "parallax_scene:"
## The meta an effect placed from a background scene keeps that scene's path in.
const SOURCE_META := &"mds_parallax_source"
## What [method apply] can change, as the tester and MCP name it.
const BULK_PROPS: PackedStringArray = ["scroll_x", "scroll_y", "vertical", "horizon", "picture_scale", "alpha", "color", "haze", "autoscroll", "repeat_x", "center_picture", "blend_add", "fill_below", "hang", "height", "seed", "vary_flip", "vary_gap", "vary_height", "vary_size", "vary_tint"]
## How [method apply] combines a value with a layer's own.
const OPS: PackedStringArray = ["set", "add", "multiply"]

## Says when [method library] changes (connect to [code]notifier().changed[/code]).
class Notifier:
	extends RefCounted
	signal changed

static var _notifier: Notifier
static var _thumbs: Dictionary = {} ## path -> [modified time, Texture2D]

static func notifier() -> Notifier:
	if not _notifier:
		_notifier = Notifier.new()
	return _notifier

# --- The folder ---------------------------------------------------------------------------------

## The numbered pictures in [param dir], lowest number first:
## [code]{files: PackedStringArray, numbers: PackedInt32Array, skipped: PackedStringArray,
## problems: PackedStringArray}[/code]. Files named by a number count ([code]7.png[/code],
## [code]007.webp[/code]), alone or after a name without digits ([code]par_07.png[/code],
## [code]layer 7.png[/code]: number 7); others are skipped. Numbers sort as numbers (2
## before 10); two files of one number ([code]1.png[/code] and [code]01.png[/code]) keep the first
## found and report the other.
static func numbered_images(dir: String) -> Dictionary:
	var out := {"files": PackedStringArray(), "numbers": PackedInt32Array(), "skipped": PackedStringArray(), "problems": PackedStringArray()}
	if not DirAccess.dir_exists_absolute(dir):
		out.problems.append("No folder %s" % dir)
		return out
	var found: Dictionary = {} ## number -> file
	var names := Array(DirAccess.get_files_at(dir))
	names.sort()
	for f: String in names:
		var ext := f.get_extension().to_lower()
		if ext in ["import", "uid", "remap"] or f == SETTINGS_FILE:
			continue
		var n := file_number(f)
		if not ext in IMAGE_EXTENSIONS or n < 0:
			out.skipped.append(f)
			continue
		if found.has(n):
			out.problems.append("%s and %s are both number %d: %s is left out" % [found[n], f, n, f])
			continue
		found[n] = f
	var numbers := found.keys()
	numbers.sort()
	for n: int in numbers:
		out.files.append(dir.path_join(found[n]))
		out.numbers.append(n)
	return out

## A seed for layer [param number] (the same number, the same seed): spread out, so neighbouring
## layers' variety looks unrelated.
static func new_seed(number: int) -> int:
	return absi(hash(number * 7919 + 17)) % 100000

## The number a picture file is named by ([code]7.png[/code], [code]par_07.png[/code]: 7), or -1.
## The number is the digits at the end of the name; what comes before has no digits.
static func file_number(file: String) -> int:
	var m := RegEx.create_from_string("^([^0-9]*)([0-9]+)$").search(file.get_file().get_basename())
	if not m or m.get_string(1) in ["-", "+"]:
		return -1
	return m.get_string(2).to_int()

## Where an import of [param dir] is saved by default: in it, named after it.
static func default_scene_path(dir: String) -> String:
	var name := dir.trim_suffix("/").get_file().to_snake_case()
	if name.is_empty():
		name = "parallax"
	return dir.path_join(name + "_parallax.tscn")

## How much background layer [param i] of [param n] scrolls (see the class description): from
## [code]far[/code] to [code]near[/code], both kept from 0 to 1.
static func depth_scroll(i: int, n: int, options: Dictionary = {}) -> Vector2:
	var o := DEFAULTS.merged(options, true)
	var x := _along(i, n, clampf(float(o.far), 0.0, 1.0), clampf(float(o.near), 0.0, 1.0), float(o.curve))
	return Vector2(x, x * float(o.vertical))

## How much foreground layer [param i] of [param n] scrolls: from [code]fg_far[/code] to
## [code]fg_near[/code], both kept from 1 to [constant FOREGROUND_MAX]; up and down
## [code]1 + (x - 1) * vertical[/code], so it also passes faster than the room vertically.
static func foreground_scroll(i: int, n: int, options: Dictionary = {}) -> Vector2:
	var o := DEFAULTS.merged(options, true)
	var x := _along(i, n, clampf(float(o.fg_far), 1.0, FOREGROUND_MAX), clampf(float(o.fg_near), 1.0, FOREGROUND_MAX), float(o.fg_curve))
	return Vector2(x, 1.0 + (x - 1.0) * float(o.vertical))

static func _along(i: int, n: int, from: float, to: float, curve: float) -> float:
	var t := 1.0 if n <= 1 else float(i) / float(n - 1)
	return from + (to - from) * pow(t, maxf(curve, 0.01))

## How much each of the pictures numbered [param numbers] (farthest first) will scroll, the ones
## in [code]options.foreground[/code] in front of the room, the others behind it.
static func scrolls_for(numbers: PackedInt32Array, options: Dictionary = {}) -> PackedVector2Array:
	var front := _ints(DEFAULTS.merged(options, true).foreground)
	var n_front := 0
	for v in numbers:
		if v in front:
			n_front += 1
	var n_back := numbers.size() - n_front
	var out := PackedVector2Array()
	var i_back := 0
	var i_front := 0
	for v in numbers:
		if v in front:
			out.append(foreground_scroll(i_front, n_front, options))
			i_front += 1
		else:
			out.append(depth_scroll(i_back, n_back, options))
			i_back += 1
	return out

static func _ints(list: Variant) -> Array:
	if list is String:
		return Array(parse_numbers(list))
	return Array(list).map(func(v: Variant) -> int: return int(v))

## The background for [param files] (farthest first, as [method numbered_images] gives them),
## not yet in a tree. [param options]: [code]far, near, curve, vertical[/code] (the depth),
## [code]foreground[/code] (the numbers drawn in front of the room) with [code]fg_far, fg_near,
## fg_curve[/code] (their depth),
## [code]sky[/code] (a sky first in the first picture's top and bottom colors, so a view taller
## than the art shows no gap), [code]blend_add[/code] (the numbers drawn added), [code]numbers[/code]
## (each file's number; default 1, 2, 3...), [code]name[/code]. [param loader] loads a file
## (default [method ResourceLoader.load]); a file that does not load is left out.
static func build(files: PackedStringArray, options: Dictionary = {}, loader := Callable()) -> MDSParallaxBackground:
	var o := DEFAULTS.merged(options, true)
	var numbers: PackedInt32Array = o.get("numbers", PackedInt32Array())
	var additive := _ints(o.blend_add)
	var front := _ints(o.foreground)
	var textures: Array[Texture2D] = []
	var nums: PackedInt32Array = []
	for i in files.size():
		var tex := _load(files[i], loader)
		if tex:
			textures.append(tex)
			nums.append(numbers[i] if i < numbers.size() else i + 1)
	var list: Array[MDSParallaxLayer] = []
	var front_list: Array[MDSParallaxLayer] = []
	# The sky takes the colors of the farthest picture behind the room (none: no sky).
	var first_back := 0
	while first_back < nums.size() and nums[first_back] in front:
		first_back += 1
	if bool(o.sky) and first_back < textures.size():
		var c := edge_colors(textures[first_back])
		var sky := MDSParallaxLayer.make(MDSParallaxLayer.Kind.SKY, {"color_top": c[0], "color_bottom": c[1], "scroll_scale": Vector2.ZERO})
		sky.resource_name = "sky"
		list.append(sky)
	var screen_h := MDSEnvironmentEffect.screen_height()
	o.foreground = front
	var scrolls := scrolls_for(nums, o)
	for i in textures.size():
		var tex := textures[i]
		# In front, its horizon is a share of the room: 1 stands it on the room's bottom edge.
		var l := MDSParallaxLayer.make(MDSParallaxLayer.Kind.PICTURE, {
			"picture": tex, "color": Color.WHITE, "scroll_scale": scrolls[i],
			"horizon": 1.0, "fill_below": false, "haze": 0.0, "alpha": 1.0, "autoscroll": 0.0, "repeat_x": true,
			"picture_scale": screen_h / maxf(float(tex.get_height()), 1.0), "blend_add": nums[i] in additive})
		l.resource_name = str(nums[i])
		# A seed of its own, so variety (vary_*) differs from layer to layer.
		l.seed_value = new_seed(nums[i])
		(front_list if nums[i] in front else list).append(l)
	var bg := MDSParallaxBackground.new()
	bg.preset = MDSParallaxBackground.Preset.CUSTOM
	bg.horizon_from_view = true
	bg.layers = list
	if not front_list.is_empty():
		bg.foreground = MDSParallaxBackground.Foreground.CUSTOM
		bg.foreground_layers = front_list
	var name := str(o.get("name", "")).strip_edges().to_pascal_case().validate_node_name()
	bg.name = name if not name.is_empty() else "Parallax"
	return bg

static func _load(path: String, loader: Callable) -> Texture2D:
	if loader.is_valid():
		return loader.call(path) as Texture2D
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

## The average color of [param tex]'s top and bottom rows (its seen pixels), for a sky behind it.
static func edge_colors(tex: Texture2D) -> Array[Color]:
	var img := tex.get_image() if tex else null
	if not img or img.is_empty():
		return [Color(0.1, 0.12, 0.2), Color(0.2, 0.22, 0.3)]
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	return [_row_color(img, 0, Color(0.1, 0.12, 0.2)), _row_color(img, img.get_height() - 1, Color(0.2, 0.22, 0.3))]

static func _row_color(img: Image, y: int, fallback: Color) -> Color:
	var sum := Color(0, 0, 0, 0)
	var count := 0
	var w := img.get_width()
	for k in 32:
		var c := img.get_pixel(clampi(int((k + 0.5) * w / 32.0), 0, w - 1), y)
		if c.a > 0.5:
			sum += c
			count += 1
	if count == 0:
		return fallback
	var avg := sum / float(count)
	return Color(avg.r, avg.g, avg.b, 1.0)

## Saves [param bg] as a scene at [param path] (its folder made if needed). Refuses to replace a
## file unless [param overwrite].
static func save(bg: MDSParallaxBackground, path: String, overwrite := false) -> Error:
	if FileAccess.file_exists(path) and not overwrite:
		return ERR_ALREADY_EXISTS
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var scene := PackedScene.new()
	var err := scene.pack(bg)
	if err != OK:
		return err
	err = ResourceSaver.save(scene, path)
	if err == OK and Engine.is_editor_hint() and path.begins_with("res://") and Engine.has_singleton(&"EditorInterface"):
		var fs: Object = Engine.get_singleton(&"EditorInterface").get_resource_filesystem()
		fs.update_file(path)
	return err

## The background a scene holds (its root, or the first one in it), or null.
static func background_in(node: Node) -> MDSParallaxBackground:
	if node is MDSParallaxBackground:
		return node
	for fx in MDSEnvironment.effects_in(node) if node else []:
		if fx is MDSParallaxBackground:
			return fx
	return null

## An [MDSParallaxBackground] like the one in scene [param path], with its own copies of the
## layers, remembering the scene in its [constant SOURCE_META] meta. Null if it holds none.
static func copy_of_scene(path: String) -> MDSParallaxBackground:
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if not packed:
		return null
	var inst := packed.instantiate()
	var src := background_in(inst)
	var out: MDSParallaxBackground = null
	if src:
		out = MDSEnvironmentEffect.from_data(src.to_data()) as MDSParallaxBackground
		out.transform = Transform2D.IDENTITY
		out.set_meta(SOURCE_META, path)
	inst.free()
	return out

# --- Layer settings beside the pictures (parallax.json) ------------------------------------------

## The file beside numbered pictures that keeps their layers' settings.
const SETTINGS_FILE := "parallax.json"
## What its [code]format[/code] says: a [constant SETTINGS_FILE] of anything else is not read.
const SETTINGS_FORMAT := "mds_parallax"
const SETTINGS_VERSION := 1

## The settings of [param bg]'s numbered picture layers (and its sky), for [method write_settings]:
## each by its number, every value but the picture and the kind, and whether it is in front.
static func settings_data(bg: MDSParallaxBackground) -> Dictionary:
	var list: Array = []
	var all := bg.all_layers()
	for i in all.size():
		var key := _settings_key(all[i])
		if key.is_empty():
			continue
		var values := {}
		for prop in _settings_props(all[i]):
			var v: Variant = all[i].get(prop.name)
			match typeof(v):
				TYPE_BOOL, TYPE_INT, TYPE_FLOAT:
					values[prop.name] = v
				TYPE_VECTOR2:
					values[prop.name] = [v.x, v.y]
				TYPE_COLOR:
					values[prop.name] = [v.r, v.g, v.b, v.a]
				TYPE_PACKED_INT32_ARRAY:
					if not (v as PackedInt32Array).is_empty():
						values[prop.name] = Array(v)
				TYPE_ARRAY:
					if not (v as Array).is_empty():
						values[prop.name] = (v as Array).map(func(poly: PackedVector2Array) -> Array: return Array(poly).map(func(p: Vector2) -> Array: return [p.x, p.y]))
		list.append({"layer": key, "front": bg.is_foreground_index(i), "values": values})
	return {"format": SETTINGS_FORMAT, "version": SETTINGS_VERSION, "horizon_from_view": bg.horizon_from_view, "layers": list}

static func _settings_key(l: MDSParallaxLayer) -> String:
	if not l:
		return ""
	if l.kind == MDSParallaxLayer.Kind.SKY:
		return "sky"
	var n := layer_number(l)
	return str(n) if l.kind == MDSParallaxLayer.Kind.PICTURE and n >= 0 else ""

static func _settings_props(l: MDSParallaxLayer) -> Array:
	return l.get_property_list().filter(func(p: Dictionary) -> bool:
		return p.usage & PROPERTY_USAGE_STORAGE and p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in COPY_SKIP)

## Writes [method settings_data] to [param path]. Refuses ([constant ERR_ALREADY_EXISTS]) to replace
## a file that is not one of ours.
static func write_settings(bg: MDSParallaxBackground, path: String) -> Error:
	if FileAccess.file_exists(path) and (read_settings(path.get_base_dir(), path.get_file()).data as Dictionary).is_empty():
		return ERR_ALREADY_EXISTS
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(settings_data(bg), "\t"))
	return OK

## The settings file of folder [param dir]: [code]{found, data, error}[/code]. [code]data[/code] is
## empty when there is none or it can't be used ([code]error[/code] says why).
static func read_settings(dir: String, file := SETTINGS_FILE) -> Dictionary:
	var path := dir.path_join(file)
	var out := {"found": FileAccess.file_exists(path), "data": {}, "error": ""}
	if not out.found:
		return out
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		out.error = "%s is not valid JSON (line %d)." % [file, json.get_error_line()]
	elif not json.data is Dictionary or json.data.get("format") != SETTINGS_FORMAT:
		out.error = "%s is not an MDS layer settings file: it is not used." % file
	elif not json.data.get("version") is float or json.data.version > SETTINGS_VERSION:
		out.error = "%s is of a newer version than this plugin reads." % file
	elif not json.data.get("layers") is Array:
		out.error = "%s lists no layers." % file
	else:
		out.data = json.data
	return out

## The entry of [param data] for each layer ("1", "2"... or "sky").
static func _settings_entries(data: Dictionary) -> Dictionary:
	var out := {}
	for e: Variant in data.get("layers", []):
		if e is Dictionary and e.get("values") is Dictionary:
			out[str(e.get("layer", ""))] = e
	return out

## Gives [param bg]'s layers their settings in [param data] ([method read_settings]), by number, so
## pictures may be added or taken away: a layer it does not list keeps its own. Values of the wrong
## kind are left out, the others kept in range. Returns how many layers it set.
static func apply_settings(bg: MDSParallaxBackground, data: Dictionary) -> int:
	var entries := _settings_entries(data)
	var all := bg.all_layers()
	var back: Array[MDSParallaxLayer] = []
	var front: Array[MDSParallaxLayer] = []
	var count := 0
	for i in all.size():
		var l := all[i]
		var in_front := bg.is_foreground_index(i)
		var key := _settings_key(l)
		if entries.has(key):
			var e: Dictionary = entries[key]
			if e.get("front") is bool:
				in_front = e.front
			for prop in _settings_props(l):
				if e.values.has(prop.name):
					var v: Variant = _settings_value(e.values[prop.name], prop)
					if v != null:
						l.set(prop.name, v)
			count += 1
		(front if in_front else back).append(l)
	if count == 0:
		return 0
	bg.layers = back
	if not front.is_empty() or not bg.foreground_layers.is_empty():
		bg.foreground = MDSParallaxBackground.Foreground.CUSTOM
		bg.foreground_layers = front
	if data.get("horizon_from_view") is bool:
		bg.horizon_from_view = data.horizon_from_view
	return count

## [param v], as JSON has it, as property [param prop] wants it; null when it is of another kind.
static func _settings_value(v: Variant, prop: Dictionary) -> Variant:
	match int(prop.type):
		TYPE_BOOL:
			return v if v is bool else null
		TYPE_INT, TYPE_FLOAT:
			if not v is float and not v is int:
				return null
			var f := float(v)
			if prop.hint == PROPERTY_HINT_RANGE:
				var r: PackedStringArray = str(prop.hint_string).split(",")
				f = clampf(f, r[0].to_float(), r[1].to_float())
			if prop.type == TYPE_INT:
				return int(f)
			return f
		TYPE_VECTOR2, TYPE_COLOR:
			var n := 2 if prop.type == TYPE_VECTOR2 else 4
			if not v is Array or v.size() != n or not v.all(func(x: Variant) -> bool: return x is float or x is int):
				return null
			if n == 2:
				return Vector2(v[0], v[1])
			return Color(v[0], v[1], v[2], v[3])
		TYPE_PACKED_INT32_ARRAY:
			if not v is Array or not v.all(func(x: Variant) -> bool: return x is float or x is int):
				return null
			return PackedInt32Array(v)
		TYPE_ARRAY:
			# Collision outlines: [[[x, y], ...], ...].
			if not v is Array:
				return null
			var shapes: Array[PackedVector2Array] = []
			for poly: Variant in v:
				var pts: PackedVector2Array = []
				if not poly is Array:
					return null
				for p: Variant in poly:
					if not p is Array or p.size() != 2 or not p.all(func(x: Variant) -> bool: return x is float or x is int):
						return null
					pts.append(Vector2(p[0], p[1]))
				if pts.size() >= 3:
					shapes.append(pts)
			return shapes
	return null

# --- Copying another background's layer values -------------------------------------------------

## What [method copy_layer_values] leaves alone: the picture (each import keeps its own), the kind
## (a picture stays a picture) and the resource's own bookkeeping.
const COPY_SKIP: PackedStringArray = ["picture", "kind", "script", "resource_name", "resource_path", "resource_local_to_scene", "resource_scene_unique_id"]

## How [param source]'s layers pair with [param target]'s, for [method copy_layer_values]: by
## index over all the layers (sky and in front too) when both have as many, else over the picture
## layers alone when those match (a sky on one side only). Returns
## [code]{pairs: [[source index, target index]...], by: "all" | "pictures" | "", source: n, target: n}[/code]
## (in [method MDSParallaxBackground.all_layers] indices; no pairs when the counts differ).
static func copy_pairs(source: MDSParallaxBackground, target: MDSParallaxBackground) -> Dictionary:
	var src := source.all_layers() if source else []
	var dst := target.all_layers() if target else []
	var out := {"pairs": [], "by": "", "source": src.size(), "target": dst.size()}
	if src.is_empty() or dst.is_empty():
		return out
	if src.size() == dst.size():
		for i in src.size():
			out.pairs.append([i, i])
		out.by = "all"
		return out
	var src_pics := _picture_indices(src)
	var dst_pics := _picture_indices(dst)
	if not src_pics.is_empty() and src_pics.size() == dst_pics.size():
		for k in src_pics.size():
			out.pairs.append([src_pics[k], dst_pics[k]])
		out.by = "pictures"
	return out

static func _picture_indices(layers: Array) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for i in layers.size():
		var l: MDSParallaxLayer = layers[i]
		if l and l.kind == MDSParallaxLayer.Kind.PICTURE:
			out.append(i)
	return out

## Gives [param target]'s layers the values of [param source]'s, layer for layer when both have as
## many layers (see [method copy_pairs]): scroll, horizon, picture scale, alpha, tint, haze, drift,
## repeat, additive, seed, variety and the rest, everything but the picture and the kind. A layer
## goes behind or in front of the room as its source layer does, and the background takes the
## source's Fit room height ([member MDSParallaxBackground.horizon_from_view]). Returns
## [code]{copied: n, by, source, target, error}[/code]: nothing is changed when the counts differ.
static func copy_layer_values(source: MDSParallaxBackground, target: MDSParallaxBackground) -> Dictionary:
	var pairing := copy_pairs(source, target)
	var out := {"copied": 0, "by": pairing.by, "source": pairing.source, "target": pairing.target, "error": ""}
	if (pairing.pairs as Array).is_empty():
		out.error = "The background to copy from has %d layers and this one %d: they must have as many (or as many pictures)." % [pairing.source, pairing.target]
		return out
	var src := source.all_layers()
	var dst := target.all_layers()
	var front_of := {}
	for p: Array in pairing.pairs:
		var from: MDSParallaxLayer = src[p[0]]
		var to: MDSParallaxLayer = dst[p[1]]
		if from and to:
			for prop in from.get_property_list():
				var pname: String = prop.name
				# The collision follows the picture it was drawn on, not this one.
				if prop.usage & PROPERTY_USAGE_STORAGE and not pname in COPY_SKIP and not pname in ["collision", "collision_modes"]:
					var v: Variant = from.get(pname)
					to.set(pname, v.duplicate() if v is Resource and not v is Texture2D else v)
			out.copied += 1
		front_of[p[1]] = source.is_foreground_index(p[0])
	# Behind or in front as its source layer is (unpaired layers stay where they are).
	var back: Array[MDSParallaxLayer] = []
	var front: Array[MDSParallaxLayer] = []
	for i in dst.size():
		var in_front: bool = front_of.get(i, target.is_foreground_index(i))
		(front if in_front else back).append(dst[i])
	target.preset = MDSParallaxBackground.Preset.CUSTOM
	target.layers = back
	if not front.is_empty() or target.foreground == MDSParallaxBackground.Foreground.CUSTOM:
		target.foreground = MDSParallaxBackground.Foreground.CUSTOM
		target.foreground_layers = front
	target.horizon_from_view = source.horizon_from_view
	return out

# --- Many layers at once ------------------------------------------------------------------------

## A layer's number: the picture's file number it was imported from, else -1.
static func layer_number(layer: MDSParallaxLayer) -> int:
	return layer.resource_name.to_int() if layer and layer.resource_name.is_valid_int() else -1

## The numbers in [param text]: [code]"3-5, 40"[/code] is 3, 4, 5, 40 (sorted, once each).
static func parse_numbers(text: String) -> PackedInt32Array:
	var found: Dictionary = {}
	for part in text.replace(";", ",").replace(" ", ",").split(",", false):
		var p := part.strip_edges()
		var dash := p.find("-", 1)
		if dash > 0 and p.substr(0, dash).is_valid_int() and p.substr(dash + 1).is_valid_int():
			var a := p.substr(0, dash).to_int()
			var b := p.substr(dash + 1).to_int()
			for n in range(mini(a, b), maxi(a, b) + 1):
				found[n] = true
		elif p.is_valid_int():
			found[p.to_int()] = true
	var out := PackedInt32Array(found.keys())
	out.sort()
	return out

## [param numbers] written short: 3, 4, 5, 40 is [code]"3-5, 40"[/code].
static func format_numbers(numbers: PackedInt32Array) -> String:
	var list := Array(numbers)
	list.sort()
	var parts: PackedStringArray = []
	var i := 0
	while i < list.size():
		var j := i
		while j + 1 < list.size() and int(list[j + 1]) == int(list[j]) + 1:
			j += 1
		parts.append(str(list[i]) if i == j else "%d-%d" % [list[i], list[j]])
		i = j + 1
	return ", ".join(parts)

## The indices in [param layers] that [param which] names: "all", a list of numbers or text like
## "3-10, 40". Numbers are the layers' picture numbers ([method layer_number]) when they have
## them, else their places counted from 1 (farthest first).
static func select(layers: Array, which: Variant) -> PackedInt32Array:
	var out: PackedInt32Array = []
	if which == null or (which is String and str(which).strip_edges().to_lower() in ["", "all"]):
		for i in layers.size():
			out.append(i)
		return out
	var wanted: PackedInt32Array = parse_numbers(str(which)) if which is String else PackedInt32Array(Array(which).map(func(v: Variant) -> int: return int(v)))
	var numbered := layers.any(func(l: MDSParallaxLayer) -> bool: return layer_number(l) >= 0)
	for i in layers.size():
		var n := layer_number(layers[i]) if numbered else i + 1
		if n >= 0 and n in wanted:
			out.append(i)
	return out

## Changes [param prop] (one of [constant BULK_PROPS]) of the layers at [param indices]:
## [param op] "set" gives them [param value], "add" adds it, "multiply" multiplies by it (numbers;
## a color is multiplied too). "vertical" sets the up-and-down scroll to that share of the
## sideways one. Returns how many changed.
static func apply(layers: Array, indices: PackedInt32Array, prop: String, op: String, value: Variant) -> int:
	var changed := 0
	for i in indices:
		if i < 0 or i >= layers.size() or not layers[i]:
			continue
		var l: MDSParallaxLayer = layers[i]
		match prop:
			"scroll_x":
				l.scroll_scale = Vector2(_combine(l.scroll_scale.x, op, value), l.scroll_scale.y)
			"scroll_y":
				l.scroll_scale = Vector2(l.scroll_scale.x, _combine(l.scroll_scale.y, op, value))
			"vertical":
				l.scroll_scale = Vector2(l.scroll_scale.x, l.scroll_scale.x * float(value))
			"color":
				var c: Color = value if value is Color else Color(str(value))
				l.color = l.color * c if op == "multiply" else c
			"seed":
				l.seed_value = int(round(_combine(float(l.seed_value), op, value)))
			"repeat_x", "center_picture", "blend_add", "fill_below", "hang", "vary_flip":
				l.set(prop, bool(value))
			"horizon", "picture_scale", "alpha", "haze", "autoscroll", "height", "vary_gap", "vary_height", "vary_size", "vary_tint":
				var v := _combine(float(l.get(prop)), op, value)
				match prop:
					"alpha", "haze":
						v = clampf(v, 0.0, 1.0)
					"picture_scale":
						v = clampf(v, 0.05, 20.0)
					"horizon":
						v = clampf(v, -1.0, 2.0)
					"autoscroll":
						v = clampf(v, -400.0, 400.0)
					"height":
						v = clampf(v, 0.0, 4000.0)
					"vary_gap":
						v = clampf(v, 0.0, 4.0)
					"vary_height":
						v = clampf(v, 0.0, 2000.0)
					"vary_size":
						v = clampf(v, 0.0, 0.9)
					"vary_tint":
						v = clampf(v, 0.0, 1.0)
				l.set(prop, v)
			_:
				continue
		changed += 1
	return changed

static func _combine(current: float, op: String, value: Variant) -> float:
	match op:
		"add":
			return current + float(value)
		"multiply":
			return current * float(value)
	return float(value)

## Spreads the layers at [param indices] (in their order) over the depth curve again, from
## [param far] to [param near]. [param vertical] below 0 keeps each layer's own up-and-down share.
static func redistribute(layers: Array, indices: PackedInt32Array, far: float, near: float, curve: float, vertical := -1.0) -> void:
	var list := Array(indices)
	list.sort()
	for k in list.size():
		var l: MDSParallaxLayer = layers[list[k]]
		if not l:
			continue
		var ratio := vertical
		if ratio < 0.0:
			ratio = l.scroll_scale.y / l.scroll_scale.x if absf(l.scroll_scale.x) > 0.0001 else 0.5
		l.scroll_scale = depth_scroll(k, list.size(), {"far": far, "near": near, "curve": curve, "vertical": ratio})

# --- The library the Room view offers -----------------------------------------------------------

## The background scenes the Room view's Effects list offers: the imported ones (still there),
## then the Painted Parallax pack's.
static func library() -> PackedStringArray:
	var out: PackedStringArray = []
	for p in ProjectSettings.get_setting(LIBRARY_SETTING, PackedStringArray()):
		if ResourceLoader.exists(str(p)) and not out.has(str(p)):
			out.append(str(p))
	if DirAccess.dir_exists_absolute(PACK_DIR):
		var files := Array(DirAccess.get_files_at(PACK_DIR)).filter(func(f: String) -> bool: return f.ends_with(".tscn"))
		files.sort()
		for f: String in files:
			var p := PACK_DIR.path_join(f)
			if not out.has(p):
				out.append(p)
	return out

## Adds scene [param path] to [method library]. [param persist] saves the project settings.
static func add_to_library(path: String, persist := Engine.is_editor_hint()) -> void:
	var list := PackedStringArray(ProjectSettings.get_setting(LIBRARY_SETTING, PackedStringArray()))
	if not list.has(path):
		list.append(path)
		_store(list, persist)
	notifier().changed.emit()

## Takes scene [param path] out of [method library] (the file stays).
static func remove_from_library(path: String, persist := Engine.is_editor_hint()) -> void:
	var list := PackedStringArray(ProjectSettings.get_setting(LIBRARY_SETTING, PackedStringArray()))
	var i := list.find(path)
	if i >= 0:
		list.remove_at(i)
		_store(list, persist)
	notifier().changed.emit()

static func _store(list: PackedStringArray, persist: bool) -> void:
	ProjectSettings.set_setting(LIBRARY_SETTING, list)
	if persist:
		ProjectSettings.save()

## The name the Effects list shows for scene [param path].
static func display_name(path: String) -> String:
	return path.get_file().get_basename().capitalize()

## A small picture of scene [param path]'s nearest picture layer (null when it has none).
static func thumbnail(path: String, px := 16) -> Texture2D:
	var t := FileAccess.get_modified_time(path) if FileAccess.file_exists(path) else 0
	var key := "%s@%d" % [path, px]
	if _thumbs.has(key) and int(_thumbs[key][0]) == t:
		return _thumbs[key][1]
	var tex: Texture2D = null
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed:
		var inst := packed.instantiate()
		var bg := background_in(inst)
		if bg:
			for k in range(bg.layers.size() - 1, -1, -1):
				var l := bg.layers[k]
				if l and l.picture:
					tex = small_texture(l.picture, px)
					break
		inst.free()
	_thumbs[key] = [t, tex]
	return tex

## [param tex] shrunk to fit [param px] square.
static func small_texture(tex: Texture2D, px: int) -> Texture2D:
	var img := tex.get_image() if tex else null
	if not img or img.is_empty():
		return null
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	var s := float(px) / float(maxi(img.get_width(), img.get_height()))
	img.resize(maxi(1, int(img.get_width() * s)), maxi(1, int(img.get_height() * s)), Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(img)
