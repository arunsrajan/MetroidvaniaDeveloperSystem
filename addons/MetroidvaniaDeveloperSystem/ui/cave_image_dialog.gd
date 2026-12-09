@tool
class_name MDSCaveImageDialog
extends ConfirmationDialog
## The Room view's "Cave from picture..." dialog: pick a picture of a cave (a sketch or painted
## art), see how it is read ([MDSCaveImageReader]) and the cave it makes ([MDSCaveFromImage]):
## the picture's cave, or new ones with its feel. What each layer is painted with is picked from
## the picture's colors ([MDSCaveFillMatcher]) and can be changed. The cave is shown in the
## dialog and over the room before anything is painted ([method MDSRoomPainter.plan_cave]);
## Make cave paints it (one undo step), Cancel leaves the room as it is.

signal made(plan: MDSCavePlan)

## The layers a fill is picked for, and the picture's class whose color a solid color takes.
const LAYERS := ["terrain", "background", "decor", "foreground"]
const LAYER_CLASSES := {"terrain": MDSCaveImageReader.Class.ROCK, "background": MDSCaveImageReader.Class.OPEN,
	"decor": MDSCaveImageReader.Class.FOLIAGE, "foreground": MDSCaveImageReader.Class.FOREGROUND}
# l10n: text
const LAYER_TITLES := {"terrain": "Terrain (rock)", "background": "Background", "decor": "Decorations", "foreground": "Foreground (in front)"}
## Statistics compared in the dialog.
# l10n: text
const STAT_NAMES := {"air_frac": "Open space", "floor_per_100u2": "Floors / 100 cells", "ledges_per_100u2": "Ledges / 100 cells", "thickness_p50": "Passage width"}

var view: MDSRoomView
var reader := MDSCaveImageReader.new()
var plan: MDSCavePlan
var read: MDSCaveImageRead
## What the matcher picked ([method MDSCaveFillMatcher.pick]).
var picks: Dictionary = {}
## Fills picked by hand: layer -> fill; layers ticked or unticked by hand: layer -> bool.
var overrides: Dictionary = {}
var layer_on: Dictionary = {}
## What else is taken from the picture ([constant MDSCaveFromImage.LAYERS]) ticked or unticked by
## hand: key -> bool; and whether the room's stamps and effects are replaced.
var picture_on: Dictionary = {}
var replace_items := false

var _path: LineEdit
var _source: TextureRect
var _classes: TextureRect
var _kind: OptionButton
var _side: OptionButton
var _split: HSlider
var _split_auto: Button
var _fit: OptionButton
var _colors_box: GridContainer
var _mode: OptionButton
var _seed: SpinBox
var _rough: HSlider
var _tries: SpinBox
var _layer_checks: Dictionary = {}
var _layer_opts: Dictionary = {}
var _layer_fills: Dictionary = {} ## layer -> the fills its option lists, in order
var _stamps_check: CheckBox
var _picture_checks: Dictionary = {}
var _replace_check: CheckBox
var _rock_as: OptionButton
## Whether the cave previewed is painted in the room now (taken back on Cancel).
var _shown := false
var _info: Label
var _numbers: Label
var _timer: Timer
var _file_dialog: EditorFileDialog
var _quiet := false

