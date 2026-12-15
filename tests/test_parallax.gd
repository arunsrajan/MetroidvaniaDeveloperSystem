extends "res://tests/test_case.gd"
## Parallax backgrounds (MDSParallaxBackground, MDSParallaxLayer): presets, layers following the
## camera, specs and checks (MDSEnvironment), undo copies, the room's or area's background in
## MDSWorldGame and the Room view, and pictures dropped on one. Foreground layers: in front of the
## room, faster than it, along the room's edges (hanging from the top one), from presets and specs.

const Fixture := preload("res://tests/game_fixture.gd")
const PICTURE := "res://addons/MetroidvaniaDeveloperSystem/assets/environment/parallax.svg"

func _run() -> void:
	await _presets()
	await _layers()
	await _blend()
	_scrolling()
	_moves_with_box()
	await _follows_camera()
	_data()
	_specs()
	await _foreground()
	_validator()
	await _in_game()
	await _canvas()

func _presets() -> void:
	var bg := MDSEnvironment.create("parallax") as MDSParallaxBackground
	check(bg != null and bg.get_effect_id() == "parallax" and MDSEnvironment.icon("parallax") != null, "parallax is an effect with an icon")
	check(bg.z_index == -100, "it draws behind the room (z %d)" % bg.z_index)
	check(not MDSEnvironment.ambient_ids().has("parallax"), "it isn't weather covering every room")
	bg.free()
	check(MDSParallaxBackground.PRESET_IDS.size() == MDSParallaxBackground.Preset.size() and MDSParallaxBackground.PRESET_NAMES.size() == MDSParallaxBackground.PRESET_IDS.size(), "an id and a name per preset")
	var real_renderer := DisplayServer.get_name() != "headless"
	check(MDSParallaxBackground.layers_of(MDSParallaxBackground.Preset.NONE).is_empty(), "the none preset has no background layers (a foreground alone)")
	for i in range(1, MDSParallaxBackground.PRESET_IDS.size()):
		var id := MDSParallaxBackground.PRESET_IDS[i]
		if id == "none":
			continue
		var list := MDSParallaxBackground.layers_of(i as MDSParallaxBackground.Preset)
		check(list.size() >= 3 and list[0].kind == MDSParallaxLayer.Kind.SKY and list[0].scroll_scale == Vector2.ZERO, "%s starts with a sky that stays put (%d layers)" % [id, list.size()])
		var far_to_near := true
		for k in range(1, list.size()):
			far_to_near = far_to_near and list[k].scroll_scale.x >= list[k - 1].scroll_scale.x
		check(far_to_near, "%s: farthest first (the nearer, the more it moves)" % id)
		var p := MDSParallaxBackground.new()
		check(p.use_preset(id) and p.preset == i and p.layers.size() == list.size(), "use_preset(%s)" % id)
		add_child(p)
		await get_tree().process_frame
		check(p.get_materials().size() == list.size() and p.get_child_count() == 0, "%s: a quad per layer, internal" % id)
		if real_renderer:
			check(p.get_materials()[0].shader.get_shader_uniform_list().size() > 10, "the layer shader compiles")
		p.free()
	var bg2 := MDSParallaxBackground.new()
	check(not bg2.use_preset("bogus") and not bg2.use_preset("custom") and bg2.preset == MDSParallaxBackground.Preset.DUSK_MOUNTAINS, "an unknown preset is refused")
	bg2.free()

func _layers() -> void:
	var bg := MDSParallaxBackground.new()
	bg.preset = MDSParallaxBackground.Preset.RUINED_CITY
	add_child(bg)
	await get_tree().process_frame
	var m: ShaderMaterial = bg.get_materials()[2]
	bg.layers[2].color = Color.RED
	bg.layers[2].horizon = 0.5
	await get_tree().process_frame
	m = bg.get_materials()[2]
	check(m.get_shader_parameter("color") == Color.RED, "a layer's change reaches its shader")
	check_near(float(m.get_shader_parameter("base_y")), bg.size.y * 0.5, 0.01, "its horizon is a share of the height")
	check(int(m.get_shader_parameter("kind")) == int(bg.layers[2].kind), "and its kind")
	var tex: Texture2D = load(PICTURE)
	var n := bg.layers.size()
	var l := bg.add_picture(tex)
	await get_tree().process_frame
	check(bg.preset == MDSParallaxBackground.Preset.CUSTOM and bg.layers.size() == n + 1 and bg.layers[-1] == l, "add_picture adds the nearest layer and makes it custom")
	check(l.kind == MDSParallaxLayer.Kind.PICTURE and l.picture == tex and bg.get_materials().size() == n + 1, "drawn from the picture")
	check((bg.get_materials()[-1].get_shader_parameter("picture_size") as Vector2) == Vector2(tex.get_size()), "its size reaches the shader")
	var old := bg.layers[0]
	var list := bg.layers.duplicate()
	list.remove_at(0)
	bg.layers = list
	await get_tree().process_frame
	check(bg.get_materials().size() == n and not old.changed.is_connected(bg._changed), "removing a layer rebuilds and lets it go")
	bg.free()

