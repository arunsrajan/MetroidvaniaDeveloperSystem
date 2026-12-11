extends Node2D
## MDS-SRP demo: a small glade drawn through an MDSPipeline. Run it (F6) and switch Looks with
## 1-9 (Tab turns the pipeline off and on). Everything is built in code from shapes, so it needs
## no art.
##
## Screen effects: H hurt, F flash, I impact, G grey (slow motion), L low-health heartbeat.
## Left and Right step through every Look, crossfading.
##
## For screenshots: godot --path . res://examples/srp/srp_demo.tscn -- --shot=<file.png> [--look=<id>]
## [--fx=hurt|flash|impact|grey|lowhp] [--fade=<id>] saves one picture after a second and quits
## (--fade: half way through a crossfade to that Look).

## The Look it starts with (a Look id or a .tres path).
@export var look := "default"

const SIZE := Vector2(1152, 648)

var pipeline: MDSPipeline
var camera: Camera2D
var hud: Label
var shock: MDSDistortionMask
var _ids: Array = []
var _t := 0.0
var _shot := ""
var _pulse_shot := false
var _fx_shot := ""
var _fade_shot := ""
var _look_i := 0
var _grey := false
var _low := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--look="):
			look = a.trim_prefix("--look=")
		elif a == "--pulse":
			_pulse_shot = true
		elif a.begins_with("--fx="):
			_fx_shot = a.trim_prefix("--fx=")
		elif a.begins_with("--fade="):
			_fade_shot = a.trim_prefix("--fade=")
	_ids = MDSLooks.LOOKS.keys()
	_look_i = maxi(_ids.find(look), 0)
	_build_world()
	camera = Camera2D.new()
	camera.position = SIZE / 2.0
	add_child(camera)
	camera.make_current()
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override(&"font_size", 18)
	ui.add_child(hud)
	pipeline = MDSPipeline.new()
	pipeline.name = "Pipeline"
	pipeline.asset = MDSLooks.resolve(look)
	add_child(pipeline)
	_update_hud()
	if not _shot.is_empty():
		_take_shot.call_deferred()

func _take_shot() -> void:
	for i in 60:
		await get_tree().process_frame
		if _pulse_shot and i == 45:
			shock.pulse()
		if i == 52 and not _fx_shot.is_empty():
			_play_fx(_fx_shot)
		if i == 30 and not _fade_shot.is_empty():
			pipeline.transition_time = 1.0
			pipeline.asset = MDSLooks.resolve(_fade_shot)
		if i == 59 and not _fade_shot.is_empty():
			# Half way through: wait until half the fade time has passed in real time.
			await get_tree().create_timer(maxf(0.5 - 29.0 / 60.0, 0.0), true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot)
	print("SRP_SHOT %s %s" % [_shot, "running" if pipeline.is_running() else "off"])
	get_tree().quit()

func _process(delta: float) -> void:
	_t += delta
	if _shot.is_empty():
		camera.position.x = SIZE.x / 2.0 + sin(_t * 0.3) * 120.0

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not k or not k.pressed or k.echo:
		return
	if k.keycode == KEY_SPACE:
		shock.pulse()
	elif k.keycode == KEY_H:
		_play_fx("hurt")
	elif k.keycode == KEY_F:
		_play_fx("flash")
	elif k.keycode == KEY_I:
		_play_fx("impact")
	elif k.keycode == KEY_G:
		_grey = not _grey
		MDSScreenEffects.of(self).set_desaturate(0.85 if _grey else 0.0, 0.4)
		Engine.time_scale = 0.35 if _grey else 1.0
	elif k.keycode == KEY_L:
		_low = not _low
		MDSScreenEffects.of(self).set_low_health(0.8 if _low else 0.0)
	elif k.keycode == KEY_LEFT or k.keycode == KEY_RIGHT:
		_look_i = wrapi(_look_i + (1 if k.keycode == KEY_RIGHT else -1), 0, _ids.size())
		look = _ids[_look_i]
		pipeline.asset = MDSLooks.resolve(look)
	elif k.keycode == KEY_TAB:
		pipeline.asset = null if pipeline.asset else MDSLooks.resolve(look)
	elif k.keycode >= KEY_1 and k.keycode <= KEY_9 and k.keycode - KEY_1 < _ids.size():
		_look_i = k.keycode - KEY_1
		look = _ids[_look_i]
		pipeline.asset = MDSLooks.resolve(look)
	_update_hud()

func _update_hud() -> void:
	var state := "off (Tab)" if not pipeline.asset else ("Look: %s" % look) if pipeline.is_running() or not MDSPipeline.is_supported() else "starting"
	if not MDSPipeline.is_supported():
		state += " - this renderer has no RenderingDevice, so the pipeline is off"
	hud.text = "MDS-SRP demo   %s   [1-9, Left/Right] Looks   [Tab] on/off   [Space] shockwave\n[H] hurt   [F] flash   [I] impact   [G] grey slow motion   [L] low health" % state

func _play_fx(what: String) -> void:
	var fx := MDSScreenEffects.of(self)
	match what:
		"hurt":
			fx.hurt()
		"flash":
			fx.flash(Color(1.0, 0.97, 0.9))
		"impact":
			fx.impact(1.5, 0.6)
		"grey":
			fx.set_desaturate(0.85, 0.01)
		"lowhp":
			fx.set_low_health(0.9)

