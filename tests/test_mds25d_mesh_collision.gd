extends "res://tests/test_case.gd"
## MDS25DMeshCollision: 2D collision cut from a room's 3D scene at the play plane.
## - a box mesh crossing the plane becomes its rectangle, in px from the scene's origin (y down);
## - a ring (rock with a cave carved in it) becomes rock around a hole, split so it can collide;
## - overlapping pieces are joined; what is behind the plane, and open faces, are left out;
## - collision shapes (Blender's -col objects) are cut in place of meshes; "platform" is one-way;
## - bake() puts one StaticBody2D in the room's 2D scene, in place of the last one.

const PPM := 64.0

func _run() -> void:
	_box()
	_ring()
	_joined_and_skipped()
	_shapes()
	_bake()

## Side walls of [param poly] (metres, y up) from z0 to z1: all a cut at a depth between them sees.
static func walls(poly: PackedVector2Array, z0: float, z1: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		out.append_array([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1)])
		out.append_array([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)])
	return out

static func mesh_node(faces: PackedVector3Array, name := "Rock") -> MeshInstance3D:
	var am := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = am
	return mi

static func rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])

static func area(polys: Array) -> float:
	var a := 0.0
	for p: PackedVector2Array in polys:
		a += absf(MDS25DMeshCollision._area(p))
	return a

static func bounds(polys: Array) -> Rect2:
	var r := Rect2((polys[0] as PackedVector2Array)[0], Vector2.ZERO)
	for p: PackedVector2Array in polys:
		for q in p:
			r = r.expand(q)
	return r

func _box() -> void:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2, 1, 4)
	mi.mesh = box
	mi.position = Vector3(3, 1.5, 0.5)
	root.add_child(mi)
	var got := MDS25DMeshCollision.polygons(root, PPM)
	check(got.source == "meshes", "with no collision shapes it cuts the meshes")
	check(got.solids.size() == 1, "a box crossing the play plane is one shape (%d)" % got.solids.size())
	var b := bounds(got.solids)
	check(b.position.is_equal_approx(Vector2(128, -128)) and b.size.is_equal_approx(Vector2(128, 64)), "...its rectangle in px from the scene's origin, y down (%s)" % b)
	mi.position.z = -3.0
	check(MDS25DMeshCollision.polygons(root, PPM).solids.is_empty(), "a box behind the play plane is scenery: no collision")
	check(MDS25DMeshCollision.polygons(root, PPM, -3.0).solids.size() == 1, "...unless the plane is cut at its depth")
	root.free()

func _ring() -> void:
	var root := Node3D.new()
	var faces := walls(rect(0, 0, 10, 6), -1, 1)
	faces.append_array(walls(rect(2, 2, 8, 4), -1, 1))
	root.add_child(mesh_node(faces))
	var got := MDS25DMeshCollision.polygons(root, PPM)
	check(got.solids.size() >= 2, "rock with a cave carved in it is split around the cave (%d pieces)" % got.solids.size())
	check(is_equal_approx(area(got.solids), (60.0 - 12.0) * PPM * PPM), "...covering the rock and not the cave (%s px²)" % area(got.solids))
	var cave := Vector2(5, -3) * PPM
	var inside := false
	for p: PackedVector2Array in got.solids:
		if Geometry2D.is_point_in_polygon(cave, p):
			inside = true
	check(not inside, "...so the player can stand in the cave")
	for p: PackedVector2Array in got.solids:
		check(not Geometry2D.decompose_polygon_in_convex(p).is_empty(), "...each piece a shape a CollisionPolygon2D can fill")
	root.free()

func _joined_and_skipped() -> void:
	var root := Node3D.new()
	var faces := walls(rect(0, 0, 4, 1), -1, 1)
	faces.append_array(walls(rect(3, 0, 7, 1), -0.5, 0.5))
	root.add_child(mesh_node(faces))
	var plane := PackedVector3Array([Vector3(10, 0, -1), Vector3(12, 0, -1), Vector3(12, 0, 1)])
	root.add_child(mesh_node(plane, "Plane"))
	var got := MDS25DMeshCollision.polygons(root, PPM)
	check(got.solids.size() == 1 and is_equal_approx(area(got.solids), 7.0 * PPM * PPM), "overlapping pieces become one shape (%d, %s px²)" % [got.solids.size(), area(got.solids)])
	check(got.open == 1, "a face with no thickness can't be cut into a shape and is counted (%d)" % got.open)
	root.free()

