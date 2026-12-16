extends "res://tests/test_case.gd"
## The Parallax tester (MDSParallaxTester): a copy of a background seen through a simulated
## camera, many layers changed at once, undo, solo, and Save to the scene or to a room's node.

const Fixture := preload("res://tests/game_fixture.gd")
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
	check(view.get_center().distance_to(tester.camera_pos + tester.view_pan) < 1.0, "the preview looks where the camera is, and the view's pan (%s)" % view.get_center())
	var offsets_ok := true
	for i in bg.layers.size():
		var off: Vector2 = bg.get_materials()[i].get_shader_parameter("offset")
		offsets_ok = offsets_ok and off.is_equal_approx(bg.layer_offset(bg.layers[i], tester.camera_pos))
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
	await _seeds(tester)
	bg = tester.preview_bg
	# Solo.
	tester.set_solo(PackedInt32Array([2]))
	tester._apply_hidden()
	check(not tester.is_shown(1) and tester.is_shown(2) and not bg._layer_quads[1].visible and bg._layer_quads[2].visible, "solo shows only the selected layers")
	tester.set_solo(PackedInt32Array([2]))
	check(tester.is_shown(1), "solo again shows them all")
	await _room_and_centre(tester)
	await _view_and_collision()
	await _same_y(tester)
	await _three_d(tester)
	bg = tester.preview_bg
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
	check(tester.preview_bg != node and tester.preview_bg.size == node.size and tester.room_size == node.size, "a room's background is tested on a copy, in a room its size")
	tester._fit_height.button_pressed = true
	tester.select_layers("all")
	tester.apply_bulk("haze", "set", 0.9)
	check(node.layers[2].haze != 0.9, "the room's untouched until Save")
	tester.save()
	check(is_equal_approx(node.layers[2].haze, 0.9) and node.preset == MDSParallaxBackground.Preset.CUSTOM and node.size == Vector2(3000, 900) and node.horizon_from_view, "Save gives it the layers and Fit room height, keeping its place")
	node.free()
	tester.queue_free()
	await get_tree().process_frame

## The room the background is tried in, Centre and Floor, and Fit room height.
func _room_and_centre(tester: MDSParallaxTester) -> void:
	var bg := tester.preview_bg
	check(bg.horizon_from_view and tester._fit_height.button_pressed, "an imported background has Fit room height, and the tick shows it")
	tester._fit_height.button_pressed = false
	tester.undo() # not a change to keep: start from the scene's layers, the fit off
	bg.horizon_from_view = false
	tester._fit_height.set_pressed_no_signal(false)
	tester.set_room_size(Vector2(2400, 2000))
	check(bg.size == Vector2(2400, 2000) and tester.camera_center.is_equal_approx(bg.get_effect_rect().get_center()) and tester._room_w.value == 2400.0, "a room 2400 x 2000: the camera's middle is its middle")
	# Centre: still, zoom 1, every layer shown, each lying as drawn (no layer moved).
	tester.zoom = 2.0
	tester.set_solo(PackedInt32Array([1]))
	tester.set_playing(true)
	tester.motion = MDSParallaxTester.Motion.CIRCLE
	tester.centre_camera()
	await get_tree().process_frame
	check(not tester.playing and tester.zoom == 1.0 and tester.is_shown(2) and tester.camera_pos.is_equal_approx(tester.camera_center), "Centre: the camera still in the middle, zoom 1, all layers shown")
	check(bg.get_materials().all(func(m: ShaderMaterial) -> bool: return (m.get_shader_parameter("offset") as Vector2).length() < 1.0), "every layer where it was drawn")
	# Floor: the camera as low as it goes.
	tester.floor_camera()
	var h := MDSEnvironmentEffect.screen_height()
	check(is_equal_approx(tester.camera_pos.y, 2000.0 - h * 0.5) and is_equal_approx(tester.camera_pos.x, 1200.0), "Floor: the view's bottom on the room's floor (%s)" % tester.camera_pos)
	await get_tree().process_frame
	var view_bottom := tester.camera_pos.y + h * 0.5
	var pics: Array[int] = []
	for i in bg.layers.size():
		if bg.layers[i].kind == MDSParallaxLayer.Kind.PICTURE:
			pics.append(i)
	# Without the fit, the far pictures stand far above the floor in a tall room.
	var far_m := bg.get_materials()[pics[0]]
	var seen_far := view_bottom - (far_m.get_shader_parameter("offset") as Vector2).y
	check(absf(seen_far - float(far_m.get_shader_parameter("base_y"))) > 100.0, "off: the farthest picture is not on the view's bottom (%s vs %s)" % [seen_far, far_m.get_shader_parameter("base_y")])
	tester._fit_height.button_pressed = true
	check(bg.horizon_from_view and tester.can_undo(), "Fit room height (undoable)")
	await get_tree().process_frame
	var all_on_floor := true
	for i in pics:
		var m := bg.get_materials()[i]
		var seen := view_bottom - (m.get_shader_parameter("offset") as Vector2).y
		all_on_floor = all_on_floor and absf(seen - float(m.get_shader_parameter("base_y"))) < 0.5
	check(all_on_floor, "on: with the camera on the floor every picture stands on the view's bottom, near or far")
	tester.set_room_size(Vector2(MDSParallaxTester.screen_width(), h))
	var small_ok := true
	for i in pics:
		small_ok = small_ok and is_equal_approx(bg.layer_base_y(bg.layers[i], i), bg.get_effect_rect().end.y)
	check(small_ok, "in a room the screen's size it is as without it: on the bottom edge")
	tester.undo()
	await get_tree().process_frame
	check(not tester.preview_bg.horizon_from_view and not tester._fit_height.button_pressed and tester.preview_bg.size == tester.room_size, "undo takes it back, in the same room")
	tester.centre_camera()