## Additive layers (blend_add): drawn with the additive shader, switched without a rebuild.
func _blend() -> void:
	var bg := MDSParallaxBackground.new()
	bg.preset = MDSParallaxBackground.Preset.RUINED_CITY
	bg.layers[3].blend_add = true
	add_child(bg)
	await get_tree().process_frame
	var mats := bg.get_materials()
	check(mats[3].shader.resource_path.ends_with("parallax_layer_add.gdshader") and mats[2].shader.resource_path.ends_with("parallax_layer.gdshader"), "an additive layer is drawn with the additive shader, the others normally")
	check(MDSParallaxBackground.layer_shader(bg.layers[3]).resource_path.ends_with("parallax_layer_add.gdshader"), "layer_shader says which")
	var m: ShaderMaterial = mats[2]
	var offset: Vector2 = m.get_shader_parameter("offset")
	var covered: Vector2 = m.get_shader_parameter("rect_size")
	bg.layers[2].blend_add = true
	check(bg.get_materials().size() == mats.size() and bg.get_materials()[2] == m and m.shader.resource_path.ends_with("parallax_layer_add.gdshader"), "ticking blend_add swaps the shader of the same material")
	check(m.get_shader_parameter("color") == bg.layers[2].color and (m.get_shader_parameter("offset") as Vector2).is_equal_approx(offset) and (m.get_shader_parameter("rect_size") as Vector2).is_equal_approx(covered), "keeping its settings")
	bg.layers[2].blend_add = false
	check(m.shader.resource_path.ends_with("parallax_layer.gdshader"), "and back")
	var d := bg.to_data()
	check((d.props.layers[3] as MDSParallaxLayer).blend_add, "snapshots keep it")
	if DisplayServer.get_name() != "headless":
		check(MDSParallaxBackground.shader("parallax_layer_add").get_shader_uniform_list().size() > 10, "the additive shader compiles")
	bg.free()

func _scrolling() -> void:
	var bg := MDSParallaxBackground.new()
	bg.size = Vector2(1000, 600)
	var far := MDSParallaxLayer.make(MDSParallaxLayer.Kind.MOUNTAINS, {"scroll_scale": Vector2(0.2, 0.1)})
	var cam := Vector2(700, 300)
	check(bg.layer_offset(far, cam).is_equal_approx(Vector2(160, 0)), "a far layer moves a fifth as far as the camera (%s)" % bg.layer_offset(far, cam))
	check(bg.layer_offset(MDSParallaxLayer.make(MDSParallaxLayer.Kind.SKY, {"scroll_scale": Vector2.ZERO}), Vector2(900, 100)).is_equal_approx(Vector2(400, -200)), "scroll 0 stays on the screen")
	check(bg.layer_offset(MDSParallaxLayer.make(MDSParallaxLayer.Kind.HILLS, {"scroll_scale": Vector2.ONE}), Vector2(900, 100)) == Vector2.ZERO, "scroll 1 moves with the room")
	check(bg.layer_offset(far, Vector2(500, 300)) == Vector2.ZERO, "everything lines up with the camera in the middle")
	check(bg.view_rect() == bg.get_effect_rect(), "out of the tree its view is its rectangle")
	bg.free()

func _moves_with_box() -> void:
	# Dragging its box in the Room view moves the whole picture with it, not only the near layers.
	var bg := MDSParallaxBackground.new()
	bg.size = Vector2(1000, 600)
	bg.position = Vector2(100, 50)
	var far := MDSParallaxLayer.make(MDSParallaxLayer.Kind.MOUNTAINS, {"scroll_scale": Vector2(0.2, 0.1)})
	var cam := Vector2(800, 400)
	var before := bg.layer_offset(far, cam - bg.position)
	var moved := Vector2(220, 130)
	bg.position += moved
	bg.drag_offset = moved
	check(bg.layer_offset(far, cam - bg.position).is_equal_approx(before), "with the view still, a dragged box keeps every layer on it (%s)" % bg.layer_offset(far, cam - bg.position))
	bg.fit_to(Rect2(-192, -192, 1600, 900))
	check(bg.position.is_equal_approx(Vector2(-192, -192) + moved) and bg.size == Vector2(1600, 900), "fitted to the room again, it keeps where it was dragged (%s)" % bg.position)
	check(MDSParallaxBackground.from_data(bg.to_data()).drag_offset == moved, "undo copies keep it")
	bg.free()

