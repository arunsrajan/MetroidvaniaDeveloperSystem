@tool
class_name MDS25DModelCheck
extends RefCounted
## Checks a 3D model before it is used with MDS 2.5D ([MDS25DModel], [member MDS25DView.enemy_models],
## [MDS25DObject], [MDS25DProp]) and says what to fix: whether it is a 3D scene with meshes, how tall
## it is, whether its origin is at its feet, which way it faces, which MDS states have an
## animation, whether its attack animations mark the hit, and the bones attachments can hang from.
## The README's "Importing models" says how to export one so it passes.
## [codeblock]
## var r := MDS25DModelCheck.check("res://models/knight.glb")
## for p in r.problems: print(p)
## [/codeblock]

## The states [MDS25DModel] plays an animation for (lower case, as looked up).
const STATES := ["idle", "run", "jump", "fall", "attack", "hurt", "death", "wallslide", "dash"]
## Names of bones [MDS25DAttachment] points map to.
const POINT_BONES := {
	"hand_r": ["hand_r", "hand.r", "righthand", "right_hand", "hand_right", "mixamorig:righthand"],
	"hand_l": ["hand_l", "hand.l", "lefthand", "left_hand", "hand_left", "mixamorig:lefthand"],
	"head": ["head", "mixamorig:head"],
	"torso": ["spine2", "chest", "spine1", "spine", "mixamorig:spine2"],
	"hips": ["hips", "pelvis", "root", "mixamorig:hips"],
	"foot_r": ["foot_r", "foot.r", "rightfoot", "mixamorig:rightfoot"],
	"foot_l": ["foot_l", "foot.l", "leftfoot", "mixamorig:leftfoot"],
}
## Too many triangles for a character seen this small (a warning, not a problem).
const MANY_TRIANGLES := 60000

## The check of the scene at [param path] (a .glb, .gltf, .blend, .fbx or .tscn): see [method check_scene].
static func check(path: String, p_animations: Dictionary = {}) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {"ok": false, "path": path, "problems": ["%s isn't in the project (or isn't imported yet)." % path], "warnings": [], "notes": []}
	var scene := load(path) as PackedScene
	if not scene:
		return {"ok": false, "path": path, "problems": ["%s isn't a scene: import it as a scene (the default for .glb and .gltf)." % path], "warnings": [], "notes": []}
	var out := check_scene(scene, p_animations)
	out.path = path
	return out

## The names of the animations in [param scene]'s first AnimationPlayer (those embedded in an
## imported .fbx, .glb, .gltf or .blend), without Godot's RESET track; empty if it has none.
static func animation_names(scene: PackedScene) -> PackedStringArray:
	var out := PackedStringArray()
	if not scene:
		return out
	var inst := scene.instantiate()
	if not inst:
		return out
	var ap := inst.find_children("*", "AnimationPlayer", true, false).pop_front() as AnimationPlayer
	if not ap and inst is AnimationPlayer:
		ap = inst
	if ap:
		for a in ap.get_animation_list():
			if a != &"RESET":
				out.append(String(a))
	inst.free()
	return out

