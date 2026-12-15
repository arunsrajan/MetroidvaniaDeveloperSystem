extends "res://tests/test_case.gd"
## MDS-SRP normal mapping and bounce light ([MDSNormalMap], the light pass's normal_mapping and
## bounce_light). Headless has no graphics card, so this checks the choices on the CPU; the
## pictures are checked by the GPU cases (tests/gpu: normals_off, normals_generated, normals_ultra,
## normals_painted, bounce_ultra).
## - the Normal render layer;
## - which way a flipped or turned sprite's sheet faces on screen;
## - where a sheet's painted normal map is looked for;
## - what each quality turns on, and the layer the light pass asks for;
## - the Looks that turn it on, the editor menu item, the pipeline adding none while stopped.

const ART := "res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png"

func _run() -> void:
	_layer()
	_basis()
	_paths()
	_qualities()
	_looks_and_menu()
	await _not_running()

func _layer() -> void:
	check(MDSRenderLayers.NORMAL == 1 << 10, "the Normal layer is render layer 11")
	check(MDSRenderLayers.NAMES.get(11, "") == "Normal", "...and is named Normal")
	check(MDSRenderLayers.MASKS & MDSRenderLayers.NORMAL != 0, "it is one of the pipeline's layer bits")

func _basis() -> void:
	var b := MDSNormalMap.basis_of(Transform2D.IDENTITY, Vector2i.ZERO)
	check(b.is_equal_approx(Vector4(1, 0, 0, 1)), "an unturned sprite's sheet faces the screen as it is")
	b = MDSNormalMap.basis_of(Transform2D.IDENTITY, Vector2i(1, 0))
	check(b.is_equal_approx(Vector4(-1, 0, 0, 1)), "flipped sideways, its right faces left")
	b = MDSNormalMap.basis_of(Transform2D.IDENTITY, Vector2i(0, 1))
	check(b.is_equal_approx(Vector4(1, 0, 0, -1)), "flipped upside down, its down faces up")
	b = MDSNormalMap.basis_of(Transform2D(PI / 2.0, Vector2(3, 3), 0.0, Vector2.ZERO), Vector2i.ZERO)
	check(b.is_equal_approx(Vector4(0, 1, -1, 0)), "turned a quarter, scaled, the directions turn and stay length 1")

func _paths() -> void:
	var t := load(ART) as Texture2D
	var paths := MDSNormalMap.map_paths(t)
	check(paths.size() == 4 and paths[0] == ART.get_basename() + "_n.png" and paths[2] == ART.get_basename() + "_normal.png",
		"a sheet's normal map is looked for as _n then _normal")
	check(MDSNormalMap.find_map(t) == null, "a sheet without one has none (made from the art instead)")
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	check(MDSNormalMap.map_paths(ImageTexture.create_from_image(img)).is_empty(), "a sheet that isn't a file has nowhere to look")
	var nm := MDSNormalMap.new()
	var painted := ImageTexture.create_from_image(img)
	nm.normal_texture = painted
	check(nm.get_map() == painted, "a painted map set by hand is the one used")
	nm.free()

func _qualities() -> void:
	var lp := MDSLightPass.new()
	check(not lp.normal_mapping, "normal mapping is off unless a Look or you turn it on")
	check(not lp.normals_at(MDSPipelineAsset.Quality.ULTRA), "...so no quality shades by it")
	var names := lp.required_layers().map(func(l: MDSLayerDef) -> StringName: return l.layer_name)
	check(not names.has(&"normal"), "...and the light pass asks for no Normal layer")
	lp.normal_mapping = true
	names = lp.required_layers().map(func(l: MDSLayerDef) -> StringName: return l.layer_name)
	check(names.has(&"normal"), "turned on, it asks for the Normal layer")
	check(not lp.normals_at(MDSPipelineAsset.Quality.LOW), "Low skips it")
	check(lp.normals_at(MDSPipelineAsset.Quality.MEDIUM) and lp.normals_at(MDSPipelineAsset.Quality.HIGH), "Medium and High shade by it")
	lp.resolution_scale = 0.5
	check(lp.scale_at(MDSPipelineAsset.Quality.HIGH) == 0.5, "below Ultra the light keeps its resolution scale")
	check(lp.scale_at(MDSPipelineAsset.Quality.ULTRA) == 1.0, "Ultra lights at full resolution, so the shading stays sharp")
	lp.normal_mapping = false
	check(lp.scale_at(MDSPipelineAsset.Quality.ULTRA) == 0.5, "without normal mapping Ultra keeps the scale too")
	check(lp.bounce_at(MDSPipelineAsset.Quality.HIGH) == 0.0, "bounce light is off below Ultra")
	check(lp.bounce_at(MDSPipelineAsset.Quality.ULTRA) == lp.bounce_light and lp.bounce_light > 0.0, "Ultra spills glowing colours onto what's near")

func _looks_and_menu() -> void:
	for id: String in MDSLooks.GLOWING:
		var look := MDSLooks.build(id)
		var lp: MDSLightPass = null
		for p in look.passes:
			if p is MDSLightPass:
				lp = p
		if lp == null:
			check(look.normal_groups.is_empty(), "Look %s has no lamps, so no normal maps" % id)
			continue
		check(lp.normal_mapping and look.normal_groups == PackedStringArray(["player", "enemy", "boss"]),
			"Look %s shades the player, enemies and bosses by which way they face" % id)
		var saved := load(MDSLooks.path_of(id)) as MDSPipelineAsset
		check(saved.normal_groups.size() == 3, "...and its preset file says so")
	check(MDSLooks.build("default").normal_groups.is_empty(), "other Looks add no normal maps")
	var tools := load("res://addons/MetroidvaniaDeveloperSystem/rendering/editor/mds_rendering_tools.gd")
	check(tools.LABELS.has(tools.Item.MARK_NORMAL) and tools.Item.MARK_NORMAL in tools.SELECTION_ITEMS,
		"Scenes > Rendering has a normal map item for the selection")

func _not_running() -> void:
	var look := MDSPipelineAsset.new()
	look.layers = [MDSLayerDef.make(&"world", MDSRenderLayers.WORLD, false, true)]
	look.normal_groups = PackedStringArray(["player"])
	var body := Node2D.new()
	body.add_to_group(&"player")
	var sprite := Sprite2D.new()
	sprite.texture = load(ART)
	body.add_child(sprite)
	add_child(body)
	var p := MDSPipeline.new()
	p.asset = look
	add_child(p)
	await get_tree().process_frame
	check(p.apply_normals() == 0 and sprite.get_node_or_null(MDSNormalMap.AUTO_NAME) == null,
		"a pipeline that isn't running (headless) adds no normal maps")
	var nm := MDSNormalMap.new()
	sprite.add_child(nm)
	await get_tree().process_frame
	check(not nm.is_drawing(), "a hand-placed one draws nothing while no pipeline runs")
	check(MDSPipeline._has_own_normal(sprite), "...and counts as the sprite's own, so the pipeline leaves the sprite alone")
	p.queue_free()
	body.queue_free()
	await get_tree().process_frame
