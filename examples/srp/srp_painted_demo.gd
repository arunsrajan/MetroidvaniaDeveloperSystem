extends Node2D
## MDS-SRP painted demo: one long room through the luminous_grove Look (plus a water pass), every
## new feature on the way. Move the wisp with the arrow keys (it carries a light); F9 shows the
## pass timings. Everything is built in code from shapes, so it needs no art.
##
##  1. A glowing grove: blurred far hills (Far band), dark foreground leaves (Near band), lamps
##     that light the world, rim light on the wisp, light shafts the leaves cut, dust in the light.
##  2. A misty marsh: a Look volume thickens the fog and the wind; reeds sway.
##  3. A dark hollow: a volume drops the ambient light; glowing fungi and the wisp's own light; a
##     bridge that is only there while lit (MDSLightSensitive).
##  4. A pool: water that mirrors, bends and ripples when the wisp dips in.
##
## For screenshots: godot --path . res://examples/srp/srp_painted_demo.tscn -- --shot=<file.png>
## [--at=<x>] saves one picture with the wisp at x and quits.

const SECTION := 1152.0
const HEIGHT := 648.0
const GROUND := 520.0

var pipeline: MDSPipeline
var camera: Camera2D
var wisp: CharacterBody2D
var water: MDSWaterSurface
var _shot := ""
var _was_under := false
var _look_id := ""

func _ready() -> void:
	var at := 300.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--look="):
			_look_id = a.trim_prefix("--look=")
		elif a.begins_with("--at="):
			at = a.trim_prefix("--at=").to_float()
	_sky()
	_far_hills()
	_grove()
	_marsh()
	_hollow()
	_pool()
	_ground()
	_make_wisp(Vector2(at, GROUND - 60.0))
	camera = Camera2D.new()
	camera.position = wisp.position
	camera.position_smoothing_enabled = true
	add_child(camera)
	camera.make_current()
	pipeline = MDSPipeline.new()
	pipeline.name = "Pipeline"
	pipeline.asset = look() if _look_id.is_empty() else MDSLooks.resolve(_look_id)
	add_child(pipeline)
	if not _shot.is_empty():
		pipeline.fixed_time = 2.0
		_take_shot.call_deferred()
	else:
		pipeline.toggle_stats.call_deferred()

## The demo's Look: luminous_grove with a water pass after its distortion pass.
static func look() -> MDSPipelineAsset:
	var a := MDSLooks.build("luminous_grove")
	var passes: Array[MDSRenderPass] = []
	for p in a.passes:
		passes.append(p)
		if p is MDSDistortionPass:
			passes.append(MDSWaterPass.new())
	a.passes = passes
	return a

func _take_shot() -> void:
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shot)
	get_tree().quit()

func _physics_process(delta: float) -> void:
	var dir := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
	wisp.velocity = wisp.velocity.move_toward(dir * 260.0, 900.0 * delta)
	wisp.move_and_slide()
	wisp.position = wisp.position.clamp(Vector2(40, 40), Vector2(SECTION * 4.0 - 40.0, HEIGHT - 20.0))
	camera.position = Vector2(clampf(wisp.position.x, 576.0, SECTION * 4.0 - 576.0), HEIGHT / 2.0)
	# Ripples where the wisp goes in or out of the pool.
	var r := water.get_world_rect()
	var under := r.has_point(wisp.global_position)
	if under != _was_under and wisp.global_position.x >= r.position.x and wisp.global_position.x <= r.end.x:
		water.splash(wisp.global_position.x, 220.0 if under else -140.0)
	_was_under = under

# ---------- the scene ----------

func _sky() -> void:
	var sky := _poly(_rect(Vector2(-200, -200), Vector2(SECTION * 4.0 + 400, HEIGHT + 400)),
		[Color(0.16, 0.24, 0.42), Color(0.16, 0.24, 0.42), Color(0.55, 0.70, 0.78), Color(0.55, 0.70, 0.78)])
	sky.name = "Sky"
	add_child(sky)
	var sun := MDSGodRaySource.new()
	sun.position = Vector2(700, 60)
	sun.color = Color(1.0, 0.9, 0.7)
	add_child(sun)

func _far_hills() -> void:
	var hills := Node2D.new()
	hills.name = "FarHills"
	add_child(hills)
	var pts := PackedVector2Array([Vector2(-200, HEIGHT)])
	for i in 60:
		var x := -200.0 + i * 90.0
		pts.append(Vector2(x, 330.0 + sin(i * 0.7) * 50.0 + sin(i * 1.9) * 20.0))
	pts.append(Vector2(SECTION * 4.0 + 200, HEIGHT))
	hills.add_child(_poly(pts, [], Color(0.30, 0.45, 0.50)))
	MDSRenderLayers.set_band(hills, MDSRenderLayers.FAR)

func _ground() -> void:
	var g := _poly(_rect(Vector2(-200, GROUND), Vector2(SECTION * 3.0 + 200 + 40, 200)), [], Color(0.08, 0.10, 0.09))
	g.name = "Ground"
	add_child(g)
	var far := _poly(_rect(Vector2(SECTION * 4.0 - 40, GROUND), Vector2(240, 200)), [], Color(0.08, 0.10, 0.09))
	add_child(far)
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(SECTION * 4.0 + 400, 40)
	shape.shape = box
	shape.position = Vector2(SECTION * 2.0, GROUND + 160.0)
	floor_body.add_child(shape)
	add_child(floor_body)

