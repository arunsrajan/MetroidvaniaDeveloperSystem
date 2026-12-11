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
	check(MDSLooks.LOOKS.size() == 7, "seven ready-made Looks (%d)" % MDSLooks.LOOKS.size())
	for id: String in MDSLooks.LOOKS:
		var a := MDSLooks.build(id)
		if not check(a != null, "%s builds" % id):
			continue
		check(a.get_problems().is_empty(), "%s has no problems (%s)" % [id, ", ".join(a.get_problems())])
		check(a.passes.back() is MDSGradePass, "%s ends with the grade" % id)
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
	var passes: Array[MDSRenderPass] = [MDSBlitPass.new(), MDSGradePass.new(), MDSBloomPass.new(), MDSDistortionPass.new(), MDSGodRayPass.new()]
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
	check(gp.size() == 12, "the grade sends 12 floats (%d)" % gp.size())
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
