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
	return out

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
