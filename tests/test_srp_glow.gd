extends "res://tests/test_case.gd"
## MDS-SRP per-object glow ([MDSGlow], [MDSGlowProfile], a Look's glow_by_group). Headless has no
## RenderingDevice, so the glows draw in their fallback mode here; what they look like through the
## pipeline is checked by the GPU cases (tests/gpu: glow_*). This checks:
## - the profiles: presets, the restrained boss, the pulse;
## - which mode a glow draws in, and the frame it copies (sheets, regions, atlases, flips);
## - the copy: drawn apart from the object (the object is never put on the emissive layer), kept
##   in step, a tile layer copy without collision or scene tiles;
## - the pipeline adding and removing glows by group, leaving hand-placed ones alone;
## - glow masks, the Looks that glow, the glow's light not counting for gameplay, the menu.

func _run() -> void:
	_profiles()
	_modes()
	_frames()
	await _copy()
	await _tiles()
	await _groups()
	_masks()
	_looks()
	await _gameplay_light()
	_menu()

func _profiles() -> void:
	for kind: String in MDSGlowProfile.PRESETS:
		check(MDSGlowProfile.preset(kind) != null, "glow preset %s exists" % kind)
	check(MDSGlowProfile.preset("nope") == null, "an unknown preset is null")
	var player := MDSGlowProfile.preset("player")
	var boss := MDSGlowProfile.preset("boss")
	check(player.aura > 0.0 and player.light_radius > 0.0, "the player has a halo and a light of its own")
	check(boss.strength < player.strength and boss.light_energy < player.light_energy and boss.aura < player.aura,
		"the boss glows less strongly than the player (a big sprite would flood the screen)")
	check(MDSGlowProfile.preset("pickup").bright_threshold == 0.0, "a pickup glows whole")
	check(MDSGlowProfile.preset("environment").self_lit and not player.self_lit, "plants and lamps light themselves; characters don't")
	check(player.intensity_at(3.0) == 1.0, "no pulse: always at full")
	boss.pulse = 0.5
	boss.pulse_speed = 1.0
	check_near(boss.intensity_at(0.0), 1.0, 0.001, "a pulse starts at full")
	check_near(boss.intensity_at(0.5), 0.5, 0.001, "...and dips by its amount half a pulse later")

func _modes() -> void:
	var p := MDSGlowProfile.new()
	check(MDSGlow.mode_for(true, p) == MDSGlow.Mode.PIPELINE, "with a pipeline running a glow goes through it")
	check(MDSGlow.mode_for(false, p) == MDSGlow.Mode.FALLBACK, "without one it draws over the picture")
	p.fallback = false
	check(MDSGlow.mode_for(false, p) == MDSGlow.Mode.OFF, "...unless its fallback is off")

func _sheet(w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 1))
	return ImageTexture.create_from_image(img)

func _frames() -> void:
	var s := Sprite2D.new()
	check(MDSGlow.frame_of(s).is_empty(), "a sprite with no texture has no frame")
	s.texture = _sheet(64, 32)
	s.hframes = 4
	s.vframes = 2
	s.frame = 5
	var f := MDSGlow.frame_of(s)
	check(f.src == Rect2(16, 16, 16, 16), "a sheet frame is cut by hframes and vframes")
	check(f.dest == Rect2(-8, -8, 16, 16), "a centred sprite draws around its origin")
	s.centered = false
	s.offset = Vector2(3, 4)
	s.region_enabled = true
	s.region_rect = Rect2(32, 0, 32, 32)
	s.hframes = 2
	s.vframes = 1
	s.frame = 1
	s.flip_h = true
	f = MDSGlow.frame_of(s)
	check(f.src == Rect2(48, 0, 16, 32), "a region is cut into frames too")
	check(f.dest == Rect2(3, 4, 16, 32) and f.flip == Vector2i(1, 0), "offset, not centred, flipped")
	var g := MDSGlow.grown(f, 2.0)
	check(g.src == Rect2(46, -2, 20, 36), "grown: the source gets room for the halo")
	check(g.dest.size.x < 0.0 and g.dest.size.y > 0.0, "grown: a flipped sprite draws mirrored")
	check(g.frame_uv.is_equal_approx(Vector4(0.75, 0.0, 1.0, 1.0)), "grown: the frame's own rectangle stays the object")
	s.free()
	var a := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	var at := AtlasTexture.new()
	at.atlas = _sheet(64, 64)
	at.region = Rect2(32, 16, 16, 24)
	sf.add_frame(&"default", at)
	a.sprite_frames = sf
	f = MDSGlow.frame_of(a)
	check(f.texture == at.atlas and f.src == Rect2(32, 16, 16, 24), "an atlas frame is followed to its sheet (a mask is painted like the sheet)")
	check(f.dest == Rect2(-8, -12, 16, 24), "an animated sprite draws its frame around its origin")
	a.free()

