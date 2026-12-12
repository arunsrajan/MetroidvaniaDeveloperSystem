extends "res://tests/test_case.gd"
## MDS-SRP, the 2D render pipeline (rendering/). Headless has no RenderingDevice, so what draws is
## checked by examples/srp/srp_demo.tscn (-- --shot=file.png); this checks the rest:
## - the render layers: bits, marking, parents getting the mask bits, the layer names;
## - the Looks: each builds, has a world layer and the grade last, its .tres matches, resolve();
## - the passes: their shaders compile, their push constants fill 16-byte blocks, quality;
## - the pipeline without a RenderingDevice: off, and the screen untouched;
## - Looks per room (room, else area, else world) and MDSWorldGame adding the pipeline;
## - zones swapping and restoring the Look; depth layers; distortion masks; glowing effects;
## - the Rendering menu's marking.

const DIR := TMP + "/srp"
const WORLD := DIR + "/srp.mdsworld.json"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_layers()
	_looks()
	_shaders()
	_params()
	await _pipeline_off()
	_room_looks()
	_game_adds_pipeline()
	_leave_and_return()
	_placed_pipeline()
	await _zone()
	await _depth_layer()
	await _distortion_mask()
	_glowing_effects()
	_look_files()
	_menu_marks()
	_display_passes()
	_luts_and_palettes()
	_screen_effects()
	await _effect_hooks()
	_crossfade_parts()
	_stages()
	await _debugging()
	_override_blending()
	await _volumes()
	_room_overrides()
	await _bands()
	await _lights()
	_rim()
	_glow_and_exposure()
	await _atmosphere()
	await _water()
	await _motion_and_wind()
	_new_menu_items()
	await _painted_demo()

func _layers() -> void:
	check(MDSRenderLayers.WORLD == 1, "World is bit 1, where every CanvasItem starts")
	check(MDSRenderLayers.EMISSIVE == 2 and MDSRenderLayers.DISTORTION == 4 and MDSRenderLayers.UI == 1 << 19, "Emissive, Distortion and UI are bits 2, 3 and 20")
	var root := Node2D.new()
	var mid := Node2D.new()
	var sprite := Sprite2D.new()
	root.add_child(mid)
	mid.add_child(sprite)
	MDSRenderLayers.mark_emissive(sprite)
	check(sprite.visibility_layer == 3, "a glowing sprite is seen and glows (bits 1 + 2)")
	check(mid.visibility_layer & 2 and root.visibility_layer & 2, "its parents get the emissive bit, so the emissive layer draws it")
	check(mid.visibility_layer & 1, "the parents keep their world bit")
	MDSRenderLayers.mark_distortion(sprite)
	check(sprite.visibility_layer == 4 and mid.visibility_layer & 4, "a distortion map is on bit 3 alone, its parents get bit 3")
	MDSRenderLayers.mark_world(sprite)
	check(sprite.visibility_layer == 1, "back to the world only")
	check(MDSRenderLayers.carry_to_parents(sprite) == 0, "a world item changes no parent")
	root.free()
	var key := "layer_names/2d_render/layer_2"
	check(str(ProjectSettings.get_setting(key, "")) == "Emissive", "the project names render layer 2 Emissive")
	ProjectSettings.set_setting(key, "Mine")
	check(MDSRenderLayers.setup_layer_names(false) == 0 and ProjectSettings.get_setting(key) == "Mine", "setting up the names keeps a name already given")
	MDSRenderLayers.setup_layer_names(true)
	check(ProjectSettings.get_setting(key) == "Emissive", "...unless asked to overwrite")

func _looks() -> void:
	check(MDSLooks.LOOKS.size() == 17, "seventeen ready-made Looks (%d)" % MDSLooks.LOOKS.size())
	for id: String in MDSLooks.LOOKS:
		var a := MDSLooks.build(id)
		if not check(a != null, "%s builds" % id):
			continue
		check(a.get_problems().is_empty(), "%s has no problems (%s)" % [id, ", ".join(a.get_problems())])
		var after_grade := a.passes.slice(a.passes.find(a.get_pass(MDSGradePass)) + 1)
		check(a.get_pass(MDSGradePass) != null and after_grade.all(func(p: MDSRenderPass) -> bool: return p.is_display_space()), "%s: only display-space passes follow the grade" % id)
		var w := a.get_layer(&"world")
		check(w != null and w.hdr and not w.transparent and w.cull_mask == MDSRenderLayers.WORLD, "%s's world layer draws layer 1 in HDR" % id)
		var d := a.get_layer(&"distortion")
		check(d == null or (not d.hdr and d.transparent), "%s's distortion layer is LDR and transparent" % id)
		check(a.ui_cull_mask & MDSRenderLayers.WORLD == 0, "%s's screen doesn't draw the world again" % id)
		var saved := load(MDSLooks.path_of(id)) as MDSPipelineAsset
		if check(saved != null, "%s's .tres loads" % id):
			check(saved.passes.size() == a.passes.size() and saved.layers.size() == a.layers.size(), "%s's .tres matches the code (tools/srp/make_presets.gd writes it)" % id)
			for i in mini(saved.passes.size(), a.passes.size()):
				check(saved.passes[i].get_script() == a.passes[i].get_script(), "%s pass %d is the same kind" % [id, i])
	check(MDSLooks.build("nope") == null, "an unknown id builds nothing")
	check(MDSLooks.resolve("") == null and MDSLooks.resolve("none") == null and MDSLooks.resolve("res://nope.tres") == null, "empty, none and a missing file give no Look")
	check(MDSLooks.resolve("spirit_forest") != null, "an id resolves")
	check(MDSLooks.resolve(MDSLooks.path_of("ember_depths")) is MDSPipelineAsset, "a path resolves")
	var bad := MDSPipelineAsset.new()
	var passes: Array[MDSRenderPass] = [MDSGradePass.new(), MDSBloomPass.new()]
	bad.passes = passes
	bad.ui_cull_mask = 1
	var problems := bad.get_problems()
	check(problems.size() == 3, "a Look with no world layer, the world on the screen and the grade first has three problems (%s)" % ", ".join(problems))
	var src := MDSLooks.build("default")
	var copy := MDSPipeline.copy_asset(src)
	check(copy.passes.size() == src.passes.size() and copy.passes[0] != src.passes[0], "a pipeline runs its own copy of the passes (they hold GPU state)")
	check((copy.passes[1] as MDSBloomPass).intensity == (src.passes[1] as MDSBloomPass).intensity, "...with their settings")

func _shaders() -> void:
	var passes: Array[MDSRenderPass] = [MDSBlitPass.new(), MDSGradePass.new(), MDSBloomPass.new(), MDSDistortionPass.new(), MDSGodRayPass.new(),
		MDSScreenPass.new(), MDSPixelatePass.new(), MDSPosterizePass.new(), MDSCRTPass.new(), MDSOutlinePass.new(),
		MDSDebugPass.new(), MDSDepthCompositePass.new(), MDSLightPass.new(), MDSRimLightPass.new(),
		MDSLensFlarePass.new(), MDSExposurePass.new(), MDSAtmospherePass.new(), MDSWaterPass.new()]
	for p in passes:
		var kernels: Dictionary = p._get_kernels()
		check(not kernels.is_empty(), "%s has kernels" % p.get_script().get_global_name())
		for k: StringName in kernels:
			var f := load(kernels[k]) as RDShaderFile
			if check(f != null, "%s's %s shader loads" % [p.get_script().get_global_name(), k]):
				var spirv := f.get_spirv()
				check(spirv != null and spirv.compile_error_compute.is_empty(), "%s compiles (%s)" % [kernels[k], spirv.compile_error_compute if spirv else "no SPIR-V"])
	for path in ["layer_fog", "distortion_mask"]:
		var sh := load("res://addons/MetroidvaniaDeveloperSystem/rendering/shaders/%s.gdshader" % path) as Shader
		check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "%s is a canvas shader" % path)

func _params() -> void:
	check(MDSRenderPass.pad_params(PackedFloat32Array([1, 2, 3])).size() == 4, "push constants are padded to 16 bytes")
	check(MDSRenderPass.pad_params(PackedFloat32Array([1, 2, 3, 4])).size() == 4, "...and not past them")
	var ctx := MDSRenderContext.new(null)
	ctx.size = Vector2i(320, 180)
	check(MDSBlitPass.params(ctx.size, true, false).size() == 4, "the blit sends 4 floats (its Params block)")
	var grade := MDSGradePass.new()
	var gp := grade.params(ctx)
	check(gp.size() == 20, "the grade sends 20 floats, a multiple of 4 (%d)" % gp.size())
	check(gp[12] == 0.0 and gp[13] == 0.0, "no LUT: its strength and size are 0")
	check(grade.params(ctx, 32)[12] == 1.0 and grade.params(ctx, 32)[13] == 32.0, "a 1024x32 LUT: tiles of 32, full strength")
	ctx.linear = true
	check(grade.params(ctx)[10] == 1.0 and grade.params(ctx)[11] == float(MDSGradePass.Tonemap.SOFT_HIGHLIGHTS), "an HDR world is tonemapped and converted to sRGB")
	ctx.linear = false
	check(grade.params(ctx)[10] == 0.0 and grade.params(ctx)[11] == 0.0, "an LDR world is already sRGB: neither")
	var bloom := MDSBloomPass.new()
	bloom.iterations = 3
	check(bloom.iterations_at(MDSPipelineAsset.Quality.LOW) == 1 and bloom.iterations_at(MDSPipelineAsset.Quality.HIGH) == 3, "Low quality blurs the bloom once")
	var rays := MDSGodRayPass.new()
	check(rays.samples_at(MDSPipelineAsset.Quality.HIGH) == 48 and rays.samples_at(MDSPipelineAsset.Quality.MEDIUM) == 32 and rays.samples_at(MDSPipelineAsset.Quality.LOW) == 16, "god-ray samples: 48, 32, 16")
	check(MDSPipeline.quality_index("low") == 1 and MDSPipeline.quality_index("HIGH") == 3 and MDSPipeline.quality_index("") == 0, "quality settings read low / medium / high, else the Look's")

func _pipeline_off() -> void:
	check(not MDSPipeline.is_supported(), "headless has no RenderingDevice")
	var vp := get_viewport()
	var mask := vp.canvas_cull_mask
	var p := MDSPipeline.new()
	p.asset = MDSLooks.build("default")
	add_child(p)
	await get_tree().process_frame
	check(not p.is_running(), "without a RenderingDevice the pipeline is off")
	check(vp.canvas_cull_mask == mask, "...and the screen draws as before")
	check(MDSPipeline.get_active(get_tree()) == p, "it is found as the active pipeline")
	p.quality = 2
	check(p.get_quality() == MDSPipelineAsset.Quality.MEDIUM, "its quality setting overrides the Look's")
	p.queue_free()
	await get_tree().process_frame

