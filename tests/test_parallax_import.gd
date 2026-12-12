extends "res://tests/test_case.gd"
## Parallax backgrounds from a folder of numbered pictures (MDSParallaxImport): which files count
## and in what order, the depth curve, each layer's settings, the sky, additive layers, saving,
## editing many layers at once, the list the Room view offers and placing one in a room, and the
## import dialog.

const Fixture := preload("res://tests/game_fixture.gd")
const DIR := TMP + "/parallax_numbered"
const OUT := TMP + "/parallax_numbered_out.tscn"
const FRONT_OUT := TMP + "/parallax_numbered_front.tscn"
const COPY_SRC := TMP + "/parallax_numbered_copy_source.tscn"
const COPY_SMALL := TMP + "/parallax_numbered_copy_small.tscn"
const COPY_OUT := TMP + "/parallax_numbered_copied.tscn"
const PICTURE_H := 90

## Writes numbered test pictures (each [constant PICTURE_H] px tall, its top row red and its
## bottom row blue) and a few files that don't count. Returns the folder.
static func write_pictures(dir := DIR) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	for n in ["1", "2", "10", "01", "bg"]:
		var img := Image.create(120, PICTURE_H, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.3, 0.6, 0.3, 1.0) if n != "bg" else Color.BLACK)
		img.fill_rect(Rect2i(0, 0, 120, 1), Color.RED)
		img.fill_rect(Rect2i(0, PICTURE_H - 1, 120, 1), Color.BLUE)
		img.save_png(dir.path_join(n + ".png"))
	var f := FileAccess.open(dir.path_join("3.txt"), FileAccess.WRITE)
	f.store_string("not a picture")
	f.close()
	return dir

## Loads a picture straight from its file (the test folder is not imported by the editor).
static func load_picture(path: String) -> Texture2D:
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img else null

func _run() -> void:
	write_pictures()
	_folder()
	await _build()
	_bulk()
	_numbers()
	_copy_values()
	_settings_file()
	await _layer_editor()
	await _library_and_room()
	await _dialog()

func _folder() -> void:
	var found := MDSParallaxImport.numbered_images(DIR)
	var names := Array(found.files).map(func(p: String) -> String: return p.get_file())
	check(Array(found.numbers) == [1, 2, 10], "numbers sort as numbers, 2 before 10 (%s)" % [found.numbers])
	check(names.size() == 3 and names[0] in ["1.png", "01.png"] and names[1] == "2.png" and names[2] == "10.png", "one file per number, in that order (%s)" % [names])
	check("bg.png" in found.skipped and "3.txt" in found.skipped, "files not named by a number are left out (%s)" % [found.skipped])
	check(found.problems.size() == 1 and str(found.problems[0]).contains("number 1"), "two files of one number are reported (%s)" % [found.problems])
	check(MDSParallaxImport.numbered_images(TMP + "/nowhere").files.is_empty(), "a missing folder has none")
	var cases := {"7.png": 7, "007.webp": 7, "par_07.png": 7, "layer 12.png": 12, "band-0.png": 0, "bg.png": -1, "a1b2.png": -1, "-3.png": -1, "+3.png": -1, "v2_7.png": -1}
	var wrong := cases.keys().filter(func(f: String) -> bool: return MDSParallaxImport.file_number(f) != cases[f])
	check(wrong.is_empty(), "a number alone or after a name without digits (wrong: %s)" % [wrong])
	var prefixed := TMP + "/parallax_prefixed"
	DirAccess.make_dir_recursive_absolute(prefixed)
	for n in ["par_00", "par_02", "par_10", "notes"]:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.save_png(prefixed.path_join(n + ".png"))
	var pf := MDSParallaxImport.numbered_images(prefixed)
	check(Array(pf.numbers) == [0, 2, 10] and "notes.png" in pf.skipped, "par_00, par_02, par_10: numbers 0, 2, 10 (%s)" % [pf.numbers])
	check(MDSParallaxImport.default_scene_path("res://art/Deep Forest") == "res://art/Deep Forest/deep_forest_parallax.tscn", "saved in the folder by default, named after it")

