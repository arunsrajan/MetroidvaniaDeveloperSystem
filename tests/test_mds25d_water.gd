extends "res://tests/test_case.gd"
## MDS 2.5D's water and machines:
## - MDS's 2D water ([MDSWater], [MDSWaterfall], [MDSHotWaterfall]) built in 3D ([MDS25DWater]):
##   pools from behind to in front of the play plane, falls with their lip, mist and steam;
## - the machine props (gear, cog, water wheel) and their turning ([member MDS25DProp.spin]);
## - the view: water shown in 3D with its 2D drawing hidden (it still works), and machines turning.

const Fixture := preload("res://tests/game_fixture.gd")
const PPM := 64.0

func _run() -> void:
	_sources()
	_pools()
	_comes_and_goes()
	_falls()
	_machines()
	_spinning()
	await _view_in_game()

static func _water(rect: Rect2) -> MDSWater:
	var w := MDSWater.new()
	w.name = "Pool"
	w.position = rect.position
	w.size = rect.size
	return w

func _sources() -> void:
	var room := Node2D.new()
	room.add_child(_water(Rect2(0, 0, 100, 50)))
	var f := MDSWaterfall.new()
	room.add_child(f)
	var hot := MDSHotWaterfall.new()
	room.add_child(hot)
	var off := _water(Rect2(0, 0, 10, 10))
	off.visible = false
	room.add_child(off)
	room.add_child(MDSRain.new())
	var found := MDS25DWater.sources(room)
	check(found.size() == 3 and f in found and hot in found and not off in found, "pools, waterfalls and hot waterfalls are water; hidden ones and rain are not (%d)" % found.size())
	check(MDS25DWater.make(Node2D.new(), MDS25DMapping.new(PPM)) == null, "a room without water has none in 3D")
	room.free()

func _pools() -> void:
	var room := Node2D.new()
	var w := _water(Rect2(640, 512, 1280, 192))
	w.wave_height = 8.0
	w.shallow_color = Color(0.1, 0.5, 0.4, 0.3)
	room.add_child(w)
	var made := MDS25DWater.make(room, MDS25DMapping.new(PPM), 2.0, 0.5)
	var pool := made.get_child(0) as MeshInstance3D if made and made.get_child_count() == 1 else null
	check(pool != null and pool.get_meta(&"mds25d_water") == "pool", "an MDSWater becomes a pool")
	if not pool:
		room.free()
		return
	var box := pool.get_aabb()
	check_near(box.position.x, 10.0, 0.01, "the pool starts at the water's left edge")
	check_near(box.end.x, 30.0, 0.01, "...and ends at its right")
	check_near(box.end.y, -8.0, 0.01, "its surface is the water's top edge")
	check_near(box.position.y, -11.0, 0.01, "its bottom is the water's bottom edge")
	check_near(box.position.z, -2.0, 0.01, "it reaches back behind the play plane")
	check_near(box.end.z, 0.5, 0.01, "...and forward in front of it")
	var m := pool.material_override as ShaderMaterial
	check(m and m.shader == MDS25DWater.WATER_SHADER, "it is drawn with the water shader")
	check(m and is_equal_approx(float(m.get_shader_parameter(&"wave_height")), 8.0 / PPM), "its waves are the 2D water's, in metres")
	check(m and m.get_shader_parameter(&"shallow_color") == w.shallow_color, "...and its colors")
	check(pool.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "water casts no shadow")
	# Tilted: drawn through the mapping, stretched up.
	var tilted := MDS25DMapping.new(PPM, 30.0)
	var t := MDS25DWater.make(room, tilted, 2.0, 0.5)
	var tb := (t.get_child(0) as MeshInstance3D).get_aabb()
	check_near(tb.end.y, tilted.to_world(Vector2(640, 512)).y, 0.01, "with a tilt the surface lines up with the mapped water")
	made.free()
	t.free()
	room.free()

## Water under an MDSAppears is seen in 3D while it is there in 2D.
func _comes_and_goes() -> void:
	var room := Node2D.new()
	add_child(room)
	var river := Node2D.new()
	river.add_child(MDSAppears.new())
	river.add_child(_water(Rect2(0, 0, 100, 50)))
	river.visible = false
	room.add_child(river)
	var spring := _water(Rect2(200, 0, 100, 50))
	spring.add_child(MDSAppears.new())
	spring.visible = false
	room.add_child(spring)
	var made := MDS25DWater.make(room, MDS25DMapping.new(PPM))
	check(made and made.get_child_count() == 2, "water that isn't there yet is built too")
	if not made or made.get_child_count() != 2:
		room.free()
		return
	add_child(made)
	var a := made.get_child(0) as Node3D
	var b := made.get_child(1) as Node3D
	check(not a.visible and not b.visible, "...and not seen")
	river.visible = true
	check(a.visible and not b.visible, "it is seen when what it stands under appears")
	spring.visible = true
	check(b.visible, "...or when it does itself")
	river.visible = false
	check(not a.visible, "and goes with it")
	made.free()
	river.visible = true
	check(river.visibility_changed.get_connections().is_empty(), "nothing is left listening once the 3D is gone")
	room.free()

