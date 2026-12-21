@tool
class_name MDS25DBackground
extends Node3D
## An animated 3D background behind a room in MDS 2.5D (made by [MDS25DView], one per room shown):
## - a sky far behind (its [member sky_depth]): the room's own animated background (the area's or
##   room's [code]background[/code], as MDS draws it in 2D: deep water, a forest canopy, storm
##   clouds...) drawn into a texture and hung on a far wall that fills the view;
## - silhouette layers between the room and the sky, each further back and paler in the haze: hills,
##   tree lines, kelp, rock spires, crystals, pines, mushrooms, ruined pillars; they sway and glow;
## - light shafts slanting down, and drifting particles in the air: leaves, bubbles, embers, snow,
##   rain, spores, dust motes;
## - for storms, lightning flashing the sky.
## A preset ([constant PRESETS]) picks the layers, particles and shafts; [method preset_for_style]
## picks one for each of MDS's animated background styles. [member speed] and [member paused] hold
## all of it (the view sets them from its [member MDS25DView.animation_speed] and
## [member MDS25DView.animations_paused]).

## Presets: the silhouette layers (back to front), the particles, light shafts, lightning.
const PRESETS := {
	"hills": {"layers": ["hills", "hills"], "particles": "motes", "shafts": false},
	"forest": {"layers": ["hills", "trees", "trees"], "particles": "leaves", "shafts": true},
	"water": {"layers": ["ruins", "kelp", "kelp"], "particles": "bubbles", "shafts": true},
	"embers": {"layers": ["spires", "spires"], "particles": "embers", "shafts": false, "glow": Color(1.0, 0.35, 0.1)},
	"crystals": {"layers": ["spires", "crystals"], "particles": "sparkles", "shafts": false, "glow": Color(0.5, 0.8, 1.0)},
	"snow": {"layers": ["mountains", "pines", "pines"], "particles": "snow", "shafts": false},
	"storm": {"layers": ["mountains", "hills"], "particles": "rain", "shafts": false, "lightning": true},
	"spores": {"layers": ["hills", "mushrooms", "mushrooms"], "particles": "spores", "shafts": true, "glow": Color(0.6, 1.0, 0.5)},
	"ruins": {"layers": ["mountains", "ruins", "ruins"], "particles": "motes", "shafts": true},
	"sky": {"layers": [], "particles": "motes", "shafts": false},
}
## Particle kinds.
const PARTICLES: PackedStringArray = ["none", "leaves", "bubbles", "embers", "snow", "rain", "spores", "sparkles", "motes"]

## The preset shown (a key of [constant PRESETS]).
var preset := "hills"
## The tint the layers take (the area's color); clear: the preset's own.
var tint := Color(0, 0, 0, 0)
## The background style id of the sky ([constant MDSAnimatedBackground.STYLE_IDS], or any value
## [method MDSEnvironment.build_background] takes); empty: a plain gradient sky.
var sky_value := ""
## How far the sky is behind the play plane (m).
var sky_depth := 40.0
## How fast it all moves (1 as made).
var speed := 1.0
## Holds it all still.
var paused := false:
	set(v):
		paused = v
		_apply_particle_speed()
## Seconds of animation shown so far (held while [member paused]).
var anim_time := 0.0

var _layers: Array[MeshInstance3D] = []
var _particles: CPUParticles3D
var _sky: MeshInstance3D
var _sky_vp: SubViewport
var _shafts: Array[MeshInstance3D] = []
var _flash: OmniLight3D
var _bounds_m := Rect2()
var _flash_left := 0.0
var _next_flash := 3.0
var _rng := RandomNumberGenerator.new()

const SHADER := preload("res://addons/MDS25D/shaders/mds25d_background.gdshader")

## The preset for an MDS animated background style id (or any background value): water styles get
## kelp and bubbles, a forest its trees and leaves, and so on.
static func preset_for_style(value: String) -> String:
	var v := value.to_lower()
	for pair: Array in [["deep_water", "water"], ["water", "water"], ["forest", "forest"], ["canopy", "forest"],
			["ember", "embers"], ["molten", "embers"], ["blood_moon", "embers"], ["lava", "embers"],
			["crystal", "crystals"], ["arcane", "crystals"], ["frozen", "snow"], ["aurora", "snow"], ["snow", "snow"],
			["storm", "storm"], ["rain", "storm"], ["spore", "spores"], ["toxic", "spores"], ["infection", "spores"],
			["starfield", "sky"], ["nebula", "sky"], ["void", "sky"], ["holy", "ruins"], ["sunset", "ruins"]]:
		if v.contains(pair[0]):
			return pair[1]
	return "hills"