func _init() -> void:
	title = "Cave from picture"
	ok_button_text = "Make cave"
	var box := VBoxContainer.new()
	MDSUi.scroll_content(self, box)
	box.add_child(MDSUi.hint("Makes the room's cave from a picture of a cave: a sketch in flat colors (dark rock, light open space) or painted art (a screenshot, concept art). Match the picture keeps its rock where it is; New variation makes new caves with its feel (as open, passages as wide, as many floors and ledges). Each layer is painted with what looks most like the picture, its rock as rock shapes (tiles for a blocky picture). The room shows the cave as it will be: Make cave keeps it (one undo step), Cancel takes it back."))
	var file_row := HBoxContainer.new()
	box.add_child(file_row)
	file_row.add_child(MDSUi.label("Picture"))
	_path = LineEdit.new()
	_path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path.placeholder_text = "an image file (drag one from the FileSystem dock)"
	MDSUi.path_drop(_path)
	MDSUi.commit_line(_path, func(t: String) -> void: load_picture(t.strip_edges()))
	file_row.add_child(_path)
	var choose := MDSUi.button("Choose...", "Pick an image anywhere on this computer")
	choose.pressed.connect(_choose_file)
	file_row.add_child(choose)
	var pictures := HBoxContainer.new()
	pictures.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(pictures)
	_source = _picture("The picture")
	_classes = _picture("How it is read, over the room: rock grey, ledges orange, open space dark blue, dark shapes in front purple, foliage green")
	for t in [_source, _classes]:
		pictures.add_child(t)
	box.add_child(MDSUi.title("Reading the picture", 13))
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	_kind = _option(grid, "Read as", MDSCaveImageReader.KIND_NAMES, "Detect: a few flat colors is a sketch, shaded art with many colors is painted")
	_kind.item_selected.connect(func(i: int) -> void: _reading_changed())
	_side = _option(grid, "Rock is", MDSCaveImageReader.SIDE_NAMES, "Painted art: which part of the picture is rock, the darker or the lighter (Detect: the part covering more of its edge, with more texture)")
	_side.item_selected.connect(func(i: int) -> void: _reading_changed())
	grid.add_child(MDSUi.label("Split at"))
	var split_row := HBoxContainer.new()
	_split = HSlider.new()
	_split.min_value = 1
	_split.max_value = 99
	_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split.custom_minimum_size.x = 160 * MDSUi.editor_scale()
	_split.tooltip_text = "Painted art: the brightness that splits rock from open space"
	_split.value_changed.connect(func(v: float) -> void:
		if not _quiet:
			reader.threshold = v / 100.0
			_reading_changed())
	split_row.add_child(_split)
	_split_auto = MDSUi.button("Auto", "Split where the picture's brightness falls in two (Otsu's method)")
	_split_auto.pressed.connect(func() -> void:
		reader.threshold = -1.0
		_reading_changed())
	split_row.add_child(_split_auto)
	grid.add_child(split_row)
	_fit = _option(grid, "Lay over room", MDSCaveImageReader.FIT_NAMES, "How the picture is laid over the room's box on the map")
	_fit.item_selected.connect(func(i: int) -> void: _schedule())
	_colors_box = GridContainer.new()
	_colors_box.columns = 3
	box.add_child(_colors_box)
	box.add_child(MDSUi.title("The cave", 13))
	var cave_grid := GridContainer.new()
	cave_grid.columns = 2
	box.add_child(cave_grid)
	_mode = _option(cave_grid, "Make", MDSCaveFromImage.MODE_NAMES, "Match the picture: its rock where it is in the room. New variation: new caves as open as it, with passages as wide and as many floors and ledges")
	_mode.item_selected.connect(func(i: int) -> void:
		_update_controls()
		_schedule())
	_rock_as = _option(cave_grid, "Rock as", MDSCaveRockShapes.ROCK_AS_NAMES, "Rock shapes: the rock traced into smooth shapes, its edges where the picture's are. Tiles: square tiles on the grid. Detect: tiles only when the picture's rock is blocky (straight sides, square corners)")
	_rock_as.item_selected.connect(func(i: int) -> void: _schedule())
	cave_grid.add_child(MDSUi.label("Seed"))
	var seed_row := HBoxContainer.new()
	_seed = SpinBox.new()
	_seed.min_value = 0
	_seed.max_value = 999999
	_seed.tooltip_text = "The same seed makes the same cave again"
	_seed.value_changed.connect(func(v: float) -> void: _schedule())
	seed_row.add_child(_seed)
	var another := MDSUi.button("New variation", "Another cave with the picture's feel (a new seed)")
	another.pressed.connect(new_variation)
	seed_row.add_child(another)
	cave_grid.add_child(seed_row)
	cave_grid.add_child(MDSUi.label("Rough edges"))
	_rough = HSlider.new()
	_rough.min_value = 0
	_rough.max_value = 100
	_rough.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rough.tooltip_text = "Match the picture: roughen the rock's edges a little (0: as read)"
	_rough.value_changed.connect(func(v: float) -> void: _schedule())
	cave_grid.add_child(_rough)
	cave_grid.add_child(MDSUi.label("Tries"))
	_tries = SpinBox.new()
	_tries.min_value = 1
	_tries.max_value = 30
	_tries.value = 8
	_tries.tooltip_text = "New variation: caves made to find the one closest to the picture's numbers"
	_tries.value_changed.connect(func(v: float) -> void: _schedule())
	cave_grid.add_child(_tries)
	var layers_title := HBoxContainer.new()
	layers_title.add_child(MDSUi.title("Layers", 13))
	var auto := MDSUi.button("Pick automatically", "Pick every layer's fill again from the picture's colors")
	auto.pressed.connect(func() -> void:
		overrides.clear()
		layer_on.clear()
		_schedule())
	layers_title.add_child(auto)
	box.add_child(layers_title)
	var layer_grid := GridContainer.new()
	layer_grid.columns = 2
	box.add_child(layer_grid)
	for layer: String in LAYERS:
		var check := CheckBox.new()
		check.text = LAYER_TITLES[layer]
		check.tooltip_text = "Paint this layer (unticked: Generate cave leaves it to its defaults: the Terrain is always painted)"
		check.disabled = layer == "terrain"
		check.toggled.connect(func(on: bool) -> void:
			if not _quiet:
				layer_on[layer] = on
				_schedule())
		layer_grid.add_child(check)
		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.item_selected.connect(func(i: int) -> void:
			if not _quiet:
				overrides[layer] = _layer_fills[layer][i]
				layer_on[layer] = true
				_schedule())
		layer_grid.add_child(opt)
		_layer_checks[layer] = check
		_layer_opts[layer] = opt
	_stamps_check = CheckBox.new()
	_stamps_check.text = "Stamps along the floors"
	_stamps_check.tooltip_text = "Scatter stamps along the floors: the project's stamps that look most like the picture's foliage (else the Stamps tool's set). Ticked when the picture has foliage"
	_stamps_check.toggled.connect(func(on: bool) -> void:
		if not _quiet:
			layer_on["stamps"] = on
			_schedule())
	box.add_child(_stamps_check)
	box.add_child(MDSUi.title("From the picture", 13))
	var picture_grid := GridContainer.new()
	picture_grid.columns = 2
	box.add_child(picture_grid)
	var picture_tips := {
		"blend": "Color the Background as the picture's open space is where each cell is: its colors smoothed, in a few shades",
		"platforms": "Platforms floating in the picture's open space become round shapes in the rock's color (Match the picture)",
		"hazards": "Spikes where the picture shows them (Match the picture), or as many as it shows (New variation)",
		"fog": "Fog in the color of the picture's smoke and haze, behind the tiles",
		"motes": "The picture's floating lights: embers, or fireflies, in front of the tiles",
		"parallax": "A parallax background in the picture's colors (the Background lets it show through a little)",
	}
	for i in MDSCaveFromImage.LAYERS.size():
		var key: String = MDSCaveFromImage.LAYERS[i]
		var check := CheckBox.new()
		check.text = MDSCaveFromImage.LAYER_NAMES[i]
		check.tooltip_text = picture_tips[key]
		check.toggled.connect(func(on: bool) -> void:
			if not _quiet:
				picture_on[key] = on
				_schedule())
		picture_grid.add_child(check)
		_picture_checks[key] = check
	_replace_check = CheckBox.new()
	_replace_check.text = "Replace the room's stamps and effects"
	_replace_check.tooltip_text = "Take out the room's stamps, effects and parallax backgrounds (placed by hand too) when the cave is made. Off: only what an earlier cave or picture put in is replaced"
	_replace_check.toggled.connect(func(on: bool) -> void:
		if not _quiet:
			replace_items = on
			_schedule())
	box.add_child(_replace_check)
	_numbers = MDSUi.hint("")
	box.add_child(_numbers)
	_info = MDSUi.hint("")
	box.add_child(_info)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.25
	_timer.timeout.connect(update_preview)
	add_child(_timer)
	confirmed.connect(_on_confirmed)
	canceled.connect(take_back)
	close_requested.connect(take_back)