func _follows_camera() -> void:
	var holder := Node2D.new()
	add_child(holder)
	var bg := MDSParallaxBackground.new()
	bg.position = Vector2(-200, -100)
	holder.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(3000, 900)
	holder.add_child(cam)
	cam.make_current()
	for i in 3:
		await get_tree().process_frame
	var view := bg.view_rect()
	check(view.get_center().is_equal_approx(cam.position - bg.position), "its view is around the camera (%s)" % view)
	var quad: Polygon2D = bg._layer_quads[1]
	var covered := Rect2(quad.polygon[0], quad.polygon[2] - quad.polygon[0])
	check(covered.encloses(view), "in the game every layer covers the view, wherever the camera is (%s)" % covered)
	var m := bg.get_materials()[1]
	check((m.get_shader_parameter("offset") as Vector2).is_equal_approx(bg.layer_offset(bg.layers[1], view.get_center())), "and is offset for it")
	bg.follow_camera = false
	await get_tree().process_frame
	covered = Rect2(quad.polygon[0], quad.polygon[2] - quad.polygon[0])
	check(covered.is_equal_approx(bg.get_effect_rect()), "follow_camera off: only its rectangle")
	holder.free()

func _data() -> void:
	var bg := MDSParallaxBackground.new()
	bg.preset = MDSParallaxBackground.Preset.DESERT_DUNES
	bg.layers[1].color = Color.RED
	var d := bg.to_data()
	bg.layers[1].color = Color.BLUE
	check((d.props.layers[1] as MDSParallaxLayer).color == Color.RED, "a snapshot keeps its own copy of the layers")
	MDSEnvironmentEffect.apply_data(bg, d)
	check(bg.layers[1].color == Color.RED and bg.preset == MDSParallaxBackground.Preset.DESERT_DUNES, "restoring it undoes a layer's change")
	var copy := MDSEnvironmentEffect.from_data(d) as MDSParallaxBackground
	check(copy.layers.size() == bg.layers.size() and copy.layers[1].color == Color.RED and copy.layers[1] != bg.layers[1], "from_data makes its own layers")
	var first := bg.layers[0]
	MDSEnvironmentEffect.apply_data(bg, bg.to_data())
	check(bg.layers[0] == first, "restoring the same settings leaves the layers alone")
	bg.free()
	copy.free()

func _specs() -> void:
	check(MDSEnvironment.parallax_spec("dusk_mountains") == "parallax(preset=dusk_mountains)", "a preset id is a parallax spec")
	check(MDSEnvironment.parallax_spec(" Misty Forest ") == "parallax(preset=misty_forest)", "its name too")
	check(MDSEnvironment.parallax_spec("res://bg.tscn") == "res://bg.tscn" and MDSEnvironment.parallax_spec("none") == "none" and MDSEnvironment.parallax_spec("") == "", "scenes, none and nothing stay")
	check(MDSEnvironment.check_parallax("").is_empty() and MDSEnvironment.check_parallax("none").is_empty() and MDSEnvironment.check_parallax("night_sky").is_empty(), "good values have no problem")
	check(MDSEnvironment.check_parallax("parallax(preset=volcanic, seed_value=4)").is_empty(), "nor a spec with settings")
	check(MDSEnvironment.check_parallax("nightsky").contains("not a parallax preset"), "a mistyped preset is reported")
	check(not MDSEnvironment.check_parallax("res://nowhere.tscn").is_empty(), "and a missing scene")
	var room := Rect2(0, 0, 1152, 648)
	check(MDSEnvironment.build_parallax("none", room) == null and MDSEnvironment.build_parallax("", room) == null, "none builds nothing")
	var node := MDSEnvironment.build_parallax("volcanic", room)
	var fx := MDSEnvironment.effects_in(node)
	check(node.name == "MDSParallax" and fx.size() == 1 and fx[0] is MDSParallaxBackground, "build_parallax makes the background node")
	check((fx[0] as MDSParallaxBackground).preset == MDSParallaxBackground.Preset.VOLCANIC, "of the preset")
	check(Rect2(fx[0].position, fx[0].size).encloses(room), "covering the room")
	node.free()
	var world := Fixture.build()
	world.set_setting("parallax", "night_sky")
	world.set_area_value("Gardens", "parallax", "misty_forest")
	world.set_room_value("Garden_02", "parallax", "none")
	world.set_room_value("Crypt_01", "parallax", "deep_cavern")
	check(MDSEnvironment.parallax_for_room(world, "Garden_01") == "misty_forest", "a room has its area's background")
	check(MDSEnvironment.parallax_for_room(world, "Garden_02") == "none", "or none")
	check(MDSEnvironment.parallax_for_room(world, "Crypt_01") == "deep_cavern", "or its own")
	world.set_room_value("Crypt_01", "parallax", "")
	check(MDSEnvironment.parallax_for_room(world, "Crypt_01") == "night_sky", "else the world's")

