extends "res://tests/mcp_test_case.gd"
## The MCP tools of MDS-SRP: Look values, lights, Look volumes, depth bands, per-object glow and
## normal maps, quality, the running game.

func _run() -> void:
	start_server()
	await _catalog()
	await _look_params()
	await _scene_tools()
	await _glow_tools()
	await _normal_tools()
	await _look_groups()
	await _quality()
	await _gpu()
	await _running_game()
	end_server()

func _catalog() -> void:
	var c: Dictionary = await ok("mds_catalog", {"kind": "render_looks"})
	var looks: Array = c.items.filter(func(i: Dictionary) -> bool: return i.get("kind") == "look")
	var overrides: Array = c.items.filter(func(i: Dictionary) -> bool: return i.get("kind") == "override")
	check(looks.size() == MDSLooks.LOOKS.size() and overrides.size() == MDSLooks.OVERRIDES.size(), "the catalog lists the Looks and the overrides (%d, %d)" % [looks.size(), overrides.size()])

func _look_params() -> void:
	var path := WORK + "/looks/mine.tres"
	await ok("mds_resource_copy", {"from": MDSLooks.path_of("luminous_grove"), "path": path})
	await ok("mds_srp_set_look_param", {"path": path, "pass": "look", "set": {"ambient_level": 0.3}})
	await ok("mds_srp_set_look_param", {"path": path, "pass": "MDSAtmospherePass", "set": {"fog_density": 0.7}})
	await ok("mds_srp_set_look_param", {"path": path, "pass": "MDSAtmospherePass", "set": {"fog_color_low": "#336699"}})
	var look := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as MDSPipelineAsset
	var air: MDSAtmospherePass
	for p in look.passes:
		if p is MDSAtmospherePass:
			air = p
	check(is_equal_approx(look.ambient_level, 0.3) and air and is_equal_approx(air.fog_density, 0.7), "a Look's own values and its passes' are set and saved")
	check(air and air.fog_color_low.is_equal_approx(Color("#336699")), "colors too")
	await refused("mds_srp_set_look_param", {"path": path, "pass": "MDSWaterPass", "set": {"reflection": 1.0}}, "not_found")
	await refused("mds_srp_set_look_param", {"path": path, "pass": "look", "set": {"nope": 1.0}}, "bad_value")
	await refused("mds_srp_set_look_param", {"path": MDSLooks.path_of("default"), "pass": "look", "set": {"ambient_level": 0.5}}, "read_only")

func _scene_tools() -> void:
	var path := WORK + "/s/room.tscn"
	await ok("mds_scene_create", {"path": path, "class": "Node2D"})
	var light: Dictionary = await ok("mds_node_add", {"scene": path, "class": "MDSLight", "pos": {"x": 100, "y": 50}, "set": {"radius": 120, "color": "#ffcc88", "flicker": 0.4, "shadows": true}})
	await ok("mds_srp_add_volume", {"scene": path, "pos": {"x": 300, "y": 200}, "size": {"x": 400, "y": 300}, "override": "withered", "blend_distance": 64})
	await refused("mds_srp_add_volume", {"scene": path, "override": "nope"}, "not_found")
	await ok("mds_node_add", {"scene": path, "class": "Node2D", "name": "Front"})
	await ok("mds_node_add", {"scene": path, "class": "Sprite2D", "name": "Leaf", "parent": "Front"})
	await ok("mds_srp_assign_bands", {"scene": path, "node": "Front", "band": "near"})
	await refused("mds_srp_assign_bands", {"scene": path, "node": "Nobody", "band": "far"}, "node_not_found")
	var root := (load(path) as PackedScene).instantiate()
	var l := root.get_node(NodePath(light.node)) as MDSLight
	check(l and l.radius == 120.0 and l.shadows and is_equal_approx(l.flicker, 0.4) and l.position == Vector2(100, 50), "the light is in the scene, as asked")
	var v := root.get_node_or_null(^"LookVolume") as MDSLookVolume
	check(v and v.override and v.override.resource_path == MDSLooks.override_path_of("withered") and v.size == Vector2(400, 300), "the volume blends the ready-made override")
	var leaf := root.get_node(^"Front/Leaf") as CanvasItem
	check(leaf.visibility_layer & MDSRenderLayers.NEAR and not leaf.visibility_layer & MDSRenderLayers.WORLD, "the node and what is under it are in the near band")
	root.free()

func _running_game() -> void:
	await refused("mds_srp_debug_view", {"view": "luminance"}, "requires_editor")
	await refused("mds_srp_stats", {}, "requires_editor")

## A sheet saved as a texture file: its left half bright, its right half dark.
func _sheet_file(path: String) -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.2, 0.2, 1))
	img.fill_rect(Rect2i(0, 0, 4, 8), Color(1, 1, 1, 1))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	ResourceSaver.save(ImageTexture.create_from_image(img), path)