func _picture(tip: String) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(220, 140) * MDSUi.editor_scale()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.tooltip_text = tip
	return t

func _option(grid: GridContainer, text: String, names: PackedStringArray, tip: String) -> OptionButton:
	grid.add_child(MDSUi.label(text))
	var o := OptionButton.new()
	for i in names.size():
		o.add_item(names[i], i)
	o.tooltip_text = tip
	grid.add_child(o)
	return o

## Opens the dialog for the view's room, with [param path] (else the picture its cave was made
## from last time, with the same settings).
func open(p_view: MDSRoomView, path := "") -> void:
	view = p_view
	overrides.clear()
	layer_on.clear()
	picture_on.clear()
	replace_items = false
	plan = null
	var last: Dictionary = {}
	if view.world and view.world.has_room(view.room_id):
		var v: Variant = view.world.get_room_value(view.room_id, "cave_image", {})
		last = v if v is Dictionary else {}
	_quiet = true
	_mode.select(maxi(0, MDSCaveFromImage.MODES.find(str(last.get("mode", "match")))))
	_seed.value = int(last.get("seed", absi(hash(view.room_id)) % 100000))
	_fit.select(int(last.get("fit", MDSCaveImageReader.Fit.CONTAIN)))
	_rough.value = float(last.get("roughness", 0.0)) * 100.0
	_tries.value = int(last.get("tries", 8))
	_rock_as.select(maxi(0, MDSCaveRockShapes.ROCK_AS.find(str(last.get("rock", "auto")))))
	MDSCaveFromImage.apply_options(reader, last.get("options", {}))
	var was_on: Variant = last.get("layers", {})
	if was_on is Dictionary:
		for k in was_on:
			picture_on[str(k)] = bool(was_on[k])
	replace_items = bool(last.get("replace", false))
	_quiet = false
	if path.is_empty():
		path = str(last.get("path", ""))
	MDSUi.popup_fitted(self, 760)
	if not path.is_empty():
		load_picture(path)
	else:
		_update_controls()
		_info.text = "Pick a picture of a cave."

