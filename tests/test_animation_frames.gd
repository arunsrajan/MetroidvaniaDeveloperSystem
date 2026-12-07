extends "res://tests/test_case.gd"
## Animations made of frames picked one by one (from several sheets and pictures, each with its own
## length and offset), the order they play in, pictures of single frames, and Aseprite's exports.

const WORK := TMP + "/animation_frames"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(WORK)
	_frames()
	_directions()
	_document()
	_sequence()
	_aseprite_parse()
	_aseprite_import()
	await _dialog()

func _texture(size := Vector2i(128, 64)) -> Texture2D:
	return ImageTexture.create_from_image(Image.create(size.x, size.y, false, Image.FORMAT_RGBA8))

func _enemy_doc() -> MDSCharacterAnimationDocument:
	var doc := MDSCharacterAnimationDocument.new()
	doc.open(MDSMoveEnemy.new())
	return doc

# --- Data -----------------------------------------------------------------------------------------

func _frames() -> void:
	var a := MDSSpriteSheet.make(_texture(), Vector2i(32, 32))
	var b := MDSSpriteSheet.make(_texture(Vector2i(64, 16)), Vector2i(16, 16))
	var picture := _texture(Vector2i(20, 30))
	var f := MDSAnimationFrame.of_sheet(a, 5)
	check(f.is_valid() and f.get_region() == Rect2i(32, 32, 32, 32), "a frame is a cell of a sheet (%s)" % f.get_region())
	check(not MDSAnimationFrame.of_sheet(a, 99).is_valid() and not MDSAnimationFrame.of_sheet(a, -1).is_valid(), "a cell that isn't there is no frame")
	var p := MDSAnimationFrame.of_texture(picture)
	check(p.is_valid() and p.get_region() == Rect2i(0, 0, 20, 30), "or a whole picture")
	var part := MDSAnimationFrame.of_texture(picture, Rect2i(2, 4, 10, 10))
	check(part.make_texture().get_size() == Vector2(10, 10), "or part of one")
	part.trim = Rect2i(3, 1, 6, 4)
	var t := part.make_texture() as AtlasTexture
	check(t.get_size() == Vector2(16, 14) and t.margin.position == Vector2(3, 1), "a trimmed frame keeps its whole size and its place in it (%s)" % t.get_size())
	var moved := MDSAnimationFrame.of_texture(picture)
	moved.offset = Vector2i(4, -3)
	var m := moved.make_texture() as AtlasTexture
	# Centred on its texture, the picture's middle moves by the offset.
	var middle := m.margin.position + Vector2(10, 15) - m.get_size() * 0.5
	check(middle == Vector2(4, -3), "an offset moves the frame alone (%s)" % middle)

	var clip := MDSAnimationClip.new()
	clip.key = &"idle"
	var long := MDSAnimationFrame.of_sheet(b, 2, 3.0)
	clip.custom_frames = [MDSAnimationFrame.of_sheet(a, 0), long, MDSAnimationFrame.of_texture(picture)] as Array[MDSAnimationFrame]
	clip.fps = 10.0
	var anims := MDSCharacterAnimations.new()
	anims.clips = [clip]
	var sf := anims.get_frames()
	check(sf.get_frame_count(&"idle") == 3, "frames of two sheets and a picture make one animation")
	check(is_equal_approx(sf.get_frame_duration(&"idle", 1), 3.0) and is_equal_approx(anims.get_length(&"idle"), 0.5), "a frame shows for its own length (%.2f s)" % anims.get_length(&"idle"))
	long.duration = 1.0
	check(is_equal_approx(anims.get_length(&"idle"), 0.3), "a change of a frame is seen")
	b.cell = Vector2i(8, 8)
	check(anims.get_frames().get_frame_texture(&"idle", 1).get_size() == Vector2(8, 8), "and a change of its sheet")
	clip.sheet = a
	clip.frames = PackedInt32Array([0])
	check(anims.get_frames().get_frame_count(&"idle") == 3, "frames picked one by one come before the sheet's")
	var stored := clip.frame_list()
	clip.custom_frames = [] as Array[MDSAnimationFrame]
	check(anims.get_frames().get_frame_count(&"idle") == 1 and clip.frame_list().size() == 1 and clip.frame_list()[0].index == 0, "without them it is the sheet's cells")
	check(stored.size() == 3, "the frames are a copy")
	var path := WORK + "/frames.tres"
	clip.custom_frames = [MDSAnimationFrame.of_sheet(a, 1, 2.0), MDSAnimationFrame.of_sheet(a, 2)] as Array[MDSAnimationFrame]
	a.texture = load("res://asset_packs/mossgrove/characters/player.png")
	anims.sheets = [a]
	check(ResourceSaver.save(anims, path) == OK, "it saves")
	var back := load_fresh(path) as MDSCharacterAnimations
	check(back.get_frames().get_frame_count(&"idle") == 2 and is_equal_approx(back.get_frames().get_frame_duration(&"idle", 0), 2.0), "and loads with its frames")
	back.clips[0].custom_frames[1].duration = 4.0
	check(is_equal_approx(back.get_frames().get_frame_duration(&"idle", 1), 4.0), "a loaded frame still tells of its changes")