func _falls() -> void:
	var room := Node2D.new()
	var f := MDSWaterfall.new()
	f.name = "Fall"
	f.position = Vector2(320, 128)
	f.size = Vector2(128, 640)
	f.flow_speed = 640.0
	room.add_child(f)
	var map := MDS25DMapping.new(PPM)
	var made := MDS25DWater.make(room, map, 2.0, 0.5, -0.4)
	var fall := made.get_child(0) as Node3D if made else null
	check(fall != null and fall.get_meta(&"mds25d_water") == "fall", "an MDSWaterfall becomes a fall")
	if not fall:
		room.free()
		return
	var sheet := fall.get_node_or_null(^"Sheet") as MeshInstance3D
	check(sheet != null, "...with a falling sheet")
	var box := sheet.get_aabb()
	check_near(box.position.x, 5.0, 0.01, "the sheet is as wide as the fall")
	check_near(box.end.x, 7.0, 0.01, "...on both sides")
	check_near(box.end.y, -2.0, 0.01, "it pours from the fall's top")
	check_near(box.position.y, -12.0, 0.01, "...to its bottom")
	check(box.position.z < -0.4 - 0.3, "its lip curls back into the wall (%s)" % box.position.z)
	check(box.end.z > -0.4 and box.end.z < 0.0, "its middle bows toward the camera but stays behind the play plane (%s)" % box.end.z)
	var m := sheet.material_override as ShaderMaterial
	check(m and m.shader == MDS25DWater.FALL_SHADER and is_equal_approx(float(m.get_shader_parameter(&"flow_speed")), 10.0), "it pours at the fall's speed, in metres")
	check(m and (m.get_shader_parameter(&"glow_color") as Color).a == 0.0, "a cold fall does not glow")
	var mist := fall.get_node_or_null(^"Mist") as CPUParticles3D
	check(mist != null and mist.position.y < -11.9, "mist rises where it lands")
	made.free()
	# Where it stands.
	check(is_equal_approx(MDS25DWater.fall_depth_of(f, -0.4), -0.4), "a fall stands where the view says")
	f.depth = MDSEnvironmentEffect.Depth.BACKGROUND
	check(is_equal_approx(MDS25DWater.fall_depth_of(f, -0.4), MDS25DWater.BACK_FALL), "...further back when it is a background effect")
	f.depth = MDSEnvironmentEffect.Depth.FOREGROUND
	check(MDS25DWater.fall_depth_of(f, -0.4) > 0.0, "...in front of the player when it is a foreground effect")
	f.set_meta(MDS25DWater.DEPTH_META, -3.0)
	check(is_equal_approx(MDS25DWater.fall_depth_of(f, -0.4), -3.0), "...and exactly where its mds25d_depth says")
	f.mist = 0.0
	made = MDS25DWater.make(room, map)
	check(made.get_child(0).get_node_or_null(^"Mist") == null, "no mist when the fall has none")
	made.free()
	room.free()
	# A hot fall glows and steams.
	var hot_room := Node2D.new()
	var hot := MDSHotWaterfall.new()
	hot.size = Vector2(96, 400)
	hot_room.add_child(hot)
	made = MDS25DWater.make(hot_room, map)
	var hf := made.get_child(0) as Node3D
	var hm := (hf.get_node(^"Sheet") as MeshInstance3D).material_override as ShaderMaterial
	check(hf.get_meta(&"mds25d_water") == "hot_fall" and (hm.get_shader_parameter(&"glow_color") as Color).a > 0.0, "a hot fall glows")
	check(hf.get_node_or_null(^"Steam") is CPUParticles3D, "...and steams")
	made.free()
	hot_room.free()

func _machines() -> void:
	for k: String in MDS25DShapes.MACHINES:
		check(k in MDS25DShapes.PROPS, "%s is a built-in prop" % k)
		var n := MDS25DShapes.prop(k, 2.0)
		var wheel := n.get_node_or_null(NodePath(MDS25DShapes.SPIN_PART)) as Node3D
		check(wheel and is_equal_approx(wheel.position.y, 1.0) and wheel.get_child_count() > 8, "a %s turns about its hub, half its height up" % k)
		check(n.get_node_or_null(^"Axle") is MeshInstance3D, "...on an axle that does not turn")
		var b := MDS25DShapes.bounds_of(n)
		check(b.position.y > -0.15 and b.end.y < 2.3 and b.size.x > 1.6, "...about as tall and wide as asked (%s)" % b)
		n.free()