func load_picture(path: String) -> void:
	if path.is_empty():
		return
	_path.text = path
	var err := reader.load_image(path)
	if err != OK:
		reader.image = null
		_info.text = "Could not read %s (error %d). PNG, JPG, WebP, BMP, TGA and SVG files work." % [path.get_file(), err]
		_source.texture = null
		_update_controls()
		return
	_source.texture = ImageTexture.create_from_image(reader.image)
	_update_controls()
	update_preview()

func _choose_file() -> void:
	if not _file_dialog:
		_file_dialog = EditorFileDialog.new()
		_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
		_file_dialog.filters = MDSTraceDialog.IMAGE_FILTERS
		_file_dialog.file_selected.connect(load_picture)
		add_child(_file_dialog)
	_file_dialog.popup_file_dialog()

## Another cave with the picture's feel: New variation, the next seed.
func new_variation() -> void:
	_mode.select(1)
	_seed.value = int(_seed.value) + 1
	_update_controls()
	_schedule()

func _reading_changed() -> void:
	if _quiet:
		return
	reader.kind = _kind.selected as MDSCaveImageReader.Kind
	reader.rock_side = _side.selected as MDSCaveImageReader.RockSide
	reader.classify()
	_update_controls()
	_schedule()

func _schedule() -> void:
	if _quiet or not is_inside_tree():
		return
	_timer.start()

## Sets the controls from the reader and the settings (without making a new preview).
func _update_controls() -> void:
	_quiet = true
	_kind.select(reader.kind)
	_side.select(reader.rock_side)
	var painted := reader.has_image() and reader.used_kind == MDSCaveImageReader.Kind.PAINTED
	_side.disabled = not painted
	_split.editable = painted
	_split_auto.disabled = not painted
	_split.value = clampf(reader.used_threshold * 100.0, 1.0, 99.0)
	var variation := _mode.selected == 1
	_rough.editable = not variation
	_tries.editable = variation
	for c in _colors_box.get_children():
		_colors_box.remove_child(c)
		c.queue_free()
	if reader.has_image() and reader.used_kind == MDSCaveImageReader.Kind.SKETCH:
		for k in reader.sketch_colors.size():
			var sc: Dictionary = reader.sketch_colors[k]
			var swatch := ColorRect.new()
			swatch.color = sc.color
			swatch.custom_minimum_size = Vector2(28, 18) * MDSUi.editor_scale()
			_colors_box.add_child(swatch)
			_colors_box.add_child(MDSUi.label("%d%%" % roundi(float(sc.share) * 100.0)))
			var opt := OptionButton.new()
			for i in MDSCaveImageReader.CLASS_NAMES.size():
				opt.add_item(MDSCaveImageReader.CLASS_NAMES[i], i)
			opt.select(int(sc["class"]))
			opt.tooltip_text = "What this color of the sketch is"
			opt.item_selected.connect(func(i: int) -> void:
				reader.class_overrides[k] = i
				reader.classify()
				_update_controls()
				_schedule())
			_colors_box.add_child(opt)
	_quiet = false

