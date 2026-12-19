extends "res://tests/test_case.gd"
## The World panel's Scene 3D room field (MDS 2.5D's scene_3d):
## - the key it writes is the one MDS25DView reads;
## - it shows with the 2.5D add-on on, or when the room already names a scene;
## - MDSUi.file_field: a path typed, picked in its file dialog or cleared, committed to the room.

func _run() -> void:
	check(MDSWorldPanel.ROOM_SCENE_3D == MDS25DView.ROOM_SCENE_KEY, "the field writes the room value MDS 2.5D reads")
	check(not MDSWorldPanel.shows_scene_3d("", false), "hidden with the 2.5D add-on off")
	check(MDSWorldPanel.shows_scene_3d("", true), "shown with it on")
	check(MDSWorldPanel.shows_scene_3d("res://rooms3d/hall.glb", false), "shown when the room already names a scene, so it can be cleared")
	check(not MDSWorldPanel.shows_scene_3d(""), "outside the editor it isn't shown by itself")
	var exts := ",".join(MDSWorldPanel.SCENE_3D_FILTERS)
	for ext in ["*.tscn", "*.glb", "*.gltf", "*.blend", "*.fbx"]:
		check(ext in exts, "the file dialog offers %s" % ext)

	var world := MDSWorld.new()
	world.path = TMP + "/scene_3d_field.mdsworld.json"
	var id := world.add_room("Hall_01", Rect2(0, 0, 640, 360))
	var commits: Array = []
	var grid := GridContainer.new()
	grid.columns = 2
	add_child(grid)
	var edit := MDSUi.file_field(grid, "Scene 3D", str(world.get_room_value(id, MDSWorldPanel.ROOM_SCENE_3D, "")), "built from collision", MDSWorldPanel.SCENE_3D_FILTERS, "Pick this room's 3D scene", func(t: String) -> void:
		commits.append(t)
		world.set_room_value(id, MDSWorldPanel.ROOM_SCENE_3D, t.strip_edges()))
	check(grid.get_child_count() == 2 and (grid.get_child(0) as Label).text == "Scene 3D", "a labelled row")
	var row := grid.get_child(1)
	check(row.get_child(0) == edit and row.get_child(1) is Button, "...a path field and a button that opens the file dialog")
	check(edit.placeholder_text == "built from collision", "empty, it says the room is built from collision")
	MDSUi.file_picked(edit, "res://rooms3d/hall.glb")
	check(world.get_room_value(id, "scene_3d", "") == "res://rooms3d/hall.glb", "a picked file names the room's 3D scene (%s)" % [world.get_room_value(id, "scene_3d", "")])
	edit.text = "  res://rooms3d/hall_b.tscn "
	edit.text_submitted.emit(edit.text)
	check(world.get_room_value(id, "scene_3d", "") == "res://rooms3d/hall_b.tscn", "a typed path too, trimmed")
	check(world.save() == OK, "the world saves")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(world.path))
	check(str(saved.rooms[id].get("scene_3d", "")) == "res://rooms3d/hall_b.tscn", "...with scene_3d on the room in the world file")
	edit.text = ""
	edit.text_submitted.emit("")
	check(not world.get_room(id).has("scene_3d"), "an empty field takes it off: the room is built from collision again")
	check(commits.size() == 3, "each change commits once (%d)" % commits.size())
	grid.queue_free()
