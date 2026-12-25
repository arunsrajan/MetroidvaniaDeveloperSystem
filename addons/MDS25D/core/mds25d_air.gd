class_name MDS25DAir
extends Node3D
## The air round the camera, as an [MDS25DAtmosphere] says: seeds, petals, snow or embers that drift
## by (a few hang still while no wind blows), shafts of light, and gusts that show as thin lines
## while the wind blows. It goes along with the camera, so it costs the same in any room, and what it
## shows stays in its place in the world as the camera passes. [MDS25DView] makes one.

const SHAFT := preload("res://addons/MDS25D/shaders/painted/mds25d_painted_shaft.gdshader")
const LINES := preload("res://addons/MDS25D/shaders/painted/mds25d_windline.gdshader")
## How far apart the places of the shafts and the gusts are (m), and how many are kept round the camera.
const SHAFT_STEP := 5.5
const GUST_STEP := 15.0
const SHAFTS := 9
const GUSTS := 5
## The box the drift fills (m).
const BOX := Vector3(24.0, 13.0, 9.0)

## How each drift moves: falls (m/s², + up), wanders, sideways speed with the wind, size (m), spin, stretched, bright.
const STYLES := {
	"seeds": {"up": 0.04, "side": 3.4, "size": 0.26, "spin": 60.0, "wander": 1.6, "bright": 1.25, "shape": "seed"},
	"petals": {"up": -0.22, "side": 2.4, "size": 0.16, "spin": 160.0, "wander": 1.8, "bright": 1.0, "shape": "petal"},
	"leaves": {"up": -0.28, "side": 2.8, "size": 0.2, "spin": 180.0, "wander": 1.8, "bright": 0.95, "shape": "petal"},
	"dust": {"up": 0.02, "side": 1.2, "size": 0.07, "spin": 0.0, "wander": 0.8, "bright": 1.1, "shape": "dot"},
	"mist": {"up": 0.01, "side": 0.7, "size": 4.5, "spin": 6.0, "wander": 0.3, "bright": 0.9, "shape": "cloud"},
	"embers": {"up": 0.45, "side": 1.6, "size": 0.07, "spin": 0.0, "wander": 2.4, "bright": 3.0, "shape": "dot"},
	"spores": {"up": 0.10, "side": 0.5, "size": 0.09, "spin": 0.0, "wander": 1.0, "bright": 2.2, "shape": "dot"},
	"snow": {"up": -0.55, "side": 3.2, "size": 0.11, "spin": 40.0, "wander": 1.4, "bright": 1.15, "shape": "dot"},
	"rain": {"up": -9.0, "side": 2.0, "size": 0.5, "spin": 0.0, "wander": 0.0, "bright": 0.8, "shape": "streak"},
	"sparks": {"up": 0.0, "side": 1.0, "size": 0.12, "spin": 0.0, "wander": 3.5, "bright": 3.4, "shape": "dot"},
}

static var _pictures := {} ## shape -> Texture2D

var _look: MDS25DAtmosphere
var _drift: GPUParticles3D
var _drift_name := ""
var _old: Array[GPUParticles3D] = []
var _shafts: Array[MeshInstance3D] = []
var _gusts: Array[MeshInstance3D] = []
var _shaft_mat: ShaderMaterial
var _wind := 0.0

func _init() -> void:
	name = "Air"
	add_to_group(MDS25DWind.LISTENERS)