## The room's box and its cells, as Generate cave sees them.
func _room_box() -> Array:
	var inside := view.painter.room_cells(view.world, view.room_id)
	var box := view.painter.room_cells(view.world, view.room_id, false)
	if inside.is_empty():
		inside = box
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(-(1 << 30), -(1 << 30))
	for c: Vector2i in box:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	return [inside, lo, hi]

## The cave settings Generate cave is given ([MDSCaveFromImage]): the Room view's hazards too.
func cave_settings() -> Dictionary:
	var cave := {"image": reader, "image_mode": MDSCaveFromImage.MODES[_mode.selected], "image_fit": _fit.selected,
		"roughness": _rough.value / 100.0, "tries": int(_tries.value)}
	if view and view.cave_shape.has("hazards"):
		cave["hazards"] = view.cave_shape.hazards
		cave["hazard_kinds"] = view.cave_shape.get("hazard_kinds", [])
	cave["image_layers"] = picture_layers()
	cave["image_rock"] = MDSCaveRockShapes.ROCK_AS[_rock_as.selected]
	cave["image_replace"] = replace_items
	return cave

## What the picture shows of [constant MDSCaveFromImage.LAYERS] (key -> bool): a blended
## background and a parallax always, the rest when it was found.
func detected() -> Dictionary:
	return MDSCaveFromImage.detected_layers(read, _mode.selected == 1)

## What else is taken from the picture: [method detected], with the boxes ticked by hand.
func picture_layers() -> Dictionary:
	var found := detected()
	var out: Dictionary = {}
	for key: String in MDSCaveFromImage.LAYERS:
		out[key] = bool(picture_on.get(key, found[key]))
	return out

## The stamps the Room view's Stamps tool scatters ({} when it has none).
func _view_stamps() -> Dictionary:
	var c := view.canvas
	if not c or not c.stamp_set or c.stamp_category.is_empty():
		return {}
	return {"set": c.stamp_set, "category": c.stamp_category, "group": c.stamp_group, "scale": c.stamp_scale, "random": c.stamp_random, "pick": c.stamp_pick}

## The fills the cave is made with: the matcher's, the ones picked by hand, the layers ticked.
func generation_fills() -> Dictionary:
	var fills := {"paths": true, "parts": true, "cave": cave_settings()}
	var picked: Dictionary = picks.get("fills", {})
	var on: Dictionary = picks.get("options", {})
	for layer: String in LAYERS:
		var want: bool = layer == "terrain" or bool(layer_on.get(layer, on.get(layer, false)))
		if not want:
			continue
		var f: Variant = overrides.get(layer, picked.get(layer))
		if f == null and _layer_fills.has(layer) and not (_layer_fills[layer] as Array).is_empty():
			f = _layer_fills[layer][0]
		if f is Dictionary:
			fills[layer] = f
	var stamps: Dictionary = picked.get("stamps", _view_stamps())
	if not stamps.is_empty() and bool(layer_on.get("stamps", on.get("stamps", false))):
		fills.stamps = stamps
	return fills