func _build() -> void:
	var found := MDSParallaxImport.numbered_images(DIR)
	var opts := {"far": 0.02, "near": 0.6, "curve": 1.6, "vertical": 0.5, "blend_add": [2], "numbers": found.numbers, "name": "forest edge"}
	var bg := MDSParallaxImport.build(found.files, opts, load_picture)
	check(bg.preset == MDSParallaxBackground.Preset.CUSTOM and bg.layers.size() == 4 and bg.name == "ForestEdge", "a sky and a layer per picture, custom (%d)" % bg.layers.size())
	var sky := bg.layers[0]
	check(sky.kind == MDSParallaxLayer.Kind.SKY and sky.scroll_scale == Vector2.ZERO, "the sky first, still")
	check(sky.color_top.is_equal_approx(Color.RED) and sky.color_bottom.is_equal_approx(Color.BLUE), "in picture 1's top and bottom colors (%s, %s)" % [sky.color_top, sky.color_bottom])
	var pics := bg.layers.slice(1)
	var rising := true
	for i in range(1, pics.size()):
		rising = rising and pics[i].scroll_scale.x > pics[i - 1].scroll_scale.x
	check(rising, "each picture moves more than the one behind it")
	check_near(pics[0].scroll_scale.x, 0.02, 0.0001, "the first (1) is the farthest")
	check_near(pics[2].scroll_scale.x, 0.6, 0.0001, "the last (10) the nearest")
	check_near(pics[1].scroll_scale.x, 0.02 + 0.58 * pow(0.5, 1.6), 0.0001, "the middle one on the curve")
	check(pics.all(func(l: MDSParallaxLayer) -> bool: return is_equal_approx(l.scroll_scale.y, l.scroll_scale.x * 0.5)), "moving half as much up and down")
	var p: MDSParallaxLayer = pics[0]
	check(p.kind == MDSParallaxLayer.Kind.PICTURE and p.picture != null and p.color == Color.WHITE and p.horizon == 1.0 and not p.fill_below and p.haze == 0.0 and p.alpha == 1.0 and p.repeat_x, "a picture standing on the bottom edge, untinted, no haze")
	check_near(p.picture_scale, MDSEnvironmentEffect.screen_height() / PICTURE_H, 0.001, "scaled to the screen's height")
	check(Array(pics.map(func(l: MDSParallaxLayer) -> String: return l.resource_name)) == ["1", "2", "10"], "each named by its number")
	check(not pics[0].blend_add and pics[1].blend_add and not pics[2].blend_add, "the numbers picked are additive")
	check(Array(pics.map(func(l: MDSParallaxLayer) -> int: return l.seed_value)) == [MDSParallaxImport.new_seed(1), MDSParallaxImport.new_seed(2), MDSParallaxImport.new_seed(10)] and pics[0].seed_value != pics[1].seed_value, "a seed each, from its number (the same import, the same seeds)")
	check(not pics.any(func(l: MDSParallaxLayer) -> bool: return l.is_varied()), "no variety until it is asked for")
	add_child(bg)
	await get_tree().process_frame
	var zs := bg._layer_quads.map(func(q: Polygon2D) -> int: return q.z_index)
	check(zs == [0, 1, 2, 3], "drawn in their order, farthest at the back (%s)" % [zs])
	check(bg.get_materials()[2].shader.resource_path.ends_with("parallax_layer_add.gdshader"), "the additive one with the additive shader")
	remove_child(bg)
	check(MDSParallaxImport.save(bg, OUT, true) == OK, "saved as a scene")
	check(MDSParallaxImport.save(bg, OUT) == ERR_ALREADY_EXISTS, "not over a scene already there unless asked")
	bg.free()
	var again := (load_fresh(OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(again != null and again.layers.size() == 4 and again.layers[2].blend_add and again.layers[3].resource_name == "10" and again.layers[3].picture != null, "it loads back with its layers")
	if again:
		again.free()
	await _foreground(found)
	# Many pictures at once.
	var many: PackedStringArray = []
	for i in 44:
		many.append(found.files[1])
	var big := MDSParallaxImport.build(many, {"sky": false}, load_picture)
	add_child(big)
	await get_tree().process_frame
	check(big.layers.size() == 44 and big.get_materials().size() == 44 and big.layers[43].resource_name == "44", "44 pictures, 44 layers (%d)" % big.get_materials().size())
	big.free()

## Pictures picked as "in front": foreground layers scrolling 1 and above, the rest 0 to 1.
func _foreground(found: Dictionary) -> void:
	var opts := {"numbers": found.numbers, "far": 0.1, "near": 0.8, "curve": 1.0, "vertical": 0.5,
		"foreground": [2, 10], "fg_far": 1.2, "fg_near": 1.8, "fg_curve": 1.0}
	var bg := MDSParallaxImport.build(found.files, opts, load_picture)
	check(bg.layers.size() == 2 and bg.foreground_layers.size() == 2 and bg.foreground == MDSParallaxBackground.Foreground.CUSTOM, "two in front, the sky and one behind (%d, %d)" % [bg.layers.size(), bg.foreground_layers.size()])
	var fg := bg.foreground_layers
	check(Array(fg.map(func(l: MDSParallaxLayer) -> String: return l.resource_name)) == ["2", "10"], "in front, farthest first")
	check_near(fg[0].scroll_scale.x, 1.2, 0.0001, "the farthest in front scrolls fg_far")
	check_near(fg[1].scroll_scale.x, 1.8, 0.0001, "the nearest fg_near")
	check_near(fg[1].scroll_scale.y, 1.0 + 0.8 * 0.5, 0.0001, "up and down 1 + (x - 1) * share: faster than the room that way too")
	check_near(bg.layers[1].scroll_scale.x, 0.8, 0.0001, "one picture behind: it takes Nearest")
	check(fg[0].kind == MDSParallaxLayer.Kind.PICTURE and fg[0].horizon == 1.0 and fg[0].picture != null, "pictures standing on the room's bottom edge")
	var scrolls := MDSParallaxImport.scrolls_for(found.numbers, opts)
	check(scrolls.size() == 3 and is_equal_approx(scrolls[1].x, 1.2) and is_equal_approx(scrolls[0].x, 0.8), "scrolls_for gives the same (%s)" % [scrolls])
	add_child(bg)
	await get_tree().process_frame
	check(bg.is_foreground_index(2) and bg._layer_quads[2].z_index >= MDSParallaxBackground.FOREGROUND_Z, "drawn over the room")
	remove_child(bg)
	MDSParallaxImport.save(bg, FRONT_OUT, true)
	bg.free()
	var again := (load_fresh(FRONT_OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(again.foreground_layers.size() == 2 and again.foreground == MDSParallaxBackground.Foreground.CUSTOM and is_equal_approx(again.foreground_layers[1].scroll_scale.x, 1.8), "kept in the scene")
	again.free()
	# Behind stays 0 to 1, in front 1 to FOREGROUND_MAX.
	var wild := {"far": -1.0, "near": 3.0, "fg_far": 0.5, "fg_near": 9.0}
	check(MDSParallaxImport.depth_scroll(0, 2, wild).x == 0.0 and MDSParallaxImport.depth_scroll(1, 2, wild).x == 1.0, "behind the room: 0 to 1")
	check(MDSParallaxImport.foreground_scroll(0, 2, wild).x == 1.0 and MDSParallaxImport.foreground_scroll(1, 2, wild).x == MDSParallaxImport.FOREGROUND_MAX, "in front: 1 to %s" % MDSParallaxImport.FOREGROUND_MAX)
	# All in front: no sky (nothing behind to take its colors from).
	var front_only := MDSParallaxImport.build(found.files, {"numbers": found.numbers, "foreground": "1-10"}, load_picture)
	check(front_only.layers.is_empty() and front_only.foreground_layers.size() == 3, "all in front (numbers typed as a range)")
	front_only.free()

func _bulk() -> void:
	var layers: Array[MDSParallaxLayer] = []
	for i in 4:
		var l := MDSParallaxLayer.make(MDSParallaxLayer.Kind.PICTURE, {"scroll_scale": Vector2(0.1 * (i + 1), 0.05 * (i + 1)), "alpha": 1.0})
		l.resource_name = str(i + 1)
		layers.append(l)
	var picked := MDSParallaxImport.select(layers, "2-3")
	check(Array(picked) == [1, 2], "layers chosen by their numbers (%s)" % [picked])
	check(MDSParallaxImport.select(layers, "all").size() == 4 and MDSParallaxImport.select(layers, [4]) == PackedInt32Array([3]), "all, or a list")
	check(MDSParallaxImport.apply(layers, picked, "scroll_x", "multiply", 2.0) == 2, "two changed")
	check(is_equal_approx(layers[1].scroll_scale.x, 0.4) and is_equal_approx(layers[2].scroll_scale.x, 0.6) and is_equal_approx(layers[0].scroll_scale.x, 0.1) and is_equal_approx(layers[3].scroll_scale.x, 0.4), "only those")
	MDSParallaxImport.apply(layers, picked, "alpha", "add", -0.7)
	check(is_equal_approx(layers[1].alpha, 0.3) and layers[0].alpha == 1.0, "add")
	MDSParallaxImport.apply(layers, picked, "alpha", "add", -5.0)
	check(layers[1].alpha == 0.0, "alpha stays 0 to 1")
	MDSParallaxImport.apply(layers, picked, "vertical", "set", 0.25)
	check(is_equal_approx(layers[2].scroll_scale.y, 0.15), "up-down as a share of sideways")
	MDSParallaxImport.apply(layers, picked, "blend_add", "set", true)
	MDSParallaxImport.apply(layers, picked, "color", "set", Color.RED)
	check(layers[1].blend_add and layers[2].color == Color.RED and not layers[0].blend_add, "flags and tint")
	MDSParallaxImport.redistribute(layers, PackedInt32Array([0, 1, 2, 3]), 0.1, 0.4, 1.0, 0.5)
	check(is_equal_approx(layers[0].scroll_scale.x, 0.1) and is_equal_approx(layers[3].scroll_scale.x, 0.4) and is_equal_approx(layers[1].scroll_scale.x, 0.2) and is_equal_approx(layers[1].scroll_scale.y, 0.1), "spread evenly again with curve 1")

func _numbers() -> void:
	check(Array(MDSParallaxImport.parse_numbers("3-5, 40 7")) == [3, 4, 5, 7, 40], "ranges and single numbers")
	check(Array(MDSParallaxImport.parse_numbers("5-3,bogus")) == [3, 4, 5], "a range backwards, junk ignored")
	check(MDSParallaxImport.format_numbers(PackedInt32Array([40, 3, 4, 5, 7])) == "3-5, 7, 40", "written short")

func _library_and_room() -> void:
	var before := MDSParallaxImport.library()
	MDSParallaxImport.add_to_library(OUT, false)
	var lib := MDSParallaxImport.library()
	check(lib.has(OUT) and lib.find(OUT) < lib.size(), "an imported background is listed")
	if DirAccess.dir_exists_absolute(MDSParallaxImport.PACK_DIR):
		check(Array(lib).any(func(p: String) -> bool: return p.begins_with(MDSParallaxImport.PACK_DIR)), "with the Painted Parallax pack's")
	check(MDSParallaxImport.thumbnail(OUT) != null and MDSParallaxImport.thumbnail(OUT).get_width() <= 16, "with a small picture")
	# The Room view's Effects list.
	var view := MDSRoomView.new()
	add_child(view)
	await get_tree().process_frame
	view.effect_category.select(2)
	view._fill_effect_list(2)
	var ids: Array = []
	for i in view.effect_list.item_count:
		ids.append(str(view.effect_list.get_item_metadata(i)))
	check(ids.has(MDSParallaxImport.SCENE_PREFIX + OUT), "the Effects list's Parallax backgrounds show it")
	check(ids[-1] == MDSRoomView.ACTION_IMPORT_PARALLAX, "and end with the import")
	view.show_parallax_background(OUT)
	check(view.effect_category.selected == 2 and str(view.effect_list.get_item_metadata(view.effect_list.get_selected_items()[0])) == MDSParallaxImport.SCENE_PREFIX + OUT, "an import picks it in the list")
	view.queue_free()
	# Placed in a room.
	var world := Fixture.build()
	var painter := MDSRoomPainter.open(world.get_scene_path("Garden_01"))
	var canvas := MDSRoomCanvas.new()
	canvas.size = Vector2(800, 500)
	add_child(canvas)
	canvas.open(world, "Garden_01", painter)
	canvas.tool = MDSRoomCanvas.Tool.EFFECT
	var data := {"type": MDSRoomCanvas.DRAG_EFFECT, "effect": MDSParallaxImport.SCENE_PREFIX + OUT}
	check(canvas._can_drop_data(Vector2(100, 100), data), "it can be dragged onto a room")
	canvas._drop_data(Vector2(100, 100), data)
	var placed := painter.effects()[0] as MDSParallaxBackground if painter.effects().size() == 1 else null
	check(placed != null and placed.layers.size() == 4 and placed.layers[2].blend_add, "dropped, it is a parallax background with the scene's layers")
	if placed:
		var src := (load(OUT) as PackedScene).instantiate() as MDSParallaxBackground
		check(placed.layers[1] != src.layers[1] and placed.get_meta(MDSParallaxImport.SOURCE_META, "") == OUT, "its own copies, remembering the scene")
		src.free()
		check(placed.fit_room and Rect2(placed.position, placed.size).encloses(canvas.room_bounds()), "covering the room (%s)" % Rect2(placed.position, placed.size))
		check(canvas.selected_effect == placed, "and selected")
		check(placed.horizon_from_view, "an imported background fits rooms of any height")
		# The room grows: what was dropped on it covers it again.
		var bigger := Rect2(0, 0, 3000, 2000)
		check(MDSEnvironment.fit_placed(painter.items_root, bigger, painter.items_root) and Rect2(placed.position, placed.size).is_equal_approx(bigger.grow(MDSEnvironment.ROOM_MARGIN)), "fit_placed covers the room as it is now (%s)" % Rect2(placed.position, placed.size))
		check(not MDSEnvironment.fit_placed(painter.items_root, bigger, painter.items_root), "and says when nothing changed")
		# The Room view's Parallax background and Parallax foreground layers.
		placed.foreground = MDSParallaxBackground.Foreground.MIST
		await get_tree().process_frame
		var back_q: Polygon2D = placed._layer_quads[1]
		var fore_q: Polygon2D = placed._layer_quads[placed.layers.size()]
		canvas.set_layer_visible("parallax_fore", false)
		check(placed.visible and back_q.visible and not fore_q.visible, "hiding Parallax foreground hides only its layers in front")
		canvas.set_layer_visible("parallax_back", false)
		check(not placed.visible, "and Parallax background too: all of it")
		canvas.set_layer_visible("parallax_fore", true)
		check(placed.visible and not back_q.visible and fore_q.visible, "Parallax foreground alone")
		canvas.set_layer_visible("parallax_back", true)
		check(back_q.visible and fore_q.visible, "both")
		painter.dirty = false
		canvas.open(world, "Garden_01", painter, true)
		check(Rect2(placed.position, placed.size).is_equal_approx(canvas.room_bounds().grow(MDSEnvironment.ROOM_MARGIN)) and painter.dirty, "opening the room in the Room view fits it to the room (%s)" % Rect2(placed.position, placed.size))
	painter.undo()
	check(painter.effects().is_empty(), "undo takes it out")
	canvas.close()
	canvas.queue_free()
	painter.free_instance()
	MDSParallaxImport.remove_from_library(OUT, false)
	check(not MDSParallaxImport.library().has(OUT) and MDSParallaxImport.library() == before, "taken off the list")

func _dialog() -> void:
	var dialog := MDSParallaxImportDialog.new()
	dialog.loader = load_picture
	add_child(dialog)
	dialog.set_folder(DIR)
	var rows := dialog._items().map(func(it: TreeItem) -> String: return it.get_text(MDSParallaxImportDialog.COL_NUMBER))
	check(rows == ["1", "2", "10"], "the dialog lists the pictures in order (%s)" % [rows])
	check(dialog.scene_path() == MDSParallaxImport.default_scene_path(DIR), "saving in the folder")
	dialog.set_additive_text("2-10")
	check(Array(dialog.additive_numbers()) == [2, 10], "typed ranges tick the rows")
	dialog.set_additive_all("invert")
	check(Array(dialog.additive_numbers()) == [1] and dialog._additive.text == "1", "invert, and the text follows the ticks")
	dialog.set_additive_all("none")
	dialog.set_additive_text("10")
	dialog.set_depth(0.05, 0.5, 1.0)
	check(dialog._items()[1].get_text(MDSParallaxImportDialog.COL_SCROLL) == "0.275", "the scroll column follows the depth (%s)" % dialog._items()[1].get_text(MDSParallaxImportDialog.COL_SCROLL))
	var got: Array = []
	dialog.imported.connect(func(p: String, t: bool) -> void: got.append([p, t]))
	dialog.set_scene_path(OUT, false)
	check(dialog.import_now().is_empty() and dialog.get_error().contains("Replace"), "not over a scene already there unless Replace is ticked")
	dialog.set_scene_path(OUT, true)
	dialog.set_open_tester(false)
	var world := Fixture.build()
	dialog.open("", world, "Garden_01")
	dialog.set_use_for(MDSParallaxImportDialog.UseFor.AREA)
	check(dialog.import_now() == OUT and got == [[OUT, false]], "Import saves it and says so")
	var bg := (load_fresh(OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(bg.layers.size() == 4 and bg.layers[3].blend_add and not bg.layers[2].blend_add and is_equal_approx(bg.layers[1].scroll_scale.x, 0.05), "with the dialog's settings")
	bg.free()
	check(str(world.get_areas()[world.get_room_area("Garden_01")].get("parallax", "")) == OUT, "and makes it the area's Parallax")
	check(MDSParallaxImport.library().has(OUT), "listed in the Room view")
	# In front of the room.
	check(dialog._far.max_value == 1.0 and dialog._near.max_value == 1.0 and dialog._fg_far.min_value == 1.0 and dialog._fg_near.min_value == 1.0, "behind: 0 to 1; in front: 1 and above")
	dialog.set_front_all("last")
	check(Array(dialog.front_numbers()) == [10] and dialog._front.text == "10", "Last puts the nearest picture in front")
	dialog.set_foreground_depth(1.3, 1.6)
	check(dialog._items()[2].get_text(MDSParallaxImportDialog.COL_SCROLL) == "1.600" and dialog._items()[1].get_text(MDSParallaxImportDialog.COL_SCROLL) == "0.500", "its scroll shows, and the one behind becomes the nearest behind (%s)" % dialog._items()[1].get_text(MDSParallaxImportDialog.COL_SCROLL))
	dialog.set_front_text("2-10")
	check(Array(dialog.front_numbers()) == [2, 10] and dialog._items()[1].get_text(MDSParallaxImportDialog.COL_SCROLL) == "1.300", "typed ranges too")
	dialog.set_use_for(MDSParallaxImportDialog.UseFor.NOTHING)
	check(dialog.import_now() == OUT, "Import")
	bg = (load_fresh(OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(bg.layers.size() == 2 and bg.foreground_layers.size() == 2 and is_equal_approx(bg.foreground_layers[0].scroll_scale.x, 1.3) and is_equal_approx(bg.foreground_layers[1].scroll_scale.x, 1.6) and bg.foreground_layers[1].blend_add, "saves them as foreground layers, keeping Additive")
	bg.free()
	dialog.set_front_all("none")
	check(dialog.front_numbers().is_empty() and dialog._front.text.is_empty(), "None")
	# Same up and down: y = x for every layer, behind or in front.
	check(not dialog._same_y.button_pressed and is_equal_approx(dialog.options().vertical, MDSParallaxImport.DEFAULTS.vertical), "by default layers move less up and down (the Up-down share)")
	dialog.set_front_all("last")
	dialog.set_same_y(true)
	var same := MDSParallaxImport.scrolls_for(PackedInt32Array([1, 2, 10]), dialog.options())
	check(dialog._same_y.button_pressed and not dialog._vertical.editable and Array(same).all(func(s: Vector2) -> bool: return is_equal_approx(s.y, s.x)), "Same up and down: scroll y = scroll x (%s)" % [same])
	dialog.set_same_y(false)
	check(dialog._vertical.editable, "off: the share can be set again")
	dialog.set_front_all("none")
	_copy_in_dialog(dialog)
	MDSParallaxImport.remove_from_library(OUT, false)
	MDSParallaxImport.remove_from_library(COPY_OUT, false)
	dialog.queue_free()

## A background whose layers were set by hand (other scroll, horizon, alpha... the nearest in front),
## saved as COPY_SRC; and one with a picture fewer, as COPY_SMALL.
func _copy_source() -> MDSParallaxBackground:
	var found := MDSParallaxImport.numbered_images(DIR)
	var src := MDSParallaxImport.build(found.files, {"numbers": found.numbers}, load_picture)
	var all := src.all_layers()
	for i in all.size():
		var l := all[i]
		l.scroll_scale = Vector2(0.1 * (i + 1), 0.1 * (i + 1))
		l.horizon = 0.3 + 0.1 * i
		l.alpha = 0.5
		l.haze = 0.25
		l.seed_value = 700 + i
		if l.kind == MDSParallaxLayer.Kind.PICTURE:
			l.picture_scale = 2.0
			l.repeat_x = false
			l.center_picture = true
			l.vary_size = 0.4
			l.blend_add = i == 2
	all[3].scroll_scale = Vector2(1.4, 1.4)
	var back: Array[MDSParallaxLayer] = [all[0], all[1], all[2]]
	var front: Array[MDSParallaxLayer] = [all[3]]
	src.layers = back
	src.foreground = MDSParallaxBackground.Foreground.CUSTOM
	src.foreground_layers = front
	src.horizon_from_view = false
	MDSParallaxImport.save(src, COPY_SRC, true)
	var small := MDSParallaxImport.build(PackedStringArray([found.files[0], found.files[1]]), {}, load_picture)
	MDSParallaxImport.save(small, COPY_SMALL, true)
	small.free()
	return src

## Copying the layer values of another background, layer for layer.
func _copy_values() -> void:
	var src := _copy_source()
	var found := MDSParallaxImport.numbered_images(DIR)
	var dst := MDSParallaxImport.build(found.files, {"numbers": found.numbers}, load_picture)
	var own_pictures := dst.all_layers().map(func(l: MDSParallaxLayer) -> Texture2D: return l.picture)
	var pairs := MDSParallaxImport.copy_pairs(src, dst)
	check(pairs.by == "all" and (pairs.pairs as Array).size() == 4, "as many layers: paired layer for layer (%s)" % [pairs])
	var r := MDSParallaxImport.copy_layer_values(src, dst)
	check(r.copied == 4 and str(r.error).is_empty(), "copies every layer (%s)" % [r])
	var s_all := src.all_layers()
	var d_all := dst.all_layers()
	var same := true
	for i in 4:
		var a := s_all[i]
		var b := d_all[i]
		same = same and a.scroll_scale == b.scroll_scale and is_equal_approx(a.horizon, b.horizon) and is_equal_approx(a.alpha, b.alpha) and is_equal_approx(a.haze, b.haze) and a.seed_value == b.seed_value and is_equal_approx(a.picture_scale, b.picture_scale) and a.repeat_x == b.repeat_x and a.center_picture == b.center_picture and is_equal_approx(a.vary_size, b.vary_size) and a.blend_add == b.blend_add
	check(same, "scroll, horizon, alpha, haze, seed, picture scale, repeat, centre, variety and additive are copied")
	check(d_all.map(func(l: MDSParallaxLayer) -> Texture2D: return l.picture) == own_pictures and d_all[0].kind == MDSParallaxLayer.Kind.SKY and d_all[1].kind == MDSParallaxLayer.Kind.PICTURE, "each layer keeps its own picture and kind")
	check(dst.layers.size() == 3 and dst.foreground_layers.size() == 1 and dst.foreground_layers[0] == d_all[3] and dst.foreground == MDSParallaxBackground.Foreground.CUSTOM, "in front as the source layer is")
	check(not dst.horizon_from_view and d_all[1] != s_all[1], "takes Fit room height; the layers are its own")
	dst.free()
	# No sky on this side: the pictures pair up.
	dst = MDSParallaxImport.build(found.files, {"numbers": found.numbers, "sky": false}, load_picture)
	r = MDSParallaxImport.copy_layer_values(src, dst)
	check(r.by == "pictures" and r.copied == 3 and dst.all_layers()[0].seed_value == s_all[1].seed_value and dst.foreground_layers.size() == 1, "a sky on one side only: picture for picture (%s)" % [r])
	dst.free()
	# Counts that differ: nothing changes.
	var small := MDSParallaxImport.copy_of_scene(COPY_SMALL)
	dst = MDSParallaxImport.build(found.files, {"numbers": found.numbers}, load_picture)
	r = MDSParallaxImport.copy_layer_values(small, dst)
	check(r.copied == 0 and not str(r.error).is_empty() and r.source == 3 and r.target == 4, "different counts: refused (%s)" % r.error)
	check(dst.all_layers()[1].alpha == 1.0 and dst.foreground_layers.is_empty() and dst.horizon_from_view, "and nothing changed")
	small.free()
	dst.free()
	src.free()

## The dialog's optional Copy from.
func _copy_in_dialog(dialog: MDSParallaxImportDialog) -> void:
	dialog.set_copy_from("", false)
	check(not dialog.is_copying() and dialog._copy_hint.text.begins_with("Off"), "off by default (%s)" % dialog._copy_hint.text)
	dialog.set_folder(DIR)
	dialog.set_use_for(MDSParallaxImportDialog.UseFor.NOTHING)
	dialog.set_open_tester(false)
	dialog.set_copy_from(COPY_SRC)
	check(dialog.is_copying() and dialog.layer_count() == 4 and dialog._copy_hint.text.contains("4 layers"), "picked: the hint says the counts match (%s)" % dialog._copy_hint.text)
	dialog.set_scene_path(COPY_OUT, true)
	check(dialog.import_now() == COPY_OUT, "imports (%s)" % dialog.get_error())
	var bg := (load_fresh(COPY_OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(bg.all_layers().size() == 4 and is_equal_approx(bg.layers[1].alpha, 0.5) and is_equal_approx(bg.layers[1].picture_scale, 2.0) and bg.foreground_layers.size() == 1 and is_equal_approx(bg.foreground_layers[0].scroll_scale.x, 1.4) and bg.layers[1].picture != null, "the saved background has the copied settings and its own pictures")
	bg.free()
	# A background with fewer layers: refused, said why.
	dialog.set_copy_from(COPY_SMALL)
	check(dialog._copy_hint.text.contains("must match"), "the hint says they don't match (%s)" % dialog._copy_hint.text)
	check(dialog.import_now().is_empty() and dialog.get_error().contains("Not copied"), "Import refuses (%s)" % dialog.get_error())
	# Unticked: imported as the settings above say.
	dialog.set_copy_from(COPY_SRC, false)
	check(not dialog.is_copying(), "unticked: not copied")
	dialog.set_scene_path(COPY_OUT, true)
	check(dialog.import_now() == COPY_OUT, "imports")
	bg = (load_fresh(COPY_OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(is_equal_approx(bg.layers[1].alpha, 1.0) and bg.foreground_layers.is_empty(), "with the usual settings")
	bg.free()

## Layer settings kept in a folder's parallax.json: written, read back and used, by layer number.
func _settings_file() -> void:
	var dir := write_pictures(TMP + "/parallax_settings")
	var path := dir.path_join(MDSParallaxImport.SETTINGS_FILE)
	check(not MDSParallaxImport.read_settings(dir).found, "no settings file: nothing read")
	var src := _copy_source()
	check(MDSParallaxImport.write_settings(src, path) == OK, "writes the settings")
	var read := MDSParallaxImport.read_settings(dir)
	check(not read.data.is_empty() and str(read.error).is_empty(), "reads them back (%s)" % read.error)
	var found := MDSParallaxImport.numbered_images(dir)
	check(not MDSParallaxImport.SETTINGS_FILE in found.skipped, "not listed as left out")
	var dst := MDSParallaxImport.build(found.files, {"numbers": found.numbers}, load_picture)
	check(MDSParallaxImport.apply_settings(dst, read.data) == 4, "sets every layer")
	var same := true
	for i in 4:
		for prop in MDSParallaxImport._settings_props(dst.all_layers()[i]):
			var a: Variant = src.all_layers()[i].get(prop.name)
			var b: Variant = dst.all_layers()[i].get(prop.name)
			same = same and (is_equal_approx(a, b) if a is float else a.is_equal_approx(b) if a is Vector2 or a is Color else a == b)
	check(same, "every value is the same again")
	check(dst.foreground_layers.size() == 1 and not dst.horizon_from_view and dst.layers[1].picture != null, "in front too, and Fit room height; own pictures")
	dst.free()
	# By number: a picture less, and no sky.
	dst = MDSParallaxImport.build(PackedStringArray([found.files[2]]), {"numbers": PackedInt32Array([10]), "sky": false}, load_picture)
	check(MDSParallaxImport.apply_settings(dst, read.data) == 1 and dst.all_layers()[0].seed_value == 703, "by number, however many pictures")
	# Values of the wrong kind are left out, others kept in range.
	var odd := {"layers": [{"layer": "10", "front": "x", "values": {"alpha": 9.0, "scroll_scale": [1], "repeat_x": "no", "haze": null, "picture": 3}}, "junk"]}
	MDSParallaxImport.apply_settings(dst, odd)
	var l := dst.all_layers()[0]
	check(is_equal_approx(l.alpha, 1.0) and is_equal_approx(l.scroll_scale.x, 1.4) and not l.repeat_x and l.picture != null, "odd values are left out or kept in range")
	dst.free()
	# The dialog and the tester.
	var dialog := MDSParallaxImportDialog.new()
	dialog.loader = load_picture
	add_child(dialog)
	dialog.set_folder(dir)
	dialog.set_open_tester(false)
	check(dialog._settings.visible and dialog.is_using_settings(), "the dialog offers it, ticked")
	dialog.set_scene_path(COPY_OUT, true)
	check(dialog.import_now() == COPY_OUT, "imports with it (%s)" % dialog.get_error())
	var bg := (load_fresh(COPY_OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(is_equal_approx(bg.layers[1].picture_scale, 2.0) and bg.foreground_layers.size() == 1, "the saved background has them")
	bg.free()
	dialog.set_use_settings(false)
	dialog.import_now()
	bg = (load_fresh(COPY_OUT) as PackedScene).instantiate() as MDSParallaxBackground
	check(is_equal_approx(bg.layers[1].alpha, 1.0) and bg.foreground_layers.is_empty(), "unticked: the usual settings")
	bg.free()
	var tester := MDSParallaxTester.new()
	add_child(tester)
	tester.open_node(src)
	tester.apply_bulk("alpha", "set", 0.3, PackedInt32Array([1]))
	check(tester.save_settings(dir) == OK, "the tester writes it, replacing its own")
	check(is_equal_approx(MDSParallaxImport.read_settings(dir).data.layers[1].values.alpha, 0.3), "with the values edited there")
	# Another kind of parallax.json is neither read nor replaced.
	for text in ['{"layers": []}', "not json {", '{"format": "mds_parallax", "version": 99, "layers": []}']:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		read = MDSParallaxImport.read_settings(dir)
		check(read.found and read.data.is_empty() and not str(read.error).is_empty(), "not used: %s" % read.error)
		check(tester.save_settings(dir) == ERR_ALREADY_EXISTS and FileAccess.get_file_as_string(path) == text, "nor replaced")
	dialog.set_folder(dir)
	check(not dialog._settings.visible and not dialog.is_using_settings() and dialog._notes.text.contains("parallax.json"), "the dialog says why")
	MDSParallaxImport.remove_from_library(COPY_OUT, false)
	tester.queue_free()
	dialog.queue_free()
	src.free()

## Edit layers: the import's layers edited with a preview before the background is made.
func _layer_editor() -> void:
	var out := TMP + "/parallax_layer_editor.tscn"
	DirAccess.remove_absolute(out)
	var dialog := MDSParallaxImportDialog.new()
	dialog.loader = load_picture
	add_child(dialog)
	dialog.set_folder(write_pictures(TMP + "/parallax_editor"))
	dialog.set_scene_path(out)
	check(dialog.edit_layers(), "Edit layers opens")
	var ed := dialog._editor
	check(ed.is_draft() and ed.ok_button_text == "Create" and ed.all_layers().size() == 4 and not FileAccess.file_exists(out), "on layers not saved yet")
	var panel := ed._panel
	var missing := MDSParallaxLayerPanel.layer_properties().filter(func(p: Dictionary) -> bool: return panel.control(p.name) == null)
	check(missing.is_empty() and MDSParallaxLayerPanel.layer_properties().size() == 26, "every layer property has a control (%d)" % MDSParallaxLayerPanel.layer_properties().size())
	check((panel.control("alpha") as SpinBox).editable == false, "none selected: nothing to edit")
	# The panel's controls change the selected layers and the preview.
	ed.select_layers("1, 2")
	(panel.control("alpha") as SpinBox).value = 0.4
	(panel.control("alpha") as SpinBox).value = 0.6
	(panel.control("kind") as OptionButton).item_selected.emit(MDSParallaxLayer.Kind.CLOUDS)
	(panel.control("scroll_scale")[0] as SpinBox).value = 0.33
	(panel.control("color_top") as ColorPickerButton).color_changed.emit(Color.RED)
	(panel.control("hang") as CheckBox).button_pressed = true
	(panel.control("feature_size") as SpinBox).value = 777.0
	var l := ed.all_layers()[1]
	check(is_equal_approx(l.alpha, 0.6) and l.kind == MDSParallaxLayer.Kind.CLOUDS and is_equal_approx(l.scroll_scale.x, 0.33) and l.color_top == Color.RED and l.hang and is_equal_approx(l.feature_size, 777.0), "the controls set the selected layers")
	check(is_equal_approx(ed.all_layers()[2].alpha, 0.6) and is_equal_approx(ed.all_layers()[3].alpha, 1.0), "both of them, no other")
	await get_tree().process_frame
	await get_tree().process_frame
	check(is_equal_approx(float(ed.preview_bg.get_materials()[1].get_shader_parameter("alpha")), 0.6) and int(ed.preview_bg.get_materials()[1].get_shader_parameter("kind")) == MDSParallaxLayer.Kind.CLOUDS, "the preview shows it")
	check(panel._labels["scroll_scale"].text.ends_with("*"), "a property they differ in is marked")
	check((panel.control("scroll_scale")[1] as SpinBox).editable, "and can be set")
	for i in 5:
		ed.undo()
	check(is_equal_approx(ed.all_layers()[1].alpha, 0.6) and ed.all_layers()[1].kind == MDSParallaxLayer.Kind.PICTURE, "each property is one undo")
	ed.undo()
	check(is_equal_approx(ed.all_layers()[1].alpha, 1.0) and not ed.can_undo(), "quick changes of one are taken back together")
	# Shown and hidden.
	ed.select_layers("2")
	ed._show_button("hide")
	check(not ed.is_shown(2) and ed.is_shown(1), "Hide hides the selected layers")
	ed._show_button("select_shown")
	check(Array(ed.selected_indices()) == [0, 1, 3], "Select shown")
	# In front: what is hidden and selected goes along.
	ed.select_layers("2")
	ed.set_property("in_front", true)
	check(ed.preview_bg.foreground_layers.size() == 1 and MDSParallaxImport.layer_number(ed.all_layers()[3]) == 2 and not ed.is_shown(3) and ed.is_shown(2) and Array(ed.selected_indices()) == [3], "In front moves it, still hidden and selected (%s)" % [ed.selected_indices()])
	ed.undo()
	check(ed.preview_bg.foreground_layers.is_empty() and not ed.is_shown(2) and ed.is_shown(3), "undo puts it back")
	ed.set_property("in_front", true, PackedInt32Array([3]))
	ed.set_property("haze", 0.7, PackedInt32Array([1]))
	# The same draft again; Create refuses a taken path, then makes it (hidden layers too).
	ed.hide()
	check(dialog.edit_layers() and is_equal_approx(dialog._editor.all_layers()[1].haze, 0.7), "opened again, it goes on")
	FileAccess.open(out, FileAccess.WRITE).close()
	check(ed.save() != OK and ed.is_draft() and ed._status.text.contains("Replace"), "Create says when the scene is there already")
	DirAccess.remove_absolute(out)
	var got: Array = []
	dialog.imported.connect(func(p: String, _t: bool) -> void: got.append(p))
	check(ed.save() == OK and got == [out] and not ed.is_draft(), "Create makes the background")
	var bg := (load_fresh(out) as PackedScene).instantiate() as MDSParallaxBackground
	var plain := MDSParallaxBackground.new()
	check(is_equal_approx(bg.layers[1].haze, 0.7) and bg.foreground_layers.size() == 1 and bg.all_layers().size() == 4 and is_equal_approx(bg.layers[2].alpha, 1.0), "with the layers as edited, hidden ones too")
	check(bg.name == "ParallaxEditor" and bg.fit_room == plain.fit_room and bg.follow_camera == plain.follow_camera and bg.size == plain.size, "and nothing of the preview's own (%s)" % bg.name)
	plain.free()
	bg.free()
	# Another folder setting makes a new draft; Revert starts it again.
	dialog.set_depth(0.1, 0.9, 1.0)
	dialog.edit_layers()
	check(is_equal_approx(ed.all_layers()[1].haze, 0.0) and is_equal_approx(ed.all_layers()[3].scroll_scale.x, 0.9), "changed settings: a new draft")
	ed.set_property("haze", 0.5, PackedInt32Array([1]))
	ed.revert()
	check(is_equal_approx(ed.all_layers()[1].haze, 0.0) and ed.is_draft() and ed.ok_button_text == "Create", "Revert starts it again")
	MDSParallaxImport.remove_from_library(out, false)
	dialog.queue_free()
	await get_tree().process_frame
