extends RefCounted
## A 3D room scene with clips made the way Blender exports them to a .glb: one AnimationPlayer with
## a clip for each moving part (WheelSpin, VineSway, GateOpen), every clip also holding the other
## parts still (one key each), so only one could play at a time as it is.

const WHEEL_TURN := TAU ## WheelSpin turns the wheel once in 2 s
const GATE_RISE := 3.0 ## GateOpen lifts the gate 3 m in 1 s
const SWAY := 0.3 ## VineSway leans the vine up to 0.3 rad in 2 s

static func make() -> Node3D:
	var root := Node3D.new()
	root.name = "Mill"
	for n in ["Wheel", "Vine", "Gate"]:
		var part := Node3D.new()
		part.name = n
		root.add_child(part)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var box := BoxMesh.new()
	mi.mesh = box
	root.get_node("Wheel").add_child(mi)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"WheelSpin", _clip(2.0, "Wheel"))
	lib.add_animation(&"VineSway", _clip(2.0, "Vine"))
	lib.add_animation(&"GateOpen", _clip(1.0, "Gate"))
	ap.add_animation_library(&"", lib)
	return root

## A clip that moves [param part] and holds the other two parts still.
static func _clip(seconds: float, part: String) -> Animation:
	var a := Animation.new()
	a.length = seconds
	for other in ["Wheel", "Vine", "Gate"]:
		var rot := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(rot, NodePath(other))
		var pos := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(pos, NodePath(other))
		if other != part:
			a.rotation_track_insert_key(rot, 0.0, Quaternion.IDENTITY)
			a.position_track_insert_key(pos, 0.0, Vector3.ZERO)
			continue
		match part:
			"Wheel":
				for i in 9:
					var t := seconds * i / 8.0
					a.rotation_track_insert_key(rot, t, Quaternion(Vector3.BACK, WHEEL_TURN * i / 8.0))
				a.position_track_insert_key(pos, 0.0, Vector3.ZERO)
			"Vine":
				for i in 9:
					var t := seconds * i / 8.0
					a.rotation_track_insert_key(rot, t, Quaternion(Vector3.BACK, SWAY * sin(TAU * i / 8.0)))
				a.position_track_insert_key(pos, 0.0, Vector3.ZERO)
			"Gate":
				a.rotation_track_insert_key(rot, 0.0, Quaternion.IDENTITY)
				a.position_track_insert_key(pos, 0.0, Vector3.ZERO)
				a.position_track_insert_key(pos, seconds, Vector3(0, GATE_RISE, 0))
	return a

## Saves the scene at [param path] (a .tscn) and returns it.
static func save(path: String) -> PackedScene:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var root := make()
	for c in root.find_children("*", "", true, false):
		c.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, path)
	root.free()
	return load(path) as PackedScene