## The check of [param scene]: {ok, problems: [what must change], warnings: [what may be wrong],
## notes, height (m), triangles, faces ("+z", "-z", "+x", "-x" or "?"), origin_offset (m, feet to
## origin), animations: [names], states: {state: animation or ""}, attack_hits: {animation: hit time
## or -1}, bones: [names], points: {point: bone}}. [param p_animations] is the model's
## [member MDS25DModel.animations] (state -> animation), if it has one.
static func check_scene(scene: PackedScene, p_animations: Dictionary = {}) -> Dictionary:
	var problems: Array = []
	var warnings: Array = []
	var notes: Array = []
	var out := {"ok": false, "problems": problems, "warnings": warnings, "notes": notes, "height": 0.0, "triangles": 0,
		"faces": "?", "origin_offset": 0.0, "animations": [], "states": {}, "attack_hits": {}, "bones": [], "points": {}}
	var inst := scene.instantiate()
	if not inst is Node3D:
		problems.append("The scene's root is a %s, not a 3D node: MDS 2.5D needs a 3D scene." % (inst.get_class() if inst else "nothing"))
		if inst:
			inst.free()
		return out
	var root := inst as Node3D
	var meshes := MDS25DShapes.meshes_of(root)
	if meshes.is_empty():
		problems.append("It has no meshes: nothing would show.")
	var tris := 0
	for mi in meshes:
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] if arr[Mesh.ARRAY_VERTEX] != null else PackedVector3Array()
				tris += (idx.size() if not idx.is_empty() else verts.size()) / 3
				var m := mi.get_active_material(s)
				if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture == null and (m as BaseMaterial3D).albedo_color == Color.WHITE and not (m as BaseMaterial3D).vertex_color_use_as_albedo:
					if not warnings.has("Some surfaces are plain white with no texture: the texture may not have been exported with the model."):
						warnings.append("Some surfaces are plain white with no texture: the texture may not have been exported with the model.")
	out.triangles = tris
	if tris > MANY_TRIANGLES:
		warnings.append("%d triangles: a lot for a character drawn this small. A lighter version (under %d) draws faster." % [tris, MANY_TRIANGLES])
	var box := MDS25DShapes.bounds_of(root)
	out.height = box.size.y
	if meshes.size() > 0:
		if box.size.y < 0.05:
			problems.append("It is %.3f m tall: probably exported in the wrong units (MDS 2.5D sizes it to the body, but its parts may be lost). Export in metres." % box.size.y)
		elif box.size.y > 100.0:
			warnings.append("It is %.0f m tall: probably exported in centimetres. MDS 2.5D sizes it to the body, but export in metres to be safe." % box.size.y)
		out.origin_offset = box.position.y
		if absf(box.position.y) > box.size.y * 0.08:
			problems.append("Its origin is %.2f m %s its feet: it would float or sink. Put the origin between the feet (y = 0 at the soles)." % [absf(box.position.y), "below" if box.position.y > 0.0 else "above"])
		var centre := box.get_center()
		if Vector2(centre.x, centre.z).length() > maxf(box.size.x, box.size.z) * 0.5:
			warnings.append("Its origin is off to the side of the model: it would stand away from the body. Centre it under the model.")
		# Which way it faces: a character is narrow front to back. Ask a guess from the bones too.
		out.faces = _faces(root, box)
		if out.faces in ["+x", "-x"]:
			warnings.append("It looks %s-facing: MDS 2.5D expects models facing +z (glTF's front). Turn it in your 3D app, or set model_faces_right." % out.faces)
	# Animations.
	var players := root.find_children("*", "AnimationPlayer", true, false)
	var names: Array = []
	if players.is_empty():
		notes.append("No AnimationPlayer: it will be shown still (fine for props and objects).")
	else:
		var ap := players[0] as AnimationPlayer
		for a in ap.get_animation_list():
			names.append(String(a))
		out.animations = names
		var states := {}
		var missing: Array = []
		for st: String in STATES:
			var found := _anim_for(st, names, p_animations)
			states[st] = found
			if found.is_empty() and st in ["idle", "run", "attack"]:
				missing.append(st)
		out.states = states
		if not missing.is_empty():
			warnings.append("No animation for %s: name them so (any case, e.g. Idle, run_loop), or map them in MDS25DModel.animations." % ", ".join(missing))
		var hits := {}
		for a: String in names:
			if a.to_lower().contains("attack") or a.to_lower().contains("slash") or a == str(states.get("attack", "")):
				var anim := ap.get_animation(a)
				var t := MDS25DAttackTiming.hit_time(anim)
				hits[a] = t
				if t < 0.0:
					notes.append("%s has no \"hit\" marker: the hit is timed by the attack's own frames. Add a marker named hit where the blow lands to time it to the animation." % a)
				var loop_mode := anim.loop_mode
				if loop_mode != Animation.LOOP_NONE:
					warnings.append("%s loops: attacks should play once." % a)
		out.attack_hits = hits
		for st in ["idle", "run"]:
			var a := str(states.get(st, ""))
			if not a.is_empty() and ap.get_animation(a).loop_mode == Animation.LOOP_NONE:
				warnings.append("%s doesn't loop: %s should (turn on looping when importing)." % [a, st])
	# Bones.
	var skel := root.find_children("*", "Skeleton3D", true, false).pop_front() as Skeleton3D
	if skel:
		var bones: Array = []
		for i in skel.get_bone_count():
			bones.append(skel.get_bone_name(i))
		out.bones = bones
		var points := {}
		for p: String in POINT_BONES:
			points[p] = bone_for(skel, p)
		out.points = points
		if str(points.hand_r).is_empty():
			notes.append("No right-hand bone found (named like hand_r, RightHand): weapon attachments will hang from the model's root. Set the attachment's point to a bone name.")
	root.free()
	out.ok = problems.is_empty()
	return out