# --- The glade ---------------------------------------------------------------------------------

func _build_world() -> void:
	var sky := Polygon2D.new()
	sky.polygon = PackedVector2Array([Vector2(-400, -200), Vector2(SIZE.x + 400, -200), Vector2(SIZE.x + 400, SIZE.y + 200), Vector2(-400, SIZE.y + 200)])
	sky.vertex_colors = PackedColorArray([Color(0.10, 0.16, 0.30), Color(0.10, 0.16, 0.30), Color(0.35, 0.45, 0.55), Color(0.35, 0.45, 0.55)])
	add_child(sky)
	# Far hills and mid hills on depth layers (fog from the Look, slower scrolling), then ground.
	_hills(Color(0.30, 0.38, 0.50), 380.0, 70.0, 0.004, 1, 0.75)
	_hills(Color(0.16, 0.26, 0.28), 450.0, 60.0, 0.007, 2, 0.4)
	var ground := Polygon2D.new()
	ground.polygon = PackedVector2Array([Vector2(-400, 540), Vector2(SIZE.x + 400, 540), Vector2(SIZE.x + 400, SIZE.y + 200), Vector2(-400, SIZE.y + 200)])
	ground.color = Color(0.07, 0.12, 0.10)
	add_child(ground)
	for i in 7:
		_tree(Vector2(80 + i * 170, 540), 120.0 + (i % 3) * 40.0)
	# A hero on the outline layer too (bits 1 + 4): looks with an outline pass draw a line around it.
	var hero := Node2D.new()
	hero.name = "Hero"
	hero.position = Vector2(330, 540)
	add_child(hero)
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(11, -40), Vector2(-11, -40)])
	body.color = Color(0.85, 0.82, 0.95)
	hero.add_child(body)
	var head := Polygon2D.new()
	var hp := PackedVector2Array()
	for i in 16:
		hp.append(Vector2.from_angle(TAU * i / 16.0) * 13.0 + Vector2(0, -54))
	head.polygon = hp
	head.color = Color(0.95, 0.95, 1.0)
	hero.add_child(head)
	MDSRenderLayers.mark_outline(body)
	MDSRenderLayers.mark_outline(head)
	# Glowing things: on the world and the emissive layers (bits 1 + 2), brighter than white.
	for i in 6:
		var orb := _circle(Vector2(140 + i * 175, 300 + sin(i * 1.7) * 90.0), 10.0 + (i % 3) * 4.0, Color(0.5, 0.9, 1.0) * 3.0)
		orb.name = "Wisp%d" % i
		MDSRenderLayers.mark_emissive(orb)
	var lantern := _circle(Vector2(SIZE.x * 0.5, 470), 16.0, Color(1.0, 0.7, 0.3) * 4.0)
	lantern.name = "Lantern"
	MDSRenderLayers.mark_emissive(lantern)
	# The sun behind the trees: glows, and light shafts stream from it through the crowns' gaps.
	var sun := _circle(Vector2(SIZE.x * 0.72, 120), 46.0, Color(1.0, 0.9, 0.7) * 2.5)
	sun.name = "Sun"
	MDSRenderLayers.mark_emissive(sun)
	var rays := MDSGodRaySource.new()
	rays.name = "SunRays"
	rays.position = sun.position
	add_child(rays)
	# Heat rising over the lantern, and a shockwave (Space).
	var haze := MDSDistortionMask.new()
	haze.name = "Haze"
	haze.position = Vector2(SIZE.x * 0.5 - 110, 260)
	haze.size = Vector2(220, 240)
	add_child(haze)
	shock = MDSDistortionMask.new()
	shock.name = "Shockwave"
	shock.mode = MDSDistortionMask.Mode.SHOCKWAVE
	shock.size = Vector2(420, 420)
	shock.position = Vector2(SIZE.x * 0.25 - 210, 330 - 210)
	add_child(shock)

func _hills(color: Color, base: float, height: float, freq: float, seed_i: int, depth: float) -> void:
	var pts := PackedVector2Array()
	var x := -400.0
	while x <= SIZE.x + 400.0:
		pts.append(Vector2(x, base - (sin(x * freq + seed_i) * 0.5 + 0.5) * height))
		x += 24.0
	pts.append(Vector2(SIZE.x + 400, SIZE.y + 200))
	pts.append(Vector2(-400, SIZE.y + 200))
	var layer := MDSDepthLayer.new()
	layer.name = "Depth%d" % seed_i
	layer.depth = depth
	layer.scroll_from_depth = true
	add_child(layer)
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	layer.add_child(p)

func _tree(at: Vector2, h: float) -> void:
	var trunk := Polygon2D.new()
	trunk.polygon = PackedVector2Array([Vector2(-8, 0), Vector2(8, 0), Vector2(5, -h), Vector2(-5, -h)])
	trunk.color = Color(0.10, 0.08, 0.07)
	trunk.position = at
	add_child(trunk)
	var crown := _circle(at + Vector2(0, -h), h * 0.45, Color(0.10, 0.30, 0.20))
	crown.name = "Crown"

func _circle(at: Vector2, r: float, color: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(Vector2.from_angle(TAU * i / 24.0) * r)
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	p.position = at
	add_child(p)
	return p
