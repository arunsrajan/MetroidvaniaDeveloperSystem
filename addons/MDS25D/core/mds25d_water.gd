@tool
class_name MDS25DWater
extends RefCounted
## 3D water for MDS's 2D water, so a room's pools and waterfalls stand in the 2.5D world as well as
## its stone. [MDS25DView] builds it for every room, the way it builds the ground from collision:
## - an [MDSWater] becomes a pool: its top edge is the surface, reaching from behind the play plane
##   to in front of it ([member MDS25DView.water_depth_back], [member MDS25DView.water_depth_front]).
##   The surface waves and shines, the body darkens with depth and shows the stone through it, bent,
##   and foam rings the surface where it meets stone. Its colors, waves, refraction and caustics
##   come from the 2D node.
## - an [MDSWaterfall] becomes a falling sheet with a lip curling back into the wall, streaks
##   pouring at its [member MDSWaterfall.flow_speed], white water where it lands and mist rising.
## - an [MDSHotWaterfall] does the same, glowing, with steam.
## [method stream] is water on its way anywhere: an [MDSCurrent], the column under a raft.
## A fall stands [member MDS25DView.waterfall_depth] m from the play plane, or behind or in front of
## the player when its [member MDSEnvironmentEffect.depth] is BACKGROUND or FOREGROUND; the metadata
## [code]mds25d_depth[/code] (m) on the node sets it exactly. The 2D node keeps doing its work
## (swimming, drag, the push of a fall); only its drawing is hidden while the 3D shows.

const WATER_SHADER := preload("res://addons/MDS25D/shaders/mds25d_water.gdshader")
const FALL_SHADER := preload("res://addons/MDS25D/shaders/mds25d_waterfall.gdshader")
## The metadata that sets how far a fall stands from the play plane (m).
const DEPTH_META := &"mds25d_depth"
## Where a BACKGROUND and a FOREGROUND fall stand (m).
const BACK_FALL := -1.6
const FRONT_FALL := 1.0

## The water nodes under [param room] that are shown in 3D. Water that an [MDSAppears] of its own has
## hidden for now is one of them.
static func sources(room: Node) -> Array:
	var out: Array = []
	for c in room.find_children("*", "Node2D", true, false):
		if is_water(c) and ((c as CanvasItem).visible or _comes_and_goes(c)):
			out.append(c)
	return out

## Whether [param n] is a water node shown in 3D.
static func is_water(n: Node) -> bool:
	return n is MDSWater or n is MDSWaterfall or n is MDSHotWaterfall

## The water of [param room] in 3D, in the world's frame, drawn through [param map]: pools reach
## [param back] m behind the play plane and [param front] m in front of it; falls stand
## [param fall_depth] m from it. Null when there is none.
static func make(room: Node, map: MDS25DMapping, back := 3.0, front := 0.6, fall_depth := -0.4) -> Node3D:
	var holder: Node3D
	for w: Node in sources(room):
		var made: Node3D
		if w is MDSWater:
			made = pool(w, map, back, front)
		else:
			made = fall(w, map, fall_depth)
		if not made:
			continue
		if not holder:
			holder = Node3D.new()
			holder.name = "Water"
		holder.add_child(made)
		_follow(made, w)
	return holder

static func _comes_and_goes(n: Node) -> bool:
	return n.get_children().any(func(c: Node) -> bool: return c is MDSAppears)

## Water with an [MDSAppears] on it, or on something it stands under (a river back in its bed),
## comes and goes in 3D as well.
static func _follow(made: Node3D, w: Node) -> void:
	var over: Array[CanvasItem] = []
	var n := w
	while n is CanvasItem:
		if _comes_and_goes(n):
			over.append(n)
		n = n.get_parent()
	if over.is_empty():
		return
	var look := func() -> void:
		made.visible = over.all(func(c: CanvasItem) -> bool: return c.visible)
	look.call()
	for c in over:
		c.visibility_changed.connect(look)
	made.tree_exiting.connect(func() -> void:
		for c: Variant in over:
			if is_instance_valid(c) and c.visibility_changed.is_connected(look):
				c.visibility_changed.disconnect(look))

