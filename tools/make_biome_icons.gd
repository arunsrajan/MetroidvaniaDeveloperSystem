extends Node
## Takes the pictures of MDS 2.5D's biome gallery (addons/MDS25D/icons/biomes): the same small room in
## each of [constant MDS25DBiome.NAMES]. Run it after a biome's look changes; needs Vulkan:
## [codeblock]
## godot --path . --rendering-driver vulkan --resolution 1040x580 res://tools/make_biome_icons.tscn
## [/codeblock]
## After "--": [code]--out=dir[/code] writes them there, at full size.

const DIR := "res://addons/MDS25D/icons/biomes"
const SIZE := Vector2i(208, 116)
const ROOM := Rect2(0, 0, 1280, 720)
## The room: [rect (px), one-way].
const GROUND := [[Rect2(0, 560, 1280, 160), false], [Rect2(1020, 400, 260, 160), false], [Rect2(0, 0, 1280, 60), false], [Rect2(300, 380, 340, 20), true]]

func _ready() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var room := Node2D.new()
	for g: Array in GROUND:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = (g[0] as Rect2).size
		cs.shape = shape
		cs.position = (g[0] as Rect2).get_center()
		cs.one_way_collision = g[1]
		body.add_child(cs)
		room.add_child(body)
	var env := WorldEnvironment.new()
	env.environment = MDS25DView.default_environment()
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(ROOM.get_center().x / 64.0, -ROOM.get_center().y / 64.0 + 0.6, 16.0)
	add_child(camera)
	DirAccess.make_dir_recursive_absolute(DIR if out.is_empty() else out)
	for name: String in MDS25DBiome.NAMES:
		var built := MDS25DRoomBuilder.build(room, MDS25DBiome.make(name), 64.0, ROOM)
		add_child(built)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if out.is_empty():
			img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		img.save_png((DIR if out.is_empty() else out).path_join(name + ".png"))
		built.free()
	room.free()
	get_tree().quit()