func _directions() -> void:
	var items := [1, 2, 3, 4]
	check(MDSAnimationClip.order(items, MDSAnimationClip.Direction.FORWARD) == [1, 2, 3, 4], "forward")
	check(MDSAnimationClip.order(items, MDSAnimationClip.Direction.REVERSE) == [4, 3, 2, 1], "reverse")
	check(MDSAnimationClip.order(items, MDSAnimationClip.Direction.PING_PONG) == [1, 2, 3, 4, 3, 2], "ping-pong goes back without showing the ends twice")
	check(MDSAnimationClip.order([1, 2], MDSAnimationClip.Direction.PING_PONG) == [1, 2], "two frames ping-pong as they are")
	var s := MDSSpriteSheet.make(_texture(), Vector2i(32, 32))
	var c := MDSAnimationClip.make(&"idle", s, PackedInt32Array([0, 1, 2]))
	c.direction = MDSAnimationClip.Direction.PING_PONG
	var a := MDSCharacterAnimations.new()
	a.clips = [c]
	check(a.get_frames().get_frame_count(&"idle") == 4, "a sheet's cells ping-pong too")

# --- Edits ----------------------------------------------------------------------------------------

func _document() -> void:
	var doc := _enemy_doc()
	var s1 := doc.add_sheet(_texture(), Vector2i(32, 32))
	var s2 := doc.add_sheet(_texture(Vector2i(64, 32)), Vector2i(32, 32))
	doc.set_frames(&"idle", s1, PackedInt32Array([0, 1]))
	check(doc.add_sheet_frames(&"idle", s2, PackedInt32Array([1])), "frames of another sheet are added")
	var c := doc.animations().get_clip(&"idle")
	check(c.is_custom() and c.custom_frames.size() == 3 and c.custom_frames[2].sheet == s2, "the clip's frames are then picked one by one")
	doc.undo.undo()
	check(not c.is_custom() and c.frames.size() == 2, "undo makes them the sheet's cells again")
	doc.undo.redo()
	check(doc.move_frame(&"idle", 2, -2) and c.custom_frames[0].sheet == s2, "a frame moves")
	check(not doc.move_frame(&"idle", 0, -1), "not past the first")
	check(doc.duplicate_frame(&"idle", 0) and c.custom_frames.size() == 4 and c.custom_frames[1].sheet == s2 and c.custom_frames[0] != c.custom_frames[1], "a frame is shown twice, as a frame of its own")
	check(doc.remove_frame(&"idle", 1) and c.custom_frames.size() == 3, "a frame goes")
	var first := c.custom_frames[0]
	check(doc.reverse_frames(&"idle") and c.custom_frames[2] == first, "the frames turn round")
	check(doc.set_frame_value(&"idle", 0, &"duration", 2.5) and is_equal_approx(c.custom_frames[0].duration, 2.5), "a frame's length is set")
	doc.undo.undo()
	check(is_equal_approx(c.custom_frames[0].duration, 1.0), "and undone")
	check(doc.set_frame_value(&"idle", 1, &"offset", Vector2i(2, 0)) and c.custom_frames[1].offset == Vector2i(2, 0), "a frame's offset is set")
	check(doc.set_all_frames(&"idle", &"duration", 2.0) and c.custom_frames.all(func(f: MDSAnimationFrame) -> bool: return is_equal_approx(f.duration, 2.0)), "every frame's length at once")

	doc.set_frames(&"walk", s1, PackedInt32Array([4, 5]))
	var w := doc.animations().get_clip(&"walk")
	check(doc.set_frame_value(&"walk", 1, &"duration", 3.0) and w.is_custom() and is_equal_approx(w.custom_frames[1].duration, 3.0), "a length makes a sheet's cells frames of their own")
	doc.set_frame_value(&"walk", 1, &"duration", 1.0)
	check(doc.simplify_frames(&"walk") and not w.is_custom() and w.frames == PackedInt32Array([4, 5]) and w.sheet == s1, "plain cells of one sheet become the sheet's again")
	check(doc.set_frames(&"idle", s1, PackedInt32Array([3])) and not c.is_custom() and c.frames == PackedInt32Array([3]), "picking a sheet's cells replaces frames picked one by one")
	var pic: Array[Texture2D] = [_texture(Vector2i(10, 10)), _texture(Vector2i(12, 12))]
	check(doc.add_image_frames(&"jump", pic) and doc.animations().get_clip(&"jump").custom_frames.size() == 2, "pictures become frames, a new clip when there was none")
	doc.add_sheet_frames(&"run", s1, PackedInt32Array([0]))
	doc.add_sheet_frames(&"run", s2, PackedInt32Array([0]))
	check(doc.remove_sheet(s2) and doc.animations().get_clip(&"run").custom_frames.size() == 1, "removing a sheet takes its frames out of clips of several sheets")
	doc.add_sheet_frames(&"fall", s1, PackedInt32Array([0]))
	check(doc.remove_sheet(s1) and doc.animations().get_clip(&"fall") == null and doc.animations().get_clip(&"run") == null, "a clip left without frames goes")
	check(doc.animations().get_clip(&"jump") != null, "a clip of pictures stays")
	doc.undo.undo()
	check(doc.animations().get_clip(&"run") != null, "undo brings them back")
	doc.target.free()