## A seed per layer: the Seed column, New seeds, and picture variety (vary_*) set from the controls.
func _seeds(tester: MDSParallaxTester) -> void:
	var bg := tester.preview_bg
	var seeds := tester.all_layers().filter(func(l: MDSParallaxLayer) -> bool: return l.kind == MDSParallaxLayer.Kind.PICTURE).map(func(l: MDSParallaxLayer) -> int: return l.seed_value)
	var distinct := {}
	for v in seeds:
		distinct[v] = true
	check(distinct.size() == seeds.size(), "imported pictures each have a seed of their own (%s)" % [seeds])
	var row := 1
	check(int(tester._items()[row].get_range(MDSParallaxTester.COL_SEED)) == bg.layers[row].seed_value, "the Seed column shows it")
	var mat: ShaderMaterial = bg.get_materials()[row]
	check(mat.get_shader_parameter("varied") == false and float(mat.get_shader_parameter("picture_seed")) == float(bg.layers[row].seed_value), "no variety by default; the seed reaches the shader")
	# Typing a seed in a row changes only that row.
	tester.select_layers("all")
	tester._items()[row].set_range(MDSParallaxTester.COL_SEED, 4321)
	tester._list.set_selected(tester._items()[row], MDSParallaxTester.COL_SEED)
	tester.apply_bulk("seed", "set", 4321, PackedInt32Array([row]))
	check(bg.layers[row].seed_value == 4321 and bg.layers[row + 1].seed_value != 4321, "a seed for one layer")
	# New seeds: every selected layer gets another one, undoable.
	var before := tester.all_layers().map(func(l: MDSParallaxLayer) -> int: return l.seed_value)
	check(tester.new_seeds() == tester.all_layers().size(), "New seeds for every selected layer")
	var after := tester.all_layers().map(func(l: MDSParallaxLayer) -> int: return l.seed_value)
	check(after != before and tester._status.text.contains("seeds"), "they change (%s)" % [after])
	tester.undo()
	await get_tree().process_frame
	check(tester.all_layers().map(func(l: MDSParallaxLayer) -> int: return l.seed_value) == before, "undo gives the old seeds back")
	bg = tester.preview_bg
	# Variety from the bulk controls.
	tester.select_layers("all")
	for p in [["vary_gap", 0.5], ["vary_height", 40.0], ["vary_size", 0.3], ["vary_tint", 0.6]]:
		tester._prop.select(MDSParallaxImport.BULK_PROPS.find(p[0]))
		tester._show_value_editor()
		tester._op.select(0)
		tester._value.value = p[1]
		tester._apply_pressed()
	tester._prop.select(MDSParallaxImport.BULK_PROPS.find("vary_flip"))
	tester._show_value_editor()
	check(tester._value_bool.visible, "Vary: flip is set Off or On")
	tester._value_bool.select(1)
	tester._apply_pressed()
	var pic: MDSParallaxLayer = bg.layers[row]
	mat = bg.get_materials()[row]
	check(pic.is_varied() and pic.vary_flip and is_equal_approx(pic.vary_gap, 0.5) and is_equal_approx(pic.vary_height, 40.0) and is_equal_approx(pic.vary_size, 0.3) and is_equal_approx(pic.vary_tint, 0.6), "every Vary setting from the controls")
	check(mat.get_shader_parameter("varied") == true and is_equal_approx(mat.get_shader_parameter("vary_size"), 0.3) and mat.get_shader_parameter("vary_flip") == true, "drawn varied")
	tester._prop.select(MDSParallaxImport.BULK_PROPS.find("vary_size"))
	tester._show_value_editor()
	tester._value.value = 5.0
	tester._apply_pressed()
	check(is_equal_approx(pic.vary_size, 0.9), "kept in range (%s)" % pic.vary_size)
	for i in 6:
		tester.undo()
	await get_tree().process_frame
	check(not tester.preview_bg.layers[row].is_varied(), "undone")

