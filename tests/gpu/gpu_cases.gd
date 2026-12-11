extends RefCounted
## The GPU test cases: {name, look (an id, a path or an MDSPipelineAsset), setup (optional:
## func(fixture, pipeline), may await), frames (optional), check (optional: func(fixture,
## pipeline) -> String, a problem or "", after the picture)}.

static func cases() -> Array:
	var out: Array = []
	# Every ready-made Look on the fixture: they must keep rendering exactly the same.
	for id: String in MDSLooks.LOOKS:
		out.append({"name": "look_" + id, "look": id})
	out.append({"name": "off", "look": "none"})
	# Debugging (phase 0): debug views and GPU timings.
	out.append({"name": "debug_layer_emissive", "look": "default", "setup": _view.bind("layer:emissive")})
	out.append({"name": "debug_luminance", "look": "default", "setup": _view.bind("luminance")})
	out.append({"name": "debug_after_pass_0", "look": "default", "setup": _view.bind("pass:0")})
	out.append({"name": "profiling", "look": "default", "frames": 12, "setup": _profile, "check": _check_stats})
	# Look volumes (phase 1): a volume at full weight looks exactly like the setting built in.
	var tinted := MDSLooks.build("default")
	(tinted.get_pass(MDSGradePass) as MDSGradePass).tint = Color(1.2, 0.8, 0.6)
	(tinted.get_pass(MDSGradePass) as MDSGradePass).saturation = 0.6
	out.append({"name": "volume_direct", "look": tinted})
	out.append({"name": "volume_full", "golden": "volume_direct", "look": "default", "setup": _volume.bind(1.0, false)})
	out.append({"name": "volume_global", "golden": "volume_direct", "look": "default", "setup": _volume.bind(1.0, true)})
	out.append({"name": "volume_half", "look": "default", "setup": _volume.bind(0.5, false)})
	out.append({"name": "volume_far_away", "golden": "look_default", "look": "default", "setup": _volume_away})
	out.append({"name": "override_lut_half", "look": "default", "setup": _lut_half})
	out.append({"name": "override_withered", "look": "default", "setup": _scripted.bind("withered")})
	return out

static func _tint() -> MDSLookOverride:
	return MDSLookOverride.new().set_value("MDSGradePass", "tint", Color(1.2, 0.8, 0.6)).set_value("MDSGradePass", "saturation", 0.6)

static func _volume(fixture: Node, _pipeline: MDSPipeline, w: float, global: bool) -> void:
	var v := MDSLookVolume.new()
	v.override = _tint()
	v.position = fixture.SIZE / 2.0
	v.size = Vector2(100, 100)
	v.weight = w
	v.global_volume = global
	fixture.add_child(v)

static func _volume_away(fixture: Node, _pipeline: MDSPipeline) -> void:
	var v := MDSLookVolume.new()
	v.override = _tint()
	v.position = Vector2(5000, 0)
	v.blend_distance = 500.0
	fixture.add_child(v)

static func _lut_half(_fixture: Node, pipeline: MDSPipeline) -> void:
	var o := MDSLookOverride.new().set_value("MDSGradePass", "lut", load(MDSLooks.LUT_DIR + "lut_sepia.png"))
	pipeline.set_override(&"lut", o, 0.5)

static func _scripted(_fixture: Node, pipeline: MDSPipeline, id: String) -> void:
	pipeline.set_override(&"scripted", MDSLooks.build_override(id), 1.0)

static func _view(_fixture: Node, pipeline: MDSPipeline, view: String) -> void:
	pipeline.debug_view = view

static func _profile(_fixture: Node, pipeline: MDSPipeline) -> void:
	pipeline.profiling = true

static func _check_stats(_fixture: Node, pipeline: MDSPipeline) -> String:
	var stats := pipeline.get_stats()
	if not stats.has("total"):
		return "no GPU timings with profiling on (%s)" % stats
	for i in pipeline.get_active_asset().passes.size():
		var found := false
		for k: String in stats:
			if k.begins_with("%d " % i):
				found = true
		if not found:
			return "no timing for pass %d (%s)" % [i, stats.keys()]
	if not MDSPipelineStats.text_of(pipeline).contains("total"):
		return "the overlay doesn't show the total"
	return ""
