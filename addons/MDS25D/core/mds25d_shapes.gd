@tool
class_name MDS25DShapes
extends RefCounted
## Built-in 3D shapes made in code, so a game looks right in 2.5D before it has 3D art: props
## ([MDS25DProp]: trees, rocks, crystals...), gameplay objects ([MDS25DObject]: pickups, benches,
## doors...). Every shape stands on y = 0, faces +z (toward the camera) and is about one metre
## across unless sized; colors are plain [StandardMaterial3D]s, so an [MDS25DArtStyle] can restyle
## them and [MDS25DGlow] can make them glow.

## The built-in props.
const PROPS := ["tree", "pine", "bush", "rock", "pillar", "crystal", "mushroom", "crate", "grass", "lantern", "stalagmite", "arch", "gear", "cog", "water_wheel"]
## The props that turn: their wheel is a child named [constant SPIN_PART], turning around its own
## z axis (toward the camera) about its hub.
const MACHINES := ["gear", "cog", "water_wheel"]
const SPIN_PART := "Spin"
## Parts that turn by themselves ([method set_spin], [method spin_all]).
const SPIN_GROUP := &"mds25d_spin"
const SPIN_META := &"mds25d_spin"
## On a turning part: how fast it turns now, times its spin (0 stopped; [MDS25DSceneAnimations] sets it).
const SPIN_SCALE_META := &"mds25d_spin_scale"