func _spinning() -> void:
	var p := MDS25DProp.new()
	p.kind = "gear"
	p.spin = 90.0
	var n := p.make_3d(PPM, p.placements()[0])
	var wheel := n.get_node(NodePath(MDS25DShapes.SPIN_PART)) as Node3D
	check(wheel.is_in_group(MDS25DShapes.SPIN_GROUP) and is_equal_approx(float(wheel.get_meta(MDS25DShapes.SPIN_META)), PI / 2.0), "a turning gear's wheel turns, in radians a second")
	check(not n.is_in_group(MDS25DShapes.SPIN_GROUP), "...not the whole gear")
	add_child(n)
	MDS25DShapes.spin_all(get_tree(), 0.5)
	check_near(wheel.rotation.z, PI / 4.0, 0.001, "spin_all turns it by its speed")
	n.queue_free()
	p.spin = 0.0
	var still := p.make_3d(PPM, p.placements()[0])
	check(not still.get_node(NodePath(MDS25DShapes.SPIN_PART)).is_in_group(MDS25DShapes.SPIN_GROUP), "spin 0 stays still")
	still.free()
	# A scene with no part named Spin turns as a whole.
	var packed := PackedScene.new()
	var src := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = MDS25DShapes.box(Vector3.ONE)
	src.add_child(mi)
	mi.owner = src
	packed.pack(src)
	src.free()
	p.scene = packed
	p.spin = -45.0
	var whole := p.make_3d(PPM, p.placements()[0])
	check(whole.is_in_group(MDS25DShapes.SPIN_GROUP) and float(whole.get_meta(MDS25DShapes.SPIN_META)) < 0.0, "a scene without a Spin part turns as a whole")
	whole.free()
	MDS25DShapes.set_spin(wheel, 0.0)
	check(not wheel.has_meta(MDS25DShapes.SPIN_META), "set_spin 0 stops it")
	p.free()

func _view_in_game() -> void:
	Fixture.build()
	var game := Fixture.make_game()
	var view := MDS25DView.new()
	view.name = "View25D"
	game.add_child(view)
	add_child(game)
	await game.room_loaded
	await get_tree().process_frame
	var pool := _water(Rect2(100, 500, 400, 100))
	pool.swimmable = true
	game.room_node.add_child(pool)
	var fall := MDSWaterfall.new()
	fall.position = Vector2(700, 100)
	fall.size = Vector2(80, 400)
	game.room_node.add_child(fall)
	var gear := MDS25DProp.new()
	gear.kind = "cog"
	gear.spin = 60.0
	gear.position = Vector2(300, 400)
	game.room_node.add_child(gear)
	view.remove_room(game.current_room)
	view._show_room(game.current_room, game.room_node)
	var built: Node3D = view.rooms.get(game.current_room)
	var water := built.get_node_or_null(^"Water") as Node3D if built else null
	check(water and water.top_level and water.get_child_count() == 2, "the room's pool and fall stand in 3D")
	check(pool.modulate.a == 0.0 and fall.modulate.a == 0.0 and pool.visible, "their 2D drawing is hidden, not switched off")
	check(pool.get_node_or_null(^"SwimZone") != null, "...so the pool still lets the player swim")
	var wheel := built.find_children(MDS25DShapes.SPIN_PART, "Node3D", true, false)
	check(wheel.size() == 1 and wheel[0].is_in_group(MDS25DShapes.SPIN_GROUP), "the cog is shown, ready to turn")
	var before: float = (wheel[0] as Node3D).rotation.z if wheel.size() == 1 else 0.0
	await get_tree().process_frame
	await get_tree().process_frame
	check(wheel.size() == 1 and not is_equal_approx((wheel[0] as Node3D).rotation.z, before), "...and the view turns it")
	# Shown again: the 2D water stays hidden, and comes back with the ground.
	view.remove_room(game.current_room)
	view._show_room(game.current_room, game.room_node)
	view.show_2d_ground()
	check(pool.modulate.a == 1.0 and fall.modulate.a == 1.0, "show_2d_ground() brings the 2D water back too")
	view.water_3d = false
	view.remove_room(game.current_room)
	view._show_room(game.current_room, game.room_node)
	built = view.rooms.get(game.current_room)
	check(built and built.get_node_or_null(^"Water") == null and pool.modulate.a == 1.0, "with water_3d off, the water stays 2D")
	game.queue_free()
	await get_tree().process_frame