## Makes a background for a room [param bounds_m] (its rectangle in metres, x right, y up, at the
## play plane), with [param spec] {preset, tint, sky, sky_depth} (missing keys: defaults).
static func make(bounds_m: Rect2, spec: Dictionary = {}) -> MDS25DBackground:
	var bg := MDS25DBackground.new()
	bg.name = "Background3D"
	bg.preset = str(spec.get("preset", "hills"))
	if not PRESETS.has(bg.preset):
		bg.preset = "hills"
	var t: Variant = spec.get("tint")
	if t is Color:
		bg.tint = t
	bg.sky_value = str(spec.get("sky", ""))
	bg.sky_depth = float(spec.get("sky_depth", 40.0))
	bg._bounds_m = bounds_m
	bg._rng.seed = hash(str(bounds_m) + bg.preset)
	bg._build()
	return bg

## Its silhouette layers (back to front).
func layers() -> Array[MeshInstance3D]:
	return _layers

## Its particles, or null.
func particles() -> CPUParticles3D:
	return _particles

## Its sky wall.
func sky() -> MeshInstance3D:
	return _sky

## Its light shafts.
func shafts() -> Array[MeshInstance3D]:
	return _shafts

func _build() -> void:
	var p: Dictionary = PRESETS[preset]
	var base := tint if tint.a > 0.0 else _preset_color(preset)
	var haze := _haze_color(base)
	_make_sky(haze, base)
	var kinds: Array = p.get("layers", [])
	var n := kinds.size()
	var glow: Color = p.get("glow", Color(0, 0, 0, 0))
	for i in n:
		# Back to front: the back one is far and pale, the front one near and dark.
		var k := float(i) / maxf(n - 1, 1)
		var depth := lerpf(sky_depth * 0.55, 4.0, k) if n > 1 else sky_depth * 0.3
		var col := base.darkened(lerpf(0.25, 0.6, k)).lerp(haze, lerpf(0.45, 0.1, k))
		_layers.append(_make_layer(str(kinds[i]), depth, col, glow, i))
	if p.get("shafts", false):
		for s in 4:
			_shafts.append(_make_shaft(s, haze.lightened(0.5)))
	var pk := str(p.get("particles", "none"))
	if pk != "none":
		_particles = _make_particles(pk)
	if p.get("lightning", false):
		_flash = OmniLight3D.new()
		_flash.name = "Lightning"
		_flash.light_color = Color(0.8, 0.85, 1.0)
		_flash.omni_range = sky_depth * 1.5
		_flash.light_energy = 0.0
		_flash.position = Vector3(_bounds_m.get_center().x, _bounds_m.end.y + 6.0, -sky_depth * 0.5)
		add_child(_flash)

static func _preset_color(p: String) -> Color:
	match p:
		"forest": return Color("#2f5a35")
		"water": return Color("#1d4f6b")
		"embers": return Color("#5a2418")
		"crystals": return Color("#2c3a66")
		"snow": return Color("#6f86a8")
		"storm": return Color("#3a4250")
		"spores": return Color("#3d5a2a")
		"ruins": return Color("#6b5a48")
		"sky": return Color("#28304a")
	return Color("#4a6450")

static func _haze_color(base: Color) -> Color:
	return base.lightened(0.45).lerp(Color(0.75, 0.82, 0.9), 0.25)

func _mat(col: Color, glow := Color(0, 0, 0, 0), sway := 0.0, height := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("glow_color", glow)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("height", height)
	m.set_shader_parameter("pulse", 1.0 if glow.a > 0.0 else 0.0)
	return m

# --- The sky -------------------------------------------------------------------------------------

func _make_sky(haze: Color, base: Color) -> void:
	_sky = MeshInstance3D.new()
	_sky.name = "Sky"
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_sky.mesh = quad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	var tex: Texture2D
	if not sky_value.is_empty() and not MDSEnvironment.is_none(sky_value):
		tex = _sky_texture(sky_value, base)
	if not tex:
		var g := Gradient.new()
		g.set_color(0, haze.lightened(0.25))
		g.set_color(1, base.darkened(0.55))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0.5, 0.0)
		gt.fill_to = Vector2(0.5, 1.0)
		gt.width = 4
		gt.height = 64
		tex = gt
	m.albedo_texture = tex
	_sky.material_override = m
	add_child(_sky)