func _copy() -> void:
	var holder := Node2D.new()
	add_child(holder)
	var s := Sprite2D.new()
	s.texture = _sheet(16, 16)
	s.position = Vector2(100, 50)
	s.z_index = 3
	s.modulate = Color(1, 1, 1, 0.5)
	holder.add_child(s)
	var glow := MDSGlow.new()
	glow.profile = MDSGlowProfile.preset("player")
	s.add_child(glow)
	await get_tree().process_frame
	var copy := glow.get_child(0, true) as CanvasItem
	check(copy != null and copy is MDSGlow.Copy, "a glow draws a copy of its sprite")
	check(s.visibility_layer == MDSRenderLayers.WORLD and holder.visibility_layer == MDSRenderLayers.WORLD,
		"the sprite and its parents stay on the world layer only (not glowing whole)")
	check(glow.get_mode() == MDSGlow.Mode.FALLBACK and copy.visibility_layer == MDSRenderLayers.WORLD,
		"with no pipeline the copy is drawn over the picture")
	check((copy as Node2D).global_position.is_equal_approx(Vector2(100, 50)) and copy.z_index == 3, "the copy stands where the sprite is, at its depth")
	check(copy.material is ShaderMaterial and (copy.material as ShaderMaterial).get_shader_parameter(&"additive") == true, "...added on top")
	check_near(float((copy.material as ShaderMaterial).get_shader_parameter(&"intensity")), 0.5, 0.01, "a half-faded sprite glows half")
	check((copy as MDSGlow.Copy).dest.size.x > 16.0, "the copy is larger than the frame, for the halo")
	s.position = Vector2(10, 20)
	s.hide()
	await get_tree().process_frame
	check(not copy.visible, "a hidden sprite's glow is hidden")
	s.show()
	await get_tree().process_frame
	check(copy.visible and (copy as Node2D).global_position.is_equal_approx(Vector2(10, 20)), "it follows the sprite")
	glow.profile.fallback = false
	glow.refresh()
	await get_tree().process_frame
	check(not copy.visible, "with its fallback off it draws nothing without a pipeline")
	holder.queue_free()
	var lone := Node2D.new()
	var bad := MDSGlow.new()
	lone.add_child(bad)
	add_child(lone)
	check(bad.get_child_count(true) == 0, "under something that isn't a sprite it does nothing")
	lone.queue_free()
	await get_tree().process_frame

func _tiles() -> void:
	var ts := TileSet.new()
	var atlas := TileSetAtlasSource.new()
	atlas.texture = _sheet(32, 32)
	atlas.texture_region_size = Vector2i(16, 16)
	atlas.create_tile(Vector2i(0, 0))
	var atlas_id := ts.add_source(atlas)
	var scenes := TileSetScenesCollectionSource.new()
	var scene_id := ts.add_source(scenes)
	var packed := PackedScene.new()
	var n := Node2D.new()
	packed.pack(n)
	n.free()
	scenes.create_scene_tile(packed)
	var layer := TileMapLayer.new()
	layer.tile_set = ts
	layer.set_cell(Vector2i(0, 0), atlas_id, Vector2i(0, 0))
	layer.set_cell(Vector2i(2, 0), atlas_id, Vector2i(0, 0))
	layer.set_cell(Vector2i(4, 0), scene_id, Vector2i(0, 0), 0)
	add_child(layer)
	var glow := MDSGlow.new()
	layer.add_child(glow)
	await get_tree().process_frame
	var copy := glow.get_child(0, true) as TileMapLayer
	check(copy != null and copy.get_used_cells().size() == 2, "a tile layer's glow copies its tiles, without scene tiles")
	check(not copy.collision_enabled and not copy.navigation_enabled, "the copy has no collision or navigation")
	layer.set_cell(Vector2i(6, 0), atlas_id, Vector2i(0, 0))
	glow._process(0.6)
	check(copy.get_used_cells().size() == 3, "it follows the layer's changes")
	layer.queue_free()
	await get_tree().process_frame

func _actor(group: String) -> Node2D:
	var body := Node2D.new()
	body.add_to_group(group)
	var sprite := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	sf.add_frame(&"default", _sheet(16, 16))
	sprite.sprite_frames = sf
	body.add_child(sprite)
	return body

