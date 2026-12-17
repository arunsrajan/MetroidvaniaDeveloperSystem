@tool
class_name MDS25DGlow
extends RefCounted
## Glow for 3D things under MDS-SRP. A mesh marked glowing is also on 3D render layer 2 (the glow
## layer): [MDS25DView] gives the pipeline's emissive layer a camera that sees only that layer, so
## MDS-SRP's bloom treats it like a glowing sprite. Without a pipeline the emission still shows,
## and Godot's own glow (an Environment with glow on) picks it up.

## The 3D render layer of glowing meshes (layer 2).
const LAYER := 1 << 1

## Marks every mesh under [param node] glowing, with an emission of [param color] at [param energy].
static func mark(node: Node, color := Color(1, 0.85, 0.5), energy := 2.0) -> int:
	var n := 0
	var list: Array = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		list.append(node)
	for c in list:
		var g := c as GeometryInstance3D
		g.layers |= LAYER
		var m := g.material_override as StandardMaterial3D
		if not m and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (g as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
		m = m.duplicate() as StandardMaterial3D if m else StandardMaterial3D.new()
		if m:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = energy
			g.material_override = m
		n += 1
	return n

## Whether [param g] glows.
static func is_glowing(g: VisualInstance3D) -> bool:
	return (g.layers & LAYER) != 0