func _sequence() -> void:
	var paths := PackedStringArray(["a/run_10.png", "a/run_2.png", "a/run-1.png", "a/Jump 3.png", "a/jump01.png", "a/hero.png"])
	var g := MDSCharacterAnimationDocument.group_sequence(paths)
	check(g.keys().size() == 3 and g.has("run") and g.has("jump") and g.has("hero"), "pictures are grouped by name (%s)" % [g.keys()])
	check(g["run"] == ["a/run-1.png", "a/run_2.png", "a/run_10.png"], "in number order, not letter order (%s)" % [g["run"]])
	check(g["jump"] == ["a/jump01.png", "a/Jump 3.png"], "whatever comes between name and number (%s)" % [g["jump"]])
	var files := PackedStringArray()
	for n in ["enemy_walk_1", "enemy_walk_2", "enemy_hurt_1", "glow_1", "glow_2"]:
		var p := WORK + "/%s.png" % n
		Image.create(8, 8, false, Image.FORMAT_RGBA8).save_png(p)
		files.append(p)
	var doc := _enemy_doc()
	check(doc.import_sequence(files, &"idle") == 3, "each group makes an animation")
	var a := doc.animations()
	check(a.get_clip(&"walk").custom_frames.size() == 2 and a.get_clip(&"hurt").custom_frames.size() == 1, "for the state its name says")
	check(a.get_clip(&"glow") != null, "a name that says none is an animation of that name")
	var doc2 := _enemy_doc()
	check(doc2.import_sequence(PackedStringArray([files[3], files[4]]), &"strike") == 1 and doc2.animations().get_clip(&"strike").custom_frames.size() == 2, "the only group goes to the row picked")
	doc.target.free()
	doc2.target.free()

# --- Aseprite -------------------------------------------------------------------------------------

## A 64x32 picture of eight 16x16 frames in two rows, and its export: tags idle (0-3, 100 ms, the
## third 200 ms), Attack (4-5, reverse, once), hover (6-7, ping-pong).
func _export(layout_hash: bool, trimmed := false) -> String:
	var name := "hero_%s%s" % ["hash" if layout_hash else "array", "_trim" if trimmed else ""]
	Image.create(64, 32, false, Image.FORMAT_RGBA8).save_png(WORK + "/%s.png" % name)
	var frames := []
	for i in 8:
		var f := {
			"filename": "hero %d.aseprite" % i,
			"frame": {"x": (i % 4) * 16, "y": (i / 4) * 16, "w": 16, "h": 16},
			"rotated": false, "trimmed": false,
			"spriteSourceSize": {"x": 0, "y": 0, "w": 16, "h": 16},
			"sourceSize": {"w": 16, "h": 16},
			"duration": 200 if i == 2 else 100,
		}
		if trimmed and i == 1:
			f["frame"] = {"x": 16, "y": 0, "w": 10, "h": 12}
			f["trimmed"] = true
			f["spriteSourceSize"] = {"x": 3, "y": 4, "w": 10, "h": 12}
		frames.append(f)
	var raw: Variant = frames
	if layout_hash:
		raw = {}
		for f: Dictionary in frames:
			raw[f["filename"]] = f
	var data := {"frames": raw, "meta": {"app": "https://www.aseprite.org/", "image": "%s.png" % name, "size": {"w": 64, "h": 32},
		"frameTags": [
			{"name": "idle", "from": 0, "to": 3, "direction": "forward"},
			{"name": "Attack", "from": 4, "to": 5, "direction": "reverse", "repeat": "1"},
			{"name": "hover", "from": 6, "to": 7, "direction": "pingpong"},
		]}}
	var path := WORK + "/%s.json" % name
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	return path