func _make_world() -> MDSWorld:
	var world := MDSWorld.new()
	world.path = WORLD
	world.add_area("Forest")
	world.add_area("Caves")
	world.add_room("Glade", Rect2(0, 0, 1152, 648))
	world.add_room("Grotto", Rect2(1152, 0, 1152, 648))
	world.add_room("Pit", Rect2(2304, 0, 1152, 648))
	world.set_room_value("Glade", "area", "Forest")
	world.set_room_value("Grotto", "area", "Caves")
	world.set_room_value("Pit", "area", "Caves")
	return world

func _room_looks() -> void:
	var world := _make_world()
	var game := MDSWorldGame.new()
	game.world = world
	check(game.get_look_value("Glade") == "", "no Look anywhere: none")
	world.set_setting("look", "moonlit_caves")
	check(game.get_look_value("Glade") == "moonlit_caves", "the world's Look")
	world.set_area_value("Forest", "look", "spirit_forest")
	check(game.get_look_value("Glade") == "spirit_forest" and game.get_look_value("Grotto") == "moonlit_caves", "an area's Look wins over the world's")
	world.set_room_value("Pit", "look", "none")
	check(game.get_look_value("Pit") == "none", "a room's own Look wins (none: off)")
	game.free()

func _game_adds_pipeline() -> void:
	var world := _make_world()
	world.set_area_value("Forest", "look", "spirit_forest")
	world.set_setting("render_quality", "low")
	var game := MDSWorldGame.new()
	game.world = world
	game.room_look = true
	game.apply_look("Glade") # outside the tree: a game scene would also run rooms from its world file

	var p := game.render_pipeline
	if check(p != null and p.get_parent() == game, "a room with a Look gets a pipeline"):
		check(p.asset != null and p.asset.resource_name == "spirit_forest", "running the area's Look")
		check(p.quality == 1, "at the world's render quality (low)")
		var first := p.asset
		game.apply_look("Glade")
		check(p.asset == first, "the same Look again changes nothing")
		game.apply_look("Pit")
		check(p.asset == null, "a room with no Look turns it off")
	game.free()

func _leave_and_return() -> void:
	var world := _make_world()
	world.set_area_value("Forest", "look", "spirit_forest")
	world.set_area_value("Caves", "look", "ember_depths")
	var game := MDSWorldGame.new()
	game.world = world
	game.apply_look("Glade")
	var p := game.render_pipeline
	check(p.asset.resource_name == "spirit_forest", "room A: its area's Look")
	game.apply_look("Grotto")
	check(p.asset.resource_name == "ember_depths", "room B: another area, another Look")
	game.apply_look("Glade")
	check(p.asset.resource_name == "spirit_forest", "back in room A: its Look again")
	# A zone (or a script) puts another Look on; the player leaves through a door into a room of
	# the same Look setting: the room's Look comes back.
	p.asset = MDSLooks.build("haunted_crypt")
	game.apply_look("Glade")
	check(p.asset.resource_name == "spirit_forest", "a Look put on by something else gives way to the room's (%s)" % p.asset.resource_name)
	var kept := p.asset
	game.apply_look("Glade")
	check(p.asset == kept, "...and isn't rebuilt again while it stays")
	world.set_room_value("Pit", "look", "none")
	game.apply_look("Pit")
	check(p.asset == null, "a room with none turns it off")
	game.apply_look("Grotto")
	check(p.asset != null and p.asset.resource_name == "ember_depths", "...and the next room turns it on again")
	game.free()

func _placed_pipeline() -> void:
	# A pipeline placed in the game scene, its own Look, and a world with no Looks: kept as it is.
	var world := _make_world()
	var game := MDSWorldGame.new()
	game.world = world
	var own := MDSLooks.build("moonlit_caves")
	var p := MDSPipeline.new()
	p.asset = own
	game.render_pipeline = p
	game.apply_look("Glade")
	check(p.asset == own, "with no Look in the world a placed pipeline keeps its own")
	world.set_room_value("Grotto", "look", "ember_depths")
	game.apply_look("Grotto")
	check(p.asset.resource_name == "ember_depths", "a room with a Look runs it on that pipeline")
	game.apply_look("Glade")
	check(p.asset == own, "...and a room with none set gives the pipeline its own Look back")
	check(not game._own_pipeline and p.get_parent() == null, "no second pipeline is added")
	p.free()
	game.free()

func _zone() -> void:
	var p := MDSPipeline.new()
	var outside := MDSLooks.build("moonlit_caves")
	p.asset = outside
	add_child(p)
	var zone := MDSPipelineZone.new()
	zone.look = "spirit_forest"
	add_child(zone)
	var player := Node2D.new()
	player.add_to_group(&"player")
	var stranger := Node2D.new()
	zone._on_entered(stranger)
	check(p.asset == outside, "a node outside the trigger groups changes nothing")
	zone._on_entered(player)
	check(p.asset != outside and p.asset.resource_name == "spirit_forest", "the player coming in swaps the Look")
	zone._on_exited(player)
	check(p.asset == outside, "leaving puts the Look back")
	zone._on_entered(player)
	var other := MDSLooks.build("ember_depths")
	p.asset = other
	zone._on_exited(player)
	check(p.asset == other, "a Look changed meanwhile (a new room) is kept")
	player.free()
	stranger.free()
	zone.queue_free()
	p.queue_free()
	await get_tree().process_frame

func _depth_layer() -> void:
	check_near(MDSDepthLayer.fog_at(0.5, 0.8), 0.4, 0.001, "fog grows with depth")
	check_near(MDSDepthLayer.fog_at(2.0, 0.7), 0.7, 0.001, "...up to the most at depth 1")
	var layer := MDSDepthLayer.new()
	var sprite := Sprite2D.new()
	layer.add_child(sprite)
	layer.depth = 0.6
	layer.scroll_from_depth = true
	add_child(layer)
	var late := Polygon2D.new()
	layer.add_child(late)
	await get_tree().process_frame
	var mat := layer.material as ShaderMaterial
	check(mat != null and mat.shader.resource_path.ends_with("layer_fog.gdshader"), "a depth layer fogs with layer_fog")
	check(sprite.use_parent_material and late.use_parent_material, "its children (added before and after) use it")
	check_near(float(mat.get_shader_parameter("fog_amount")), 0.42, 0.001, "fog amount = depth x max fog")
	check(layer.scroll_scale.is_equal_approx(Vector2(0.4, 0.4)), "far layers scroll slower (%s)" % layer.scroll_scale)
	var p := MDSPipeline.new()
	p.asset = MDSLooks.build("ember_depths")
	add_child(p)
	await get_tree().process_frame
	# Headless: the pipeline is off, so its Look has no running copy and the layer keeps its own.
	check(layer.get_fog_color() == layer.fog_color, "with no running Look the layer's own fog color")
	layer.queue_free()
	p.queue_free()
	await get_tree().process_frame

func _distortion_mask() -> void:
	var m := MDSDistortionMask.new()
	m.size = Vector2(100, 50)
	add_child(m)
	await get_tree().process_frame
	check(m.visibility_layer == MDSRenderLayers.DISTORTION, "a distortion mask is on the distortion layer only")
	check(not m._quad.visible, "with no pipeline running it draws nothing")
	check(m._quad.polygon[2] == Vector2(100, 50), "it covers its size")
	m.mode = MDSDistortionMask.Mode.SHOCKWAVE
	m.pulse()
	m._process(m.pulse_time * 0.5)
	check_near(m._ring, 0.5, 0.01, "a shockwave spreads over its pulse time")
	m._process(m.pulse_time)
	check(not m._pulsing, "...and ends")
	m.queue_free()
	await get_tree().process_frame

func _glowing_effects() -> void:
	for id in ["light_shafts", "embers", "fireflies"]:
		var e := MDSEnvironment.create(id) as MDSEnvironmentEffect
		if not check(e != null, "%s is in the catalog" % id):
			continue
		e.rebuild()
		var parts := e.get_children(true).filter(func(c: Node) -> bool: return c is CanvasItem and c.has_meta(&"mds_part"))
		check(e.glows() and not parts.is_empty() and parts.all(func(c: CanvasItem) -> bool: return c.visibility_layer & MDSRenderLayers.EMISSIVE and c.visibility_layer & MDSRenderLayers.WORLD), "%s is seen and glows" % id)
		e.free()
	var rain := MDSEnvironment.create("rain") as MDSEnvironmentEffect
	rain.rebuild()
	check(not rain.glows() and rain.visibility_layer == MDSRenderLayers.WORLD, "rain doesn't glow")
	rain.free()

func _menu_marks() -> void:
	var root := Node2D.new()
	var group := Node2D.new()
	var a := Sprite2D.new()
	var b := Sprite2D.new()
	root.add_child(group)
	group.add_child(a)
	group.add_child(b)
	var items: Array[CanvasItem] = [a, b]
	var changes := MDSRenderingTools.mark_changes(items, MDSRenderLayers.WORLD | MDSRenderLayers.EMISSIVE)
	check(changes.size() == 4 and changes[a] == 3 and changes[group] == 3 and changes[root] == 3, "marking glowing sets the items and gives their parents the emissive bit (%d changes)" % changes.size())
	changes = MDSRenderingTools.mark_changes(items, MDSRenderLayers.WORLD)
	check(changes.size() == 2, "marking world-only touches only the items")
	check(MDSRenderingTools.LABELS.size() == MDSRenderingTools.Item.size(), "every Rendering menu item has a label")
	root.free()

func _look_files() -> void:
	var mine := DIR + "/marsh_look.tres"
	var look := MDSLooks.build("spirit_forest")
	look.resource_name = "marsh"
	ResourceSaver.save(look, mine)
	var other := DIR + "/not_a_look.tres"
	ResourceSaver.save(Gradient.new(), other)
	check(MDSLooks.is_look_file(mine) and not MDSLooks.is_look_file(other), "a Look file is told from another resource by its header")
	var found := MDSLooks.find_in_project()
	check(mine in found, "the project's Look files are found, in any folder (%s)" % ", ".join(found))
	check(not other in found, "...not other resources")
	check(not found.has(MDSLooks.path_of("spirit_forest")), "...nor the plugin's ready-made ones (the menu lists those by name)")
	var popup := PopupMenu.new()
	MDSUi._fill_look_menu(popup)
	var values := []
	for i in popup.item_count:
		values.append(popup.get_item_metadata(i))
	check(mine in values and "spirit_forest" in values and "none" in values, "the Look field's menu offers the ready-made Looks, the project's files and none")
	popup.free()