const OBJ_SCENE := WORK + "/g/room.tscn"

func _glow_tools() -> void:
	var path := OBJ_SCENE
	_sheet_file(WORK + "/art/hero.tres")
	_sheet_file(WORK + "/art/moth.tres")
	await ok("mds_scene_create", {"path": path, "class": "Node2D"})
	await ok("mds_node_add", {"scene": path, "class": "Sprite2D", "name": "Hero", "set": {"texture": WORK + "/art/hero.tres"}})
	await ok("mds_node_add", {"scene": path, "class": "Sprite2D", "name": "Moth", "set": {"texture": WORK + "/art/moth.tres"}})
	await ok("mds_node_add", {"scene": path, "class": "Node2D", "name": "Box"})
	var g: Dictionary = (await ok("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"profile": "player"}})).get("glow", {})
	check(g.get("added") == true and g.get("profile") == "player" and str(g.get("mask", "")).begins_with("none"), "a glow is added with the player preset, glowing its brightest pixels: %s" % g)
	var again: Dictionary = (await ok("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"tune": {"strength": 5.0, "color": "#ff8800"}}})).get("glow", {})
	check(again.get("added") == false and again.get("node") == g.get("node"), "asking again changes the same glow")
	await refused("mds_srp_object", {"scene": path, "node": "Box", "glow": {}}, "bad_arguments")
	await refused("mds_srp_object", {"scene": path, "node": "Nobody", "glow": {}}, "node_not_found")
	await refused("mds_srp_object", {"scene": path, "node": "Hero"}, "bad_arguments")
	await refused("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"colour": 1}}, "bad_arguments")
	await refused("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"profile": "nope"}}, "not_found")
	await refused("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"tune": {"nope": 1}}}, "bad_value")
	var root := (load(path) as PackedScene).instantiate()
	var glows := root.get_node(^"Hero").find_children("*", "MDSGlow", false, false)
	var glow: MDSGlow = glows[0] if glows.size() == 1 else null
	check(glow != null and glow.profile and is_equal_approx(glow.profile.strength, 5.0) and glow.profile.color.is_equal_approx(Color("#ff8800")) and is_equal_approx(glow.profile.aura, MDSGlowProfile.preset("player").aura), "one glow, the player preset tuned on its own copy")
	root.free()
	# A profile file, shared.
	await ok("mds_resource_create", {"path": WORK + "/glow/moth.tres", "class": "MDSGlowProfile", "set": {"pulse": 0.6, "self_lit": true}})
	await ok("mds_srp_object", {"scene": path, "node": "Moth", "glow": {"profile": WORK + "/glow/moth.tres"}})
	# Glow masks.
	var masks: Dictionary = (await ok("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"make_mask": 0.5}})).get("glow", {})
	check(masks.get("masks_written", []).size() == 1 and FileAccess.file_exists(WORK + "/art/hero_glow.png") and masks.get("mask") == WORK + "/art/hero_glow.png", "a mask is written beside the sheet and found: %s" % masks)
	var img := Image.load_from_file(ProjectSettings.globalize_path(WORK + "/art/hero_glow.png"))
	check(img and img.get_pixel(1, 1).a > 0.9 and img.get_pixel(6, 1).a < 0.01, "the mask keeps the bright half and clears the dark one")
	var kept: Dictionary = (await ok("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"make_mask": 0.9}})).get("glow", {})
	check(kept.get("masks_written", []).is_empty() and kept.get("masks_kept", []).size() == 1, "an existing mask is kept")
	await ok("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"mask": WORK + "/art/moth.tres"}})
	root = (load(path) as PackedScene).instantiate()
	var with_mask := root.get_node(^"Hero").find_children("*", "MDSGlow", false, false)[0] as MDSGlow
	var moth_glow := root.get_node(^"Moth").find_children("*", "MDSGlow", false, false)[0] as MDSGlow
	check(with_mask.mask and with_mask.mask.resource_path == WORK + "/art/moth.tres", "a mask can be set by hand")
	check(moth_glow.profile and moth_glow.profile.resource_path == WORK + "/glow/moth.tres", "a glow can use a profile file")
	root.free()
	await ok("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"mask": ""}})
	await refused("mds_srp_object", {"scene": path, "node": "Hero", "glow": {"mask": WORK + "/art/none.png"}}, "not_found")

func _normal_tools() -> void:
	var path := OBJ_SCENE
	var n: Dictionary = (await ok("mds_srp_object", {"scene": path, "node": "Hero", "normal": {"strength": 3.0, "bevel": 2}})).get("normal", {})
	check(n.get("added") == true and n.get("map") == "made from the art" and n.get("bevel") == 2, "a normal map is added, made from the art: %s" % n)
	var both: Dictionary = await ok("mds_srp_object", {"scene": path, "node": "Hero", "normal": {"detail": 0.8, "texture": WORK + "/art/moth.tres"}, "glow": {"profile": "boss"}})
	check(both.get("normal", {}).get("added") == false and both.normal.get("map") == WORK + "/art/moth.tres" and both.get("glow", {}).get("profile") == "boss", "glow and normal map change in one call")
	await refused("mds_srp_object", {"scene": path, "node": "Hero", "normal": {"bump": 1}}, "bad_arguments")
	var root := (load(path) as PackedScene).instantiate()
	var maps := root.get_node(^"Hero").find_children("*", "MDSNormalMap", false, false)
	var nm: MDSNormalMap = maps[0] if maps.size() == 1 else null
	check(nm and is_equal_approx(nm.strength, 3.0) and nm.bevel == 2 and is_equal_approx(nm.detail, 0.8) and nm.normal_texture, "the scene keeps one normal map with every value")
	root.free()

func _look_groups() -> void:
	var path := WORK + "/looks/groups.tres"
	await ok("mds_resource_copy", {"from": MDSLooks.path_of("luminous_grove"), "path": path})
	var r: Dictionary = await ok("mds_srp_look_groups", {"path": path, "glow": {"npc": "environment", "pickup": "", "moth": WORK + "/glow/moth.tres"}, "normal_add": ["npc"], "normal_remove": ["boss"]})
	var look := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as MDSPipelineAsset
	check(look.glow_by_group.has(&"npc") and look.glow_by_group.has(&"player") and not look.glow_by_group.has(&"pickup"), "glow groups are added and removed, the rest kept")
	check(look.glow_by_group.get(&"moth") and look.glow_by_group[&"moth"].resource_path == WORK + "/glow/moth.tres" and r.glow_by_group.get("moth") == WORK + "/glow/moth.tres", "a group can use a profile file")
	check("npc" in look.normal_groups and not "boss" in look.normal_groups and "player" in look.normal_groups and not r.has("hint"), "normal groups too")
	await refused("mds_srp_look_groups", {"path": path, "glow": {"x": "nope"}}, "not_found")
	await refused("mds_srp_look_groups", {"path": MDSLooks.path_of("luminous_grove"), "normal_add": ["x"]}, "read_only")
	var plain := WORK + "/looks/plain.tres"
	await ok("mds_resource_copy", {"from": MDSLooks.path_of("default"), "path": plain})
	var hinted: Dictionary = await ok("mds_srp_look_groups", {"path": plain, "normal_add": ["player"]})
	check(hinted.has("hint"), "a Look without normal mapping in its light pass says so")

func _quality() -> void:
	var path := WORK + "/looks/groups.tres"
	await ok("mds_srp_set_look_param", {"path": path, "pass": "look", "set": {"quality": "Ultra"}})
	var look := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as MDSPipelineAsset
	check(look.quality == MDSPipelineAsset.Quality.ULTRA, "a Look's own quality is set by name with mds_srp_set_look_param")
	await make_world()
	await ok("mds_srp_quality", {"world": WORLD, "quality": "auto"})
	check(str(MDSWorld.load_world(WORLD).get_setting("render_quality", "")) == "auto", "the world's render quality is set")
	await ok("mds_srp_quality", {"world": WORLD, "quality": "look"})
	check(str(MDSWorld.load_world(WORLD).get_setting("render_quality", "x")) == "", "...and back to the Look's")
	await refused("mds_srp_quality", {"world": WORLD, "quality": "low", "auto_target_fps": 30}, "bad_arguments")
	await refused("mds_srp_quality", {"world": WORLD}, "bad_arguments")
	var scene := WORK + "/g/game.tscn"
	await ok("mds_scene_create", {"path": scene, "class": "Node2D"})
	await refused("mds_srp_quality", {"scene": scene, "quality": "auto"}, "node_not_found")
	await ok("mds_node_add", {"scene": scene, "class": "MDSPipeline", "name": "Pipeline"})
	var q: Dictionary = await ok("mds_srp_quality", {"scene": scene, "quality": "auto", "auto_target_fps": 30})
	var root := (load(scene) as PackedScene).instantiate()
	var p := root.get_node(^"Pipeline") as MDSPipeline
	check(p and p.quality == MDSPipeline.QUALITY_AUTO and is_equal_approx(p.auto_target_fps, 30.0) and q.get("node") == "Pipeline" and q.get("quality") == "auto", "a scene's pipeline gets Auto and its frame rate")
	root.free()

func _gpu() -> void:
	var g: Dictionary = await ok("mds_srp_gpu")
	check(g.get("auto_by_card", {}).get("discrete") == "Ultra" and g.auto_by_card.get("software") == "Low", "the tier for each kind of card")
	check(g.get("lights_by_quality", {}).get("Low") == 64 and g.lights_by_quality.get("Ultra") == MDSLights.MAX, "the lights each quality draws")
	check(g.get("this_computer", {}).get("auto_starts_at") == "High" and g.has("game_hint"), "headless: no card, Auto starts at High, no game heard")