## Shows the air of [param look].
func use(look: MDS25DAtmosphere) -> void:
	_look = look
	if look.drift != _drift_name:
		_change_drift(look.drift)
	if _drift:
		var m := _drift.draw_pass_1.surface_get_material(0) as StandardMaterial3D
		var st: Dictionary = STYLES[_drift_name]
		m.albedo_color = Color(look.drift_color.r * st.bright, look.drift_color.g * st.bright, look.drift_color.b * st.bright, look.drift_color.a)
		var amount := maxi(look.drift_amount, 1)
		if absi(_drift.amount - amount) > amount / 4:
			_drift.amount = amount
		(_drift.process_material as ParticleProcessMaterial).scale_min = 0.5 * look.drift_size
		(_drift.process_material as ParticleProcessMaterial).scale_max = 1.4 * look.drift_size
		_drift.emitting = look.drift_amount > 0
	set_wind(_wind)
	if look.shafts > 0.0 and _shafts.is_empty():
		_make_shafts()
	if _shaft_mat:
		_shaft_mat.set_shader_parameter(&"tint", look.shaft_color)
		_shaft_mat.set_shader_parameter(&"power", look.shafts)
	if look.gusts > 0.0 and _gusts.is_empty():
		_make_gusts()
	for g in _gusts:
		var gm := g.material_override as ShaderMaterial
		gm.set_shader_parameter(&"power", look.gusts)
		gm.set_shader_parameter(&"tint", look.gust_color)

## The wind changed ([MDS25DWind]): more drifts by, and faster.
func set_wind(value: float) -> void:
	_wind = value
	if _drift and _look:
		_drift.amount_ratio = lerpf(_look.drift_still, 1.0, clampf(value, 0.0, 1.0))
		var falls := absf(float(STYLES[_drift_name].up)) > 0.15
		_drift.speed_scale = lerpf(0.6 if falls else 0.08, 1.0, smoothstep(0.0, 1.0, value))

## Follows [param camera], looking at [param at] on the play plane.
func follow(at: Vector3) -> void:
	if _drift:
		_drift.position = at + Vector3(0, 0, -2.5)
	for o in _old:
		o.position = at + Vector3(0, 0, -2.5)
	if not _look:
		return
	for i in _shafts.size():
		# A shaft for each place along the way, each always the same, moved on as the camera passes.
		var k := floori(at.x / SHAFT_STEP) - SHAFTS / 2 + i
		var r := _rand(k, 1.0)
		var s := _shafts[posmod(k, SHAFTS)]
		s.visible = _look.shafts > 0.0 and r > 0.25
		s.position = Vector3((k + r) * SHAFT_STEP, at.y + 1.5 + (_rand(k, 2.0) - 0.5) * 2.0, -1.8 - 7.0 * _rand(k, 3.0))
		s.rotation_degrees.z = _look.shaft_lean + (_rand(k, 4.0) - 0.5) * 8.0
		s.scale.x = 0.6 + 0.9 * _rand(k, 5.0)
	for i in _gusts.size():
		var k := floori(at.x / GUST_STEP) - GUSTS / 2 + i
		var row := floori(at.y / 5.0)
		var g := _gusts[posmod(k, GUSTS)]
		g.visible = _look.gusts > 0.0 and _wind > 0.02
		g.position = Vector3((k + 0.5) * GUST_STEP, (row + 0.4 + 0.8 * _rand(k + row * 7, 6.0)) * 5.0, -0.8 - 3.6 * _rand(k, 7.0))
		g.rotation_degrees.z = (_rand(k + row, 8.0) - 0.5) * 12.0

static func _rand(k: int, salt: float) -> float:
	return fposmod(sin(k * 127.1 + salt * 311.7) * 43758.5453, 1.0)

func _make_shafts() -> void:
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = SHAFT
	var q := QuadMesh.new()
	q.size = Vector2(3.2, 19.0)
	for i in SHAFTS:
		_shafts.append(_card(q, _shaft_mat, "Shaft"))

func _make_gusts() -> void:
	for i in GUSTS:
		var q := QuadMesh.new()
		q.size = Vector2(GUST_STEP * 1.4, 3.4)
		var m := ShaderMaterial.new()
		m.shader = LINES
		m.set_shader_parameter(&"lines", 5.0)
		m.set_shader_parameter(&"speed", 0.3)
		m.set_shader_parameter(&"seed", float(i) * 3.7)
		_gusts.append(_card(q, m, "Gust"))

func _card(mesh: Mesh, mat: Material, title: String) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	c.name = title
	c.mesh = mesh
	c.material_override = mat
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(c, true)
	return c