## The rectangle [param e] covers, in 2D world px.
static func rect_of(e: Node2D) -> Rect2:
	var r: Rect2 = e.call(&"get_effect_rect")
	var gt := e.global_transform if e.is_inside_tree() else e.transform
	return Rect2(gt * r.position, r.size * gt.get_scale()).abs()

## How far a fall stands from the play plane (m).
static func fall_depth_of(e: Node2D, fall_depth: float) -> float:
	if e.has_meta(DEPTH_META):
		return float(e.get_meta(DEPTH_META))
	match int(e.get(&"depth")):
		MDSEnvironmentEffect.Depth.BACKGROUND:
			return BACK_FALL
		MDSEnvironmentEffect.Depth.FOREGROUND:
			return FRONT_FALL
	return fall_depth

# --- Pools --------------------------------------------------------------------------------------

## A pool for [param w]: its surface, front and ends as one mesh.
static func pool(w: MDSWater, map: MDS25DMapping, back: float, front: float) -> MeshInstance3D:
	var r := rect_of(w)
	if r.size.x < 1.0 or r.size.y < 1.0:
		return null
	var ppm := maxf(map.ppm, 0.001)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := _cuts(r.position.x, r.end.x, 48.0)
	var zs := _cuts(-back, front, 0.75)
	var top := r.position.y
	var bottom := r.end.y
	var deep := (bottom - top) / ppm
	# The surface: a grid that waves.
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var q := [Vector2(xs[i], zs[j]), Vector2(xs[i + 1], zs[j]), Vector2(xs[i + 1], zs[j + 1]), Vector2(xs[i], zs[j + 1])]
			var pts: Array = []
			var uvs: Array = []
			for v: Vector2 in q:
				pts.append(map.to_world(Vector2(v.x, top), v.y))
				uvs.append(Vector2(v.x / ppm, v.y))
			_quad(st, pts, uvs, Color(1, 0, 0), Vector3.UP)
	# The front, and both ends (hidden where stone stands).
	for i in xs.size() - 1:
		var pts := [map.to_world(Vector2(xs[i], top), front), map.to_world(Vector2(xs[i + 1], top), front),
			map.to_world(Vector2(xs[i + 1], bottom), front), map.to_world(Vector2(xs[i], bottom), front)]
		_quad(st, pts, [Vector2(xs[i] / ppm, 0), Vector2(xs[i + 1] / ppm, 0), Vector2(xs[i + 1] / ppm, deep), Vector2(xs[i] / ppm, deep)], Color(0, 0, 0), Vector3.BACK)
	for x: float in [r.position.x, r.end.x]:
		for j in zs.size() - 1:
			var pts := [map.to_world(Vector2(x, top), zs[j]), map.to_world(Vector2(x, top), zs[j + 1]),
				map.to_world(Vector2(x, bottom), zs[j + 1]), map.to_world(Vector2(x, bottom), zs[j])]
			_quad(st, pts, [Vector2(zs[j], 0), Vector2(zs[j + 1], 0), Vector2(zs[j + 1], deep), Vector2(zs[j], deep)], Color(0, 0, 0), Vector3.LEFT if x == r.position.x else Vector3.RIGHT)
	var mi := MeshInstance3D.new()
	mi.name = "Pool_%s" % w.name
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter(&"shallow_color", w.shallow_color)
	m.set_shader_parameter(&"deep_color", w.deep_color)
	m.set_shader_parameter(&"surface_color", w.surface_color)
	m.set_shader_parameter(&"caustic_color", w.caustic_color)
	m.set_shader_parameter(&"wave_height", w.wave_height / ppm)
	m.set_shader_parameter(&"wave_speed", w.wave_speed)
	m.set_shader_parameter(&"refraction", w.refraction)
	m.set_shader_parameter(&"caustics", w.caustics)
	m.set_shader_parameter(&"deep_metres", clampf(deep, 0.5, 4.0))
	mi.material_override = m
	mi.set_meta(&"mds25d_water", "pool")
	return mi