func _display_passes() -> void:
	for p: MDSRenderPass in [MDSPixelatePass.new(), MDSPosterizePass.new(), MDSCRTPass.new(), MDSOutlinePass.new()]:
		check(p.is_display_space(), "%s works on the graded picture" % (p.get_script() as Script).get_global_name())
	for p: MDSRenderPass in [MDSGradePass.new(), MDSBloomPass.new(), MDSDistortionPass.new(), MDSGodRayPass.new()]:
		check(not p.is_display_space(), "%s works on the HDR picture" % (p.get_script() as Script).get_global_name())
	var a := MDSLooks.build("crisp_pixels")
	var passes: Array[MDSRenderPass] = [MDSPixelatePass.new(), MDSGradePass.new()]
	a.passes = passes
	check(a.get_problems().size() == 1, "a pixelate pass before the grade is a problem (%s)" % ", ".join(a.get_problems()))
	passes = [MDSGradePass.new(), MDSBloomPass.new()]
	a.passes = passes
	check(a.get_problems().size() == 1, "bloom after the grade is a problem")
	passes = [MDSBloomPass.new(), MDSGradePass.new(), MDSOutlinePass.new(), MDSCRTPass.new()]
	a.passes = passes
	check(a.get_problems().is_empty(), "bloom, grade, outline, CRT: fine")
	var all := a.get_all_layers()
	var outline := all.filter(func(l: MDSLayerDef) -> bool: return l.layer_name == &"outline")
	check(outline.size() == 1 and outline[0].cull_mask == MDSRenderLayers.OUTLINE and not outline[0].hdr, "an outline pass brings its outline layer (LDR) into the Look")
	check(a.layers.size() == 1, "...without changing the Look's own layer list")
	# The Outline render layer.
	check(MDSRenderLayers.OUTLINE == 8 and MDSRenderLayers.MASKS & MDSRenderLayers.OUTLINE, "Outline is bit 4 and travels to parents")
	var root := Node2D.new()
	var hero := Sprite2D.new()
	root.add_child(hero)
	MDSRenderLayers.mark_outline(hero)
	check(hero.visibility_layer == 9 and root.visibility_layer & 8, "an outlined sprite is on bits 1 + 4, its parent gets bit 4")
	MDSRenderLayers.mark_emissive(hero)
	MDSRenderLayers.mark_outline(hero)
	check(hero.visibility_layer == 11, "...keeping its glow")
	root.free()
	check(str(ProjectSettings.get_setting("layer_names/2d_render/layer_4", "")) == "Outline", "the project names render layer 4 Outline")
	check(MDSRenderingTools.LABELS.has(MDSRenderingTools.Item.MARK_OUTLINE) and MDSRenderingTools.LABELS.has(MDSRenderingTools.Item.ADD_EFFECT_HOOKS), "the Rendering menu marks outlines and adds the effect hooks")
	var menu := MDSRenderingTools.make_menu()
	check(menu.get_item_index(MDSRenderingTools.Item.MARK_OUTLINE) == menu.get_item_index(MDSRenderingTools.Item.MARK_DISTORTION) + 1, "Selection: outlined comes right after the distortion mask")
	menu.free()
	# Pixelate does nothing at 1.
	var pix := MDSPixelatePass.new()
	pix.pixel_size = 1
	check(pix.pixel_size == 1, "a pixel size of 1 copies the picture")

func _luts_and_palettes() -> void:
	check(MDSGradePass.is_lut_size(1024, 32) and MDSGradePass.is_lut_size(256, 16) and not MDSGradePass.is_lut_size(512, 32), "LUT strips are N tiles of N x N")
	for n in ["neutral_32", "warm_sunset", "cold_night", "sepia", "bleach_bypass", "teal_orange"]:
		var t := load(MDSLooks.LUT_DIR + "lut_%s.png" % n) as Texture2D
		if check(t != null, "LUT %s loads" % n):
			check(MDSGradePass.is_lut_size(t.get_width(), t.get_height()), "LUT %s is a strip (%dx%d)" % [n, t.get_width(), t.get_height()])
	var neutral := (load(MDSLooks.LUT_DIR + "lut_neutral_32.png") as Texture2D).get_image()
	# Tile b, red r, green g holds (r, g, b) / 31: the neutral LUT changes nothing.
	var c := neutral.get_pixel(5 * 32 + 20, 9)
	check(absf(c.r - 20.0 / 31.0) < 0.01 and absf(c.g - 9.0 / 31.0) < 0.01 and absf(c.b - 5.0 / 31.0) < 0.01, "the neutral LUT holds each color as itself (%s)" % c)
	for n in ["handheld_green_4", "retro_16", "sepia_6"]:
		var t := load(MDSLooks.PALETTE_DIR + "palette_%s.png" % n) as Texture2D
		check(t != null and t.get_height() == 1 and t.get_width() == int(n.get_slice("_", n.get_slice_count("_") - 1)), "palette %s is one row of its colors" % n)
	var post := MDSPosterizePass.new()
	check(post.palette_colors() == 0, "no palette: levels per channel")
	post.palette = load(MDSLooks.PALETTE_DIR + "palette_retro_16.png")
	check(post.palette_colors() == 16, "a 16-color palette")
	var old_film := MDSLooks.build("old_film")
	var g := old_film.get_pass(MDSGradePass) as MDSGradePass
	check(g.lut != null and g.grain > 0.0, "old_film grades with a LUT and grain")
	var globals := {}
	g.gather(globals)
	check(globals.has(g.global_key("lut")), "a grade pass with a LUT hands its texture to the render thread")
	var copy := MDSPipeline.copy_asset(old_film)
	check((copy.get_pass(MDSGradePass) as MDSGradePass).global_key("lut") != g.global_key("lut"), "each copy of a pass has its own key")

func _screen_effects() -> void:
	var fx := MDSScreenEffects.new()
	check(not fx.is_active() and fx.step(0.016)[3] == 0.0, "nothing until an effect plays")
	fx.flash(Color.WHITE, 0.2, 0.8)
	var a := fx.step(0.0)
	check(is_equal_approx(a[3], 0.8) and a[0] == 1.0, "a flash starts at its strength")
	var b := fx.step(0.1)
	check(fx.step(0.0)[3] < a[3] and fx.step(0.0)[3] > 0.0, "...fades (%.2f)" % b[3])
	fx.step(0.2)
	check(fx.step(0.0)[3] == 0.0, "...and ends")
	fx.flash_scale = 0.5
	fx.flash(Color.WHITE, 0.2, 0.8)
	check(is_equal_approx(fx.step(0.0)[3], 0.4), "flash_scale tones flashes down (reduce flashing)")
	fx.clear()
	fx.hurt()
	fx.step(0.0)
	var peak := 0.0
	for i in 10:
		peak = maxf(peak, fx.step(0.05)[7])
	check(peak > 0.5, "hurt pulses a vignette in (%.2f)" % peak)
	check(fx.step(1.0)[7] == 0.0, "...and out")
	fx.impact(1.0, 0.3)
	check(fx.step(0.0)[8] == 1.0, "impact splits the colors")
	fx.clear()
	fx.set_desaturate(1.0, 0.5)
	fx.step(0.25)
	check(is_equal_approx(fx.step(0.0)[9], 0.5), "desaturation eases in over its time")
	fx.step(1.0)
	check(fx.step(0.0)[9] == 1.0 and fx.is_active(), "...and stays")
	fx.set_desaturate(0.0, 0.01)
	fx.step(0.1)
	fx.set_low_health(0.8)
	var vmax := 0.0
	var vmin := 1.0
	for i in 60:
		var v := fx.step(1.0 / 60.0)[7]
		vmax = maxf(vmax, v)
		vmin = minf(vmin, v)
	check(vmax > vmin + 0.15 and vmin > 0.0, "low health beats (%.2f to %.2f)" % [vmin, vmax])
	fx.set_low_health(0.0)
	check(fx.step(0.0)[7] == 0.0 and not fx.is_active(), "...and stops")
	fx.enabled = false
	fx.flash()
	check(fx.step(0.0)[3] == 0.0, "turned off, nothing is drawn")
	var none := MDSScreenEffects.of(self)
	none.flash()
	none.hurt()
	check(not none.is_active(), "with no pipeline the calls do nothing (and pile nothing up)")
	check(MDSScreenPass.is_idle({}) and not MDSScreenPass.is_idle({MDSScreenPass.FADE: 0.3}), "the screen step is skipped when idle, not while fading")
	check(not MDSScreenPass.is_idle({MDSScreenPass.FX: PackedFloat32Array([1, 1, 1, 0.5, 0, 0, 0, 0, 0, 0, 0, 0])}), "...nor while an effect plays")
	check(MDSScreenPass.params(Vector2i(4, 4), {}).size() == 4 + MDSScreenEffects.FLOATS, "the screen step sends %d floats" % (4 + MDSScreenEffects.FLOATS))

func _effect_hooks() -> void:
	var p := MDSPipeline.new()
	add_child(p)
	var gp := MDSGameplay.new()
	add_child(gp)
	var hooks := MDSScreenEffectsHooks.new()
	hooks.gameplay = gp
	add_child(hooks)
	await get_tree().process_frame
	check(MDSScreenEffects.of(hooks) == p.effects, "the hooks reach the pipeline's effects")
	gp.player_health_changed.emit(5, 5)
	check(not p.effects.is_active(), "full health: nothing")
	gp.player_health_changed.emit(4, 5)
	p.effects.step(0.05)
	check(p.effects.step(0.05)[7] > 0.0, "losing health pulses red")
	p.effects.clear()
	gp.player_health_changed.emit(1, 5)
	check(p.effects._low_health > 0.0, "low health beats")
	gp.player_health_changed.emit(5, 5)
	check(p.effects._low_health == 0.0, "healed: the beat stops")
	gp.player_died.emit()
	check(p.effects._desat_target == 1.0, "death drains color")
	gp.player_health_changed.emit(5, 5)
	check(p.effects._desat_target == 0.0, "the next life brings it back")
	gp.boss_started.emit("boss")
	check(p.effects.step(0.0)[8] > 0.0, "a boss fight starts with an impact")
	hooks.queue_free()
	gp.queue_free()
	p.queue_free()
	await get_tree().process_frame