func _foreground() -> void:
	check(MDSParallaxBackground.FOREGROUND_IDS.size() == MDSParallaxBackground.Foreground.size() and MDSParallaxBackground.FOREGROUND_NAMES.size() == MDSParallaxBackground.FOREGROUND_IDS.size(), "an id and a name per foreground")
	check(MDSParallaxBackground.FOREGROUND_Z > 24, "foreground layers draw over the room's foreground stamps (z %d)" % MDSParallaxBackground.FOREGROUND_Z)
	for i in range(2, MDSParallaxBackground.FOREGROUND_IDS.size()):
		var id := MDSParallaxBackground.FOREGROUND_IDS[i]
		var list := MDSParallaxBackground.foreground_layers_of(i as MDSParallaxBackground.Foreground)
		check(not list.is_empty() and list.all(func(l: MDSParallaxLayer) -> bool: return l.scroll_scale.x > 1.0 and l.scroll_scale.y >= 1.0), "%s: every layer moves faster than the room (%d layers)" % [id, list.size()])
		var bg := MDSParallaxBackground.new()
		check(bg.use_foreground(id) and bg.foreground == i and bg.foreground_layers.size() == list.size() and bg.preset == MDSParallaxBackground.Preset.DUSK_MOUNTAINS, "use_foreground(%s) leaves the background as it is" % id)
		bg.free()
	check(MDSParallaxBackground.foreground_layers_of(MDSParallaxBackground.Foreground.FOLIAGE).any(func(l: MDSParallaxLayer) -> bool: return l.hang), "foliage hangs along the top edge too")
	var none := MDSParallaxBackground.new()
	check(none.foreground == MDSParallaxBackground.Foreground.NONE and none.foreground_layers.is_empty(), "no foreground unless asked")
	check(not none.use_foreground("bogus"), "an unknown foreground is refused")
	none.free()
	# In front of the room, the background behind it.
	var holder := Node2D.new()
	add_child(holder)
	var room := Rect2(0, 0, 1152, 648)
	var node := MDSEnvironment.build_parallax("parallax(preset=misty_forest, foreground=foliage)", room)
	holder.add_child(node)
	await get_tree().process_frame
	var bg := MDSEnvironment.effects_in(node)[0] as MDSParallaxBackground
	check(bg.preset == MDSParallaxBackground.Preset.MISTY_FOREST and bg.foreground == MDSParallaxBackground.Foreground.FOLIAGE, "a spec gives a background and a foreground")
	var back := bg.layers.size()
	var quads: Array = []
	for c in bg.get_children(true):
		if c is Polygon2D:
			quads.append(c)
	check(quads.size() == back + bg.foreground_layers.size(), "a quad per layer, foreground ones too (%d)" % quads.size())
	var behind := quads.slice(0, back).all(func(q: Polygon2D) -> bool: return q.z_as_relative and q.z_index < 50)
	var in_front := quads.slice(back).all(func(q: Polygon2D) -> bool: return not q.z_as_relative and q.z_index >= MDSParallaxBackground.FOREGROUND_Z)
	check(behind and in_front, "the background's quads behind the room (z -100 + i), the foreground's in front at z %d and up" % MDSParallaxBackground.FOREGROUND_Z)
	var local_room := Rect2(bg.to_local(node.to_global(room.position)), room.size)
	check(bg.fit_room and bg.room_rect().is_equal_approx(local_room), "fitted to a room, the foreground measures from the room, not the margin around it (%s)" % bg.room_rect())
	var mats := bg.get_materials()
	var bottom: MDSParallaxLayer = bg.foreground_layers[0]
	var top: MDSParallaxLayer = bg.foreground_layers[1]
	check(is_equal_approx(float(mats[back].get_shader_parameter("base_y")), local_room.position.y + bottom.horizon * local_room.size.y), "its bottom layer stands on the room's bottom edge (%.0f)" % float(mats[back].get_shader_parameter("base_y")))
	check(float(mats[back + 1].get_shader_parameter("base_y")) < local_room.position.y + 10.0 and mats[back + 1].get_shader_parameter("hang") == true and mats[back].get_shader_parameter("hang") == false, "its top layer hangs from the room's top edge")
	var off := bg.layer_offset(bottom, bg.get_effect_rect().get_center() + Vector2(100, 0))
	check(is_equal_approx(off.x, 100.0 * (1.0 - bottom.scroll_scale.x)) and off.x < 0.0, "moving the camera right, it slides left past the room: faster than it (%.0f)" % off.x)
	node.free()
	# A foreground alone.
	node = MDSEnvironment.build_parallax("parallax(preset=none, foreground=mist)", room)
	bg = MDSEnvironment.effects_in(node)[0] as MDSParallaxBackground
	check(bg.layers.is_empty() and bg.foreground_layers.size() == 1 and bg.all_layers().size() == 1, "preset=none: a foreground alone")
	node.free()
	holder.free()
	# The Parallax field puts a foreground with the background picked.
	check(MDSParallaxBackground.with_foreground("misty_forest", "foliage") == "parallax(preset=misty_forest, foreground=foliage)", "a foreground with a preset")
	check(MDSParallaxBackground.with_foreground("parallax(preset=misty_forest, foreground=foliage)", "mist") == "parallax(preset=misty_forest, foreground=mist)", "another foreground replaces it")
	check(MDSParallaxBackground.with_foreground("parallax(preset=volcanic, seed_value=4, foreground=ruins)", "none") == "parallax(preset=volcanic, seed_value=4)", "none takes it away, settings stay")
	check(MDSParallaxBackground.with_foreground("parallax(preset=night_sky, foreground=mist)", "none") == "night_sky", "back to the plain preset")
	check(MDSParallaxBackground.with_foreground("", "cave_rocks") == "parallax(preset=none, foreground=cave_rocks)" and MDSParallaxBackground.with_foreground("none", "mist") == "parallax(preset=none, foreground=mist)", "a foreground alone")
	check(MDSParallaxBackground.with_foreground("res://bg.tscn", "ruins") == "res://bg.tscn, parallax(preset=none, foreground=ruins)", "beside a background scene")
	check(MDSParallaxBackground.foreground_of("parallax(preset=volcanic, foreground=Cave_Rocks)") == "cave_rocks" and MDSParallaxBackground.foreground_of("volcanic").is_empty(), "foreground_of reads it back")
	check(MDSEnvironment.check_parallax(MDSParallaxBackground.with_foreground("misty_forest", "foliage")).is_empty(), "and the field takes it")