## Reads the picture over the room, picks the layers, makes the cave and paints it in the room,
## the cave shown before taken back first: what the room shows is what Make cave keeps.
func update_preview() -> void:
	_timer.stop()
	if not view or not view.painter or not view.world or not view.world.has_room(view.room_id):
		_info.text = "Open a room in the Room view first."
		return
	if not reader.has_image():
		return
	take_back(false)
	var b := _room_box()
	read = reader.read(b[0], b[1], b[2], _fit.selected as MDSCaveImageReader.Fit)
	if not read:
		return
	_classes.texture = ImageTexture.create_from_image(read.class_image())
	picks = MDSCaveFillMatcher.pick(read, view.painter, _view_stamps())
	_fill_layer_controls()
	var fills := generation_fills()
	var tf: Dictionary = fills.get("terrain", {})
	var t := Vector2i(int(tf.get("set", 0)), int(tf.get("terrain", 0))) if str(tf.get("type", "")) == "terrain" else Vector2i.ZERO
	plan = view.painter.plan_cave(view.world, view.room_id, int(_seed.value), t.x, t.y, {}, fills)
	if not plan.ok:
		_info.text = plan.message
		view._changed("No cave: %s" % plan.message)
		return
	_shown = view.painter.apply_plan(plan)
	view._changed("Previewing %s's cave from %s: Make cave keeps it, Cancel takes it back." % [view.room_id, reader.source_path.get_file() if not reader.source_path.is_empty() else "a picture"])
	_show_numbers()
	var kind_name: String = MDSCaveImageReader.KIND_NAMES[read.kind]
	var text := "Read as %s%s. " % [kind_name.to_lower(), " (detected)" if reader.kind == MDSCaveImageReader.Kind.AUTO else ""]
	if read.kind == MDSCaveImageReader.Kind.PAINTED:
		text += "Rock is the %s part (split at %d%%). " % ["darker" if reader.rock_dark else "lighter", roundi(reader.used_threshold * 100.0)]
	text += "%d doorway(s)%s; %d hazard(s); %d stamp(s); %d rock shape(s); %d effect(s)." % [plan.gate_openings.size(), "" if plan.paths_joined else " (not every gate could be joined to the others: the room is too thin on the map)",
		plan.hazard_rects.size(), plan.count("stamp"), plan.count("freeform"), plan.count("effect")]
	var st: Dictionary = plan.fills.get("stamps", {})
	if st.get("set") is MDSStampSet:
		text += " Stamps: %s, %s." % [(st.set as MDSStampSet).get_display_name(), st.category]
	_info.text = text

## The layers' options: what each can be painted with, the one used selected.
func _fill_layer_controls() -> void:
	_quiet = true
	var painter := view.painter
	var fills := generation_fills()
	var on: Dictionary = picks.get("options", {})
	for layer: String in LAYERS:
		var opt: OptionButton = _layer_opts[layer]
		opt.clear()
		var list: Array = []
		for t: Array in painter.get_terrains():
			var tname := str(t[2]) if not str(t[2]).is_empty() else "Terrain %d/%d" % [t[0], t[1]]
			list.append(["Terrain: %s" % tname, {"type": "terrain", "set": t[0], "terrain": t[1]}])
		if layer != "terrain" or not painter.has_terrains():
			for kind in painter.get_decor_tiles():
				list.append(["%s (random)" % str(kind).capitalize(), {"type": "kind", "kind": kind}])
		var own: Color = read.colors.get(LAYER_CLASSES[layer], Color("#03070a") if layer == "foreground" else Color.DIM_GRAY)
		var current: Variant = fills.get(layer)
		if current is Dictionary and str(current.get("type", "")) == "color":
			own = current.color
		list.append(["The picture's color", {"type": "color", "color": own}])
		_layer_fills[layer] = list.map(func(e: Array) -> Dictionary: return e[1])
		var sel := -1
		for i in list.size():
			var f: Dictionary = list[i][1]
			var col := MDSCaveFillMatcher.fill_color(painter, f)
			opt.add_icon_item(MDSUi.color_icon(col if col.a > 0.0 else Color.TRANSPARENT), list[i][0], i)
			if current is Dictionary and _same_fill(f, current):
				sel = i
		if sel >= 0:
			opt.select(sel)
		var check: CheckBox = _layer_checks[layer]
		check.button_pressed = layer == "terrain" or bool(layer_on.get(layer, on.get(layer, false)))
		var d: Variant = (picks.get("distances", {}) as Dictionary).get(layer)
		opt.tooltip_text = "What %s is painted with%s" % [LAYER_TITLES[layer].to_lower(), " (picked: it looks closest to the picture)" if not overrides.has(layer) and d != null else ""]
	var stamps: Dictionary = (picks.get("fills", {}) as Dictionary).get("stamps", _view_stamps())
	_stamps_check.disabled = stamps.is_empty()
	_stamps_check.button_pressed = not stamps.is_empty() and bool(layer_on.get("stamps", on.get("stamps", false)))
	# What else the picture shows, and what was found.
	var found := detected()
	var layers := picture_layers()
	var notes := {
		"platforms": "%d" % read.platforms.size(),
		"hazards": "%d%% of the open space" % roundi(read.spike_share * 100.0),
		"fog": "%d%%" % roundi(float(read.fog.get("share", 0.0)) * 100.0) if not read.fog.is_empty() else "",
		"motes": "%d, %s" % [int(read.motes.count), MDSCaveFromImage.motes_effect(read.motes.color)] if not read.motes.is_empty() else "",
	}
	for i in MDSCaveFromImage.LAYERS.size():
		var key: String = MDSCaveFromImage.LAYERS[i]
		var check: CheckBox = _picture_checks[key]
		var note: String = notes.get(key, "")
		check.text = MDSCaveFromImage.LAYER_NAMES[i] + (" (%s)" % note if found[key] and not note.is_empty() else ("" if found[key] else " (not in the picture)"))
		check.button_pressed = bool(layers[key])
	_replace_check.button_pressed = replace_items
	_quiet = false

