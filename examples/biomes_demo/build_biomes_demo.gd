@tool
extends SceneTree
## Generates the biomes demo, a small world in 3D with two of MDS 2.5D's starter biomes:
##   examples/biomes_demo/biomes_demo.mdsworld.json
##   examples/biomes_demo/rooms/*.tscn
##   examples/biomes_demo/biomes/*.tres
##   examples/biomes_demo/game.tscn
##
## Two rooms of the Green Wood (Forest), then two of the Hollow (Cave), in a row. The rooms are plain
## 2D blockouts: rectangles of ground and one-way ledges. All of the 3D is from each area's biome,
## given as the 2.5D dock's gallery gives it ([MDS25DBiomePlaces]).
##
##   godot --headless --path . --script res://examples/biomes_demo/build_biomes_demo.gd

const DEMO_DIR := "res://examples/biomes_demo"
const ROOMS_DIR := DEMO_DIR + "/rooms"
const WORLD_PATH := DEMO_DIR + "/biomes_demo.mdsworld.json"
const GAME_PATH := DEMO_DIR + "/game.tscn"
const SIZE := Vector2(1920, 768)
## The floor at a room's doors (y, px).
const FLOOR := 576.0
const WOOD := "Green Wood"
const HOLLOW := "Hollow"
## Each room: its area, its ground and its ledges, in its scene's coordinates. A jump is about 90 px.
const ROOMS := {
	"Wood_Clearing": {"area": WOOD,
		"rock": [Rect2(0, 576, 1920, 192), Rect2(0, 0, 64, 576), Rect2(1240, 496, 360, 80)],
		"ledges": [Rect2(420, 496, 240, 24), Rect2(720, 416, 280, 24)]},
	"Wood_Hill": {"area": WOOD,
		"rock": [Rect2(0, 576, 1920, 192), Rect2(520, 496, 900, 80), Rect2(760, 416, 420, 80)],
		"ledges": [Rect2(280, 416, 200, 24), Rect2(1240, 336, 260, 24)]},
	"Hollow_Mouth": {"area": HOLLOW,
		"rock": [Rect2(0, 576, 1920, 192), Rect2(0, 0, 1920, 128), Rect2(0, 128, 64, 256), Rect2(860, 496, 260, 80), Rect2(1300, 128, 300, 120)],
		"ledges": [Rect2(420, 496, 260, 24), Rect2(1240, 416, 260, 24)]},
	"Hollow_Deep": {"area": HOLLOW,
		"rock": [Rect2(0, 576, 1920, 192), Rect2(0, 0, 1920, 96), Rect2(1856, 96, 64, 480), Rect2(1300, 416, 556, 160), Rect2(1120, 496, 180, 80)],
		"ledges": [Rect2(360, 496, 240, 24), Rect2(660, 416, 260, 24)]},
}

func _init() -> void:
	build_all()
	quit(0)

static func build_all() -> MDSWorld:
	DirAccess.make_dir_recursive_absolute(ROOMS_DIR)
	var w := MDSWorld.new()
	w.path = WORLD_PATH
	w.data.name = "Biomes Demo"
	w.data.areas[WOOD] = {"title": "The Green Wood", "color": "#5f8a3c"}
	w.data.areas[HOLLOW] = {"title": "The Hollow", "color": "#565464"}
	var x := 0.0
	var before := ""
	for id: String in ROOMS:
		w.add_room(id, Rect2(x, 0, SIZE.x, SIZE.y), 0, ROOMS[id].area)
		if not before.is_empty():
			w.get_gates(before)["right1"] = {"pos": [SIZE.x, FLOOR - 64], "side": "right"}
			w.get_gates(id)["left1"] = {"pos": [0, FLOOR - 64], "side": "left"}
			w.connect_gates(before, "right1", id, "left1")
		before = id
		x += SIZE.x
	w.data.start_room = "Wood_Clearing"
	for id: String in ROOMS:
		_build_room(w, id)
	_give(w, WOOD, "forest")
	_give(w, HOLLOW, "cave")
	MDS25DBiomePlaces.put_play_3d(w, true)
	var err := MDSWorldSceneTools.create_game_scene(w, GAME_PATH, true)
	if err != OK:
		push_error("Failed to create the game scene: %d" % err)
	_add_view()
	w.set_setting("play_scene", GAME_PATH)
	MDSMcpHost.write_world_file(w)
	print("Biomes demo built at %s" % DEMO_DIR)
	return w

## A view of its own, so the demo is in 3D where the MDS 2.5D add-on isn't enabled too.
static func _add_view() -> void:
	var game := MDSWorldSceneTools.load_fresh(GAME_PATH).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	var view := MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	view.owner = game
	var packed := PackedScene.new()
	packed.pack(game)
	game.free()
	ResourceSaver.save(packed, GAME_PATH)

static func _give(w: MDSWorld, area: String, biome: String) -> void:
	# Over the file there is, so building again makes no second one.
	var path := "%s/biomes/biomes_demo_area_%s.tres" % [DEMO_DIR, area.to_snake_case()]
	if FileAccess.file_exists(path):
		w.set_area_value(area, MDS25DView.ROOM_STYLE_KEY, path)
	MDS25DBiomePlaces.give(w, MDS25DBiomePlaces.area(area), MDS25DBiome.make(biome))

static func _build_room(w: MDSWorld, id: String) -> void:
	var path := "%s/%s.tscn" % [ROOMS_DIR, id.to_lower()]
	var err := MDSWorldSceneTools.create_scene_for_room(w, id, path)
	if err != OK:
		push_error("%s: %s" % [id, error_string(err)])
		return
	var root := MDSWorldSceneTools.load_fresh(path).instantiate()
	var ground := Node2D.new()
	ground.name = "Freeform"
	root.add_child(ground)
	var style := MDSFreeformStyle.new()
	var n := 0
	for r: Rect2 in ROOMS[id].rock + ROOMS[id].ledges:
		n += 1
		var f := MDSFreeform.new()
		f.name = "Ground%d" % n
		f.style = style
		f.smooth = false
		f.points = MDSGeometry.rect_polygon(r)
		if r.size.y < 30.0:
			f.set_collision_override(MDSFreeformStyle.Role.PLATFORM, true)
		ground.add_child(f)
	match id:
		"Wood_Clearing", "Hollow_Mouth":
			var bench := MDSBench.new()
			bench.name = "Bench"
			bench.position = Vector2(240, FLOOR)
			root.add_child(bench)
		"Wood_Hill", "Hollow_Deep":
			var walker: Node2D = (load("res://addons/MetroidvaniaDeveloperSystem/gameplay/enemies/templates/mds_walker.tscn") as PackedScene).instantiate()
			walker.name = "Walker"
			walker.position = Vector2(1000, 380) if id == "Wood_Hill" else Vector2(700, 540)
			root.add_child(walker)
	for c in root.find_children("*", "", true, false):
		if not c.owner:
			c.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	root.free()
	ResourceSaver.save(packed, path)