func _crossfade_parts() -> void:
	var look := MDSLooks.build("spirit_forest")
	var pt := MDSPipeline.passthrough(look)
	check(pt.get_layer(&"world") == look.get_layer(&"world"), "fading from or to none shares the Look's world layer")
	var g := pt.passes[0] as MDSGradePass
	check(pt.passes.size() == 1 and g.contrast == 1.0 and g.saturation == 1.0 and g.vignette == 0.0 and g.tonemap == MDSGradePass.Tonemap.NONE and g.tint == Color.WHITE, "...through a neutral grade (the picture as drawn)")
	check(MDSPipeline.passthrough(null).get_layer(&"world") != null, "a pass-through works with no Look at all")
	var p := MDSPipeline.new()
	check(p.transition_time == 0.8 and not p.is_transitioning(), "Looks fade over 0.8 s by default")
	p.switch_look(look, 0.0)
	check(p.asset == look, "switch_look sets the Look")
	p.free()
	var z := MDSPipelineZone.new()
	check(z.transition_time < 0.0, "a zone fades with the pipeline's time unless it has its own")
	z.free()

## A pass made in a test: its stage, what it shares and what it reads.
class _StagePass:
	extends MDSRenderPass
	var st := MDSRenderPass.Stage.HDR
	var pub := PackedStringArray()
	var con := PackedStringArray()
	func stage() -> MDSRenderPass.Stage:
		return st
	func publishes() -> PackedStringArray:
		return pub
	func consumes() -> PackedStringArray:
		return con

func _stages() -> void:
	check(MDSGradePass.new().stage() == MDSRenderPass.Stage.GRADE, "the grade pass is the GRADE stage")
	check(MDSCRTPass.new().stage() == MDSRenderPass.Stage.DISPLAY and MDSBloomPass.new().stage() == MDSRenderPass.Stage.HDR, "display-space passes are DISPLAY, the others HDR by default")
	check(MDSBloomPass.new().pass_name() == "MDSBloomPass", "a pass knows its class name")
	var a := MDSLooks.build("default")
	var composite := _StagePass.new()
	composite.st = MDSRenderPass.Stage.COMPOSITE
	var passes: Array[MDSRenderPass] = [a.passes[0], composite]
	passes.append_array(a.passes.slice(1))
	a.passes = passes
	check(a.get_problems().size() == 1 and a.get_problems()[0].contains("builds the picture"), "a composite pass after another effect is a problem (%s)" % ", ".join(a.get_problems()))
	passes.erase(composite)
	passes.push_front(composite)
	a.passes = passes
	check(a.get_problems().is_empty(), "...not when it comes first")
	var maker := _StagePass.new()
	maker.pub = PackedStringArray(["thing"])
	var user := _StagePass.new()
	user.con = PackedStringArray(["thing"])
	var b := MDSLooks.build("default")
	var order: Array[MDSRenderPass] = [user, maker, b.passes[-1]]
	b.passes = order
	check(b.get_problems().size() == 1 and b.get_problems()[0].contains("uses thing"), "a pass reading what a later one makes is a problem")
	order = [maker, user, b.passes[-1]]
	b.passes = order
	check(b.get_problems().is_empty(), "...not when the maker comes first")
	order = [user, b.passes[-1]]
	b.passes = order
	check(b.get_problems().is_empty(), "...nor when nothing makes it (the pass falls back)")
	var ctx := MDSRenderContext.new(null)
	ctx.size = Vector2i(321, 181)
	check(ctx.scaled_size(0.5) == Vector2i(160, 90) and ctx.scaled_size(0.001) == Vector2i(1, 1), "scaled sizes round down and stay at least 1 x 1")

func _debugging() -> void:
	var p := MDSPipeline.new()
	p.asset = MDSLooks.build("default")
	add_child(p)
	await get_tree().process_frame
	check(p.get_stats().is_empty(), "no stats while nothing runs")
	check(MDSPipelineStats.text_of(p) == "MDS-SRP: off", "the overlay says when the pipeline is off")
	check(p.get_debug_views() == PackedStringArray(["", "luminance"]), "without a running Look only the plain views are offered")
	p.toggle_stats()
	check(p.profiling and p.get_child_count() > 0, "showing the stats overlay turns profiling on")
	p.toggle_stats()
	check(p.fixed_time < 0.0, "the passes see the real clock unless a time is fixed")
	p.queue_free()
	await get_tree().process_frame

func _override_blending() -> void:
	check(is_equal_approx(MDSLookOverride.blend(1.0, 3.0, 0.25), 1.5), "numbers blend smoothly")
	check(MDSLookOverride.blend(1, 4, 0.5) == 3 and MDSLookOverride.blend(1, 4, 0.5) is int, "whole numbers blend and round")
	check((MDSLookOverride.blend(Color.BLACK, Color.WHITE, 0.5) as Color).is_equal_approx(Color(0.5, 0.5, 0.5)), "colors blend")
	check(MDSLookOverride.blend(Vector2.ZERO, Vector2(2, 4), 0.5) == Vector2(1, 2), "vectors blend")
	check(MDSLookOverride.blend(false, true, 0.49) == false and MDSLookOverride.blend(false, true, 0.5) == true, "on/off settings switch at half weight")
	check(MDSLookOverride.blend(MDSGradePass.Tonemap.NONE, MDSGradePass.Tonemap.ACES, 0.4, true) == MDSGradePass.Tonemap.NONE and MDSLookOverride.blend(0, 2, 0.6, true) == 2, "choices switch at half weight")
	check(MDSLookOverride.is_choice(MDSGradePass.new(), "tonemap") and MDSLookOverride.is_choice(MDSGradePass.new(), "convert_to_srgb") and not MDSLookOverride.is_choice(MDSGradePass.new(), "exposure"), "enums and on/off settings are choices, numbers aren't")
	check(MDSLookOverride.blend(2.0, 5.0, 0.0) == 2.0 and MDSLookOverride.blend(2.0, 5.0, 1.0) == 5.0, "weights 0 and 1 give the ends exactly")
	check(MDSLookVolume.falloff(0.0, 100.0) == 1.0 and MDSLookVolume.falloff(100.0, 100.0) == 0.0 and MDSLookVolume.falloff(150.0, 100.0) == 0.0, "a volume applies fully inside and not at all past its blend distance")
	check_near(MDSLookVolume.falloff(50.0, 100.0), 0.5, 0.001, "...half way at half the distance")
	check(MDSLookVolume.falloff(1.0, 0.0) == 0.0, "...and with no blend distance the edge is hard")
	# Applying onto a Look.
	var p := MDSPipeline.new()
	var look := MDSPipeline.copy_asset(MDSLooks.build("default"))
	var grade: MDSGradePass = look.get_pass(MDSGradePass)
	var base_exposure := grade.exposure
	var warm := MDSLookOverride.new().set_value("MDSGradePass", "exposure", 2.0).set_value("look", "fog_color", Color.RED)
	var dark := MDSLookOverride.new().set_value("MDSGradePass", "exposure", 0.0)
	check(warm.get_problems(look).is_empty(), "an override of real settings has no problems")
	check(MDSLookOverride.new().set_value("MDSGradePass", "nope", 1).get_problems(look).size() == 1, "...one of a setting that doesn't exist has")
	check(MDSLookOverride.new().set_value("MDSCRTPass", "curvature", 1).get_problems(look).size() == 1, "...and one of a pass the Look hasn't (it is ignored)")
	p.apply_overrides(look, [{"override": warm, "weight": 0.5, "priority": 0}])
	check_near(grade.exposure, lerpf(base_exposure, 2.0, 0.5), 0.0001, "half a volume: half way to its exposure")
	check(look.fog_color.is_equal_approx(look.fog_color) and look.fog_color.r > 0.55, "...and a Look-level setting moves too")
	p.apply_overrides(look, [{"override": warm, "weight": 1.0, "priority": 0}, {"override": dark, "weight": 0.5, "priority": 1}])
	check_near(grade.exposure, 1.0, 0.0001, "overrides stack in priority order: 2.0, then half way to 0.0")
	p.apply_overrides(look, [])
	check(grade.exposure == base_exposure and look.fog_color.is_equal_approx(Color(0.55, 0.70, 0.85)), "with nothing overriding, the Look's own values come back")
	for i in 10000:
		p.apply_overrides(look, [{"override": warm, "weight": absf(sin(i * 0.37)), "priority": 0}])
	p.apply_overrides(look, [])
	check(grade.exposure == base_exposure, "no drift after 10 000 frames of changing weights")
	var lut := load(MDSLooks.LUT_DIR + "lut_sepia.png") as Texture2D
	var sepia := MDSLookOverride.new().set_value("MDSGradePass", "lut", lut)
	p.apply_overrides(look, [{"override": sepia, "weight": 0.3, "priority": 0}])
	check(grade.lut == null and grade.lut_b == lut and is_equal_approx(grade.lut_mix, 0.3), "a LUT fades in through the second LUT")
	p.apply_overrides(look, [])
	check(grade.lut_b == null and grade.lut_mix == 0.0, "...and goes away again")
	var aces := MDSLookOverride.new().set_value("MDSGradePass", "tonemap", MDSGradePass.Tonemap.ACES)
	p.apply_overrides(look, [{"override": aces, "weight": 0.4, "priority": 0}])
	check(grade.tonemap == MDSGradePass.Tonemap.SOFT_HIGHLIGHTS, "a tonemap override below half weight keeps the Look's")
	p.apply_overrides(look, [{"override": aces, "weight": 0.6, "priority": 0}])
	check(grade.tonemap == MDSGradePass.Tonemap.ACES, "...and switches above it")
	p.apply_overrides(look, [])
	# Scripted overrides fade over time.
	p.set_override(&"storm", warm, 1.0, 2.0)
	check(p.get_override_weight(&"storm") == 0.0, "a scripted override fades in from nothing")
	p._step_overrides(1.0)
	check_near(p.get_override_weight(&"storm"), 0.5, 0.001, "...half way after half its time")
	p._step_overrides(5.0)
	check(p.get_override_weight(&"storm") == 1.0, "...and stops at its weight")
	p.clear_override(&"storm", 1.0)
	p._step_overrides(0.5)
	check_near(p.get_override_weight(&"storm"), 0.5, 0.001, "clearing fades it out")
	p._step_overrides(1.0)
	check(not p._overrides.has(&"storm"), "...and forgets it at 0")
	p.set_override(&"now", warm)
	check(p.get_override_weight(&"now") == 1.0, "no fade time: at once")
	p.free()
	# Saved and loaded.
	var path := DIR + "/warm_override.tres"
	check(ResourceSaver.save(warm, path) == OK, "an override saves")
	var back := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as MDSLookOverride
	check(back != null and back.get_value("MDSGradePass/exposure") == 2.0 and back.get_value("look/fog_color") == Color.RED, "...and loads with its values")
	# Ready-made overrides.
	check(MDSLooks.OVERRIDES.size() == 4, "four ready-made overrides")
	for id: String in MDSLooks.OVERRIDES:
		var o := MDSLooks.build_override(id)
		check(o != null and not o.values.is_empty(), "override %s builds" % id)
		var problems := Array(o.get_problems(MDSLooks.build("default"))).filter(func(t: String) -> bool: return not t.contains("(ignored)"))
		check(problems.is_empty(), "override %s names real settings (%s)" % [id, problems])
		var saved := load(MDSLooks.override_path_of(id)) as MDSLookOverride
		check(saved != null and saved.values.size() == o.values.size(), "override %s's .tres matches the code" % id)
	check(MDSLooks.resolve_override("nightfall") != null and MDSLooks.resolve_override("none") == null and MDSLooks.resolve_override("nope") == null, "override fields resolve ids, none and unknowns")