## The room's 2D animated background, drawn into a texture (a SubViewport of its own).
func _sky_texture(value: String, base: Color) -> Texture2D:
	var size := Vector2i(480, 270)
	var node := MDSEnvironment.build_background(value, Rect2(Vector2.ZERO, Vector2(size)))
	if not node:
		return null
	_sky_vp = SubViewport.new()
	_sky_vp.name = "SkyViewport"
	_sky_vp.size = size
	_sky_vp.disable_3d = true
	_sky_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_sky_vp)
	if tint.a > 0.0:
		MDSEnvironment.apply_area_color(node, base)
	_sky_vp.add_child(node)
	return _sky_vp.get_texture()

## Draws the sky's texture once now (a background made ahead, unseen: its shader gets ready).
func draw_sky_once() -> void:
	if _sky_vp:
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

## Keeps the sky filling what [param cam] sees, [member sky_depth] behind the play plane.
func fit_sky(cam: Camera3D) -> void:
	if not _sky or not cam:
		return
	var at := cam.global_position
	var aspect := cam.get_viewport().get_visible_rect().size.aspect() if cam.get_viewport() else 16.0 / 9.0
	var h: float
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		h = cam.size * 1.3
	else:
		var dist := absf(at.z) + sky_depth
		h = 2.0 * dist * tan(deg_to_rad(cam.fov) * 0.5) * 1.15
	_sky.global_position = Vector3(at.x, at.y, -sky_depth)
	_sky.global_basis = Basis.IDENTITY.scaled(Vector3(h * aspect, h, 1.0))

# --- Layers --------------------------------------------------------------------------------------

## A silhouette ribbon of [param kind] at [param depth] m behind the play plane, covering the room
## and a margin on each side (more the further it is, as the view sees further there).
func _make_layer(kind: String, depth: float, col: Color, glow: Color, index: int) -> MeshInstance3D:
	var margin := 8.0 + depth * 0.9
	var x0 := _bounds_m.position.x - margin
	var x1 := _bounds_m.end.x + margin
	var floor_world := _bounds_m.position.y - 2.0
	var floor_y := 0.0 # built from its own floor up; placed at floor_world
	var tall := maxf(_bounds_m.size.y * 0.55, 3.0) * (0.6 + depth / maxf(sky_depth, 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s%d%s" % [kind, index, preset])
	var sway := 0.0
	match kind:
		"hills", "mountains":
			var steps := int((x1 - x0) / 1.5) + 2
			var top := PackedVector2Array()
			var f := 0.18 if kind == "hills" else 0.35
			var amp := tall * (0.5 if kind == "hills" else 1.0)
			var ph := rng.randf() * TAU
			for s in steps:
				var x := lerpf(x0, x1, float(s) / (steps - 1))
				var y := floor_y + tall * 0.45 + sin(x * f + ph) * amp * 0.5 + sin(x * f * 2.7 + ph * 2.0) * amp * 0.25
				if kind == "mountains":
					y += absf(sin(x * f * 0.5 + ph)) * amp * 0.6
				top.append(Vector2(x, y))
			for s in steps - 1:
				_quad_strip(st, top[s], top[s + 1], floor_y - 20.0, floor_y)
		"trees", "pines", "kelp", "spires", "crystals", "mushrooms", "ruins":
			# A ground band, and shapes standing on it.
			_quad_strip(st, Vector2(x0, floor_y + 0.6), Vector2(x1, floor_y + 0.6), floor_y - 20.0, floor_y)
			var x := x0
			while x < x1:
				var hh := tall * rng.randf_range(0.5, 1.1)
				var ww := rng.randf_range(0.8, 2.2) * (1.0 + depth * 0.04)
				match kind:
					"trees":
						_add_tree(st, x, floor_y, ww * 1.4, hh, rng)
						sway = 0.25
					"pines":
						_add_pine(st, x, floor_y, ww, hh)
						sway = 0.08
					"kelp":
						_add_blade(st, x, floor_y, ww * 0.35, hh * 1.2, rng)
						sway = 0.7
					"spires", "crystals":
						_add_spire(st, x, floor_y, ww * (0.6 if kind == "crystals" else 1.0), hh * (1.2 if kind == "crystals" else 1.0), rng)
					"mushrooms":
						_add_mushroom(st, x, floor_y, ww, hh * 0.7)
						sway = 0.12
					"ruins":
						_add_ruin(st, x, floor_y, ww, hh, rng)
				x += ww * rng.randf_range(1.2, 2.6)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Layer%d_%s" % [index, kind]
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, floor_world, -depth)
	var g := glow if kind in ["crystals", "mushrooms", "spires"] and glow.a > 0.0 else Color(0, 0, 0, 0)
	# The sway grows with height above the floor (a plant's top moves, not its root).
	mi.material_override = _mat(col, Color(g.r, g.g, g.b, 0.6 if g.a > 0.0 else 0.0), sway * (1.0 + depth * 0.03), tall)
	add_child(mi)
	return mi

static func _quad_strip(st: SurfaceTool, a: Vector2, b: Vector2, bottom: float, _floor: float) -> void:
	var p0 := Vector3(a.x, bottom, 0)
	var p1 := Vector3(b.x, bottom, 0)
	var p2 := Vector3(b.x, b.y, 0)
	var p3 := Vector3(a.x, a.y, 0)
	for v: Vector3 in [p0, p1, p2, p0, p2, p3]:
		st.add_vertex(v)

static func _tri(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2) -> void:
	st.add_vertex(Vector3(a.x, a.y, 0))
	st.add_vertex(Vector3(b.x, b.y, 0))
	st.add_vertex(Vector3(c.x, c.y, 0))

static func _rect(st: SurfaceTool, x0: float, y0: float, x1: float, y1: float) -> void:
	_tri(st, Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1))
	_tri(st, Vector2(x0, y0), Vector2(x1, y1), Vector2(x0, y1))

