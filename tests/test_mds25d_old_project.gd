extends "res://tests/test_case.gd"
## A project made with 3.7.0 (tests/fixtures/mds25d_3_7_0) runs with its rooms in 3D as they were
## then: every mesh and piece of each room is compared with geometry.json, written by that release.
## Its pictures are compared by tests/gpu/mds25d_rooms.tscn, and open_project.sh in the fixture opens
## it in the editor as a project of its own.

const FIXTURE := "res://tests/fixtures/mds25d_3_7_0/"
## [game scene, room]
const ROOMS := [["game", "Hall"], ["game", "Gallery"], ["game", "Vault"], ["game_scripted", "Hall"], ["game_scripted", "Gallery"]]

func _run() -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE + "geometry.json"))
	for r: Array in ROOMS:
		var key := "%s/%s" % r
		_compare(key, await describe(self, r[0], r[1]), golden[key])

## Room [param room] of the fixture's game [param scene], run under [param parent]: for each 3D node
## its place, and for a mesh its size, color and the sums of its vertices and vertex colors.
static func describe(parent: Node, scene: String, room: String) -> Dictionary:
	var game: MDSWorldGame = (load(FIXTURE + scene + ".tscn") as PackedScene).instantiate()
	parent.add_child(game)
	await game.room_loaded
	if game.current_room != room:
		game.load_room(room, "left1")
		await game.room_loaded
	var built: Node3D = (game.get_node(^"View25D") as MDS25DView).rooms[room]
	var out := {}
	for n: Node in [built] + built.find_children("*", "Node3D", true, false):
		var xf := (n as Node3D).transform
		var nums: Array = [xf.origin.x, xf.origin.y, xf.origin.z, xf.basis.x.x, xf.basis.y.y, xf.basis.z.z, xf.basis.x.z]
		if n is MeshInstance3D:
			var mesh := (n as MeshInstance3D).mesh
			var mat := (n as MeshInstance3D).material_override as StandardMaterial3D
			var box := mesh.get_aabb()
			nums.append_array([box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z])
			nums.append_array([mat.albedo_color.r, mat.uv1_scale.x, mat.roughness, float(mat.disable_receive_shadows), float(n.cast_shadow)])
			for s in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(s)
				var sum := Vector3.ZERO
				for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
					sum += v
				nums.append_array([(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), sum.x, sum.y, sum.z])
				if arrays[Mesh.ARRAY_COLOR]:
					var color := Color(0, 0, 0)
					for c: Color in arrays[Mesh.ARRAY_COLOR]:
						color += c
					nums.append_array([color.r, color.g, color.b])
		out[str(built.get_path_to(n))] = nums
	game.queue_free()
	await parent.get_tree().process_frame
	return out

func _compare(key: String, got: Dictionary, want: Dictionary) -> void:
	check(got.size() == want.size() and got.has_all(want.keys()), "%s: the same nodes as in 3.7.0 (%d, then %d)" % [key, got.size(), want.size()])
	var off: PackedStringArray = []
	for n: String in want:
		var a: Array = got.get(n, [])
		var b: Array = want[n]
		var same := a.size() == b.size()
		for i in mini(a.size(), b.size()):
			same = same and absf(a[i] - b[i]) <= maxf(0.001, absf(b[i]) * 0.00001)
		if not same:
			off.append(n)
	check(off.is_empty(), "%s: every mesh and piece as in 3.7.0 (not %s)" % [key, ", ".join(off)])