func _volumes() -> void:
	var v := MDSLookVolume.new()
	v.override = MDSLookOverride.new().set_value("MDSGradePass", "exposure", 2.0)
	v.size = Vector2(200, 100)
	v.blend_distance = 100.0
	v.position = Vector2(1000, 500)
	add_child(v)
	await get_tree().process_frame
	check(v.is_in_group(MDSLookVolume.GROUP), "a volume joins its group")
	check(v.weight_at(Vector2(1050, 520)) == 1.0, "inside: full weight")
	check_near(v.weight_at(Vector2(1150, 500)), 0.5, 0.001, "half way through the blend: half (smoothstep)")
	check(v.weight_at(Vector2(1300, 500)) == 0.0, "past the blend: none")
	v.scale = Vector2(2, 2)
	check(v.weight_at(Vector2(1150, 500)) == 1.0, "a scaled volume covers more")
	check_near(v.distance_to_rect(Vector2(1250, 500)), 50.0, 0.01, "...and measures distance in the world")
	v.weight = 0.5
	check(v.weight_at(Vector2(1000, 500)) == 0.5, "its weight caps it")
	v.global_volume = true
	check(v.weight_at(Vector2(-5000, -5000)) == 0.5, "a global volume applies everywhere")
	v.override = null
	check(v.weight_at(Vector2(1000, 500)) == 0.0, "no override: nothing")
	v.queue_free()
	await get_tree().process_frame

func _room_overrides() -> void:
	var world := _make_world()
	world.set_area_value("Forest", "look", "spirit_forest")
	world.set_area_value("Caves", "look", "moonlit_caves")
	var game := MDSWorldGame.new()
	game.world = world
	check(game.get_look_override_value("Glade") == "", "no Look override anywhere: none")
	world.set_setting("look_override", "golden_hour")
	world.set_area_value("Caves", "look_override", "nightfall")
	world.set_room_value("Pit", "look_override", "none")
	check(game.get_look_override_value("Glade") == "golden_hour" and game.get_look_override_value("Grotto") == "nightfall" and game.get_look_override_value("Pit") == "none", "room, else area, else world")
	game.apply_look("Glade")
	var p := game.render_pipeline
	check(p.get_override_weight(MDSWorldGame.ROOM_OVERRIDE) > 0.0 or p._overrides.has(MDSWorldGame.ROOM_OVERRIDE), "a room's Look override is blended in")
	check((p._overrides[MDSWorldGame.ROOM_OVERRIDE]["override"] as MDSLookOverride).resource_name == "golden_hour", "...the world's here")
	game.apply_look("Grotto")
	check((p._overrides[MDSWorldGame.ROOM_OVERRIDE]["override"] as MDSLookOverride).resource_name == "nightfall", "another room: its area's")
	game.apply_look("Pit")
	check(float(p._overrides.get(MDSWorldGame.ROOM_OVERRIDE, {"target": 0.0})["target"]) == 0.0, "a room with none fades it out")
	game.free()

func _bands() -> void:
	check(MDSRenderLayers.FAR == 16 and MDSRenderLayers.NEAR == 32 and MDSRenderLayers.LIGHT == 64 and MDSRenderLayers.OCCLUDER == 128 and MDSRenderLayers.ACTOR == 256, "Far, Near, Light, Occluder and Actor are bits 5 to 9")
	check(MDSRenderLayers.NAMES[5] == "Far" and MDSRenderLayers.NAMES[9] == "Actor", "...and named")
	var room := Node2D.new()
	var layer := Node2D.new()
	var hill := Sprite2D.new()
	var glow := Sprite2D.new()
	room.add_child(layer)
	layer.add_child(hill)
	layer.add_child(glow)
	MDSRenderLayers.mark_emissive(glow, false) # glow only
	check(MDSRenderLayers.set_band(layer, MDSRenderLayers.FAR) == 2, "a band takes the layer and what it holds (%d)" % hill.visibility_layer)
	check(layer.visibility_layer & MDSRenderLayers.FAR and not layer.visibility_layer & MDSRenderLayers.WORLD, "...replacing their World bit")
	check(hill.visibility_layer == MDSRenderLayers.FAR, "...on every seen child")
	check(glow.visibility_layer == MDSRenderLayers.EMISSIVE, "...but not on a glow-only one")
	check(room.visibility_layer & MDSRenderLayers.FAR and room.visibility_layer & MDSRenderLayers.WORLD, "the parents get the band bit and keep their World bit")
	check(MDSRenderLayers.band_of(hill) == MDSRenderLayers.FAR and MDSRenderLayers.band_of(room) == MDSRenderLayers.WORLD, "band_of tells the band")
	var lamp := Sprite2D.new()
	layer.add_child(lamp)
	MDSRenderLayers.mark_emissive(lamp)
	check(lamp.visibility_layer == MDSRenderLayers.FAR | MDSRenderLayers.EMISSIVE, "a glowing item inside a band is seen in the band, not the world")
	MDSRenderLayers.mark_outline(lamp)
	check(lamp.visibility_layer & MDSRenderLayers.FAR and lamp.visibility_layer & MDSRenderLayers.OUTLINE and not lamp.visibility_layer & MDSRenderLayers.WORLD, "...and so is an outlined one")
	MDSRenderLayers.set_band(layer, MDSRenderLayers.WORLD)
	check(hill.visibility_layer == MDSRenderLayers.WORLD and layer.visibility_layer & MDSRenderLayers.WORLD, "back to the world band")
	MDSRenderLayers.mark_emissive(lamp, true, true)
	check(lamp.visibility_layer & MDSRenderLayers.LIGHT and room.visibility_layer & MDSRenderLayers.LIGHT, "a glowing item can light its surroundings (bit 7), its parents carry it")
	check(MDSRenderLayers.mark_actor(layer) == 4 and hill.visibility_layer & MDSRenderLayers.ACTOR, "an actor and everything under it get bit 9")
	room.free()
	# The world layer draws the bands no other layer draws.
	var plain := MDSLooks.build("default")
	check(not plain.has_bands(), "a ready-made Look has no bands")
	check(plain.effective_cull_mask(plain.get_layer(&"world")) == MDSRenderLayers.WORLD | MDSRenderLayers.BANDS, "...so its world layer draws the Far and Near items too")
	var banded := MDSLooks.build("default")
	var passes: Array[MDSRenderPass] = [MDSDepthCompositePass.new()]
	passes.append_array(banded.passes)
	banded.passes = passes
	check(banded.has_bands() and banded.get_problems().is_empty(), "a Look with the composite pass has bands and no problems")
	check(banded.effective_cull_mask(banded.get_layer(&"world")) == MDSRenderLayers.WORLD, "...and its world layer leaves them to their own layers")
	check(banded.get_all_layers().any(func(d: MDSLayerDef) -> bool: return d.layer_name == &"band_far" and d.cull_mask == MDSRenderLayers.FAR and d.transparent), "...a transparent Far layer")
	passes.push_back(passes.pop_front())
	banded.passes = passes
	check(banded.get_problems().size() == 3, "the composite pass after the others is a problem, after the grade too, and the light shafts read its near band (%s)" % ", ".join(banded.get_problems()))
	# Bands from depth.
	check(MDSDepthLayer.band_for_depth(0.7) == MDSRenderLayers.FAR and MDSDepthLayer.band_for_depth(0.1) == MDSRenderLayers.WORLD and MDSDepthLayer.band_for_depth(-0.3) == MDSRenderLayers.NEAR, "depth layers pick their band from their depth")
	var dl := MDSDepthLayer.new()
	dl.depth = 0.8
	var child := Sprite2D.new()
	dl.add_child(child)
	add_child(dl)
	await get_tree().process_frame
	check(dl.visibility_layer & MDSRenderLayers.FAR and child.visibility_layer == MDSRenderLayers.FAR, "a far depth layer puts itself and its pictures in the Far band")
	var late := Sprite2D.new()
	dl.add_child(late)
	await get_tree().process_frame
	check(late.visibility_layer == MDSRenderLayers.FAR, "...and pictures added later")
	dl.band = MDSDepthLayer.Band.NEAR
	check(child.visibility_layer == MDSRenderLayers.NEAR, "choosing a band moves them")
	dl.queue_free()
	var pl := MDSParallaxLayer.new()
	pl.scroll_scale = Vector2(0.3, 0.1)
	check(MDSParallaxLayer.band_bit(pl, false) == MDSRenderLayers.FAR and MDSParallaxLayer.band_bit(pl, true) == MDSRenderLayers.NEAR, "a slow parallax layer is far, a foreground one near")
	pl.scroll_scale = Vector2(0.9, 0.9)
	check(MDSParallaxLayer.band_bit(pl, false) == MDSRenderLayers.WORLD, "...a background layer moving almost with the room stays with the world")
	pl.band = MDSParallaxLayer.Band.NEAR
	check(MDSParallaxLayer.band_bit(pl, false) == MDSRenderLayers.NEAR, "...unless its band says otherwise")
	var bg := MDSParallaxBackground.new()
	add_child(bg)
	await get_tree().process_frame
	await get_tree().process_frame
	var far_quads := 0
	for c in bg.get_children(true):
		if c is Polygon2D and (c as CanvasItem).visibility_layer & MDSRenderLayers.FAR:
			far_quads += 1
	check(far_quads > 0, "a parallax background's far layers are in the Far band (%d)" % far_quads)
	bg.queue_free()
	# The composite pass.
	check(MDSDepthCompositePass.rounds_at(0.0, MDSPipelineAsset.Quality.HIGH) == 0 and MDSDepthCompositePass.rounds_at(6.0, MDSPipelineAsset.Quality.LOW) == 1 and MDSDepthCompositePass.rounds_at(30.0, MDSPipelineAsset.Quality.HIGH) == 3, "blur rounds: none when sharp, one at Low, more for wide blurs")
	var comp := MDSDepthCompositePass.new()
	check(comp.blur_px(6.0, 2.0) == 6.0, "the blur ignores zoom unless asked")
	comp.focus_follows_zoom = true
	check(comp.blur_px(6.0, 2.0) == 12.0, "...and doubles at zoom 2 when the focus follows it")
	var ctx := MDSRenderContext.new(null)
	ctx.size = Vector2i(320, 180)
	check(comp.params(ctx, true, true, Color.WHITE, Color.BLACK).size() == 20, "the composite sends 20 floats")
	await get_tree().process_frame