# --- Falls --------------------------------------------------------------------------------------

## A fall for [param f] (an [MDSWaterfall] or [MDSHotWaterfall]): the sheet and its mist or steam.
static func fall(f: Node2D, map: MDS25DMapping, fall_depth: float) -> Node3D:
	var r := rect_of(f)
	if r.size.x < 1.0 or r.size.y < 1.0:
		return null
	var ppm := maxf(map.ppm, 0.001)
	var hot := f is MDSHotWaterfall
	var depth := fall_depth_of(f, fall_depth)
	var width := r.size.x / ppm
	var height := r.size.y / ppm
	var root := Node3D.new()
	root.name = "Fall_%s" % f.name
	root.set_meta(&"mds25d_water", "hot_fall" if hot else "fall")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := _cuts(0.0, r.size.x, 0.25 * ppm)
	var ys := _cuts(0.0, r.size.y, 0.4 * ppm)
	var at := func(ax: float, dy: float) -> Vector3:
		var down := dy / ppm
		var u := ax / maxf(r.size.x, 1.0)
		# The lip curls back into the wall; the middle of the sheet bows toward the camera.
		var curl := -pow(maxf(0.6 - down, 0.0), 2.0) * 1.4
		var bow := sin(u * PI) * minf(width * 0.08, 0.3)
		return map.to_world(r.position + Vector2(ax, dy), depth + curl + bow)
	for i in xs.size() - 1:
		for j in ys.size() - 1:
			var pts := [at.call(xs[i], ys[j]), at.call(xs[i + 1], ys[j]), at.call(xs[i + 1], ys[j + 1]), at.call(xs[i], ys[j + 1])]
			var uvs := [Vector2(xs[i], ys[j]) / ppm, Vector2(xs[i + 1], ys[j]) / ppm, Vector2(xs[i + 1], ys[j + 1]) / ppm, Vector2(xs[i], ys[j + 1]) / ppm]
			_quad(st, pts, uvs, Color(0, 0, 0), Vector3.BACK, Vector2(width, 0))
	var sheet := MeshInstance3D.new()
	sheet.name = "Sheet"
	sheet.mesh = st.commit()
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = FALL_SHADER
	m.set_shader_parameter(&"water_color", f.get(&"water_color"))
	m.set_shader_parameter(&"foam_color", f.get(&"foam_color"))
	m.set_shader_parameter(&"glow_color", f.get(&"glow_color") if hot else Color(0, 0, 0, 0))
	m.set_shader_parameter(&"flow_speed", float(f.get(&"flow_speed")) / ppm)
	m.set_shader_parameter(&"refraction", float(f.get(&"refraction")))
	m.set_shader_parameter(&"height", height)
	sheet.material_override = m
	root.add_child(sheet)
	# Mist where it lands; a hot fall also steams all the way up.
	var foot := map.to_world(Vector2(r.get_center().x, r.end.y), depth + 0.2)
	if hot:
		var steam := float(f.get(&"steam"))
		if steam > 0.0:
			var spread := float(f.get(&"steam_spread")) / ppm
			var rise := float(f.get(&"steam_height")) / ppm
			root.add_child(_puffs("Steam", foot, Vector3(width * 0.5 + spread * 0.3, 0.2, 0.4), f.get(&"steam_color"), steam, rise, width, 2.6))
	else:
		var mist := float(f.get(&"mist"))
		if mist > 0.0:
			var spread := float(f.get(&"mist_spread")) / ppm
			var up := float(f.get(&"mist_depth")) / ppm
			root.add_child(_puffs("Mist", foot, Vector3(width * 0.5 + spread * 0.5, 0.1, 0.5), f.get(&"mist_color"), mist, maxf(up, 0.6), width, 1.8))
	return root