func _change_drift(kind: String) -> void:
	_drift_name = kind if STYLES.has(kind) else ""
	if _drift:
		# The old one stops coming and fades out by itself.
		var gone := _drift
		gone.emitting = false
		_old.append(gone)
		var tree := get_tree() if is_inside_tree() else null
		if tree:
			tree.create_timer(gone.lifetime).timeout.connect(func() -> void:
				_old.erase(gone)
				if is_instance_valid(gone):
					gone.queue_free())
		else:
			_old.erase(gone)
			gone.free()
	_drift = null
	if _drift_name.is_empty():
		return
	var st: Dictionary = STYLES[_drift_name]
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = BOX
	pm.direction = Vector3(1, 0.1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = float(st.side) * 0.65
	pm.initial_velocity_max = float(st.side) * 1.45
	pm.gravity = Vector3(0.0, st.up, 0.0)
	if float(st.wander) > 0.0:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = st.wander
		pm.turbulence_noise_scale = 3.0
		pm.turbulence_influence_min = 0.05
		pm.turbulence_influence_max = 0.14
	pm.angle_min = -180.0 if float(st.spin) > 0.0 else 0.0
	pm.angle_max = 180.0 if float(st.spin) > 0.0 else 0.0
	pm.angular_velocity_min = -float(st.spin)
	pm.angular_velocity_max = float(st.spin)
	var c := Curve.new()
	for p: Vector2 in [Vector2(0, 0), Vector2(0.15, 1), Vector2(0.82, 1), Vector2(1, 0)]:
		c.add_point(p)
	var ct := CurveTexture.new()
	ct.curve = c
	pm.scale_curve = ct
	var q := QuadMesh.new()
	q.size = Vector2(st.size, st.size) * (Vector2(0.05, 1.0) if st.shape == "streak" else Vector2.ONE)
	var m := StandardMaterial3D.new()
	m.albedo_texture = picture(st.shape)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	q.material = m
	_drift = GPUParticles3D.new()
	_drift.name = "Drift"
	_drift.amount = maxi(_look.drift_amount if _look else 200, 1)
	_drift.lifetime = 2.0 if st.shape == "streak" else 9.0
	_drift.preprocess = _drift.lifetime
	_drift.process_material = pm
	_drift.draw_pass_1 = q
	_drift.visibility_aabb = AABB(-BOX * 2.0, BOX * 4.0)
	_drift.fixed_fps = 30
	_drift.local_coords = false
	add_child(_drift)

## The small picture a drift is made of: seed, petal, dot, cloud or streak.
static func picture(shape: String) -> Texture2D:
	if _pictures.has(shape):
		return _pictures[shape]
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var a := 0.0
			match shape:
				"seed":
					# A seed under its parachute of hairs.
					var q := p + Vector2(0, 0.36)
					a = clampf(1.0 - Vector2(q.x / 0.10, (q.y - 0.95) / 0.24).length(), 0, 1)
					a = maxf(a, clampf(1.0 - absf(q.x) / 0.035, 0, 1) * float(q.y > 0 and q.y < 0.85))
					a = maxf(a, 0.85 * smoothstep(0.6, 0.2, q.length()) * pow(absf(cos(q.angle() * 5.5)), 6.0) * float(q.y < 0.16))
				"petal":
					a = smoothstep(1.0, 0.8, Vector2(p.x / (0.55 * (1.0 - 0.45 * p.y)), p.y / 0.9).length())
				"streak":
					a = clampf(1.0 - absf(p.x), 0, 1) * smoothstep(1.0, 0.2, absf(p.y)) * 0.5
				"cloud":
					a = pow(clampf(1.0 - p.length(), 0, 1), 1.6) * 0.16
				_:
					a = smoothstep(1.0, 0.1, p.length())
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0, 1)))
	img.generate_mipmaps()
	_pictures[shape] = ImageTexture.create_from_image(img)
	return _pictures[shape]