static func _blob(st: SurfaceTool, c: Vector2, r: Vector2, sides := 10) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		_tri(st, c, c + Vector2(cos(a0), sin(a0)) * r, c + Vector2(cos(a1), sin(a1)) * r)

static func _add_tree(st: SurfaceTool, x: float, y: float, w: float, h: float, rng: RandomNumberGenerator) -> void:
	_rect(st, x - w * 0.06, y, x + w * 0.06, y + h * 0.55)
	for k in 3:
		_blob(st, Vector2(x + rng.randf_range(-w * 0.3, w * 0.3), y + h * rng.randf_range(0.6, 0.85)), Vector2(w * rng.randf_range(0.35, 0.55), h * rng.randf_range(0.2, 0.3)))

static func _add_pine(st: SurfaceTool, x: float, y: float, w: float, h: float) -> void:
	_rect(st, x - w * 0.05, y, x + w * 0.05, y + h * 0.2)
	for k in 3:
		var y0 := y + h * (0.15 + k * 0.25)
		var ww := w * (0.6 - k * 0.15)
		_tri(st, Vector2(x - ww, y0), Vector2(x + ww, y0), Vector2(x, y0 + h * 0.45))

static func _add_blade(st: SurfaceTool, x: float, y: float, w: float, h: float, rng: RandomNumberGenerator) -> void:
	var segs := 6
	var bend := rng.randf_range(-0.4, 0.4)
	for s in segs:
		var k0 := float(s) / segs
		var k1 := float(s + 1) / segs
		var cx0 := x + sin(k0 * 3.0) * bend
		var cx1 := x + sin(k1 * 3.0) * bend
		var w0 := w * (1.0 - k0 * 0.8)
		var w1 := w * (1.0 - k1 * 0.8)
		_tri(st, Vector2(cx0 - w0, y + h * k0), Vector2(cx0 + w0, y + h * k0), Vector2(cx1 + w1, y + h * k1))
		_tri(st, Vector2(cx0 - w0, y + h * k0), Vector2(cx1 + w1, y + h * k1), Vector2(cx1 - w1, y + h * k1))

static func _add_spire(st: SurfaceTool, x: float, y: float, w: float, h: float, rng: RandomNumberGenerator) -> void:
	_tri(st, Vector2(x - w * 0.5, y), Vector2(x + w * 0.5, y), Vector2(x + rng.randf_range(-w * 0.2, w * 0.2), y + h))
	if rng.randf() < 0.6:
		var x2 := x + w * rng.randf_range(0.3, 0.6)
		_tri(st, Vector2(x2 - w * 0.25, y), Vector2(x2 + w * 0.25, y), Vector2(x2, y + h * 0.55))

static func _add_mushroom(st: SurfaceTool, x: float, y: float, w: float, h: float) -> void:
	_rect(st, x - w * 0.08, y, x + w * 0.08, y + h * 0.8)
	_blob(st, Vector2(x, y + h * 0.82), Vector2(w * 0.55, h * 0.22), 12)

static func _add_ruin(st: SurfaceTool, x: float, y: float, w: float, h: float, rng: RandomNumberGenerator) -> void:
	var broken := h * rng.randf_range(0.5, 1.0)
	_rect(st, x - w * 0.18, y, x + w * 0.18, y + broken)
	_rect(st, x - w * 0.26, y, x + w * 0.26, y + h * 0.06)
	if broken > h * 0.85:
		_rect(st, x - w * 0.28, y + broken, x + w * 0.28, y + broken + h * 0.06)

# --- Light shafts and particles ------------------------------------------------------------------

