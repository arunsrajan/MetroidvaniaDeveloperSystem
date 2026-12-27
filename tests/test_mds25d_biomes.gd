extends "res://tests/test_case.gd"
## MDS 2.5D's biomes (MDS25DBiome), the 2.5D dock's gallery of them (MDS25DBiomePanel) and the plain
## words about a room (MDS25DRoomChecks):
## - six starter biomes from built-in shapes only; the simple controls and what each changes;
## - a click gives a room, an area or the world one, in a file of its own and in the world's file;
## - every step is undone and done again, files and all; your own files are never written;
## - a room built from a blockout in each biome; what the checks say.

const DIR := TMP + "/mds25d_biomes"
const WORLD := DIR + "/Tale.mdsworld.json"
const Key := MDS25DView.ROOM_STYLE_KEY

## Stands in for the editor's EditorUndoRedoManager.
class FakeUndo:
	var steps: Array = []
	var at := 0
	var _now := {}
	func create_action(n: String) -> void:
		_now = {"name": n}
	func add_do_method(o: Object, m: StringName, ...args: Array) -> void:
		_now.redo = Callable(o, m).bindv(args)
	func add_undo_method(o: Object, m: StringName, ...args: Array) -> void:
		_now.undo = Callable(o, m).bindv(args)
	func commit_action(execute := true) -> void:
		steps.resize(at)
		steps.append(_now)
		at += 1
		if execute:
			_now.redo.call()
	func undo() -> void:
		at -= 1
		steps[at].undo.call()
	func redo() -> void:
		steps[at].redo.call()
		at += 1

func _run() -> void:
	_clean()
	_biomes()
	_controls()
	_checks()
	await _start_scene()
	await _dock()
	_clean()

## Removes what this test wrote.
func _clean() -> void:
	for d: String in [DIR + "/biomes", DIR]:
		for f in DirAccess.get_files_at(d) if DirAccess.dir_exists_absolute(d) else PackedStringArray():
			DirAccess.remove_absolute(d.path_join(f))

static func _room(ground: Array) -> Node2D:
	var room := Node2D.new()
	room.name = "Room"
	for g: Array in ground:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = (g[0] as Rect2).size
		cs.shape = shape
		cs.position = (g[0] as Rect2).get_center()
		cs.one_way_collision = g[1]
		body.add_child(cs)
		room.add_child(body)
		body.owner = room
		cs.owner = room
	return room

const HALL := [[Rect2(0, 560, 1280, 160), false], [Rect2(0, 0, 1280, 60), false], [Rect2(300, 380, 340, 20), true]]

func _biomes() -> void:
	check(MDS25DBiome.make("nope") == null, "no such biome")
	check(MDS25DBiome.NAMES.slice(0, 3) == MDS25DRoomKit.PRESETS, "the three looks there were come first")
	var room := _room(HALL)
	for name: String in MDS25DBiome.NAMES:
		var style := MDS25DBiome.make(name)
		var kit := style.kit
		check(MDS25DBiome.TITLES.has(name) and MDS25DBiome.ABOUT.has(name) and ResourceLoader.exists(MDS25DBiomePanel.ICONS % name), "%s has a name, a line about it and a picture" % name)
		check(kit.separate_seeds, "...each step picks on its own, so a control changes one thing")
		check(not kit.rules.any(func(r: MDS25DRule) -> bool: return r is MDS25DScatterRule and (r as MDS25DScatterRule).pieces.any(func(p: MDS25DScatterPiece) -> bool: return p.scene != null or not MDS25DShapes.PROPS.has(p.prop))), "...built-in shapes only")
		var built := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(0, 0, 1280, 720))
		var n := int((built.get_node(^"Kit").get_meta(&"mds25d_kit") as Dictionary).get("scatter", 0))
		check((n > 0) == MDS25DBiome.has_pieces(style), "...built, with %d pieces" % n)
		check(built.find_children("*", "CollisionObject3D", true, false).is_empty(), "...nothing collides")
		built.free()
	room.free()
	var plain := MDS25DRoomKit.preset("castle")
	var castle := MDS25DBiome.make("castle").kit
	check(castle.stone_color == plain.stone_color and castle.haze == plain.haze and castle.rules.is_empty(), "the castle looks as its preset does")
	check(not plain.rough_stone and plain.ledge_blocks and is_equal_approx(plain.scatter_amount, 1.0), "a kit's new settings change nothing by themselves")