func _aseprite_parse() -> void:
	for layout_hash: bool in [true, false]:
		var d := MDSAsepriteImport.read(_export(layout_hash))
		check(not d.has("error") and (d["frames"] as Array).size() == 8, "an export is read, %s layout" % ("hash" if layout_hash else "array"))
		check(d["frames"][5]["region"] == Rect2i(16, 16, 16, 16) and d["frames"][2]["duration"] == 200, "with each frame's place and length")
		check((d["tags"] as Array).size() == 3 and d["tags"][1]["direction"] == "reverse" and d["tags"][1]["repeat"] == 1, "and its tags")
		check(str(d["image"]).ends_with(".png") and FileAccess.file_exists(d["image"]), "its picture is found beside it")
	check(MDSAsepriteImport.parse("{}").has("error") and MDSAsepriteImport.parse("not json").has("error"), "something else isn't read")
	var trimmed := MDSAsepriteImport.read(_export(false, true))
	check(trimmed["frames"][1]["trim"] == Rect2i(3, 4, 6, 4), "a trimmed frame keeps its place in the whole (%s)" % trimmed["frames"][1]["trim"])
	var keys: Array[StringName] = [&"idle", &"attack", &"strike", &"hover"]
	check(MDSAsepriteImport.key_of_tag("Attack", keys) == &"attack" and MDSAsepriteImport.key_of_tag("big strike", keys) == &"strike" and MDSAsepriteImport.key_of_tag("Spin", keys) == &"spin", "a tag's name says its row")
	var t := _texture(Vector2i(64, 32))
	var grid := MDSAsepriteImport.grid_of(t, MDSAsepriteImport.read(_export(true))["frames"])
	check(grid.has("sheet") and (grid["sheet"] as MDSSpriteSheet).cell == Vector2i(16, 16) and grid["indices"] == PackedInt32Array(range(8)), "frames on a grid make a spritesheet")
	check(MDSAsepriteImport.grid_of(t, trimmed["frames"]).is_empty(), "trimmed ones don't")
	check(MDSAsepriteImport.export_arguments("a.aseprite", "o.png", "o.json").has("--list-tags"), "Aseprite is asked for the tags")