## A plain material.
static func mat(color: Color, roughness := 0.8, emission := Color(0, 0, 0, 0), energy := 1.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission.a > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m

static func mesh(m: Mesh, material: Material, at := Vector3.ZERO, rot := Vector3.ZERO, scale := Vector3.ONE, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = at
	mi.rotation = rot
	mi.scale = scale
	if not name.is_empty():
		mi.name = name
	return mi

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func cylinder(top: float, bottom: float, height: float, sides := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c

static func sphere(radius: float, segments := 12, rings := 6) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segments
	s.rings = rings
	return s

static func capsule(radius: float, height: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = maxf(height, radius * 2.0)
	c.radial_segments = 10
	c.rings = 3
	return c

## A diamond (eight faces), [param height] tall.
static func gem(width: float, height: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = width * 0.5
	s.height = height
	s.radial_segments = 4
	s.rings = 1
	return s

## A built-in prop ([constant PROPS]) [param size] metres tall, colored [param color] (transparent:
## its own), varied by [param seed].
static func prop(kind: String, size := 1.0, color := Color(0, 0, 0, 0), seed := 0) -> Node3D:
	var root := Node3D.new()
	root.name = kind.capitalize().replace(" ", "")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + seed * 7919
	var h := size
	var c := color
	match kind:
		"tree":
			var leaf := mat(c if c.a > 0.0 else Color("#4f7a3a"))
			root.add_child(mesh(cylinder(h * 0.05, h * 0.08, h * 0.55), mat(Color("#5b4030")), Vector3(0, h * 0.275, 0)))
			for i in 3:
				var r := h * (0.28 - i * 0.05) * rng.randf_range(0.9, 1.1)
				root.add_child(mesh(sphere(r, 10, 6), leaf, Vector3(rng.randf_range(-0.08, 0.08) * h, h * (0.6 + i * 0.16), rng.randf_range(-0.05, 0.05) * h)))
		"pine":
			var leaf := mat(c if c.a > 0.0 else Color("#2f5a3e"))
			root.add_child(mesh(cylinder(h * 0.04, h * 0.06, h * 0.3), mat(Color("#4a3426")), Vector3(0, h * 0.15, 0)))
			for i in 3:
				root.add_child(mesh(cylinder(0.0, h * (0.32 - i * 0.07), h * 0.36, 8), leaf, Vector3(0, h * (0.38 + i * 0.2), 0)))
		"bush":
			var leaf := mat(c if c.a > 0.0 else Color("#5c8a3c"))
			for i in 4:
				root.add_child(mesh(sphere(h * rng.randf_range(0.3, 0.45), 8, 5), leaf, Vector3(rng.randf_range(-0.4, 0.4) * h, h * 0.3, rng.randf_range(-0.2, 0.2) * h)))
		"rock":
			var r := mesh(sphere(h * 0.5, 7, 4), mat(c if c.a > 0.0 else Color("#6b6f76"), 0.95), Vector3(0, h * 0.35, 0), Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.3), Vector3(rng.randf_range(1.0, 1.5), rng.randf_range(0.6, 0.85), rng.randf_range(0.8, 1.2)))
			root.add_child(r)
		"pillar":
			var stone := mat(c if c.a > 0.0 else Color("#8a8478"), 0.9)
			root.add_child(mesh(box(Vector3(h * 0.3, h * 0.08, h * 0.3)), stone, Vector3(0, h * 0.04, 0)))
			root.add_child(mesh(cylinder(h * 0.1, h * 0.11, h * 0.84, 12), stone, Vector3(0, h * 0.5, 0)))
			root.add_child(mesh(box(Vector3(h * 0.3, h * 0.08, h * 0.3)), stone, Vector3(0, h * 0.96, 0)))
		"crystal":
			var glow := c if c.a > 0.0 else Color("#7fd8ff")
			var m := mat(glow.darkened(0.2), 0.2, glow, 1.2)
			for i in 4:
				var s := h * rng.randf_range(0.45, 1.0)
				root.add_child(mesh(gem(s * 0.3, s), m, Vector3(rng.randf_range(-0.2, 0.2) * h, s * 0.4, rng.randf_range(-0.15, 0.15) * h), Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))))
		"mushroom":
			var cap := c if c.a > 0.0 else Color("#c46ad8")
			root.add_child(mesh(cylinder(h * 0.07, h * 0.1, h * 0.6), mat(Color("#e8dcc8")), Vector3(0, h * 0.3, 0)))
			var top := mesh(sphere(h * 0.32, 12, 6), mat(cap, 0.5, cap, 0.8), Vector3(0, h * 0.62, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
			root.add_child(top)
		"crate":
			var wood := mat(c if c.a > 0.0 else Color("#8a6038"))
			root.add_child(mesh(box(Vector3(h, h, h)), wood, Vector3(0, h * 0.5, 0)))
			var band := mat(wood.albedo_color.darkened(0.35))
			for y in [0.15, 0.85]:
				root.add_child(mesh(box(Vector3(h * 1.02, h * 0.08, h * 1.02)), band, Vector3(0, h * y, 0)))
		"grass":
			var g := mat(c if c.a > 0.0 else Color("#6f9a45"))
			for i in 9:
				var bh := h * rng.randf_range(0.5, 1.0)
				root.add_child(mesh(cylinder(0.0, h * 0.04, bh, 4), g, Vector3(rng.randf_range(-0.5, 0.5) * h, bh * 0.5, rng.randf_range(-0.3, 0.3) * h), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))))
		"lantern":
			var light := c if c.a > 0.0 else Color("#ffc46b")
			root.add_child(mesh(cylinder(h * 0.03, h * 0.04, h * 0.85), mat(Color("#3b3532")), Vector3(0, h * 0.425, 0)))
			root.add_child(mesh(box(Vector3(h * 0.16, h * 0.2, h * 0.16)), mat(light, 0.3, light, 3.0), Vector3(0, h * 0.92, 0), Vector3.ZERO, Vector3.ONE, "Light"))
		"stalagmite":
			var stone := mat(c if c.a > 0.0 else Color("#5d5a60"), 0.95)
			root.add_child(mesh(cylinder(0.0, h * 0.22, h, 7), stone, Vector3(0, h * 0.5, 0)))
			root.add_child(mesh(cylinder(0.0, h * 0.12, h * 0.5, 6), stone, Vector3(h * 0.2, h * 0.25, h * 0.05)))
		"arch":
			var stone := mat(c if c.a > 0.0 else Color("#7d766a"), 0.9)
			root.add_child(mesh(box(Vector3(h * 0.18, h, h * 0.25)), stone, Vector3(-h * 0.45, h * 0.5, 0)))
			root.add_child(mesh(box(Vector3(h * 0.18, h, h * 0.25)), stone, Vector3(h * 0.45, h * 0.5, 0)))
			root.add_child(mesh(box(Vector3(h * 1.1, h * 0.16, h * 0.28)), stone, Vector3(0, h * 1.05, 0)))
		"gear":
			# A spoked wooden wheel with teeth and a brass ring, its hub h/2 up.
			var r := h * 0.5
			var wood := mat(c if c.a > 0.0 else Color("#5f5040"), 0.85)
			var brass := mat(Color("#a8843c"), 0.35)
			brass.metallic = 0.6
			var w := _wheel(root, r)
			var sides := 12
			var side := 2.0 * r * tan(PI / sides) + r * 0.02
			for i in sides:
				var a := TAU * i / sides
				w.add_child(mesh(box(Vector3(side, r * 0.14, r * 0.22)), wood, Vector3(cos(a), sin(a), 0) * r * 0.93, Vector3(0, 0, a + PI / 2)))
			for i in 4:
				w.add_child(mesh(box(Vector3(r * 1.8, r * 0.08, r * 0.16)), wood, Vector3.ZERO, Vector3(0, 0, PI * i / 4)))
			for i in 24:
				var a := TAU * (i + 0.5) / 24
				w.add_child(mesh(box(Vector3(r * 0.1, r * 0.14, r * 0.18)), wood, Vector3(cos(a), sin(a), 0) * r * 1.04, Vector3(0, 0, a + PI / 2)))
			var ring := TorusMesh.new()
			ring.inner_radius = r * 0.6
			ring.outer_radius = r * 0.67
			ring.rings = 32
			ring.ring_segments = 8
			w.add_child(mesh(ring, brass, Vector3(0, 0, r * 0.1), Vector3(PI / 2, 0, 0), Vector3.ONE, "Ring"))
			w.add_child(mesh(cylinder(r * 0.14, r * 0.14, r * 0.34, 12), brass, Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3.ONE, "Hub"))
		"cog":
			# A solid iron cog with square teeth, its hub h/2 up.
			var r := h * 0.5
			var iron := mat(c if c.a > 0.0 else Color("#6c6964"), 0.45)
			iron.metallic = 0.7
			var dark := mat(iron.albedo_color.darkened(0.45), 0.6)
			var w := _wheel(root, r)
			w.add_child(mesh(cylinder(r * 0.86, r * 0.86, r * 0.24, 24), iron, Vector3.ZERO, Vector3(PI / 2, 0, 0)))
			for i in 14:
				var a := TAU * i / 14
				w.add_child(mesh(box(Vector3(r * 0.2, r * 0.22, r * 0.24)), iron, Vector3(cos(a), sin(a), 0) * r * 0.92, Vector3(0, 0, a + PI / 2)))
			for i in 5:
				var a := TAU * i / 5
				w.add_child(mesh(cylinder(r * 0.13, r * 0.13, r * 0.26, 10), dark, Vector3(cos(a), sin(a), 0) * r * 0.5, Vector3(PI / 2, 0, 0)))
			w.add_child(mesh(cylinder(r * 0.2, r * 0.2, r * 0.36, 12), dark, Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3.ONE, "Hub"))
		"water_wheel":
			# A wooden wheel with paddles between two rims, its hub h/2 up.
			var r := h * 0.5
			var wood := mat(c if c.a > 0.0 else Color("#6b5038"), 0.9)
			var plank := mat(wood.albedo_color.darkened(0.15), 0.9)
			var w := _wheel(root, r)
			var sides := 16
			var side := 2.0 * r * tan(PI / sides) + r * 0.02
			for z in [-0.22, 0.22]:
				for i in sides:
					var a := TAU * i / sides
					w.add_child(mesh(box(Vector3(side, r * 0.07, r * 0.06)), wood, Vector3(cos(a) * r * 0.9, sin(a) * r * 0.9, z * r * 2.0), Vector3(0, 0, a + PI / 2)))
				for i in 8:
					w.add_child(mesh(box(Vector3(r * 1.8, r * 0.06, r * 0.06)), wood, Vector3(0, 0, z * r * 2.0), Vector3(0, 0, PI * i / 8)))
			for i in sides:
				var a := TAU * (i + 0.5) / sides
				w.add_child(mesh(box(Vector3(r * 0.3, r * 0.04, r * 0.92)), plank, Vector3(cos(a), sin(a), 0) * r * 0.95, Vector3(0, 0, a)))
			w.add_child(mesh(cylinder(r * 0.12, r * 0.12, r * 1.0, 10), plank, Vector3.ZERO, Vector3(PI / 2, 0, 0), Vector3.ONE, "Hub"))
		_:
			root.add_child(mesh(box(Vector3(h, h, h)), mat(c if c.a > 0.0 else Color("#888888")), Vector3(0, h * 0.5, 0)))
	return root

## The turning part of a machine of radius [param r]: its hub r up, with an axle into the wall.
static func _wheel(root: Node3D, r: float) -> Node3D:
	var w := Node3D.new()
	w.name = SPIN_PART
	w.position = Vector3(0, r, 0)
	root.add_child(w)
	root.add_child(mesh(cylinder(r * 0.07, r * 0.07, r * 1.4, 8), mat(Color("#3a3634"), 0.6), Vector3(0, r, -r * 0.7), Vector3(PI / 2, 0, 0), Vector3.ONE, "Axle"))
	return w

## Makes [param node] turn [param degrees_per_second] around its own z axis, every frame that
## [method spin_all] runs (the view runs it). 0 stops it.
static func set_spin(node: Node3D, degrees_per_second: float) -> void:
	if is_zero_approx(degrees_per_second):
		node.remove_meta(SPIN_META)
		if node.is_in_group(SPIN_GROUP):
			node.remove_from_group(SPIN_GROUP)
		return
	node.set_meta(SPIN_META, deg_to_rad(degrees_per_second))
	node.add_to_group(SPIN_GROUP)

## Turns every part of [param tree] that [method set_spin] set turning, by [param delta] s.
static func spin_all(tree: SceneTree, delta: float) -> void:
	if not tree:
		return
	for n in tree.get_nodes_in_group(SPIN_GROUP):
		var n3 := n as Node3D
		if n3:
			n3.rotate_object_local(Vector3.BACK, float(n3.get_meta(SPIN_META, 0.0)) * float(n3.get_meta(SPIN_SCALE_META, 1.0)) * delta)

## Every [MeshInstance3D] under [param node].
static func meshes_of(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for c in node.find_children("*", "MeshInstance3D", true, false):
		out.append(c)
	return out

## The bounds of everything drawn under [param n], in its own space.
static func bounds_of(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var list: Array = n.find_children("*", "VisualInstance3D", true, false)
	if n is VisualInstance3D:
		list.push_front(n)
	for c in list:
		var vi := c as VisualInstance3D
		var xf := Transform3D.IDENTITY
		var at: Node = vi
		while at and at != n:
			if at is Node3D:
				xf = (at as Node3D).transform * xf
			at = at.get_parent()
		if vi == n:
			xf = Transform3D.IDENTITY
		var box_ := xf * vi.get_aabb()
		out = box_ if first else out.merge(box_)
		first = false
	return out
