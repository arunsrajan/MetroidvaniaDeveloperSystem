@tool
class_name MDS25DShapes
extends RefCounted
## Built-in 3D shapes made in code, so a game looks right in 2.5D before it has 3D art: props
## ([MDS25DProp]: trees, rocks, crystals...), gameplay objects ([MDS25DObject]: pickups, benches,
## doors...). Every shape stands on y = 0, faces +z (toward the camera) and is about one metre
## across unless sized; colors are plain [StandardMaterial3D]s, so an [MDS25DArtStyle] can restyle
## them and [MDS25DGlow] can make them glow.

## The built-in props.
const PROPS := ["tree", "pine", "bush", "rock", "pillar", "crystal", "mushroom", "crate", "grass", "lantern", "stalagmite", "arch"]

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
		_:
			root.add_child(mesh(box(Vector3(h, h, h)), mat(c if c.a > 0.0 else Color("#888888")), Vector3(0, h * 0.5, 0)))
	return root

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
