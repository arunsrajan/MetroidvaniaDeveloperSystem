@tool
class_name MDS25DHazards
extends RefCounted
## The 3D looks of MDS's hazards ([MDSHazard]) in MDS 2.5D, shown by an [MDS25DObject] of kind
## [code]hazard[/code]: a row of steel spikes or briar thorns that sink into the floor while off and
## shoot up when on, a dark pit, a spinning saw blade (on its rail when it travels), a laser between
## two emitters, a fire jet with flames, sparks and light, a spiked crusher block on its rod, and an
## electric fence crackling between two posts. Each shows the hazard's state: off, warning (the
## spikes rattle half out, the laser flickers, the jet's pilot light flares, the fence sparks) and on.

## How deep into the screen a hazard reaches (m), centred on the play plane.
const DEPTH := 0.9

## The 3D of [param h], [param ppm] px a metre; centred where the hazard's middle is.
static func make(h: MDSHazard, ppm: float) -> Node3D:
	var S := MDS25DShapes
	var root := Node3D.new()
	root.name = "Hazard"
	var sz := h.size / ppm
	var w := sz.x
	var ht := sz.y
	var c := h.color
	var moving := Node3D.new()
	moving.name = "Moving"
	match h.look:
		MDSHazard.Look.SPIKES, MDSHazard.Look.THORNS:
			var thorns := h.look == MDSHazard.Look.THORNS
			var base_col := Color(0.25, 0.22, 0.2) if not thorns else Color(0.2, 0.16, 0.1)
			root.add_child(S.mesh(S.box(Vector3(w, ht * 0.18, DEPTH)), S.mat(base_col), Vector3(0, -ht * 0.5 + ht * 0.09, 0)))
			# The spikes stand on the floor; they shoot up out of it by their scale.
			moving.position.y = -ht * 0.5
			root.add_child(moving)
			var metal := S.mat(c, 0.35) if not thorns else S.mat(Color(0.3, 0.42, 0.2), 0.9)
			var n := maxi(1, int(round(w / (16.0 / ppm))))
			var rows := 2 if not thorns else 3
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(h.name)
			for row in rows:
				var z := lerpf(-DEPTH * 0.3, DEPTH * 0.3, (row + 0.5) / rows) if rows > 1 else 0.0
				for i in n:
					var x := lerpf(-w * 0.5, w * 0.5, (i + 0.5) / n) + (w / n * 0.5 if row % 2 == 1 else 0.0)
					if x > w * 0.5:
						continue
					var sh := ht * (1.0 if not thorns else rng.randf_range(0.7, 1.15))
					var rot := Vector3.ZERO if not thorns else Vector3(rng.randf_range(-0.35, 0.35), rng.randf(), rng.randf_range(-0.35, 0.35))
					moving.add_child(S.mesh(S.cylinder(0.0, w / n * 0.45, sh, 6), metal, Vector3(x, sh * 0.5, z), rot))
		MDSHazard.Look.PIT:
			root.add_child(S.mesh(S.box(Vector3(w, ht, DEPTH * 1.6)), S.mat(Color(0.02, 0.02, 0.03), 1.0), Vector3.ZERO))
		MDSHazard.Look.SAW:
			var r := minf(w, ht) * 0.5
			if h.travel != Vector2.ZERO:
				var rail := Node3D.new()
				rail.name = "Rail"
				root.add_child(rail)
				var t3 := Vector3(h.travel.x, -h.travel.y, 0.0) / ppm
				var slot := S.mesh(S.box(Vector3(t3.length() + r * 0.6, r * 0.3, 0.12)), S.mat(Color(0.12, 0.11, 0.1)), t3 * 0.5 + Vector3(0, 0, -0.12), Vector3(0, 0, atan2(t3.y, t3.x)))
				rail.add_child(slot)
			root.add_child(moving)
			var steel := S.mat(c, 0.25)
			moving.add_child(S.mesh(S.cylinder(r * 0.8, r * 0.8, 0.05, 24), steel, Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
			for k in 16:
				var a := TAU * k / 16.0
				moving.add_child(S.mesh(S.cylinder(0.0, r * 0.14, r * 0.3, 4), steel, Vector3(cos(a), sin(a), 0) * r * 0.85, Vector3(0, 0, a - PI * 0.5)))
			moving.add_child(S.mesh(S.cylinder(r * 0.22, r * 0.22, 0.12, 12), S.mat(Color(0.2, 0.18, 0.18), 0.6), Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
		MDSHazard.Look.LASER:
			var horiz := w >= ht
			var length := w if horiz else ht
			var thick := minf(w, ht)
			var beam_col := h.laser_color()
			var dir := Vector3(1, 0, 0) if horiz else Vector3(0, 1, 0)
			var case_mat := S.mat(Color(0.28, 0.28, 0.32), 0.5)
			for s in [-1.0, 1.0]:
				var at: Vector3 = dir * length * 0.5 * s
				root.add_child(S.mesh(S.box(Vector3(0.22, 0.22, 0.3)), case_mat, at))
				root.add_child(S.mesh(S.sphere(0.07), S.mat(beam_col, 0.2, beam_col, 3.0), at - dir * 0.11 * s, Vector3.ZERO, Vector3.ONE, "Lens"))
			root.add_child(moving)
			var beam := S.mesh(S.cylinder(thick * 0.3, thick * 0.3, length - 0.2, 8), _glow_mat(beam_col, 4.0), Vector3.ZERO, Vector3(0, 0, PI * 0.5) if horiz else Vector3.ZERO, Vector3.ONE, "Beam")
			moving.add_child(beam)
			moving.add_child(S.mesh(S.cylinder(thick * 0.1, thick * 0.1, length - 0.2, 6), _glow_mat(Color(1, 0.95, 0.95), 6.0), Vector3.ZERO, beam.rotation, Vector3.ONE, "Core"))
			MDS25DGlow.mark(moving, beam_col, 4.0)
			var light := OmniLight3D.new()
			light.name = "Light"
			light.light_color = beam_col
			light.omni_range = maxf(length * 0.6, 1.5)
			light.light_energy = 1.2
			moving.add_child(light)
		MDSHazard.Look.FLAME:
			root.add_child(S.mesh(S.cylinder(0.12, 0.16, 0.2, 10), S.mat(Color(0.25, 0.22, 0.21), 0.5), Vector3(0, -ht * 0.5 + 0.1, 0)))
			root.add_child(moving)
			var fire := CPUParticles3D.new()
			fire.name = "Fire"
			fire.amount = 48
			fire.lifetime = 0.5
			fire.position = Vector3(0, -ht * 0.5 + 0.2, 0)
			fire.direction = Vector3.UP
			fire.spread = 8.0
			fire.gravity = Vector3.ZERO
			fire.initial_velocity_min = ht / 0.5 * 0.8
			fire.initial_velocity_max = ht / 0.5 * 1.1
			fire.scale_amount_min = w * 0.5
			fire.scale_amount_max = w * 0.9
			fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			fire.emission_sphere_radius = 0.06
			var curve := Curve.new()
			curve.add_point(Vector2(0, 0.6))
			curve.add_point(Vector2(0.3, 1.0))
			curve.add_point(Vector2(1, 0.1))
			fire.scale_amount_curve = curve
			var grad := Gradient.new()
			grad.set_color(0, Color(1.0, 0.85, 0.4, 0.9))
			grad.set_color(1, Color(0.5, 0.08, 0.0, 0.0))
			grad.add_point(0.35, Color(1.0, 0.45, 0.08, 0.8))
			fire.color_ramp = grad
			var quad := QuadMesh.new()
			quad.size = Vector2(1, 1)
			var fm := StandardMaterial3D.new()
			fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			fm.vertex_color_use_as_albedo = true
			fm.albedo_texture = _soft_dot()
			quad.material = fm
			fire.mesh = quad
			fire.emitting = false
			moving.add_child(fire)
			var pilot := S.mesh(S.sphere(0.05), _glow_mat(Color(0.4, 0.7, 1.0), 3.0), Vector3(0, -ht * 0.5 + 0.24, 0), Vector3.ZERO, Vector3.ONE, "Pilot")
			root.add_child(pilot)
			var light := OmniLight3D.new()
			light.name = "Light"
			light.light_color = Color(1.0, 0.55, 0.2)
			light.omni_range = maxf(ht * 1.4, 2.0)
			light.position = Vector3(0, 0, 0.3)
			moving.add_child(light)
		MDSHazard.Look.CRUSHER:
			root.add_child(moving)
			var stone := S.mat((Color(0.42, 0.4, 0.43) if c.is_equal_approx(Color(0.78, 0.78, 0.82)) else c).darkened(0.1), 0.7)
			moving.add_child(S.mesh(S.box(Vector3(w, ht, DEPTH)), stone, Vector3.ZERO))
			var teeth := S.mat(Color(0.6, 0.58, 0.56), 0.35)
			var n := maxi(1, int(round(w / (20.0 / ppm))))
			for i in n:
				for z in [-DEPTH * 0.25, DEPTH * 0.25]:
					moving.add_child(S.mesh(S.cylinder(w / n * 0.42, 0.0, 10.0 / ppm * 1.6, 6), teeth, Vector3(lerpf(-w * 0.5, w * 0.5, (i + 0.5) / n), -ht * 0.5 - 10.0 / ppm * 0.8, z)))
			var rod_len := h.travel.length() / ppm + 4.0
			moving.add_child(S.mesh(S.cylinder(0.12, 0.12, rod_len, 10), S.mat(Color(0.35, 0.33, 0.32), 0.4), Vector3(0, ht * 0.5 + rod_len * 0.5, 0)))
		MDSHazard.Look.ELECTRIC:
			var post := S.mat(Color(0.3, 0.3, 0.34), 0.5)
			for s in [-1.0, 1.0]:
				root.add_child(S.mesh(S.box(Vector3(0.12, ht, 0.16)), post, Vector3(w * 0.5 * s, 0, 0)))
				root.add_child(S.mesh(S.sphere(0.08), _glow_mat(Color(0.5, 0.8, 1.0), 2.0), Vector3(w * 0.5 * s, ht * 0.5, 0)))
			root.add_child(moving)
			var arcs := MeshInstance3D.new()
			arcs.name = "Arcs"
			arcs.mesh = ImmediateMesh.new()
			arcs.material_override = _glow_mat(Color(0.6, 0.85, 1.0), 5.0)
			arcs.layers |= MDS25DGlow.LAYER
			moving.add_child(arcs)
			var light := OmniLight3D.new()
			light.name = "Light"
			light.light_color = Color(0.5, 0.75, 1.0)
			light.omni_range = maxf(w, 2.0)
			moving.add_child(light)
		_:
			root.add_child(moving)
	root.set_meta(&"mds25d_hazard_size", sz)
	return root

## Shows [param h]'s state on its 3D [param root] ([method make]), [param time] s since it was
## made, [param dt] s since the last frame.
static func show_state(root: Node3D, h: MDSHazard, time: float, dt: float, ppm: float) -> void:
	if not root or not is_instance_valid(h):
		return
	var moving := root.get_node_or_null(^"Moving") as Node3D
	if not moving:
		return
	var on := h.is_on()
	var warn := h.is_warning()
	var sz: Vector2 = root.get_meta(&"mds25d_hazard_size", h.size / ppm)
	var k := clampf(dt * 14.0, 0.0, 1.0)
	match h.look:
		MDSHazard.Look.SPIKES, MDSHazard.Look.THORNS:
			# Off they are stubs in the floor, warning half out and rattling, on all the way up.
			var target := 1.0 if on else (0.45 if warn else 0.08)
			moving.scale.y = lerpf(moving.scale.y, target, k if on else k * 0.6)
			moving.position.x = sin(time * 70.0) * 0.012 if warn else 0.0
		MDSHazard.Look.SAW:
			if on:
				moving.rotation.z -= dt * 18.0
			var rail := root.get_node_or_null(^"Rail") as Node3D
			if rail:
				# The rail stays where the saw was placed; the saw runs along it.
				var off := (h.position - h.home()) / ppm
				rail.position = Vector3(-off.x, off.y, 0.0)
		MDSHazard.Look.LASER:
			var flicker := warn and int(time * 18.0) % 2 == 0
			moving.visible = on or flicker
			var beam := moving.get_node_or_null(^"Beam") as Node3D
			if beam:
				var thin := 0.25 if (warn and not on) else (1.0 + 0.08 * sin(time * 40.0))
				beam.scale = Vector3(thin, 1.0, thin)
			var light := moving.get_node_or_null(^"Light") as OmniLight3D
			if light:
				light.light_energy = 1.2 if on else 0.3
		MDSHazard.Look.FLAME:
			var fire := moving.get_node_or_null(^"Fire") as CPUParticles3D
			if fire and fire.emitting != on:
				fire.emitting = on
			var light := moving.get_node_or_null(^"Light") as OmniLight3D
			if light:
				var want := (1.4 + 0.4 * sin(time * 23.0) + 0.2 * sin(time * 37.0)) if on else 0.0
				light.light_energy = lerpf(light.light_energy, want, k)
			var pilot := root.get_node_or_null(^"Pilot") as Node3D
			if pilot:
				pilot.scale = Vector3.ONE * ((2.2 + sin(time * 30.0) * 0.4) if warn else 1.0)
		MDSHazard.Look.ELECTRIC:
			var arcs := moving.get_node_or_null(^"Arcs") as MeshInstance3D
			var show := on or (warn and int(time * 14.0) % 3 == 0)
			if arcs:
				arcs.visible = show
				if show:
					_draw_arcs(arcs.mesh as ImmediateMesh, sz, int(time * 24.0))
			var light := moving.get_node_or_null(^"Light") as OmniLight3D
			if light:
				light.light_energy = (0.8 + randf() * 0.8) if show else 0.0

static func _draw_arcs(im: ImmediateMesh, sz: Vector2, seed: int) -> void:
	im.clear_surfaces()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for line in 3:
		var y := lerpf(-sz.y * 0.4, sz.y * 0.4, (line + 0.5) / 3.0) + rng.randf_range(-0.05, 0.05)
		im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for s in 13:
			var x := lerpf(-sz.x * 0.5 + 0.06, sz.x * 0.5 - 0.06, s / 12.0)
			var jitter := 0.0 if s == 0 or s == 12 else rng.randf_range(-0.09, 0.09)
			im.surface_add_vertex(Vector3(x, y + jitter, rng.randf_range(-0.03, 0.03)))
		im.surface_end()

static func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

static var _dot: GradientTexture2D

static func _soft_dot() -> GradientTexture2D:
	if _dot:
		return _dot
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_dot = GradientTexture2D.new()
	_dot.gradient = g
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.width = 64
	_dot.height = 64
	return _dot