func _make_shaft(i: int, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Shaft%d" % i
	var q := QuadMesh.new()
	var h := _bounds_m.size.y + 8.0
	q.size = Vector2(_rng.randf_range(1.0, 2.2), h)
	q.center_offset = Vector3(0, -h * 0.5, 0)
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := _mat(Color(col.r, col.g, col.b, 0.09))
	m.set_shader_parameter("shaft", 1.0)
	m.render_priority = 1
	mi.material_override = m
	var x := lerpf(_bounds_m.position.x, _bounds_m.end.x, (i + _rng.randf_range(0.2, 0.8)) / 4.0)
	mi.position = Vector3(x, _bounds_m.end.y + 3.0, -_rng.randf_range(2.0, 6.0))
	mi.rotation.z = deg_to_rad(_rng.randf_range(12.0, 22.0))
	add_child(mi)
	return mi

func _make_particles(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Particles_%s" % kind
	var c := _bounds_m.get_center()
	var depth_mid := -4.0
	p.position = Vector3(c.x, c.y, depth_mid)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(_bounds_m.size.x * 0.5 + 4.0, _bounds_m.size.y * 0.5 + 2.0, 3.5)
	p.preprocess = 2.0
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = MDS25DHazards._soft_dot()
	p.gravity = Vector3.ZERO
	p.amount = 80
	p.lifetime = 8.0
	match kind:
		"leaves":
			q.size = Vector2(0.18, 0.12)
			m.albedo_texture = null
			p.gravity = Vector3(0.3, -0.35, 0)
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.4
			p.angular_velocity_min = -90.0
			p.angular_velocity_max = 90.0
			p.color = Color(0.75, 0.7, 0.3)
			p.hue_variation_min = -0.06
			p.hue_variation_max = 0.04
			m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"bubbles":
			q.size = Vector2(0.1, 0.1)
			p.direction = Vector3.UP
			p.spread = 10.0
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 0.9
			p.color = Color(0.75, 0.95, 1.0, 0.6)
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.6
		"embers":
			q.size = Vector2(0.07, 0.07)
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			p.direction = Vector3.UP
			p.spread = 30.0
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 0.9
			p.color = Color(1.0, 0.55, 0.15)
			p.amount = 110
		"snow":
			q.size = Vector2(0.08, 0.08)
			p.gravity = Vector3(0.15, -0.5, 0)
			p.initial_velocity_min = 0.0
			p.initial_velocity_max = 0.2
			p.color = Color(0.95, 0.97, 1.0, 0.85)
			p.amount = 160
		"rain":
			q.size = Vector2(0.02, 0.5)
			m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
			p.direction = Vector3(0.2, -1, 0)
			p.spread = 2.0
			p.initial_velocity_min = 9.0
			p.initial_velocity_max = 12.0
			p.lifetime = 1.6
			p.preprocess = 2.0
			p.color = Color(0.75, 0.8, 0.9, 0.35)
			p.amount = 260
		"spores", "sparkles":
			q.size = Vector2(0.07, 0.07)
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 0.05
			p.initial_velocity_max = 0.25
			p.color = Color(0.7, 1.0, 0.55) if kind == "spores" else Color(0.7, 0.9, 1.0)
		_: # motes
			q.size = Vector2(0.06, 0.06)
			p.direction = Vector3.UP
			p.spread = 180.0
			p.initial_velocity_min = 0.03
			p.initial_velocity_max = 0.15
			p.color = Color(1.0, 0.95, 0.8, 0.55)
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _apply_particle_speed() -> void:
	if _particles:
		_particles.speed_scale = 0.0 if paused else speed

## Moves it on by [param delta] seconds (at [member speed]; nothing while [member paused]) and keeps
## the sky on [param cam].
func tick(delta: float, cam: Camera3D) -> void:
	fit_sky(cam)
	if _sky_vp:
		_sky_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if paused else SubViewport.UPDATE_ALWAYS
	if _particles:
		_particles.speed_scale = 0.0 if paused else speed
	if paused:
		return
	anim_time += delta * speed
	for l in _layers:
		(l.material_override as ShaderMaterial).set_shader_parameter("anim_time", anim_time)
	for s in _shafts:
		(s.material_override as ShaderMaterial).set_shader_parameter("anim_time", anim_time)
	if _flash:
		_next_flash -= delta * speed
		if _next_flash <= 0.0:
			_flash_left = 0.25
			_next_flash = _rng.randf_range(2.5, 7.0)
		_flash_left = maxf(_flash_left - delta * speed, 0.0)
		_flash.light_energy = 6.0 * (_flash_left / 0.25) * (0.6 + 0.4 * sin(_flash_left * 90.0)) if _flash_left > 0.0 else 0.0
