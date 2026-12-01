extends "res://tests/test_case.gd"
## The Parallax tester (MDSParallaxTester): a copy of a background seen through a simulated
## camera, many layers changed at once, undo, solo, and Save to the scene or to a room's node.

const Import := preload("res://tests/test_parallax_import.gd")
const DIR := TMP + "/parallax_tester_pictures"
const SCENE := TMP + "/parallax_tester.tscn"

func _run() -> void:
	Import.write_pictures(DIR)
	var found := MDSParallaxImport.numbered_images(DIR)
	var built := MDSParallaxImport.build(found.files, {"numbers": found.numbers}, Import.load_picture)
	check(MDSParallaxImport.save(built, SCENE, true) == OK, "a background to test")
	built.free()
	var tester := MDSParallaxTester.new()
	add_child(tester)
	check(tester.open_scene(SCENE), "it opens a scene")
	await get_tree().process_frame
	var bg := tester.preview_bg
	check(bg != null and bg.layers.size() == 4 and bg.cover_view and bg.follow_camera, "a copy covering the view, following the camera")
	check(tester.all_layers().size() == 4 and tester._items().size() == 4, "a row per layer")
	# The camera.
	tester.motion = MDSParallaxTester.Motion.PAN_X
	tester.speed = 300.0
	tester.motion_range = 500.0
	tester.step(1.0)
	await get_tree().process_frame
	check(not tester.camera_pos.is_equal_approx(tester.camera_center) and is_equal_approx(tester.camera_pos.y, tester.camera_center.y), "panning moves the camera sideways (%s)" % tester.camera_pos)
	var view := bg.view_rect()
	check(view.get_center().distance_to(tester.camera_pos) < 1.0, "the preview looks where the camera is (%s)" % view.get_center())
	var offsets_ok := true
	for i in bg.layers.size():
		var off: Vector2 = bg.get_materials()[i].get_shader_parameter("offset")
		offsets_ok = offsets_ok and off.is_equal_approx(bg.layer_offset(bg.layers[i], view.get_center()))
	check(offsets_ok, "each layer is offset for that camera")
	var quad: Polygon2D = bg._layer_quads[1]
	check(Rect2(quad.polygon[0], quad.polygon[2] - quad.polygon[0]).encloses(view), "covering the whole view")
	tester.motion = MDSParallaxTester.Motion.CIRCLE
	tester.step(0.3)
	check(not is_equal_approx(tester.camera_pos.y, tester.camera_center.y), "circling moves it up and down too")
	# Many layers at once.
	tester.select_layers("1-2")
	check(Array(tester.selected_indices()) == [1, 2], "layers selected by number (%s)" % [tester.selected_indices()])
	var before := bg.layers.map(func(l: MDSParallaxLayer) -> float: return l.scroll_scale.x)
	check(tester.apply_bulk("scroll_x", "multiply", 2.0) == 2, "two layers changed")
	check(is_equal_approx(bg.layers[1].scroll_scale.x, before[1] * 2.0) and is_equal_approx(bg.layers[2].scroll_scale.x, before[2] * 2.0) and bg.layers[3].scroll_scale.x == before[3], "only the selected ones")
	tester.select_layers("all")
	tester.apply_bulk("blend_add", "set", true)
	check(bg.layers.all(func(l: MDSParallaxLayer) -> bool: return l.blend_add), "all of them")
	check(tester.undo() and not bg.layers[1].blend_add and is_equal_approx(bg.layers[1].scroll_scale.x, before[1] * 2.0), "undo takes back one change")
	check(tester.undo() and is_equal_approx(bg.layers[1].scroll_scale.x, before[1]) and not tester.can_undo(), "and the one before")
	var file_bg := (load_fresh(SCENE) as PackedScene).instantiate() as MDSParallaxBackground
	check(is_equal_approx(file_bg.layers[1].scroll_scale.x, before[1]), "the scene is untouched until Save")
	file_bg.free()
	# A click in the list (ticking Additive) changes the layers while the Tree handles it: the rows
	# are updated in place, never cleared or made then (Godot refuses that).
	var rows := tester._items()
	tester.select_layers("2")
	tester._in_click = true
	tester.apply_bulk("blend_add", "set", true)
	check(tester._items() == rows and rows[2].is_checked(MDSParallaxTester.COL_ADD) and not rows[1].is_checked(MDSParallaxTester.COL_ADD), "a change updates the rows it has, the same rows")
	var root_before := tester._list.get_root()
	bg.layers = bg.layers.slice(0, 3)
	tester.refresh_list()
	check(tester._list.get_root() == root_before and tester._items().size() == 4, "fewer layers during a click: the list is made again after it")
	tester._in_click = false
	await get_tree().process_frame
	check(tester._items().size() == 3, "and then it is (%d rows)" % tester._items().size())
	tester.undo()
	check(tester._items().size() == 4 and not bg.layers[2].blend_add, "undo brings the layer back")
	# Apply from the controls: Repeat sideways Off with no layer selected turns it off on all of them.
	tester.select_layers("none")
	tester._prop.select(MDSParallaxImport.BULK_PROPS.find("repeat_x"))
	tester._show_value_editor()
	tester._value_bool.select(0)
	tester._apply_pressed()
	var pictures := bg.layers.filter(func(l: MDSParallaxLayer) -> bool: return l.kind == MDSParallaxLayer.Kind.PICTURE)
	check(not pictures.is_empty() and pictures.all(func(l: MDSParallaxLayer) -> bool: return not l.repeat_x), "Apply with nothing selected changes every layer")
	check(tester.selected_indices().size() == tester.all_layers().size() and tester._status.text.contains("all"), "and says so in the window (%s)" % tester._status.text)
	var pic_row := bg.layers.find(pictures[0])
	check(not tester._items()[pic_row].is_checked(MDSParallaxTester.COL_REPEAT), "the Repeat column shows it")
	check(bg.get_materials()[pic_row].get_shader_parameter("repeat_x") == false, "the preview draws it once")
	tester._value_bool.select(1)
	tester._apply_pressed()
	check(pictures.all(func(l: MDSParallaxLayer) -> bool: return l.repeat_x) and tester._items()[pic_row].is_checked(MDSParallaxTester.COL_REPEAT), "On turns it back on")
	tester.undo()
	tester.undo()
	# Centre picture: a picture drawn once stands with its middle on the background's middle.
	check(MDSParallaxTester.PROP_NAMES.size() == MDSParallaxImport.BULK_PROPS.size(), "a name for every property")
	check(is_zero_approx(bg.get_materials()[pic_row].get_shader_parameter("picture_x")), "by default its left edge is on x = 0")
	tester.select_layers("all")
	tester._prop.select(MDSParallaxImport.BULK_PROPS.find("center_picture"))
	tester._show_value_editor()
	check(tester._value_bool.visible and not tester._op.visible, "Centre picture is set Off or On")
	tester._value_bool.select(1)
	tester._apply_pressed()
	var pic: MDSParallaxLayer = bg.layers[pic_row]
	var left: float = bg.get_materials()[pic_row].get_shader_parameter("picture_x")
	var middle := left + pic.picture.get_width() * pic.picture_scale * 0.5
	check(pic.center_picture and is_equal_approx(middle, bg.get_effect_rect().get_center().x), "centred: its middle on the background's (%s, %s)" % [middle, bg.get_effect_rect().get_center().x])
	check(is_equal_approx(left, bg.picture_left(pic)), "picture_left says where")
	var sky_rows := bg.layers.filter(func(l: MDSParallaxLayer) -> bool: return l.kind != MDSParallaxLayer.Kind.PICTURE)
	check(sky_rows.all(func(l: MDSParallaxLayer) -> bool: return bg.picture_left(l) == 0.0), "other kinds have no picture to move")
	check(tester.save() == OK, "Save")
	var saved_bg := (load_fresh(SCENE) as PackedScene).instantiate() as MDSParallaxBackground
	check(saved_bg.layers[pic_row].center_picture, "is kept in the scene")
	saved_bg.free()
	tester.undo()
	await get_tree().process_frame # the layers are made again on the next frame
	check(not bg.layers[pic_row].center_picture and is_zero_approx(bg.get_materials()[pic_row].get_shader_parameter("picture_x")), "undo puts it back on x = 0 (%s)" % bg.get_materials()[pic_row].get_shader_parameter("picture_x"))
	# Solo.
	tester.set_solo(PackedInt32Array([2]))
	tester._apply_hidden()
	check(not tester.is_shown(1) and tester.is_shown(2) and bg._layer_quads[1].self_modulate.a == 0.0 and bg._layer_quads[2].self_modulate.a == 1.0, "solo shows only the selected layers")
	tester.set_solo(PackedInt32Array([2]))
	check(tester.is_shown(1), "solo again shows them all")
	# Spread and save.
	tester.select_layers("1, 2, 10")
	tester.redistribute_selected(0.1, 0.5, 1.0)
	check(is_equal_approx(bg.layers[1].scroll_scale.x, 0.1) and is_equal_approx(bg.layers[3].scroll_scale.x, 0.5) and is_equal_approx(bg.layers[2].scroll_scale.x, 0.3), "Spread depth over the selected layers")
	tester.select_layers([10])
	tester.apply_bulk("alpha", "set", 0.5)
	check(tester.save() == OK, "Save")
	file_bg = (load_fresh(SCENE) as PackedScene).instantiate() as MDSParallaxBackground
	check(is_equal_approx(file_bg.layers[3].scroll_scale.x, 0.5) and is_equal_approx(file_bg.layers[3].alpha, 0.5) and file_bg.layers[3].picture != null, "writes the layers to the scene")
	file_bg.free()
	tester.apply_bulk("alpha", "set", 0.2)
	tester.revert()
	check(is_equal_approx(tester.preview_bg.layers[3].alpha, 0.5) and not tester.can_undo(), "Revert starts again from the scene")
	# A room's background.
	var node := MDSParallaxBackground.new()
	node.preset = MDSParallaxBackground.Preset.DUSK_MOUNTAINS
	node.size = Vector2(3000, 900)
	add_child(node)
	tester.open_node(node)
	check(tester.preview_bg != node and tester.preview_bg.size != node.size, "a room's background is tested on a copy, screen-sized")
	tester.select_layers("all")
	tester.apply_bulk("haze", "set", 0.9)
	check(node.layers[2].haze != 0.9, "the room's untouched until Save")
	tester.save()
	check(is_equal_approx(node.layers[2].haze, 0.9) and node.preset == MDSParallaxBackground.Preset.CUSTOM and node.size == Vector2(3000, 900), "Save gives it the layers, keeping its place")
	node.free()
	tester.queue_free()
	await get_tree().process_frame