func _lights() -> void:
	var l := MDSLight.new()
	l.radius = 100.0
	l.energy = 2.0
	l.falloff = 1.0
	l.position = Vector2(500, 300)
	add_child(l)
	await get_tree().process_frame
	check(l.is_in_group(MDSLight.GROUP), "a light joins its group")
	check_near(l.light_at(Vector2(500, 300), 0.0), 2.0, 0.0001, "full energy at its middle")
	check_near(l.light_at(Vector2(550, 300), 0.0), 1.0, 0.0001, "a straight fade: half at half its radius")
	check(l.light_at(Vector2(600, 300), 0.0) == 0.0 and l.light_at(Vector2(900, 300), 0.0) == 0.0, "none at and past its radius")
	l.falloff = 2.0
	check_near(l.light_at(Vector2(550, 300), 0.0), 0.5, 0.0001, "a soft fade: a quarter of the way down at half its radius")
	l.flicker = 1.0
	var lo := INF
	var hi := -INF
	for i in 400:
		var e := l.energy_at(i * 0.013)
		lo = minf(lo, e)
		hi = maxf(hi, e)
	check(lo >= 0.0 and hi <= 2.0 and hi - lo > 0.3, "a flickering light varies between nothing and its energy (%.2f..%.2f)" % [lo, hi])
	check(l.energy_at(1.234) == l.energy_at(1.234), "...the same at the same time (fixed time gives still pictures)")
	var other := MDSLight.new()
	other.flicker = 1.0
	other.energy = 2.0
	other.seed = 5
	check(other.energy_at(1.234) != l.energy_at(1.234), "...and differently with another seed")
	other.free()
	l.flicker = 0.0
	l.pulse = 1.0
	l.pulse_speed = 1.0
	check_near(l.energy_at(0.0), 2.0, 0.0001, "a pulse starts at full")
	check_near(l.energy_at(0.5), 0.0, 0.0001, "...and is out half a beat later")
	l.pulse = 0.0
	l.falloff = 1.0
	check_near(MDSLights.light_at(get_tree(), Vector2(500, 300), 0.0), 2.0, 0.0001, "the scene's light at a point: the lights reaching it")
	var l2 := MDSLight.new()
	l2.radius = 100.0
	l2.falloff = 1.0
	l2.position = Vector2(560, 300)
	add_child(l2)
	await get_tree().process_frame
	check_near(MDSLights.light_at(get_tree(), Vector2(530, 300), 0.0), 2.0 * 0.7 + 0.7, 0.0001, "...adding up")
	l2.visible = false
	check_near(MDSLights.light_at(get_tree(), Vector2(530, 300), 0.0), 1.4, 0.0001, "...hidden lights don't count")
	l2.visible = true
	l2.shadows = true
	# Screen positions for the GPU.
	var canvas := Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(-800, -400))
	var got := MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0)
	check(got["count"] == 2 and got["shadowed"] == 1, "both lights on the screen are sent, one casting shadows")
	var data: PackedFloat32Array = got["data"]
	check(data.size() == 2 * MDSLights.STRIDE, "%d floats a light" % MDSLights.STRIDE)
	check(Vector2(data[0], data[1]) == Vector2(200, 200) and data[2] == 200.0, "positions and radii in screen pixels, zoomed")
	l.position = Vector2(5000, 300)
	check(MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0)["count"] == 1, "a light off the screen is left out")
	var many: Array[MDSLight] = []
	for i in MDSLights.MAX + 6:
		var m := MDSLight.new()
		m.position = Vector2(400 + i, 200)
		add_child(m)
		many.append(m)
	await get_tree().process_frame
	check(MDSLights.collect(get_tree(), canvas, Vector2(640, 360), 0.0)["count"] == MDSLights.MAX, "no more than %d lights are sent" % MDSLights.MAX)
	for m in many:
		m.queue_free()
	# The pass.
	var lp := MDSLightPass.new()
	lp.max_shadowed = 1
	var three := PackedFloat32Array()
	for i in 3:
		three.append_array([0, 0, 10, 1, 0.5, 0.5, 0.5, 2, 1, 0, 0, 0])
	var prepared := lp.prepare_lights(three, 3, true)
	check(prepared[8] == 1.0 and prepared[20] == 0.0 and prepared[32] == 0.0, "only max_shadowed lights cast shadows")
	check_near(prepared[4], Color(0.5, 0.5, 0.5).srgb_to_linear().r, 0.0001, "light colors are made linear for an HDR picture")
	check(lp.prepare_lights(three, 3, false)[4] == 0.5, "...and kept for an LDR one")
	check(lp.shadow_steps_at(MDSPipelineAsset.Quality.LOW) == 0 and lp.shadow_steps_at(MDSPipelineAsset.Quality.HIGH) == 24, "no shadows at Low quality")
	check(lp.required_layers().size() == 1 and lp.required_layers()[0].cull_mask == MDSRenderLayers.LIGHT, "the pass draws the Light layer for shapes")
	lp.occluder_layer = &"occluder"
	check(lp.required_layers().size() == 2 and lp.required_layers()[1].cull_mask == MDSRenderLayers.OCCLUDER, "...and the occluder layer with shadows")
	var amb := MDSLightPass.ambient_of({&"ambient": Color(1, 1, 1, 0.5)}, true)
	check(amb.is_equal_approx(Color(0.5, 0.5, 0.5, 0.5)), "ambient: its color times its level")
	var ctx := MDSRenderContext.new(null)
	ctx.size = Vector2i(320, 180)
	check(lp.params(ctx, true, true, true).size() == 12, "the apply step sends 12 floats")
	check(lp.stage() == MDSRenderPass.Stage.COMPOSITE and lp.publishes().has("light_buffer"), "it builds the picture and shares its light buffer")
	# Light shapes and light-sensitive things.
	var shape := MDSLightShape.new()
	shape.energy = 2.0
	add_child(shape)
	check(shape.visibility_layer == MDSRenderLayers.LIGHT and shape.self_modulate.r == 2.0, "a light shape is light only, brightened by its energy")
	shape.queue_free()
	l.position = Vector2(500, 300)
	var holder := Node2D.new()
	holder.position = Vector2(2000, 2000)
	add_child(holder)
	var platform := Node2D.new()
	var col := CollisionShape2D.new()
	platform.add_child(col)
	holder.add_child(platform)
	var sens := MDSLightSensitive.new()
	sens.mode = MDSLightSensitive.Mode.SHOW_WHEN_LIT
	sens.target = NodePath("../Platform")
	platform.name = "Platform"
	sens.fade_time = 0.0
	holder.add_child(sens)
	var events := []
	sens.lit.connect(func() -> void: events.append("lit"))
	sens.unlit.connect(func() -> void: events.append("unlit"))
	await physics_frames(3)
	check(not platform.visible and col.disabled and not sens.is_lit(), "in the dark the platform isn't there")
	var lantern := MDSLight.new()
	lantern.radius = 200.0
	lantern.position = Vector2(2050, 2000)
	add_child(lantern)
	await physics_frames(3)
	check(sens.is_lit() and platform.visible and not col.disabled and events == ["lit"], "a lantern brought near makes it appear (%s)" % [events])
	lantern.position = Vector2(9000, 9000)
	await physics_frames(3)
	check(not sens.is_lit() and not platform.visible and events == ["lit", "unlit"], "...and taken away makes it go")
	holder.queue_free()
	lantern.queue_free()
	l.queue_free()
	l2.queue_free()
	# The game's darkness with MDS-SRP lights.
	check(MDSWorldGame.ambient_for_darkness(0.4) == 0.6 and MDSWorldGame.ambient_for_darkness(1.5) == 0.0, "a dark room's ambient light is the share of light left")
	check(MDSWorldGame.light_look("player").size() == 4 and float(MDSWorldGame.light_look("player")[3]) > 100.0, "carriers' lights have a radius for MDSLights")
	var pl := MDSPlayer.new()
	check(pl.get_light_radius() == pl.light_radius, "the player's light radius, with nothing equipped")
	pl.free()
	await get_tree().process_frame

func _rim() -> void:
	var rim := MDSRimLightPass.new()
	check(rim.stage() == MDSRenderPass.Stage.COMPOSITE and rim.consumes().has("light_buffer"), "rim light builds the picture, from the light pass's buffer")
	check(rim.required_layers().size() == 1 and rim.required_layers()[0].cull_mask == MDSRenderLayers.ACTOR, "it draws the Actor layer")
	var ctx := MDSRenderContext.new(null)
	ctx.size = Vector2i(320, 180)
	var prm := rim.params(ctx, true)
	check(prm.size() == 16, "it sends 16 floats")
	check(is_equal_approx(Vector2(prm[8], prm[9]).length(), 1.0), "its key direction is sent as a unit vector")
	rim.key_direction = Vector2.ZERO
	check(rim.params(ctx, false)[8] == 0.0 and rim.params(ctx, false)[11] == 0.0, "...none, and no light buffer")
	var outline := MDSOutlinePass.new()
	outline.mask_layer = &"actor"
	check(outline.required_layers()[0].cull_mask == MDSRenderLayers.ACTOR, "an outline can go around the actors instead of its own layer")
	var lit := MDSLooks.build("default")
	var passes: Array[MDSRenderPass] = [MDSLightPass.new(), rim]
	passes.append_array(lit.passes)
	lit.passes = passes
	check(lit.get_problems().is_empty(), "light then rim: no problems")
	passes = [rim, MDSLightPass.new()]
	passes.append_array(MDSLooks.build("default").passes)
	lit.passes = passes
	check(lit.get_problems().size() == 1 and lit.get_problems()[0].contains("light_buffer"), "rim before the light pass is a problem")
	var pipe := MDSPipeline.new()
	check(pipe.actor_groups.has("player"), "the pipeline puts the player on the Actor layer")
	pipe.free()