static func _same_fill(a: Dictionary, b: Dictionary) -> bool:
	if str(a.get("type")) != str(b.get("type")):
		return false
	match str(a.get("type")):
		"terrain":
			return int(a.get("set")) == int(b.get("set")) and int(a.get("terrain")) == int(b.get("terrain"))
		"kind":
			return str(a.get("kind")) == str(b.get("kind"))
	return true

func _show_numbers() -> void:
	var lines: PackedStringArray = ["                         picture   cave"]
	for key: String in STAT_NAMES:
		var a := float(read.stats.get(key, 0.0))
		var b := float(plan.stats.get(key, 0.0))
		lines.append("%-24s %7s %7s" % [STAT_NAMES[key], _num(key, a), _num(key, b)])
	var d := MDSCaveProfile.from_value(read.profile()).distance(plan.stats)
	lines.append("How far the cave is from the picture's numbers: %.2f (0: within them all)" % d)
	_numbers.text = "\n".join(lines)

static func _num(key: String, v: float) -> String:
	return "%d%%" % roundi(v * 100.0) if key == "air_frac" else "%.1f" % v

## Takes the cave shown in the room back out (the room as it was before the dialog showed it).
func take_back(tell := true) -> void:
	if tell:
		_timer.stop()
	if not _shown:
		return
	_shown = false
	if view and view.painter and view.painter.take_back():
		if tell:
			view._changed("Cave from picture canceled: %s is as it was." % view.room_id)

## Keeps the cave shown in the room (made again first when a setting changed since).
func make_cave() -> bool:
	if not _timer.is_stopped() or not plan or not _shown:
		update_preview()
	if not plan or not plan.ok or not view or not view.painter or not _shown:
		return false
	_shown = false
	# The room remembers the picture and the settings, to make its cave again later.
	if not reader.source_path.is_empty():
		view.world.set_room_value(view.room_id, "cave_image", {"path": reader.source_path, "mode": MDSCaveFromImage.MODES[_mode.selected],
			"seed": int(_seed.value), "fit": _fit.selected, "roughness": _rough.value / 100.0, "tries": int(_tries.value),
			"options": MDSCaveFromImage.options_of(reader), "layers": picture_on.duplicate(), "replace": replace_items,
			"rock": MDSCaveRockShapes.ROCK_AS[_rock_as.selected]})
	view._changed("Made %s's cave from %s (%s). Ctrl+Z undoes it; paint over it, then Save." % [view.room_id,
		reader.source_path.get_file() if not reader.source_path.is_empty() else "a picture", MDSCaveFromImage.MODE_NAMES[_mode.selected].to_lower()])
	made.emit(plan)
	return true

func _on_confirmed() -> void:
	make_cave()