func _tree(x: float, h: float, crown: Color) -> void:
	var t := Node2D.new()
	t.position = Vector2(x, GROUND)
	add_child(t)
	t.add_child(_poly(_rect(Vector2(-7, -h), Vector2(14, h)), [], Color(0.18, 0.12, 0.10)))
	var c := _circle(Vector2(0, -h), h * 0.35, crown)
	t.add_child(c)

func _lamp(at: Vector2, color: Color, radius := 170.0) -> MDSLight:
	var orb := _circle(at, 7.0, Color(color.r * 3.0, color.g * 3.0, color.b * 3.0))
	add_child(orb)
	MDSRenderLayers.mark_emissive(orb)
	var l := MDSLight.new()
	l.position = at
	l.radius = radius
	l.color = color
	l.energy = 1.3
	l.flicker = 0.15
	add_child(l)
	return l

func _grove() -> void:
	for i in 5:
		_tree(120.0 + i * 220.0, 230.0 + (i % 2) * 60.0, Color(0.12, 0.32, 0.22))
	_lamp(Vector2(260, 380), Color(1.0, 0.8, 0.5))
	_lamp(Vector2(720, 330), Color(0.6, 0.95, 1.0))
	var near := Node2D.new()
	near.name = "NearLeaves"
	add_child(near)
	for i in 4:
		near.add_child(_circle(Vector2(80.0 + i * 330.0, HEIGHT - 10.0), 110.0, Color(0.05, 0.10, 0.07)))
	MDSRenderLayers.set_band(near, MDSRenderLayers.NEAR)
	var dust := MDSDustMotes.new()
	dust.position = Vector2(600, 300)
	dust.area = Vector2(1000, 400)
	add_child(dust)

func _marsh() -> void:
	var x0 := SECTION
	for i in 26:
		var reed := _poly(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(1, -90 - (i % 5) * 18), Vector2(-1, -90 - (i % 5) * 18)]),
			[], Color(0.22, 0.30, 0.18))
		reed.uv = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		reed.position = Vector2(x0 + 40.0 + i * 42.0, GROUND)
		add_child(reed)
		MDSWind.make_sway(reed, 10.0)
	var o := MDSLookOverride.new()
	o.set_value("MDSAtmospherePass", "fog_density", 0.45)
	o.set_value("MDSAtmospherePass", "fog_noise", 0.7)
	o.set_value("look", "wind_strength", 0.9)
	o.set_value("MDSGradePass", "saturation", 0.8)
	add_child(_volume(Vector2(x0 + SECTION / 2.0, HEIGHT / 2.0), o))

func _hollow() -> void:
	var x0 := SECTION * 2.0
	var roof := _poly(PackedVector2Array([Vector2(x0, -200), Vector2(x0 + SECTION, -200), Vector2(x0 + SECTION, 140), Vector2(x0 + SECTION * 0.5, 200), Vector2(x0, 140)]), [], Color(0.06, 0.07, 0.09))
	add_child(roof)
	MDSRenderLayers.mark_occluder(roof)
	for i in 6:
		var at := Vector2(x0 + 100.0 + i * 180.0, GROUND - 6.0)
		_lamp(at, Color(0.4, 1.0, 0.9), 110.0).energy = 0.9
	var o := MDSLooks.build_override("nightfall")
	o.set_value("look", "ambient_level", 0.08)
	add_child(_volume(Vector2(x0 + SECTION / 2.0, HEIGHT / 2.0), o))
	# A bridge only there while lit.
	var bridge := _poly(_rect(Vector2(-80, -8), Vector2(160, 16)), [], Color(0.5, 0.8, 0.9))
	bridge.name = "LitBridge"
	bridge.position = Vector2(x0 + 700.0, GROUND - 120.0)
	add_child(bridge)
	var sensor := MDSLightSensitive.new() # shows its parent, the bridge, only while lit
	sensor.mode = MDSLightSensitive.Mode.SHOW_WHEN_LIT
	bridge.add_child(sensor)

func _pool() -> void:
	var x0 := SECTION * 3.0
	water = MDSWaterSurface.new()
	water.position = Vector2(x0 + 40.0, GROUND - 30.0)
	water.size = Vector2(SECTION - 80.0, HEIGHT - GROUND + 60.0)
	add_child(water)
	_lamp(Vector2(x0 + 500.0, 300.0), Color(1.0, 0.85, 0.6))
	for i in 3:
		_tree(x0 + 150.0 + i * 380.0, 260.0, Color(0.10, 0.30, 0.26))

func _make_wisp(at: Vector2) -> void:
	wisp = CharacterBody2D.new()
	wisp.name = "Wisp"
	wisp.position = at
	wisp.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	wisp.add_to_group(&"player")
	add_child(wisp)
	var shape := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 12.0
	shape.shape = c
	wisp.add_child(shape)
	wisp.add_child(_circle(Vector2.ZERO, 14.0, Color(0.85, 0.92, 1.0)))
	var light := MDSLight.new()
	light.radius = 170.0
	light.color = Color(0.85, 0.95, 1.0)
	wisp.add_child(light)

func _volume(at: Vector2, o: MDSLookOverride) -> MDSLookVolume:
	var v := MDSLookVolume.new()
	v.position = at
	v.size = Vector2(SECTION - 200.0, HEIGHT)
	v.blend_distance = 200.0
	v.override = o
	return v

static func _poly(points: PackedVector2Array, colors: Array, color := Color.WHITE) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	if not colors.is_empty():
		p.vertex_colors = PackedColorArray(colors)
	return p

static func _circle(at: Vector2, r: float, color: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in 24:
		pts.append(at + Vector2.from_angle(TAU * i / 24.0) * r)
	return _poly(pts, [], color)

static func _rect(at: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([at, at + Vector2(size.x, 0), at + size, at + Vector2(0, size.y)])