func _validator() -> void:
	var world := Fixture.build()
	world.set_area_value("Gardens", "parallax", "misty forrest")
	world.set_room_value("Crypt_01", "parallax", "res://nowhere.tscn")
	var analysis := MDSAnalysis.new(MDSGraph.from_world(world, {}), world, {}).run()
	var messages: Array = MDSWorldValidator.run(world, analysis, {}).map(func(i: Dictionary) -> String: return i.message)
	check(messages.any(func(m: String) -> bool: return m.contains("Gardens's parallax background") and m.contains("misty forrest")), "the Issues tab reports an area's mistyped background")
	check(messages.any(func(m: String) -> bool: return m.contains("parallax background") and m.contains("nowhere.tscn")), "and a room's missing scene")

func _in_game() -> void:
	var world := Fixture.build()
	world.set_area_value("Gardens", "parallax", "misty_forest")
	world.set_room_value("Garden_02", "parallax", "none")
	world.set_setting("parallax", "night_sky")
	world.save()
	MDSWorld._cache.erase(Fixture.WORLD)
	var game := Fixture.make_game()
	add_child(game)
	await game.room_loaded
	var fx := MDSEnvironment.effects_in(game.parallax) if game.parallax else []
	check(game.parallax != null and game.parallax.get_parent() == game.room_node, "Garden_01 gets its area's background, in the room")
	check(fx.size() == 1 and (fx[0] as MDSParallaxBackground).preset == MDSParallaxBackground.Preset.MISTY_FOREST, "the misty forest")
	await get_tree().process_frame
	var bg := fx[0] as MDSParallaxBackground if not fx.is_empty() else null
	if bg:
		var quad: Polygon2D = bg._layer_quads[0]
		check(Rect2(quad.polygon[0], quad.polygon[2] - quad.polygon[0]).encloses(bg.view_rect()), "covering what the camera sees")
	game.load_room("Garden_02", "left1")
	await game.room_loaded
	check(game.parallax == null and game.room_node.get_node_or_null("MDSParallax") == null, "a room set to none has none")
	game.load_room("Crypt_01", "left1")
	await game.room_loaded
	fx = MDSEnvironment.effects_in(game.parallax) if game.parallax else []
	check(fx.size() == 1 and (fx[0] as MDSParallaxBackground).preset == MDSParallaxBackground.Preset.NIGHT_SKY, "the Crypt has the world's")
	game.queue_free()
	await get_tree().process_frame
	var plain := Fixture.make_game()
	plain.room_parallax = false
	add_child(plain)
	await plain.room_loaded
	check(plain.parallax == null, "room_parallax off: none")
	plain.queue_free()
	await get_tree().process_frame