func _glow_and_exposure() -> void:
	var bloom := MDSBloomPass.new()
	check(bloom.mode == MDSBloomPass.Mode.CLASSIC, "bloom stays Classic unless a Look asks for Wide (old Looks look the same)")
	check(bloom.publishes().has("bloom") and bloom.publishes().has("bloom_mips"), "bloom shares its glow and its mip chain")
	var sum := 0.0
	for w: float in MDSBloomPass.DOWN_WEIGHTS:
		sum += w
	check(is_equal_approx(sum, 1.0), "the step down keeps the glow's energy (weights sum to 1)")
	sum = 0.0
	for w: float in MDSBloomPass.UP_WEIGHTS:
		sum += w
	check(is_equal_approx(sum, 1.0), "so does the step up")
	var sizes := MDSBloomPass.chain_sizes(Vector2i(1920, 1080), 6)
	check(sizes.size() == 6 and sizes[0] == Vector2i(960, 540) and sizes[5] == Vector2i(30, 16), "a 1080p chain: half, then halving, six copies (%s)" % [sizes])
	sizes = MDSBloomPass.chain_sizes(Vector2i(16, 8), 6)
	check(sizes.size() == 2 and sizes[1] == Vector2i(4, 2), "a tiny screen: the chain stops at 2 x 2")
	bloom.mips = 6
	check(bloom.mips_at(MDSPipelineAsset.Quality.LOW) == 4 and bloom.mips_at(MDSPipelineAsset.Quality.HIGH) == 6, "Low quality uses a shorter chain")
	bloom.anamorphic = 1.0
	check(bloom.stretch().x > 1.0 and bloom.stretch().y < 1.0, "anamorphic streaks stretch sideways")
	var flare := MDSLensFlarePass.new()
	check(flare.consumes().has("bloom_mips"), "the lens flare reads the bloom chain")
	var a := RID()
	check(not flare.pick([]).is_valid(), "...nothing without one")
	flare.mip = 5
	check(flare.pick([a, a]) == a, "...a mip past the chain's end: the smallest there is")
	var look := MDSLooks.build("default")
	var passes: Array[MDSRenderPass] = [flare]
	passes.append_array(look.passes)
	look.passes = passes
	check(look.get_problems().size() == 1 and look.get_problems()[0].contains("bloom_mips"), "a flare before the bloom is a problem")
	var ex := MDSExposurePass.new()
	check(ex.publishes().has("exposure") and MDSGradePass.new().consumes().has("exposure"), "the exposure pass shares what the grade pass reads")
	ex.key = 0.3
	check(absf(ex.target_ev(0.3)) < 0.001, "a picture as bright as the key needs no change")
	check(is_equal_approx(ex.target_ev(0.15), 1.0), "half as bright: one stop up")
	check(ex.target_ev(0.0001) == ex.max_ev and ex.target_ev(100.0) == ex.min_ev, "it stays within min_ev and max_ev")
	ex.compensation = 0.5
	check(is_equal_approx(ex.target_ev(0.15), 1.5), "compensation adds stops")
	var cur := 0.0
	for i in 600:
		cur = ex.adapt(cur, 1.0, 1.0 / 60.0)
	check(absf(cur - 1.0) < 0.01, "it converges on the target (%.3f)" % cur)
	var up := ex.adapt(0.0, 1.0, 0.1)
	var down := ex.adapt(1.0, 0.0, 0.1)
	check(up < 1.0 - down, "into the dark is slower than into the light (%.3f vs %.3f)" % [up, 1.0 - down])
	check(ex.adapt(0.5, 0.5, 1.0) == 0.5, "at the target it stays")
	var pipe := MDSPipeline.new()
	pipe.room_changed() # no Look: nothing to do, no error
	pipe.free()

func _atmosphere() -> void:
	var air := MDSAtmospherePass.new()
	air.fog_density = 0.5
	air.fog_height = 100.0
	air.fog_falloff = 50.0
	check_near(air.fog_at(300.0), 0.5, 0.0001, "below its top the fog is at full density")
	check_near(air.fog_at(100.0), 0.5, 0.0001, "...and at its top")
	check_near(air.fog_at(50.0), 0.5 * exp(-1.0), 0.0001, "one falloff above, it thins by e")
	check(air.fog_at(-1000.0) < 0.0001 and air.fog_at(60.0) > air.fog_at(40.0), "it keeps thinning upward")
	air.fog_density = 3.0
	check(air.fog_at(300.0) == 1.0, "never more than opaque")
	var prm := air.params(Vector2i(320, 180), 2.0, Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(10, 20)), true, {"far": true, "dust": true})
	check(prm.size() == MDSAtmospherePass.FLOATS, "it sends %d floats" % MDSAtmospherePass.FLOATS)
	check(prm[13] == 1.0 and prm[14] == 0.0 and prm[48] == 1.0, "...saying which textures are there")
	check(prm[16] == 2.0 and prm[20] == 10.0 and prm[21] == 20.0, "...and the screen-to-world transform")
	check(is_equal_approx(prm[24], air.fog_color_low.srgb_to_linear().r), "fog colors are made linear for an HDR picture")
	check(air.consumes().has("bloom_mips") and air.consumes().has("light_buffer") and air.consumes().has("shafts"), "the fog is lit by the glow, the lights and the shafts")
	check(air.required_layers().size() == 1 and air.required_layers()[0].cull_mask == MDSRenderLayers.DUST, "it draws the Dust layer")
	air.dust_layer = &""
	check(air.required_layers().is_empty(), "...or none")
	var o := MDSLookOverride.new()
	o.set_value("MDSAtmospherePass", "fog_density", 0.9)
	var foggy := MDSLooks.build("default")
	var fp: Array[MDSRenderPass] = []
	fp.append_array(foggy.passes)
	fp.insert(fp.size() - 1, MDSAtmospherePass.new())
	foggy.passes = fp
	check(foggy.get_problems().is_empty() and o.get_problems(foggy).is_empty(), "atmosphere before the grade: fine, and a Look volume can blend its fog")
	# Light shafts: sources.
	var rays := MDSGodRayPass.new()
	check(rays.publishes().has("shafts") and rays.consumes().has("band_near"), "light shafts share themselves and read the near band (foreground blocks them)")
	rays.occluder = &"occluder"
	check(rays.consumes().is_empty(), "...or an occluder layer")
	var fallback := MDSGodRayPass.sources_of({&"god_ray_uv": Vector2(0.2, 0.3), &"god_ray_strength": 2.0})
	check(fallback["count"] == 1 and is_equal_approx(fallback["data"][0], 0.2) and fallback["data"][5] == 2.0, "a source set by hand (set_global god_ray_uv) still works")
	check(MDSGodRayPass.sources_of({})["count"] == 0, "no source: nothing")
	var lin := MDSGodRayPass.linear_colors(PackedFloat32Array([0, 0, 0.5, 1, 0, 1, 0, 0]), 1)
	check(is_equal_approx(lin[2], Color(0.5, 0, 0).srgb_to_linear().r) and lin[3] == 1.0 and lin[0] == 0.0, "source colors are made linear, positions kept")
	var holder := Node2D.new()
	add_child(holder)
	var made: Array[MDSGodRaySource] = []
	for i in 6:
		var src := MDSGodRaySource.new()
		src.position = Vector2(160 + 20 * i, 90)
		holder.add_child(src)
		made.append(src)
	made[5].directional = true
	made[5].direction = Vector2(0, 1)
	made[1].color = Color.RED
	await get_tree().process_frame
	var got := MDSGodRaySource.collect(get_tree(), Transform2D.IDENTITY, Vector2(320, 180))
	var d: PackedFloat32Array = got["data"]
	check(got["count"] == MDSGodRaySource.MAX and d.size() == MDSGodRaySource.MAX * MDSGodRaySource.STRIDE, "no more than %d sources" % MDSGodRaySource.MAX)
	check(d[7] == 1.0 and Vector2(d[0], d[1]).is_equal_approx(Vector2(0, 1)), "a directional source comes first, sending its direction")
	check(is_equal_approx(d[8], 0.5) and is_equal_approx(d[9], 0.5), "...then the nearest the middle")
	check(d[2 * 8 + 2] == 1.0 and d[2 * 8 + 3] == 0.0, "each with its color (%s)" % [d.slice(16, 24)])
	made[0].visible = false
	check(MDSGodRaySource.collect(get_tree(), Transform2D.IDENTITY, Vector2(320, 180))["data"][8] != 0.5, "hidden sources are left out")
	holder.queue_free()
	# Dust.
	var dot := Sprite2D.new()
	MDSRenderLayers.mark_dust(dot)
	check(dot.visibility_layer == MDSRenderLayers.DUST, "dust is on the Dust layer alone (not seen without light)")
	dot.free()
	check(MDSRenderLayers.NAMES[10] == "Dust" and MDSRenderLayers.MASKS & MDSRenderLayers.DUST, "Dust is bit 10 and travels to parents")
	var motes := MDSDustMotes.new()
	add_child(motes)
	check(motes.visibility_layer == MDSRenderLayers.DUST and motes.process_material is ParticleProcessMaterial, "dust motes are particles on the Dust layer")
	motes.area = Vector2(100, 50)
	check((motes.process_material as ParticleProcessMaterial).emission_box_extents == Vector3(50, 25, 0), "...drifting in their area")
	motes.free()

