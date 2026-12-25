@tool
class_name MDS25DSceneImport
extends EditorScenePostImportPlugin
## What MDS 2.5D does to a 3D scene as Godot imports it (a .glb from Blender), so rooms made of many
## copies stay light and share the project's materials:
## - [b]Materials by name:[/b] a material of the file named as one in the project's folder
##   ([code]mds25d/import/materials_folder[/code] in Project Settings: [code]GrassLight[/code] ->
##   [code]res://materials/GrassLight.tres[/code]) is replaced by it. Change that one file and every
##   room follows.
## - [b]Copies together:[/b] linked duplicates in Blender (Alt+D: objects sharing one mesh), [code]mds25d/instance_repeats[/code]
##   or more of them, become one MultiMeshInstance3D for each stretch of [code]mds25d/repeats_chunk[/code]
##   metres, drawn at once: thousands of tufts of grass cost as much as a few objects. Copies with
##   animations, children or a name an animation uses are left as they are.
## - [b]No shadow:[/b] a part whose name holds [code]noshadow[/code] casts none.
##
## Each .glb has the options in its Import dock.

const MATERIALS_SETTING := "mds25d/import/materials_folder"

func _get_import_options(_path: String) -> void:
	add_import_option_advanced(TYPE_STRING, "mds25d/materials_folder", ProjectSettings.get_setting(MATERIALS_SETTING, ""), PROPERTY_HINT_DIR)
	add_import_option_advanced(TYPE_INT, "mds25d/instance_repeats", 8, PROPERTY_HINT_RANGE, "0,1000,1")
	add_import_option_advanced(TYPE_FLOAT, "mds25d/repeats_chunk", 16.0, PROPERTY_HINT_RANGE, "0,1000,0.5")

func _post_process(scene: Node) -> void:
	var folder: Variant = get_option_value("mds25d/materials_folder")
	var least: Variant = get_option_value("mds25d/instance_repeats")
	var chunk: Variant = get_option_value("mds25d/repeats_chunk")
	prepare(scene, str(folder) if folder != null else "", int(least) if least != null else 8, float(chunk) if chunk != null else 16.0)

## Does all of it to [param scene]; returns {materials: replaced, repeats: copies drawn together, groups}.
static func prepare(scene: Node, materials_folder := "", least := 8, chunk := 16.0) -> Dictionary:
	var out := {"materials": use_materials(scene, materials_folder), "repeats": 0, "groups": 0}
	for g in scene.find_children("*noshadow*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if least > 1:
		out.merge(join_repeats(scene, least, chunk), true)
	return out

## Replaces the materials of [param scene]'s meshes by those of the same name in [param folder].
static func use_materials(scene: Node, folder: String) -> int:
	if folder.is_empty():
		return 0
	var n := 0
	var seen := {}
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		if not mesh or seen.has(mesh):
			continue
		seen[mesh] = true
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			var title := mat.resource_name if mat else ""
			for ext: String in ["tres", "res", "material"]:
				var path := folder.path_join("%s.%s" % [title, ext])
				if not title.is_empty() and ResourceLoader.exists(path):
					mesh.surface_set_material(i, load(path))
					n += 1
					break
	return n

## Makes one MultiMeshInstance3D of the copies of each mesh ([param least] or more), for each stretch
## of [param chunk] m (0: one for all of them).
static func join_repeats(scene: Node, least: int, chunk: float) -> Dictionary:
	var moved := _animated_names(scene)
	var by_mesh := {}
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.mesh or mi.get_child_count() > 0 or mi.skin or moved.has(String(mi.name)):
			continue
		by_mesh.get_or_add(mi.mesh, []).append(mi)
	var copies := 0
	var groups := 0
	for mesh: Mesh in by_mesh:
		var all: Array = by_mesh[mesh]
		if all.size() < least:
			continue
		var by_place := {}
		for mi: MeshInstance3D in all:
			var at := _in_scene(mi, scene)
			by_place.get_or_add(floori(at.origin.x / chunk) if chunk > 0.0 else 0, []).append([mi, at])
		for k: int in by_place:
			var some: Array = by_place[k]
			var first := some[0][0] as MeshInstance3D
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = some.size()
			var box := AABB()
			# Set as one buffer: an import with no window (--headless) keeps nothing else.
			var rows := PackedFloat32Array()
			for i in some.size():
				var t: Transform3D = some[i][1]
				for r in 3:
					rows.append_array([t.basis.x[r], t.basis.y[r], t.basis.z[r], t.origin[r]])
				var b: AABB = some[i][1] * mesh.get_aabb()
				box = b if i == 0 else box.merge(b)
			mm.buffer = rows
			mm.custom_aabb = box.grow(0.6) # what sways stays inside
			var node := MultiMeshInstance3D.new()
			node.name = "%s_Many" % String(first.name).rstrip("0123456789_.")
			node.multimesh = mm
			node.cast_shadow = first.cast_shadow
			scene.add_child(node, true)
			node.owner = scene
			groups += 1
			copies += some.size()
		for mi: MeshInstance3D in all:
			mi.get_parent().remove_child(mi)
			mi.free()
	return {"repeats": copies, "groups": groups}

static func _in_scene(n: Node3D, scene: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p and p != scene:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

static func _animated_names(scene: Node) -> Dictionary:
	var out := {}
	for ap in scene.find_children("*", "AnimationPlayer", true, false):
		for a in (ap as AnimationPlayer).get_animation_list():
			var anim := (ap as AnimationPlayer).get_animation(a)
			for t in anim.get_track_count():
				for part in String(anim.track_get_path(t)).get_slice(":", 0).split("/"):
					out[part] = true
	return out