## Up-down = sideways: every layer's scroll y set to its x, and kept so while ticked.
func _same_y(tester: MDSParallaxTester) -> void:
	var row := 1
	check(not tester.is_same_y() and not tester._same_y.button_pressed, "imported layers move less up and down than sideways, and the tick shows it")
	tester._same_y.button_pressed = true
	check(tester.is_same_y() and tester.can_undo() and tester._status.text.contains("up and down"), "ticked: every layer's y = x (undoable)")
	tester.apply_bulk("scroll_x", "set", 0.4, PackedInt32Array([row]))
	var s := tester.all_layers()[row].scroll_scale
	check(s.is_equal_approx(Vector2(0.4, 0.4)), "changing x changes y too (%s)" % s)
	tester.apply_bulk("scroll_y", "set", 0.3, PackedInt32Array([row]))
	s = tester.all_layers()[row].scroll_scale
	check(s.is_equal_approx(Vector2(0.3, 0.3)), "and the other way round (%s)" % s)
	tester._same_y.button_pressed = false
	tester.apply_bulk("scroll_x", "set", 0.2, PackedInt32Array([row]))
	s = tester.all_layers()[row].scroll_scale
	check(s.is_equal_approx(Vector2(0.2, 0.3)), "unticked: set apart (%s)" % s)
	for i in 4:
		tester.undo()
	await get_tree().process_frame
	check(not tester.is_same_y() and not tester._same_y.button_pressed, "undo takes it all back, the tick too")