func _aseprite_import() -> void:
	var doc := _enemy_doc()
	var json := _export(true)
	var r := doc.import_aseprite(json)
	check(not r.has("error") and r["clips"] == 3, "each tag becomes an animation (%s)" % [r])
	var a := doc.animations()
	var idle := a.get_clip(&"idle")
	check(idle and idle.custom_frames.size() == 4 and is_equal_approx(idle.fps, 10.0), "100 ms frames are 10 fps (%s)" % (idle.fps if idle else -1.0))
	check(is_equal_approx(idle.custom_frames[2].duration, 2.0), "a 200 ms frame shows twice as long")
	check(is_equal_approx(a.get_length(&"idle"), 0.5), "the animation is as long as in Aseprite (%.2f s)" % a.get_length(&"idle"))
	check(idle.loop and a.sheets.size() == 1 and idle.custom_frames[0].sheet == a.sheets[0], "it repeats, and its picture becomes a spritesheet")
	var attack := a.get_clip(&"attack")
	check(attack and not attack.loop and attack.custom_frames[0].index == 5, "a reverse tag that plays once")
	check(a.get_clip(&"hover").direction == MDSAnimationClip.Direction.PING_PONG, "a ping-pong tag")
	check(a.aseprite_files == PackedStringArray([json]) and idle.source.ends_with("#idle"), "it remembers where they came from")
	doc.set_frame_value(&"idle", 0, &"duration", 5.0)
	check(doc.reimport_aseprite() == 3 and is_equal_approx(doc.animations().get_clip(&"idle").custom_frames[0].duration, 1.0), "importing again takes the export's frames")
	check(doc.animations().sheets.size() == 1 and doc.animations().aseprite_files.size() == 1, "without a second sheet or file")
	doc.undo.undo()
	check(is_equal_approx(doc.animations().get_clip(&"idle").custom_frames[0].duration, 5.0), "undo brings the frames before back")
	var trimmed := _enemy_doc()
	trimmed.import_aseprite(_export(false, true))
	var tf := trimmed.animations().get_clip(&"idle").custom_frames
	check(trimmed.animations().sheets.is_empty() and tf[1].region == Rect2i(16, 0, 10, 12) and tf[1].trim == Rect2i(3, 4, 6, 4), "trimmed frames are parts of the picture, in their place")
	check(trimmed.animations().get_frames().get_frame_texture(&"idle", 1).get_size() == Vector2(16, 16), "as big as the others")
	var file := FileAccess.open(WORK + "/untagged.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"frames": [{"frame": {"x": 0, "y": 0, "w": 16, "h": 16}, "duration": 50}], "meta": {"image": "hero_hash.png"}}))
	file.close()
	var plain := _enemy_doc()
	r = plain.import_aseprite(WORK + "/untagged.json", &"strike")
	check(r.get("keys", []) == [&"strike"] and is_equal_approx(plain.animations().get_clip(&"strike").fps, 20.0), "without tags it is the row picked")
	check(plain.import_aseprite(WORK + "/none.json").has("error"), "a missing file says so")
	var copied := MDSAsepriteImport.copy_export(ProjectSettings.globalize_path(json), WORK)
	check(not copied.has("error") and copied["json"] != json and FileAccess.file_exists(copied["image"]), "an export is copied in beside, never over a file")
	check(MDSAsepriteImport.read(copied["json"])["image"] == copied["image"], "and points at its copied picture")
	for d in [doc, trimmed, plain]:
		d.target.free()

# --- The dialog -----------------------------------------------------------------------------------

func _dialog() -> void:
	var d := MDSCharacterAnimationDialog.new()
	add_child(d)
	var e := MDSMoveEnemy.new()
	d.doc.open(e)
	d.refresh()
	d.add_texture(_texture(), Vector2i(32, 32))
	d.select_key(&"idle")
	d.sheet_view.picked.emit(PackedInt32Array([0, 1]))
	check(d.frame_list.item_count == 2, "the frames are listed")
	d.append_box.button_pressed = true
	d.sheet_view.picked.emit(PackedInt32Array([6]))
	check(e.animations.get_clip(&"idle").custom_frames.size() == 3 and d.frame_list.item_count == 3, "with Add to the end the cells dragged over are added")
	d.append_box.button_pressed = false
	d.frame_list.select(2)
	d.frame_list.item_selected.emit(2)
	d.duration_box.value = 3.0
	check(is_equal_approx(e.animations.get_clip(&"idle").custom_frames[2].duration, 3.0), "the selected frame's length is set")
	d.frame_offset[0].value = 5.0
	check(e.animations.get_clip(&"idle").custom_frames[2].offset == Vector2i(5, 0), "and its offset")
	d._frame_action(&"left")
	check(e.animations.get_clip(&"idle").custom_frames[1].index == 6 and d.frame_list.get_selected_items() == PackedInt32Array([1]), "◀ moves it earlier and keeps it selected")
	d.sheet_view.picked.emit(PackedInt32Array([3]))
	var kept := e.animations.get_clip(&"idle").custom_frames
	check(kept.size() == 1 and kept[0].index == 3, "dragging again replaces the sheet's frames")
	d.direction_picker.select(2)
	d.direction_picker.item_selected.emit(2)
	check(e.animations.get_clip(&"idle").direction == MDSAnimationClip.Direction.PING_PONG, "the direction is set")
	d.sheet_view.picked.emit(PackedInt32Array([0, 1, 2]))
	await get_tree().process_frame
	d.step_preview(1)
	check(not d.preview.is_playing() and d.preview.frame == 1, "stepping pauses the preview on the next frame")
	d.step_preview(-2)
	check(d.preview.frame == 3, "and goes round (%d of 4, ping-pong)" % (d.preview.frame + 1))
	d.set_preview_playing(true)
	check(d.preview.is_playing(), "it plays again")
	await d.import_aseprite_file(_export(true), "")
	check(e.animations.get_clip(&"hover") != null and d.frame_list.item_count > 0, "an Aseprite export is imported from the dialog")
	d.queue_free()
	e.free()
