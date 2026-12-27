@tool
class_name MDS25DArtStyle
extends Resource
## One look for everything MDS 2.5D draws in 3D, so built-in shapes, your models and the rooms
## built from collision all match: flat toon bands of light, and an outline. Set it on
## [member MDS25DView.art_style]; the view restyles rooms, props, objects and characters as it
## makes them ([method apply]). Each material keeps its colors, textures, vertex colors and glow.

enum Shading { STANDARD, TOON }

const TOON := preload("res://addons/MDS25D/shaders/mds25d_toon.gdshader")
const OUTLINE := preload("res://addons/MDS25D/shaders/mds25d_outline.gdshader")

## STANDARD: Godot's own lighting (only the outline changes); TOON: bands of light.
@export var shading: Shading = Shading.TOON
## How many bands of light (toon).
@export_range(1, 8) var bands := 3
## How dark the shaded side is (0 black, 1 no shading).
@export_range(0.0, 1.0, 0.01) var shade := 0.35
## A light edge on the silhouette (0 none).
@export_range(0.0, 1.0, 0.01) var rim := 0.25
@export_group("Outline")
@export var outline := true
@export var outline_color := Color(0.06, 0.05, 0.08)
## How thick the outline is (m).
@export_range(0.0, 0.2, 0.001) var outline_width := 0.025
## Rooms built from collision get no outline (their flat faces don't outline well).
@export var outline_rooms := false

## A toon style with an outline.
static func toon_outline() -> MDS25DArtStyle:
	return MDS25DArtStyle.new()

## Restyles every mesh under [param node]. [param room]: it is a room built from collision.
func apply(node: Node, room := false) -> int:
	var n := 0
	for mi in MDS25DShapes.meshes_of(node):
		_style(mi, room)
		n += 1
	for c in node.find_children("*", "MultiMeshInstance3D", true, false):
		if c.has_meta(MDS25DScatterRule.META):
			_style_many(c as MultiMeshInstance3D, room)
			n += 1
	return n

## Styles what an [MDS25DScatterRule] draws many at once.
func _style_many(mi: MultiMeshInstance3D, room: bool) -> void:
	var with_outline := outline and outline_width > 0.0 and (outline_rooms or not room)
	if mi.material_override:
		mi.material_override = to_style(mi.material_override, with_outline)
		return
	var mesh := mi.multimesh.mesh.duplicate() as Mesh
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		mesh.surface_set_material(i, to_style(m if m else StandardMaterial3D.new(), with_outline))
	mi.multimesh.mesh = mesh

func _style(mi: MeshInstance3D, room: bool) -> void:
	if not mi.mesh:
		return
	var with_outline := outline and outline_width > 0.0 and (outline_rooms or not room)
	if mi.material_override:
		mi.material_override = to_style(mi.material_override, with_outline)
	else:
		for i in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(i)
			if not m:
				m = mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, to_style(m if m else StandardMaterial3D.new(), with_outline))

## [param m] in this style: a toon material with its colors (from a [BaseMaterial3D]), and an
## outline pass. Other materials keep their shader and only get the outline.
func to_style(m: Material, with_outline := true) -> Material:
	if m.has_meta(&"mds25d_styled"):
		return m
	var out: Material = m
	if shading == Shading.TOON and m is BaseMaterial3D and not m.has_meta(&"mds25d_toon"):
		var b := m as BaseMaterial3D
		var t := ShaderMaterial.new()
		t.shader = TOON
		t.set_shader_parameter(&"albedo", b.albedo_color)
		if b.albedo_texture:
			t.set_shader_parameter(&"texture_albedo", b.albedo_texture)
			t.set_shader_parameter(&"use_texture", true)
			t.set_shader_parameter(&"use_triplanar", b.uv1_triplanar)
			t.set_shader_parameter(&"triplanar_scale", b.uv1_scale.x)
		t.set_shader_parameter(&"use_vertex_color", b.vertex_color_use_as_albedo)
		if b.emission_enabled:
			t.set_shader_parameter(&"emission", b.emission)
			t.set_shader_parameter(&"emission_energy", b.emission_energy_multiplier)
		t.set_shader_parameter(&"bands", float(bands))
		t.set_shader_parameter(&"shade", shade)
		t.set_shader_parameter(&"rim", rim)
		t.set_shader_parameter(&"roughness_value", b.roughness)
		t.set_meta(&"mds25d_toon", true)
		out = t
	elif with_outline:
		out = m.duplicate()
	if with_outline and not out.next_pass:
		var o := ShaderMaterial.new()
		o.shader = OUTLINE
		o.set_shader_parameter(&"outline_color", outline_color)
		o.set_shader_parameter(&"width", outline_width)
		out.next_pass = o
	out.set_meta(&"mds25d_styled", true)
	return out