## The 3D view: a card per layer at the depth its scroll stands for, lining up with the 2D view from
## the front; dragging turns it, Play swings it, hidden layers hide their cards.
func _three_d(tester: MDSParallaxTester) -> void:
	var bg := tester.preview_bg
	var v := tester._view_3d
	tester.set_3d(true)
	check(tester.is_3d() and v.visible and not tester._view_box.visible and tester._three_d.button_pressed, "3D shows instead of the 2D view")
	check(v.card_count() == bg.all_layers().size(), "a card for every layer (%d)" % v.card_count())
	var play := MDSParallaxTester3D.play_distance()
	var row := 1
	var f := bg.all_layers()[row].scroll_scale.x
	check(is_equal_approx(v.card(row).position.z, -play / f), "a layer scrolling %s stands at play / %s (%s)" % [f, f, v.card(row).position.z])
	var depths_ok := true
	for i in range(1, v.card_count() - 1):
		var a := bg.all_layers()[i].scroll_scale.x
		var b := bg.all_layers()[i + 1].scroll_scale.x
		if a > 0.0 and b > a:
			depths_ok = depths_ok and v.card(i + 1).position.z > v.card(i).position.z
	check(depths_ok, "the more a layer scrolls, the nearer it is")
	check(v.card(0).position.z < v.card(row).position.z, "a still sky is farthest")
	# From the front, each card covers the view exactly: its top and bottom edges on the view's.
	var vs := Vector2(v._world.size)
	v.reset_view()
	var cam := v.get_camera()
	var quad := v.card(row).mesh as QuadMesh
	var top_left := cam.unproject_position(v.card(row).global_position + Vector3(-quad.size.x, quad.size.y, 0.0) * 0.5)
	var bottom_right := cam.unproject_position(v.card(row).global_position + Vector3(quad.size.x, -quad.size.y, 0.0) * 0.5)
	check(absf(top_left.y) < 1.0 and vs.y > 0.0 and absf(bottom_right.y - vs.y) < 1.0 and absf(top_left.x + bottom_right.x - vs.x) < 1.0, "from the front it lines up with the 2D view (%s, %s)" % [top_left, bottom_right])
	# A changed scroll moves the card.
	tester.apply_bulk("scroll_x", "set", 0.25, PackedInt32Array([row]))
	v.step(0.0)
	check(is_equal_approx(v.card(row).position.z, -play / 0.25), "a changed scroll moves its card (%s)" % v.card(row).position.z)
	# Dragging turns it.
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	v._on_input(press)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(100, 20)
	v._on_input(move)
	press.pressed = false
	v._on_input(press)
	check(v.yaw < -0.1 and v.pitch < 0.0 and not cam.global_basis.z.is_equal_approx(Vector3.BACK), "dragging turns the view (yaw %s, pitch %s)" % [v.yaw, v.pitch])
	tester.centre_camera()
	check(is_zero_approx(v.yaw) and is_zero_approx(v.pitch), "Centre turns it back to the front")
	# Play swings it.
	tester.set_playing(true)
	v.step(1.0)
	check(v.swinging and absf(v.yaw) > 0.1, "Play swings it (yaw %s)" % v.yaw)
	tester.set_playing(false)
	# Hidden layers hide their cards.
	tester.set_solo(PackedInt32Array([row]))
	tester._process(0.0)
	check(v.card(row).visible and not v.card(row + 1).visible, "solo shows only the selected layers' cards")
	tester.set_solo(PackedInt32Array([row]))
	tester._process(0.0)
	tester.undo()
	await get_tree().process_frame
	tester.set_3d(false)
	check(not tester.is_3d() and tester._view_box.visible and not v.visible, "off: the 2D view again")
	tester.centre_camera()