## Water running from its origin along +Y, [param length] m far and [param width] m wide, at
## [param speed] m/s: a rounded front and a back, streaks and white water at both ends. Turn it to
## where it goes; scale it along Y while it starts and stops.
static func stream(width: float, length: float, speed: float, color: Color) -> Node3D:
	var root := Node3D.new()
	var w := maxf(width, 0.1)
	var l := maxf(length, 0.1)
	var xs := _cuts(0.0, w, 0.25)
	var ys := _cuts(0.0, l, 0.8)
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var at := func(x: float, y: float) -> Vector3:
			# It spreads a little where it goes in and where it comes out.
			var open := 1.0 + 0.12 * exp(-y * 2.0) + 0.10 * exp((y - l) * 2.0)
			return Vector3((x - w * 0.5) * open, y, side * sin(x / w * PI) * minf(w * 0.32, 0.7) * open)
		for i in xs.size() - 1:
			for j in ys.size() - 1:
				var q := [Vector2(xs[i], ys[j]), Vector2(xs[i + 1], ys[j]), Vector2(xs[i + 1], ys[j + 1]), Vector2(xs[i], ys[j + 1])]
				_quad(st, [at.call(q[0].x, q[0].y), at.call(q[1].x, q[1].y), at.call(q[2].x, q[2].y), at.call(q[3].x, q[3].y)], q, Color(0, 0, 0), Vector3.BACK * side, Vector2(w, 0))
		var mi := MeshInstance3D.new()
		mi.name = "Front" if side > 0.0 else "Back"
		mi.mesh = st.commit()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = FALL_SHADER
		m.render_priority = 1 if side > 0.0 else 0
		m.set_shader_parameter(&"water_color", color)
		m.set_shader_parameter(&"foam_color", color.lerp(Color.WHITE, 0.75))
		m.set_shader_parameter(&"flow_speed", speed)
		m.set_shader_parameter(&"height", l)
		mi.material_override = m
		root.add_child(mi)
	root.add_child(_puffs("Mist", Vector3(0, l, 0.3), Vector3(w * 0.5, 0.1, 0.3), Color(color.lerp(Color.WHITE, 0.8), 0.5), 0.5, 0.7, w, 1.6))
	root.set_meta(&"mds25d_water", "stream")
	return root

## Soft puffs of mist or steam: [param box] around [param at], rising about [param rise] m.
static func _puffs(name: String, at: Vector3, box: Vector3, color: Color, amount: float, rise: float, width: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = name
	p.position = at
	p.amount = clampi(int(24.0 * amount * clampf(width, 0.6, 4.0)), 6, 96)
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3(0, 1, 0.4)
	p.spread = 35.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = rise / life * 0.6
	p.initial_velocity_max = rise / life * 1.2
	p.damping_min = 0.3
	p.damping_max = 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.set_color(1, Color(color, 0.0))
	fade.add_point(0.2, Color(color, color.a * 0.55))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	g.gradient = soft
	g.width = 64
	g.height = 64
	mat.albedo_texture = g
	q.material = mat
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

# --- Helpers ------------------------------------------------------------------------------------

## Cuts from [param a] to [param b], at most [param step] apart (both ends included).
static func _cuts(a: float, b: float, step: float) -> PackedFloat32Array:
	var n := maxi(1, ceili(absf(b - a) / maxf(step, 0.001)))
	var out := PackedFloat32Array()
	for i in n + 1:
		out.append(lerpf(a, b, float(i) / n))
	return out

static func _quad(st: SurfaceTool, pts: Array, uvs: Array, color: Color, normal: Vector3, uv2 := Vector2.ZERO) -> void:
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(color)
		st.set_normal(normal)
		st.set_uv(uvs[k])
		st.set_uv2(uv2)
		st.add_vertex(pts[k])