func _canvas() -> void:
	var world := Fixture.build()
	world.set_area_value("Gardens", "parallax", "dusk_mountains")
	var painter := MDSRoomPainter.open(world.get_scene_path("Garden_01"))
	var canvas := MDSRoomCanvas.new()
	canvas.size = Vector2(800, 500)
	add_child(canvas)
	canvas.open(world, "Garden_01", painter)
	var preview := canvas.get_parallax_preview()
	check(preview != null and preview.get_index() == 0 and MDSEnvironment.effects_in(preview).size() == 1, "the Room view shows the area's background behind the room")
	check(painter.effects().is_empty() and preview.get_parent() != painter.items_root, "as a preview, not part of the room")
	world.set_area_value("Gardens", "parallax", "volcanic")
	canvas.refresh_weather()
	preview = canvas.get_parallax_preview()
	check(preview != null and (MDSEnvironment.effects_in(preview)[0] as MDSParallaxBackground).preset == MDSParallaxBackground.Preset.VOLCANIC, "and follows the Areas tab")
	canvas.set_parallax_preview(false)
	await get_tree().process_frame
	check(canvas.get_parallax_preview() == null, "it can be hidden")
	# A picture dropped on a parallax background in the room becomes its nearest layer.
	canvas.tool = MDSRoomCanvas.Tool.EFFECT
	canvas._drop_data(Vector2(100, 100), {"type": MDSRoomCanvas.DRAG_EFFECT, "effect": "parallax"})
	var bg := canvas.selected_effect as MDSParallaxBackground
	check(bg != null and painter.effects().size() == 1, "a parallax background can be dropped in the room")
	var n := bg.layers.size() if bg else 0
	var traced: Array = []
	canvas.image_dropped.connect(func(p: String) -> void: traced.append(p))
	canvas._drop_data(Vector2(100, 100), {"type": "files", "files": [PICTURE]})
	check(bg.layers.size() == n + 1 and bg.layers[-1].picture == load(PICTURE), "a picture dropped on it is added as a layer")
	check(traced.is_empty(), "instead of being traced")
	painter.undo()
	var again := painter.effects()[0] as MDSParallaxBackground if not painter.effects().is_empty() else null
	check(again != null and again.layers.size() == n, "undo takes the layer out")
	# Dragging its box in the Room view moves the picture with it.
	canvas.selected_effect = again
	var start := again.position
	canvas._begin_effect_drag(1, Vector2.ZERO, false)
	var mm := InputEventMouseMotion.new()
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	mm.position = canvas.local_to_screen(Vector2(160, 90))
	canvas._effect_motion(mm)
	var moved := again.position - start
	check(moved.length() > 50 and again.drag_offset.is_equal_approx(moved), "dragging its box moves the whole picture with it (%s)" % again.drag_offset)
	painter.undo()
	again = painter.effects()[0] as MDSParallaxBackground
	check(again.position.is_equal_approx(start) and again.drag_offset == Vector2.ZERO, "undo puts it back")
	canvas.tool = MDSRoomCanvas.Tool.TERRAIN
	canvas._drop_data(Vector2(100, 100), {"type": "files", "files": [PICTURE]})
	check(traced == [PICTURE] and again.layers.size() == n, "with another tool a dropped picture is traced")
	canvas.close()
	canvas.queue_free()
	painter.free_instance()