func _groups() -> void:
	var look := MDSPipelineAsset.new()
	look.layers = [MDSLayerDef.make(&"world", MDSRenderLayers.WORLD, false, true)]
	look.glow_by_group = {&"player": MDSGlowProfile.preset("player"), &"boss": MDSGlowProfile.preset("boss")}
	var player := _actor("player")
	var boss := _actor("boss")
	var other := _actor("npc")
	var own := _actor("boss")
	var own_glow := MDSGlow.new()
	own.get_child(0).add_child(own_glow)
	var skipped := _actor("boss")
	skipped.add_to_group(&"mds_no_glow")
	for a in [player, boss, other, own, skipped]:
		add_child(a)
	var p := MDSPipeline.new()
	p.asset = look
	add_child(p)
	await get_tree().process_frame
	check(MDSPipeline.glow_target(player) == player.get_child(0), "a glowing group member glows on its sprite")
	p.apply_glows() # (it also runs by itself twice a second)
	var pg := player.get_child(0).get_node_or_null(MDSGlow.AUTO_NAME) as MDSGlow
	check(boss.get_child(0).get_node_or_null(MDSGlow.AUTO_NAME) != null and pg != null and pg.auto and pg.profile == look.glow_by_group[&"player"], "the pipeline gives the player and the boss their Look's glow")
	check(other.get_child(0).get_node_or_null(MDSGlow.AUTO_NAME) == null, "a member of no glowing group doesn't glow")
	check(own.get_child(0).get_node_or_null(MDSGlow.AUTO_NAME) == null, "a sprite with its own glow is left alone")
	check(skipped.get_child(0).get_node_or_null(MDSGlow.AUTO_NAME) == null, "mds_no_glow is left alone")
	check(p.apply_glows() == 0, "applying again changes nothing")
	var calmer := look.duplicate() as MDSPipelineAsset
	calmer.glow_by_group = {&"player": MDSGlowProfile.preset("enemy")}
	p.asset = calmer
	check(p.apply_glows() == 1, "a Look without the boss's group takes its glow away")
	check(pg.profile == calmer.glow_by_group[&"player"], "...and the player's glow takes the new Look's profile")
	await get_tree().process_frame
	check(boss.get_child(0).get_node_or_null(MDSGlow.AUTO_NAME) == null and is_instance_valid(own_glow), "the boss's glow is gone; the hand-placed one stays")
	p.queue_free()
	await get_tree().process_frame
	check(get_tree().get_nodes_in_group(MDSGlow.AUTO_GROUP).filter(func(g: Node) -> bool: return not g.is_queued_for_deletion()).is_empty(),
		"a pipeline leaving takes its glows with it")
	for a in [player, boss, other, own, skipped]:
		a.queue_free()
	await get_tree().process_frame

func _masks() -> void:
	var img := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0.9, 0.2, 0.2, 1.0))
	img.set_pixel(1, 0, Color(0.3, 0.3, 0.3, 1.0))
	var m := MDSGlow.mask_image(img, 0.75)
	check(m.get_pixel(0, 0).a > 0.9 and m.get_pixel(1, 0).a == 0.0, "a starting mask keeps only the bright pixels")
	check(MDSGlow.mask_image(img, 0.0).get_pixel(1, 0).a > 0.9, "threshold 0 keeps the whole sprite")
	var t := load("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png") as Texture2D
	check(MDSGlow.mask_path(t) == "res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds_glow.png", "a sheet's mask sits beside it, named _glow")
	check(MDSGlow.find_mask(t) == null, "a sheet without a mask has none")
	check(MDSGlow.mask_path(_sheet(4, 4)) == "", "a sheet that isn't a file has no mask path")
	var a := AnimatedSprite2D.new()
	var sf := SpriteFrames.new()
	var at := AtlasTexture.new()
	at.atlas = t
	sf.add_frame(&"default", at)
	sf.add_frame(&"default", t)
	a.sprite_frames = sf
	check(MDSGlow.sheets_of(a) == [t], "an animated sprite's sheets, atlases followed, each once")
	a.free()

func _looks() -> void:
	for id: String in MDSLooks.GLOWING:
		var look := MDSLooks.build(id)
		check(look.glow_by_group.has(&"player") and look.glow_by_group.has(&"enemy") and look.glow_by_group.has(&"boss") and look.glow_by_group.has(&"pickup"),
			"Look %s makes the player, enemies, bosses and pickups glow" % id)
		var saved := load(MDSLooks.path_of(id)) as MDSPipelineAsset
		check(saved.glow_by_group.size() == 4, "...and its preset file says so")
	check(MDSLooks.build("default").glow_by_group.is_empty(), "other Looks add no glows")

func _gameplay_light() -> void:
	var l := MDSLight.new()
	l.position = Vector2(5000, 5000)
	add_child(l)
	await get_tree().process_frame
	check(MDSLights.light_at(get_tree(), Vector2(5000, 5000), 0.0) > 0.5, "a light counts for gameplay")
	l.counts_for_gameplay = false
	check(MDSLights.light_at(get_tree(), Vector2(5000, 5000), 0.0) == 0.0, "...unless it is only for show (a glow's light)")
	l.queue_free()
	await get_tree().process_frame

func _menu() -> void:
	check(MDSRenderingTools.LABELS.has(MDSRenderingTools.Item.MARK_GLOW) and MDSRenderingTools.LABELS.has(MDSRenderingTools.Item.MAKE_GLOW_MASK),
		"the Rendering menu adds glows and makes glow masks")
	var menu := MDSRenderingTools.make_menu()
	check(menu.get_item_index(MDSRenderingTools.Item.MARK_GLOW) >= 0, "...listed in the menu")
	menu.free()
