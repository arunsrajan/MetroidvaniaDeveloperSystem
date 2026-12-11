extends "res://tests/mcp_test_case.gd"
## The MCP tools of MDS-SRP: Look values, lights, Look volumes, depth bands, the running game.

func _run() -> void:
	start_server()
	await _catalog()
	await _look_params()
	await _scene_tools()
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
	await ok("mds_srp_set_look_param", {"path": path, "pass": "look", "property": "ambient_level", "value": 0.3})
	await ok("mds_srp_set_look_param", {"path": path, "pass": "MDSAtmospherePass", "property": "fog_density", "value": 0.7})
	await ok("mds_srp_set_look_param", {"path": path, "pass": "MDSAtmospherePass", "property": "fog_color_low", "value": "#336699"})
	var look := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as MDSPipelineAsset
	var air: MDSAtmospherePass
	for p in look.passes:
		if p is MDSAtmospherePass:
			air = p
	check(is_equal_approx(look.ambient_level, 0.3) and air and is_equal_approx(air.fog_density, 0.7), "a Look's own values and its passes' are set and saved")
	check(air and air.fog_color_low.is_equal_approx(Color("#336699")), "colors too")
	await refused("mds_srp_set_look_param", {"path": path, "pass": "MDSWaterPass", "property": "reflection", "value": 1.0}, "not_found")
	await refused("mds_srp_set_look_param", {"path": path, "pass": "look", "property": "nope", "value": 1.0}, "bad_value")
	await refused("mds_srp_set_look_param", {"path": MDSLooks.path_of("default"), "pass": "look", "property": "ambient_level", "value": 0.5}, "read_only")

func _scene_tools() -> void:
	var path := WORK + "/s/room.tscn"
	await ok("mds_scene_create", {"path": path, "class": "Node2D"})
	var light: Dictionary = await ok("mds_srp_add_light", {"scene": path, "pos": {"x": 100, "y": 50}, "radius": 120, "color": "#ffcc88", "flicker": 0.4, "shadows": true})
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