## The view (fitted on the layers, zoomed and panned apart from the camera) and collision drawn on
## layers: kept, the room's terrain where the background is placed, a body in the game elsewhere.
func _view_and_collision() -> void:
	var path := TMP + "/parallax_collision.tscn"
	var found := MDSParallaxImport.numbered_images(DIR)
	var built := MDSParallaxImport.build(found.files, {"numbers": found.numbers}, Import.load_picture)
	MDSParallaxImport.save(built, path, true)
	built.free()
	var t := MDSParallaxTester.new()
	add_child(t)
	t.open_scene(path)
	t.set_playing(false)
	for i in 4:
		await get_tree().process_frame
	var bg := t.preview_bg
	var box := t.layers_rect()
	check(bg.view_rect().get_center().distance_to(box.get_center()) < 1.0 and bg.view_rect().grow(1.0).encloses(box), "it opens on the middle of the layers, all of them in view (%s, %s)" % [bg.view_rect(), box])
	t.centre_camera()
	check(is_equal_approx(t.zoom, 1.0) and bg.view_rect().get_center().distance_to(box.get_center()) < 1.0 and t.camera_pos == t.camera_center, "Centre: the middle of the layers at zoom 1")
	# The wheel zooms at the mouse; the camera and the layers stay.
	var mouse := Vector2(40, 30)
	var at := t.to_world(mouse)
	var offset: Vector2 = bg.get_materials()[2].get_shader_parameter("offset")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = mouse
	t._on_view_input(wheel)
	check(is_equal_approx(t.zoom, 1.15) and t.to_world(mouse).distance_to(at) < 0.1, "the wheel zooms at the mouse")
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	for i in 80:
		t._on_view_input(wheel)
	check(is_equal_approx(t.zoom, MDSParallaxTester.ZOOM_MIN) and t.camera_pos == t.camera_center and offset.is_equal_approx(bg.get_materials()[2].get_shader_parameter("offset")), "far out too, no layer moved")
	t.set_zoom(1.0, mouse)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	t._on_view_input(press)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(10, 0)
	var pan := t.view_pan
	t._on_view_input(move)
	press.pressed = false
	t._on_view_input(press)
	check(t.view_pan.x < pan.x and t.camera_pos == t.camera_center, "the right button drags the view, not the camera")
	# Drawing: nothing without a layer selected, nor when it crosses itself.
	t.set_drawing(true)
	t._list.deselect_all()
	check(not t.add_point(Vector2(10, 10)), "no layer selected: nothing to draw on")
	t.select_layers("1-2")
	for p in [Vector2(0, 0), Vector2(100, 100), Vector2(100, 0), Vector2(0, 100)]:
		t.add_point(p)
	check(t.close_shape() == 0 and t._draw_points.size() == 4, "an outline crossing itself is refused, and can be drawn on")
	t._draw_points = []
	var drawn := PackedVector2Array([Vector2(100, 300), Vector2(400, 300), Vector2(400, 400), Vector2(100, 400)])
	t.centre_camera()
	t.set_drawing(true)
	# The clicks of the mouse, the last one on the first point.
	for p in drawn + PackedVector2Array([drawn[0]]):
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = (p - t.to_world(Vector2.ZERO)) * t.view_scale()
		t._on_view_input(press)
	var l1 := t.all_layers()[1]
	var l2 := t.all_layers()[2]
	check(l1.collision.size() == 1 and l2.collision.size() == 1 and l1.scroll_scale == Vector2.ONE and t.all_layers()[3].collision.is_empty(), "drawn on both selected layers, which now move with the room")
	var same := bg.collision_shapes().filter(func(s: PackedVector2Array) -> bool: return s.size() == 4 and s[0].distance_to(drawn[0]) < 1.0)
	check(same.size() == 1, "the two layers' outline is one piece of terrain, where it was drawn (%s)" % [bg.collision_shapes()])
	check(l1.repeat_x and bg.collision_shapes().size() == t.collision_outlines().size() / 2, "repeated along the room with the picture")
	# Solid, one-way, off: both layers' outline together, undoable.
	var here := func() -> Array: return t.preview_bg.collision_pieces().filter(func(p: Dictionary) -> bool: return (p.points as PackedVector2Array)[0].distance_to(drawn[0]) < 1.0)
	check(here.call()[0].one_way == false and t._mode_label.text == "Selected: solid", "solid to start with")
	check(t.toggle_one_way() == 2 and here.call()[0].one_way and t._mode_label.text == "Selected: one-way", "One-way on")
	t.toggle_one_way()
	check(not here.call()[0].one_way, "and off")
	t.toggle_solid()
	check(here.call().is_empty() and t._mode_label.text == "Selected: off" and t.all_layers()[1].collision.size() == 1, "Solid off: no collision, the outline kept")
	t.undo()
	check(here.call().size() == 1, "undo makes it solid again")
	t.all_layers()[1].set_collision_mode(0, MDSParallaxLayer.Collide.ONE_WAY)
	check(not here.call()[0].one_way, "one-way on one layer, solid on the other: solid")
	t.all_layers()[1].set_collision_mode(0, MDSParallaxLayer.Collide.SOLID)
	var many := MDSParallaxLayer.new()
	for m in 3:
		many.add_collision(drawn, m as MDSParallaxLayer.Collide)
	many.remove_collision(1)
	check(many.collision.size() == 2 and Array(many.collision_modes) == [0, 2], "removing an outline keeps the others' settings")
	# A point dragged, undo, delete.
	t._shape = Vector2i(1, 0)
	t._checkpoint()
	t._drag_point = 1
	t._move_point(Vector2(420, 290))
	check(bg.collision_shapes().any(func(s: PackedVector2Array) -> bool: return s[1].distance_to(Vector2(420, 290)) < 1.0), "a point can be dragged")
	t.undo()
	check(not bg.collision_shapes().any(func(s: PackedVector2Array) -> bool: return s[1].distance_to(Vector2(420, 290)) < 1.0), "undo takes it back")
	t._shape = Vector2i(2, 0)
	check(t.delete_shape() and t.all_layers()[2].collision.is_empty() and t.undo() and t.all_layers()[2].collision.size() == 1, "an outline can be deleted, and that undone")
	t.select_layers("2")
	check(t.clear_collision() == 1 and t.all_layers()[2].collision.is_empty(), "Clear")
	# One copy, to look at below.
	t.select_layers("1")
	t.set_property("repeat_x", false)
	t._shape = Vector2i(-1, -1)
	check(t.toggle_one_way() == 1, "with no outline selected: those of the selected layers")
	check(t.save() == OK, "saved")
	# parallax.json keeps it, Copy from leaves it.
	var data: Dictionary = JSON.parse_string(JSON.stringify(MDSParallaxImport.settings_data(bg)))
	var fresh := MDSParallaxImport.build(found.files, {"numbers": found.numbers}, Import.load_picture)
	MDSParallaxImport.copy_layer_values(bg, fresh)
	check(fresh.layers[1].collision.is_empty(), "Copy from leaves collision alone")
	MDSParallaxImport.apply_settings(fresh, data)
	check(fresh.layers[1].collision_mode(0) == MDSParallaxLayer.Collide.ONE_WAY and fresh.layers[1].collision.size() == 1 and fresh.layers[1].collision[0].size() == 4, "parallax.json keeps it")
	fresh.free()
	# Placed in a room: terrain, undone with it.
	var world := Fixture.build()
	var painter := MDSRoomPainter.open(world.get_scene_path("Garden_01"))
	var canvas := MDSRoomCanvas.new()
	canvas.size = Vector2(800, 500)
	add_child(canvas)
	canvas.open(world, "Garden_01", painter)
	var before := painter.items("Freeform").size()
	var placed := canvas.place_effect(MDSParallaxImport.SCENE_PREFIX + path, Vector2(100, 100)) as MDSParallaxBackground
	var terrain := painter.parallax_terrain(placed)
	check(terrain.size() == 1 and (terrain[0] as MDSFreeform).is_platform() and (terrain[0] as MDSFreeform).is_one_way() and not placed.layers_solid, "placed in a room, the collision is its terrain")
	var want := MDSGeometry.transformed(placed.transform, placed.collision_shapes()[0])
	check((terrain[0] as MDSFreeform).points == want and MDSFreeform.draws_nothing((terrain[0] as MDSFreeform).style), "on the layer's picture, drawing nothing")
	# Dragging the background's box takes its terrain along.
	canvas.tool = MDSRoomCanvas.Tool.EFFECT
	canvas.selected_effect = placed
	var terrain_at := (terrain[0] as Node2D).position
	canvas._begin_effect_drag(1, Vector2.ZERO, false)
	var mm := InputEventMouseMotion.new()
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	mm.position = canvas.local_to_screen(Vector2(120, 40))
	canvas._effect_motion(mm)
	check(((terrain[0] as Node2D).position - terrain_at).is_equal_approx(placed.drag_offset) and placed.drag_offset.length() > 50, "dragging the background moves its terrain with it (%s)" % placed.drag_offset)
	painter.undo()
	placed = painter.effects()[0] as MDSParallaxBackground
	terrain = painter.parallax_terrain(placed)
	painter.remove_item(placed)
	check(painter.items("Freeform").size() == before, "removing the background removes it")
	painter.undo()
	check(painter.effects().is_empty() and painter.items("Freeform").size() == before, "undo takes back the placing")
	# Edited in place: the terrain follows.
	placed = canvas.place_effect(MDSParallaxImport.SCENE_PREFIX + path, Vector2(100, 100)) as MDSParallaxBackground
	t.open_node(placed, painter)
	t.select_layers("1")
	t.toggle_one_way()
	t.save()
	check((painter.parallax_terrain(placed)[0] as MDSFreeform).is_terrain(), "solid in the tester: solid terrain in the room")
	painter.undo()
	placed = painter.effects()[0]
	t.open_node(placed, painter)
	t.select_layers("1")
	t.toggle_solid()
	t.save()
	check(painter.parallax_terrain(placed).is_empty() and not placed.layers_solid, "off: no terrain")
	t.toggle_solid()
	t.clear_collision()
	t.save()
	check(painter.parallax_terrain(placed).is_empty(), "collision taken away in the tester takes the terrain away")
	painter.undo()
	painter.undo()
	check(painter.items("Freeform").size() == before + 1, "undoable in the Room view")
	canvas.free()
	painter.free_instance()
	# As an area's Parallax (no shapes in the room): a body in the game.
	var game := MDSEnvironment.build_parallax(path, Rect2(0, 0, 1152, 648))
	add_child(game)
	await get_tree().physics_frame
	var solid := MDSEnvironment.effects_in(game)[0] as MDSParallaxBackground
	var body: Node = null
	for c in solid.get_children(true):
		if c is StaticBody2D:
			body = c
	check(body != null and body.get_child_count() == 1 and (body.get_child(0) as CollisionPolygon2D).one_way_collision, "in the game its layers are solid")
	game.queue_free()
	t.queue_free()
	await get_tree().process_frame