func _controls() -> void:
	var style := MDS25DBiome.make("forest")
	var room := _room(HALL)
	var count := func() -> int:
		var built := MDS25DRoomBuilder.build(room, style, 64.0, Rect2(0, 0, 1280, 720))
		var n := int((built.get_node(^"Kit").get_meta(&"mds25d_kit") as Dictionary).get("scatter", 0))
		built.free()
		return n
	var as_made: int = count.call()
	MDS25DBiome.set_density(style, 0.3)
	var few: int = count.call()
	MDS25DBiome.set_density(style, 0.0)
	check(few < as_made and few > 0 and count.call() == 0, "density: %d pieces, %d, then none" % [as_made, few])
	check(MDS25DBiome.ruins(style) == 0.0, "a forest has no ruins")
	MDS25DBiome.set_ruins(style, 8.0)
	check(style.kit.ruins and is_equal_approx(MDS25DBiome.ruins(style), 8.0), "...until some are asked for")
	MDS25DBiome.set_ruins(style, 0.0)
	check(not style.kit.ruins, "...0 takes them away")
	MDS25DBiome.set_haze(style, 2.0)
	check(is_equal_approx(style.kit.haze, 1.0), "haze goes up to 1")
	var ledge := style.kit.ledge_color
	var rock := style.kit.rock_color
	var green := MDS25DBiome.main_color(style)
	var leaf := (style.kit.rules[5] as MDS25DScatterRule).pieces[0].color
	MDS25DBiome.set_main_color(style, Color("#c08030"))
	check(style.kit.top_color == Color("#c08030") and style.kit.ledge_color != ledge and (style.kit.rules[5] as MDS25DScatterRule).pieces[0].color != leaf, "a forest's main color is its green: the grass and the leaves turn")
	check(style.kit.rock_color == rock, "...the earth stays")
	MDS25DBiome.set_main_color(style, Color.BLACK)
	MDS25DBiome.set_main_color(style, green)
	check(style.kit.ledge_color.is_equal_approx(ledge) and (style.kit.rules[5] as MDS25DScatterRule).pieces[0].color.is_equal_approx(leaf), "...and going back gives the same shades")
	var seed := style.kit.seed
	MDS25DBiome.shuffle(style)
	check(style.kit.seed != seed, "Shuffle changes the seed")
	var kin := MDS25DBiome.copy(style)
	kin.kit.haze = 0.0
	(kin.kit.rules[5] as MDS25DScatterRule).pieces[0].size = 9.0
	check(style.kit.haze == 1.0 and (style.kit.rules[5] as MDS25DScatterRule).pieces[0].size != 9.0, "a copy shares nothing with what it was made from")
	room.free()

func _checks() -> void:
	var kit := MDS25DRoomStyle.new()
	kit.kit = MDS25DRoomKit.preset("sandstone")
	var room := _room([[Rect2(0, 3000, 2000, 100), false], [Rect2(100, 400, 400, 20), true], [Rect2(700, 500, 400, 20), true], [Rect2(1300, 2800, 400, 20), true], [Rect2(1800, 2800, 60, 20), true]])
	var said := MDS25DRoomChecks.check(room, kit)
	check(said.has("This room has 2 platforms with no ground within 720 px below, so they have no pillars."), "platforms high up have no pillars, and it says why (%s)" % said)
	check(said.has("1 platform is too narrow for pillars."), "...nor has a narrow one")
	kit.kit.supports = false
	check(MDS25DRoomChecks.check(room, kit).is_empty(), "nothing to say of a kit without pillars")
	room.free()
	var bare := Node2D.new()
	check(MDS25DRoomChecks.check(bare, kit)[0].begins_with("This room has no ground yet"), "an empty room is told of")
	bare.free()
	var heavy := Node3D.new()
	var mi := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 256
	ball.rings = 160
	mi.mesh = ball
	heavy.add_child(mi)
	mi.owner = heavy
	var packed := PackedScene.new()
	packed.pack(heavy)
	heavy.free()
	DirAccess.make_dir_recursive_absolute(DIR)
	ResourceSaver.save(packed, DIR + "/boulder.tscn")
	kit.kit.arch_scene = load(DIR + "/boulder.tscn")
	room = _room(HALL)
	said = MDS25DRoomChecks.check(room, kit)
	check(said.size() == 1 and said[0].begins_with("The model boulder.tscn is too heavy: "), "a heavy model is named (%s)" % said)
	room.free()

