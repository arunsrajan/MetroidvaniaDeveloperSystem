extends Node
## Pictures and numbers of MDS 2.5D's rooms in the 3.7.0 project of tests/fixtures/mds25d_3_7_0, each
## compared with its golden picture, made with the released 3.7.0: a project made then must look the
## same now. Needs Vulkan, as run_gpu does:
## [codeblock]
## xvfb-run godot --path . --rendering-driver vulkan --resolution 640x360 --fixed-fps 60 res://tests/gpu/mds25d_rooms.tscn
## [/codeblock]
## After "--": [code]--out=dir[/code] writes the pictures there instead and compares nothing, and a
## word keeps only the cases whose name contains it. Exits with 1 when a picture differs.

const FIXTURE := "res://tests/fixtures/mds25d_3_7_0/"
const GOLDEN := FIXTURE + "golden/"
const OUT := "res://tests/gpu/out/"
const RunGpu := preload("res://tests/gpu/run_gpu.gd")
## [name, game scene, room, the gate the player stands at ("" the room's start), kit: a preset, "none",
## or "" for the game's own]
const CASES := [
	["hall_none", "game", "Hall", "", "none"],
	["hall_sandstone", "game", "Hall", "", "sandstone"],
	["hall_castle", "game", "Hall", "", "castle"],
	["hall_temple", "game", "Hall", "", "temple"],
	["hall_custom_kit", "game", "Hall", "", ""],
	["hall_scripted_kit", "game_scripted", "Hall", "", ""],
	["gallery_custom_kit", "game", "Gallery", "right1", ""],
	["vault_own_scene", "game", "Vault", "left1", ""],
]
## Frames before the picture is taken: the camera has settled and the shaders are made.
const FRAMES := 30
## The build time is the middle one of this many builds.
const BUILDS := 11

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	var filter := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		else:
			filter = a
	if not RenderingServer.get_rendering_device():
		printerr("mds25d_rooms: no RenderingDevice (run with --rendering-driver vulkan, not headless)")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(OUT if out.is_empty() else out)
	var failed: PackedStringArray = []
	for c: Array in CASES:
		if not filter.is_empty() and not String(c[0]).contains(filter):
			continue
		var img := await _picture(c)
		if not out.is_empty():
			img.save_png(out.path_join(c[0] + ".png"))
			continue
		var golden := Image.load_from_file(ProjectSettings.globalize_path(GOLDEN + c[0] + ".png"))
		var result: Dictionary = RunGpu.compare(img, golden) if golden else {"ok": false, "why": "no golden"}
		if result.ok:
			print("  ok   %s (%.3f%% differ)" % [c[0], result.share * 100.0])
			continue
		printerr("  FAIL: %s: %s" % [c[0], result.why])
		failed.append(c[0])
		img.save_png(OUT + c[0] + ".png")
	print("mds25d_rooms: %d failed%s" % [failed.size(), (": " + ", ".join(failed)) if not failed.is_empty() else ""])
	get_tree().quit(1 if not failed.is_empty() else 0)

## Runs case [param c]'s game, prints what its room costs and returns its picture.
func _picture(c: Array) -> Image:
	var game: MDSWorldGame = (load(FIXTURE + c[1] + ".tscn") as PackedScene).instantiate()
	var view: MDS25DView = game.get_node(^"View25D")
	if c[4] == "none":
		view.room_style = MDS25DRoomStyle.new()
	elif c[4] != "":
		view.room_style = MDS25DRoomStyle.new()
		view.room_style.kit = MDS25DRoomKit.preset(c[4])
	add_child(game)
	await game.room_loaded
	if game.current_room != c[2]:
		game.load_room(c[2], c[3])
		await game.room_loaded
	# The figure's idle pose moves with time, and the pictures are of the rooms.
	game.player.visible = false
	var figure := game.player.get_node_or_null(^"Model25D")
	if figure:
		figure.queue_free()
	view.auto_models = PackedStringArray()
	for i in FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var built: Node3D = view.rooms[c[2]]
	var draws := RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var shadow_draws := RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var times: Array[float] = []
	for i in BUILDS:
		var t := Time.get_ticks_usec()
		var again := view.build_room(c[2], game.room_node)
		times.append((Time.get_ticks_usec() - t) / 1000.0)
		again.free()
	times.sort()
	print("  room %s: %d nodes, %d draw calls (+%d shadow), built in %.1f ms" % [c[0], built.find_children("*", "", true, false).size() + 1, draws, shadow_draws, times[BUILDS / 2]])
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return img