## The animation playing state [param st]: the mapped one, else one named like it.
static func _anim_for(st: String, names: Array, mapped: Dictionary) -> String:
	return anim_for(st, names, mapped)

## The animation of [param names] for [param st] (lower case: "idle", "wallslide", "strike"):
## mapped to it in [param mapped] (any case), named so (any case), or named starting or ending with
## it ("run_loop", "Armature|Idle", "IdleBreathing"); "" if none. The object name an .fbx or .glb
## puts before "|" ("Runner|Airborne") is left out, so it never matches by itself. [MDS25DModel]
## plays by the same rule.
static func anim_for(st: String, names: Array, mapped: Dictionary) -> String:
	for k in mapped:
		if String(k).to_lower() == st and names.has(String(mapped[k])):
			return String(mapped[k])
	for n: String in names:
		if n.to_lower() == st or short_name(n).to_lower() == st:
			return n
	for n: String in names:
		var l := short_name(n).to_lower().replace("_", "").replace("-", "").replace(" ", "")
		if l.begins_with(st) or l.ends_with(st):
			return n
	return ""

## [param anim] without the object name an export puts before "|": "Armature|Idle" -> "Idle".
static func short_name(anim: String) -> String:
	return anim.get_slice("|", anim.get_slice_count("|") - 1)

## The bone of [param skel] that attachment point [param point] means (or a bone name itself), or "".
static func bone_for(skel: Skeleton3D, point: String) -> String:
	if skel.find_bone(point) >= 0:
		return point
	var wanted: Array = POINT_BONES.get(point, [])
	for i in skel.get_bone_count():
		var b := skel.get_bone_name(i)
		var l := b.to_lower().replace(" ", "")
		if wanted.has(l):
			return b
	for i in skel.get_bone_count():
		var b := skel.get_bone_name(i).to_lower()
		for w: String in wanted:
			if b.ends_with(w):
				return skel.get_bone_name(i)
	return ""

static func _faces(root: Node3D, box: AABB) -> String:
	var skel := root.find_children("*", "Skeleton3D", true, false).pop_front() as Skeleton3D
	if skel:
		var hr := bone_for(skel, "hand_r")
		var hl := bone_for(skel, "hand_l")
		if not hr.is_empty() and not hl.is_empty():
			var r := skel.get_bone_global_rest(skel.find_bone(hr)).origin
			var l := skel.get_bone_global_rest(skel.find_bone(hl)).origin
			var side := r - l
			# Facing +z, the right hand is at -x.
			if absf(side.x) > absf(side.z):
				return "+z" if side.x < 0.0 else "-z"
			return "-x" if side.z < 0.0 else "+x"
	if box.size.x > box.size.z * 1.6:
		return "+z"
	if box.size.z > box.size.x * 1.6:
		return "+x"
	return "?"

## One line per problem and warning, for a log or a dock.
static func summary(r: Dictionary) -> String:
	var lines: Array = []
	lines.append("%s: %s (%.2f m tall, %d triangles, %d animations)" % [r.get("path", "model"), "ready" if r.ok else "needs fixing", r.height, r.triangles, r.animations.size()])
	for p in r.problems:
		lines.append("  problem: " + str(p))
	for w in r.warnings:
		lines.append("  warning: " + str(w))
	for n in r.notes:
		lines.append("  note: " + str(n))
	return "\n".join(lines)