## The autoload and a game that is in the tree before it, as the scene a project starts with is.
func _start_scene() -> void:
	for asked: bool in [false, true]:
		var game: MDSWorldGame = (load("res://tests/fixtures/mds25d_3_7_0/game.tscn") as PackedScene).instantiate()
		game.get_node(^"View25D").free()
		get_tree().root.add_child(game)
		await get_tree().process_frame
		var world := game.world.data.duplicate(true)
		game.world.set_setting(MDS25DView.SETTING, true)
		if asked:
			game.world.set_setting("view_25d_from_start", true)
		var auto: Node = load("res://addons/MDS25D/mds25d_runtime.gd").new()
		add_child(auto)
		await get_tree().process_frame
		await get_tree().process_frame
		check((game.get_node_or_null(^"View25D") != null) == asked, "the scene the project starts with %s" % ("is in 3D when the world asks for it" if asked else "stays as it was in a world with view_25d alone"))
		game.world.data = world
		auto.free()
		game.free()

func _on_disk() -> MDSWorld:
	return MDSWorld.load_world(WORLD)

func _dock() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var w := MDSWorld.new()
	w.path = WORLD
	w.data.areas["Dark Woods"] = {}
	for id: String in ["Glade", "Den"]:
		var root := _room(HALL)
		var p := PackedScene.new()
		p.pack(root)
		root.free()
		ResourceSaver.save(p, DIR + "/%s.tscn" % id.to_lower())
		w.add_room(id, Rect2(0 if id == "Glade" else 1280, 0, 1280, 720), 0, "Dark Woods")
		w.set_room_scene(id, DIR + "/%s.tscn" % id.to_lower())
	check(MDSMcpHost.write_world_file(w) == OK, "a world of two rooms in one area")
	var before := FileAccess.get_file_as_string(WORLD)
	var glade := (load(DIR + "/glade.tscn") as PackedScene).instantiate()
	add_child(glade)
	var dock := MDS25DPreview.new()
	add_child(dock)
	var panel := dock.biomes
	var undo := FakeUndo.new()
	panel.undo = undo
	check((panel._tiles["forest"] as Button).disabled and panel._said.text.begins_with("Open a room"), "with no room open it says what to do")
	dock.read_world(_on_disk())
	dock._room = glade
	dock.rebuild()
	check(not (panel._tiles["forest"] as Button).disabled and panel.place() == MDS25DBiomePlaces.area("Dark Woods"), "a room with no biome starts at its area")
	check((panel._tiles[""] as Button).button_pressed and not panel._simple.visible, "...with None picked and no controls")

	(panel._tiles["forest"] as Button).pressed.emit()
	var file := DIR + "/biomes/Tale_area_dark_woods.tres"
	check(_on_disk().get_areas()["Dark Woods"].get(Key) == file and FileAccess.file_exists(file), "one click gives the area a biome, saved in the world")
	dock.rebuild()
	check(dock.shown_pieces > 0 and MDS25DBiome.name_of(dock.shown_style) == "forest" and (panel._tiles["forest"] as Button).button_pressed and panel._simple.visible, "the dock shows it")
	check(panel.notes().has("The game still shows this world flat. Tick Play in 3D to change that."), "...and says the game is flat still")
	panel._play.button_pressed = true
	check(_on_disk().get_setting(MDS25DView.SETTING, false) == true and _on_disk().get_setting("view_25d_from_start", false) == true, "Play in 3D sets the world to 3D, however the game is started")
	panel._play.button_pressed = false
	check(not _on_disk().data.settings.has(MDS25DView.SETTING) and not _on_disk().data.settings.has("view_25d_from_start"), "...and back leaves nothing behind")

	(panel._sliders.haze as HSlider).value = 0.9
	check(is_equal_approx((load(file) as MDS25DRoomStyle).kit.haze, 0.9), "a slider changes the area's file")
	var seed := (load(file) as MDS25DRoomStyle).kit.seed
	panel._shuffle.pressed.emit()
	check((load(file) as MDS25DRoomStyle).kit.seed != seed, "Shuffle too")
	undo.undo()
	check((load(file) as MDS25DRoomStyle).kit.seed == seed and is_equal_approx((load(file) as MDS25DRoomStyle).kit.haze, 0.9), "Ctrl+Z takes back the shuffle alone")
	undo.undo()
	check(is_equal_approx((load(file) as MDS25DRoomStyle).kit.haze, 0.45), "...then the haze")
	undo.undo()
	undo.undo()
	undo.undo()
	check(not FileAccess.file_exists(file) and JSON.parse_string(FileAccess.get_file_as_string(WORLD)) == JSON.parse_string(before), "...and then all of it: no file, the world as it was")
	for i in 5:
		undo.redo()
	check(is_equal_approx((load(file) as MDS25DRoomStyle).kit.haze, 0.9) and (load(file) as MDS25DRoomStyle).kit.seed != seed and _on_disk().get_areas()["Dark Woods"].get(Key) == file, "and it is all done again")

	panel.set_scope("room")
	panel.set_control("density", 0.5)
	var own := str(_on_disk().get_room_value("Glade", Key, ""))
	check(own == DIR + "/biomes/Tale_room_glade.tres" and is_equal_approx((load(own) as MDS25DRoomStyle).kit.scatter_amount, 0.5) and is_equal_approx((load(file) as MDS25DRoomStyle).kit.scatter_amount, 1.0), "a control for this room alone makes it a biome of its own; its area's stays")
	panel.set_scope("area")
	check(panel.notes().has("This room shows its own biome, which wins over the one picked here."), "...and the area's says it isn't what shows here")
	panel.set_scope("room")
	panel.choose("")
	check(_on_disk().get_room_value("Glade", Key, null) == null and FileAccess.file_exists(own), "None takes the room's away and keeps its file")

	# A style of your own, with a kit in a file of its own.
	var mine := MDS25DRoomStyle.new()
	ResourceSaver.save(MDS25DRoomKit.preset("temple"), DIR + "/my_kit.tres")
	mine.kit = load(DIR + "/my_kit.tres")
	ResourceSaver.save(mine, DIR + "/mine.tres")
	var texts := [FileAccess.get_file_as_string(DIR + "/mine.tres"), FileAccess.get_file_as_string(DIR + "/my_kit.tres")]
	var now := _on_disk()
	now.set_room_value("Glade", Key, DIR + "/mine.tres")
	MDSMcpHost.write_world_file(now)
	panel.set_control("haze", 0.7)
	var made := str(_on_disk().get_room_value("Glade", Key, ""))
	check(made != DIR + "/mine.tres" and is_equal_approx((load(made) as MDS25DRoomStyle).kit.haze, 0.7), "a change to your own style goes to a copy (%s)" % made.get_file())
	check(texts == [FileAccess.get_file_as_string(DIR + "/mine.tres"), FileAccess.get_file_as_string(DIR + "/my_kit.tres")] and not is_equal_approx((load(DIR + "/my_kit.tres") as MDS25DRoomKit).haze, 0.7), "...your files stay as they are")
	check(_on_disk().get_areas()["Dark Woods"].get(Key) == file, "what was changed in the world's file meanwhile is kept")
	var f := FileAccess.open(made, FileAccess.READ_WRITE)
	f.seek_end()
	f.store_string("\n")
	f.close()
	undo.undo()
	check(FileAccess.file_exists(made) and panel._said.text.contains("was changed since") and str(_on_disk().get_room_value("Glade", Key, "")) == DIR + "/mine.tres", "a file changed by someone else since is left alone by Ctrl+Z")

	panel.set_scope("world")
	panel.choose("cave")
	check(str(_on_disk().get_setting(Key, "")) == DIR + "/biomes/Tale_world.tres", "the whole world can have one")
	dock.queue_free()
	glade.queue_free()
	await get_tree().process_frame