func _shapes() -> void:
	var root := Node3D.new()
	root.add_child(mesh_node(walls(rect(0, 0, 20, 20), -1, 1), "Art"))
	var body := StaticBody3D.new()
	body.name = "Floor"
	root.add_child(body)
	var floor := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 2)
	floor.shape = box
	floor.position = Vector3(5, -0.5, 0)
	body.add_child(floor)
	var ledge_body := StaticBody3D.new()
	ledge_body.name = "LedgePlatform"
	root.add_child(ledge_body)
	var ledge := CollisionShape3D.new()
	var lb := BoxShape3D.new()
	lb.size = Vector3(2, 0.25, 1)
	ledge.shape = lb
	ledge.position = Vector3(4, 3, 0)
	ledge_body.add_child(ledge)
	var pillar := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = 3.0
	pillar.shape = cyl
	pillar.position = Vector3(8, 1.5, 0)
	body.add_child(pillar)
	var tri := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.set_faces(walls(rect(12, 0, 14, 2), -1, 1))
	tri.shape = concave
	body.add_child(tri)
	var got := MDS25DMeshCollision.polygons(root, PPM)
	check(got.source == "collision", "with collision shapes it cuts them, not the meshes drawn")
	check(got.platforms.size() == 1, "a shape named for a platform is one-way (%d)" % got.platforms.size())
	var pb := bounds(got.platforms)
	check(pb.size.is_equal_approx(Vector2(128, 16)), "...a 2 m by 0.25 m ledge (%s)" % pb.size)
	var b := bounds(got.solids)
	check(b.position.is_equal_approx(Vector2(0, -192)) and is_equal_approx(b.end.x, 14 * PPM) and is_equal_approx(b.end.y, 64.0), "floor box, cylinder (3 m tall) and concave shape are cut too (%s)" % b)
	check(MDS25DMeshCollision.polygons(root, PPM, 0.0, "meshes").solids.size() == 1, "source meshes cuts the art instead")
	root.free()

func _bake() -> void:
	var packed := PackedScene.new()
	var root := Node3D.new()
	root.name = "Hall"
	var mi := mesh_node(walls(rect(0, 0, 10, 1), -1, 1), "Floor")
	root.add_child(mi)
	mi.owner = root
	var ledge := mesh_node(walls(rect(2, 3, 4, 3.25), -1, 1), "OneWay_Ledge")
	root.add_child(ledge)
	ledge.owner = root
	packed.pack(root)
	root.free()
	var room := Node2D.new()
	room.name = "Room"
	var got := MDS25DMeshCollision.bake(room, packed, PPM)
	var body := MDS25DMeshCollision.body_of(room)
	check(body != null and got.body == body and body.name == MDS25DMeshCollision.BODY_NAME, "bake puts one body in the room")
	check(got.solids == 1 and got.platforms == 1 and body.get_child_count() == 2, "...a solid and a one-way platform (%s)" % got)
	var plat := body.get_node("Platform") as CollisionPolygon2D
	check(plat and plat.one_way_collision and body.collision_layer == MDSStampCollision.LAYER, "...the platform one-way, on the world's layer")
	check(body.owner == room and plat.owner == room, "...saved with the room's scene")
	var shapes := MDS25DRoomBuilder.collect(room)
	check(shapes.size() == 2, "the 2.5D preview and room builder see it as the room's collision (%d)" % shapes.size())
	MDS25DMeshCollision.bake(room, packed, PPM)
	check(room.get_child_count() == 1, "baking again replaces it, not adds a second")
	var empty := Node3D.new()
	var gone := MDS25DMeshCollision.bake(room, empty, PPM)
	check(gone.body == null and room.get_child_count() == 0, "a scene with nothing on the play plane leaves no body")
	empty.free()
	room.free()