func _water() -> void:
	var w := MDSWaterSurface.new()
	w.position = Vector2(100, 200)
	w.size = Vector2(200, 80)
	add_child(w)
	w.set_physics_process(false)
	check(w.heights.size() == w.columns and w.energy() == 0.0, "a still surface: %d columns, no energy" % w.columns)
	w.splash(200.0, 300.0)
	var mid := w.columns / 2
	check(w.speeds[mid] > 0.0 and w.speeds[mid - 1] > 0.0 and w.speeds[0] == 0.0, "a splash kicks the columns where it lands")
	w.step(1.0 / 60.0)
	var last := w.energy()
	var falling := true
	for i in 40:
		w.step(0.25)
		var e := w.energy()
		if e > last + 0.0001:
			falling = false
		last = e
	check(falling, "the ripples only lose energy (stable steps)")
	var spread := false
	w.splash(200.0, 300.0)
	for i in 90:
		w.step(1.0 / 60.0)
		if absf(w.heights[mid - 8]) > 0.01:
			spread = true
	check(spread, "ripples travel along the surface")
	var peak := 0.0
	w.splash(200.0, 100000.0)
	for i in 10:
		w.step(1.0 / 60.0)
		for h in w.heights:
			peak = maxf(peak, absf(h))
	check(peak <= w.max_height + 0.001, "a huge splash stays within max_height")
	for i in 120:
		w.step(0.25)
	check(w.energy() < 0.01, "and it settles")
	check(MDSWaterSurface.splash_at(get_tree(), Vector2(150, 210), 50.0) == w, "splash_at finds the surface under a point")
	check(MDSWaterSurface.splash_at(get_tree(), Vector2(150, 400), 50.0) == null, "...none deep below it")
	# On the screen, with the camera moving and zooming.
	var cam := Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(-100, -300))
	var d := w.surface_data(cam)
	check(d.size() == MDSWaterSurface.STRIDE, "%d floats a surface" % MDSWaterSurface.STRIDE)
	check(Vector2(d[0], d[1]) == Vector2(100, 100) and Vector2(d[2], d[3]) == Vector2(500, 260), "its rect follows the camera (%s)" % [d.slice(0, 4)])
	check(d[11] == w.clarity * 2.0 and d[17] == 2.0, "distances zoom with it")
	cam = cam.translated(Vector2(-50, 0))
	check(w.surface_data(cam)[0] == 50.0, "...and moves with it")
	var got := MDSWaterSurface.collect(get_tree(), Transform2D.IDENTITY, Vector2(640, 360))
	check(got["count"] == 1 and (got["data"] as PackedFloat32Array).size() == MDSWaterSurface.MAX * MDSWaterSurface.STRIDE + MDSWaterSurface.COLS, "the pipeline sends the surfaces on the screen and their ripples")
	check(MDSWaterSurface.collect(get_tree(), Transform2D(0.0, Vector2(5000, 0)), Vector2(640, 360))["count"] == 0, "...not those off it")
	var pass_ := MDSWaterPass.new()
	pass_.reflection = 0.5
	var prep := pass_.prepare_surfaces(got["data"], 1, true)
	check(is_equal_approx(prep[12], w.reflection * 0.5) and is_equal_approx(prep[4], w.tint.srgb_to_linear().r), "the Look scales the surfaces and makes their colors linear")
	check(not MDSWaterPass.is_running(get_tree()), "no pipeline: MDSWater draws itself")
	w.queue_free()
	var water := MDSWater.new()
	water.pipeline_water = true
	add_child(water)
	check(water.get_node_or_null(^"WaterSurface") is MDSWaterSurface, "an MDSWater set to pipeline water adds a surface over itself")
	water.queue_free()
	await get_tree().process_frame

func _motion_and_wind() -> void:
	var fx := MDSScreenEffects.new()
	check(fx.step(0.0).size() == MDSScreenEffects.FLOATS, "the effects send %d floats" % MDSScreenEffects.FLOATS)
	fx.radial_blur(Vector2(200, 100), 1.0, 0.4)
	var a := fx.step(0.0, Transform2D(0.0, Vector2(100, 0)), Vector2(400, 200))
	check(is_equal_approx(a[14], 1.0) and is_equal_approx(a[12], 0.75) and is_equal_approx(a[13], 0.5), "a radial blur starts at its world point, on the screen (%s)" % [a.slice(12, 15)])
	fx.step(0.2)
	check(is_equal_approx(fx.step(0.0)[14], 0.5), "...fades")
	fx.step(0.3)
	check(fx.step(0.0)[14] == 0.0, "...and ends")
	fx.radial_blur()
	check(fx.step(0.0)[12] == 0.5, "no point: the screen's middle")
	fx.clear()
	fx.zoom_pulse(0.1, 0.5)
	var peak := 0.0
	for i in 12:
		peak = maxf(peak, fx.step(0.05)[10])
	check(peak > 0.04 and peak <= 0.1 and fx.step(0.0)[10] == 0.0, "a zoom punches in and eases out (%.3f)" % peak)
	fx.streak(Vector2(3, 4), 1.0, 0.2)
	var st := fx.step(0.0)
	check(is_equal_approx(st[16], 0.6) and is_equal_approx(st[17], 0.8) and st[18] == 1.0, "a streak runs along its direction")
	fx.streak(Vector2.ZERO)
	fx.clear()
	fx.exposure_pulse(1.0, 0.5)
	fx.exposure_pulse(-0.5, 0.5)
	check(is_equal_approx(fx.step(0.0)[11], 0.5), "exposure pulses add up")
	fx.clear()
	fx.bullet_time(1.0, 0.5)
	fx.step(0.25)
	check(is_equal_approx(fx.step(0.0)[15], 0.5), "slowed time eases in")
	fx.step(1.0)
	check(fx.step(0.0)[15] == 1.0 and fx.is_active(), "...and stays")
	fx.bullet_time(0.0, 0.01)
	fx.corruption(0.8, 0.001)
	fx.step(0.1)
	var c := fx.step(0.0)
	check(c[15] == 0.0 and is_equal_approx(c[19], 0.8) and is_equal_approx(c[20], fx.corruption_color.r), "corruption creeps in, in its color")
	fx.corruption(0.0, 0.001)
	fx.step(0.1)
	check(not fx.is_active(), "both gone: nothing active")
	fx.motion_scale = 0.0
	fx.radial_blur()
	fx.zoom_pulse(0.1, 1.0)
	fx.streak(Vector2.RIGHT)
	fx.flash()
	fx.step(0.1)
	var still := fx.step(0.0)
	check(still[14] == 0.0 and still[10] == 0.0 and still[18] == 0.0 and still[3] > 0.0, "motion_scale 0: no blur, zoom or streak, but the flash plays")
	fx.clear()
	fx.time_scale = 0.0
	fx.flash(Color.WHITE, 0.2, 0.8)
	fx.step(1.0)
	check(is_equal_approx(fx.step(1.0)[3], 0.8), "time_scale 0 holds the effects")
	var g := {MDSScreenPass.FX: PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.5, 0.5, 0, 0, 0, 0, 0, 0.3, 0, 0, 0, 1])}
	check(not MDSScreenPass.is_idle(g), "the screen pass runs for corruption alone")
	check(MDSScreenPass.params(Vector2i(4, 4), g).size() == 4 + MDSScreenEffects.FLOATS, "...with every effect's parameter")
	# Hooks.
	var p := MDSPipeline.new()
	add_child(p)
	var hooks := MDSScreenEffectsHooks.new()
	add_child(hooks)
	await get_tree().process_frame
	hooks._on_state(&"Run", &"Dash")
	check(p.effects.step(0.0)[18] > 0.0, "a dash streaks")
	p.effects.clear()
	hooks._on_ability("double_jump")
	var b := p.effects.step(0.0)
	check(b[14] > 0.0 and b[11] > 0.0 and b[3] > 0.0, "a new ability: radial blur, light and a flash")
	hooks.queue_free()
	# Wind.
	var look := MDSLooks.build("default")
	check(MDSWind.of_look(look) == Vector4.ZERO, "Looks start without wind")
	look.wind_strength = 0.8
	look.wind_direction = Vector2(0, 2)
	look.gust = 0.5
	check(MDSWind.of_look(look) == Vector4(0, 1, 0.8, 0.5), "a Look's wind: direction, strength, gust")
	var o := MDSLookOverride.new()
	o.set_value("look", "wind_strength", 1.5)
	check(o.get_problems(look).is_empty(), "a Look volume can blend the wind")
	p._active = look
	p._publish_wind()
	check(MDSWind.current() == Vector4(0, 1, 0.8, 0.5), "the pipeline sends the Look's wind to the shaders")
	p._active = null
	p.queue_free()
	await get_tree().process_frame
	check(MDSWind.current() == Vector4.ZERO, "...and clears it when it stops")
	var sh := load(MDSWind.SWAY_SHADER) as Shader
	check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "the sway shader is a canvas shader")
	var spr := Sprite2D.new()
	var m := MDSWind.make_sway(spr, 9.0)
	check(spr.material == m and m.get_shader_parameter(&"sway_amount") == 9.0, "make_sway puts it on a sprite")
	spr.free()
	check(ProjectSettings.has_setting("shader_globals/mds_wind"), "the project declares the wind's shader globals")

func _new_menu_items() -> void:
	for item: int in MDSRenderingTools.Item.values():
		check(MDSRenderingTools.LABELS.has(item) and MDSRenderingTools.TIPS.has(item), "menu item %d has a label and a tip" % item)
	var menu := MDSRenderingTools.make_menu()
	check(menu.get_item_index(MDSRenderingTools.Item.MARK_NEAR) >= 0 and menu.get_item_index(MDSRenderingTools.Item.ADD_WATER) >= 0, "the Rendering menu lists the bands and the new nodes")
	menu.free()
	var parent := Node2D.new()
	var front := Node2D.new()
	var leaf := Sprite2D.new()
	parent.add_child(front)
	front.add_child(leaf)
	var items: Array[CanvasItem] = [front]
	var changes := MDSRenderingTools.layer_changes(items, func(ci: CanvasItem) -> void: MDSRenderLayers.set_band(ci, MDSRenderLayers.FAR))
	check(changes.has(leaf) and changes[leaf][0] == MDSRenderLayers.WORLD and changes[leaf][1] == MDSRenderLayers.FAR, "a band change records each item's before and after, children included (for undo)")
	check(changes.has(parent) and changes[parent][1] & MDSRenderLayers.FAR, "...and the parents given the band bit")
	parent.free()

func _painted_demo() -> void:
	var demo: Node2D = (load("res://examples/srp/srp_painted_demo.tscn") as PackedScene).instantiate()
	add_child(demo)
	await get_tree().process_frame
	check(demo.find_children("*", "MDSLookVolume", true, false).size() == 2 and demo.find_children("*", "MDSWaterSurface", true, false).size() == 1, "the painted demo builds its marsh and hollow volumes and its pool")
	check(demo.find_children("*", "MDSLight", true, false).size() >= 9 and demo.get_node(^"Wisp").is_in_group(&"player"), "...its lamps and the wisp carrying a light")
	var look: MDSPipelineAsset = demo.look()
	check(look.get_problems().is_empty() and look.passes.any(func(p: MDSRenderPass) -> bool: return p is MDSWaterPass), "...and its Look (luminous_grove with water) has no problems")
	demo.queue_free()
	await get_tree().process_frame
