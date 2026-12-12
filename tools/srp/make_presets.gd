extends SceneTree
## Writes every MDSLooks Look to rendering/presets/<id>.tres and every ready-made Look override to
## rendering/presets/overrides/<id>.tres.
##   godot --headless --path . --script res://tools/srp/make_presets.gd

func _initialize() -> void:
	var looks: Variant = load("res://addons/MetroidvaniaDeveloperSystem/rendering/core/mds_looks.gd")
	DirAccess.make_dir_recursive_absolute(looks.DIR)
	for id: String in looks.LOOKS:
		var a: Resource = looks.build(id)
		var p: String = looks.path_of(id)
		var err := ResourceSaver.save(a, p)
		print("%s: %s" % [p, error_string(err)])
	DirAccess.make_dir_recursive_absolute(looks.OVERRIDE_DIR)
	for id: String in looks.OVERRIDES:
		var o: Resource = looks.build_override(id)
		var p: String = looks.override_path_of(id)
		var err := ResourceSaver.save(o, p)
		print("%s: %s" % [p, error_string(err)])
	quit()
