@tool
class_name MDS25DEffects
extends RefCounted
## 3D effects for MDS 2.5D: every burst of [MDSHitParticles] (blood, sparks, embers, ink...) flies
## in 3D too, out of the play plane toward and away from the camera, in the burst's colors and
## glow; and the player throws up dust when landing, jumping and running. The 2D burst is hidden
## (it would be drawn flat over the 3D). A body frozen or shocked wears it on its model
## ([method body_from_2d]), not in a flat square around it. [MDS25DView] runs it with [member MDS25DView.effects_3d].

## Seconds between dust puffs while running.
const RUN_DUST_EVERY := 0.22
## The dust's color.
const DUST := Color(0.78, 0.72, 0.62, 0.9)

const BODY := preload("res://addons/MDS25D/shaders/mds25d_body.gdshader")
const ZONE := preload("res://addons/MDS25D/shaders/mds25d_zone.gdshader")
## MDS's effects on a body ([constant MDSAttackFX.EFFECTS]) shown on its model.
const ON_BODY: PackedStringArray = ["freeze_overlay", "electrocute"]

var view: MDS25DView
var parent: Node3D
## How many 3D bursts are going.
var live := 0
var _run_left := 0.0

func _init(p_view: MDS25DView = null, p_parent: Node3D = null) -> void:
	view = p_view
	parent = p_parent

## A 3D burst like [param p] (an [MDSHitParticles]): hides [param p] and returns the 3D one. Soft kinds (dust,
## smoke, mist) are soft here too, facing the camera; the rest are grains.
func from_2d(p: CPUParticles2D) -> CPUParticles3D:
	if not view or not parent or not is_instance_valid(p):
		return null
	var ppm := view.pixels_per_metre
	var b := CPUParticles3D.new()
	b.name = "Burst3D"
	b.one_shot = true
	b.explosiveness = p.explosiveness
	b.amount = maxi(p.amount, 1)
	b.lifetime = p.lifetime
	b.direction = Vector3(p.direction.x, -p.direction.y, 0.0)
	b.spread = clampf(p.spread, 10.0, 180.0)
	b.flatness = 0.0
	b.initial_velocity_min = p.initial_velocity_min / ppm
	b.initial_velocity_max = p.initial_velocity_max / ppm
	b.gravity = Vector3(p.gravity.x, -p.gravity.y, 0.0) / ppm
	b.damping_min = p.damping_min / ppm
	b.damping_max = p.damping_max / ppm
	b.color = p.color
	b.color_ramp = p.color_ramp
	b.color_initial_ramp = p.color_initial_ramp
	var m := StandardMaterial3D.new()
	if p is MDSHitParticles and str(MDSHitParticles.PARTICLES.get((p as MDSHitParticles).particles, {}).get("tex", "")) == "soft" and p.texture:
		var soft := QuadMesh.new()
		soft.size = p.texture.get_size() / ppm
		b.mesh = soft
		b.scale_amount_curve = p.scale_amount_curve
		m.albedo_texture = p.texture
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
	else:
		var size := maxf(p.scale_amount_max, 1.0) * 4.0 / ppm
		var q := SphereMesh.new()
		q.radius = size * 0.5
		q.height = size
		q.radial_segments = 6
		q.rings = 3
		b.mesh = q
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.material_override = m
	b.scale_amount_min = p.scale_amount_min
	b.scale_amount_max = p.scale_amount_max
	b.position = view.to_world(p.global_position, MDSInDepth.depth_of(p) / ppm)
	if p.material is CanvasItemMaterial and (p.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD or p.get_meta(&"glow", 0.0) > 0.0:
		MDS25DGlow.mark(b, p.color, 2.0)
	_launch(b)
	p.modulate.a = 0.0
	return b

## Shows [param fx] (an [MDSAttackFX] of [constant ON_BODY]) on the 3D model of the body it is on,
## for as long and in the colors it plays, and hides the flat one. Returns whether that body has a
## model.
func body_from_2d(fx: MDSAttackFX) -> bool:
	if not is_instance_valid(fx) or not fx.effect in ON_BODY or not fx.get_parent():
		return false
	var model: MDS25DModel
	for c in fx.get_parent().get_children():
		if c is MDS25DModel and is_instance_valid((c as MDS25DModel).instance):
			model = c
	if not model:
		return false
	var m := ShaderMaterial.new()
	m.shader = BODY
	m.set_shader_parameter(&"shocked", 1.0 if fx.effect == "electrocute" else 0.0)
	var flat := fx.get_material_fx()
	for key in [&"core_color", &"glow_color"]:
		if flat:
			m.set_shader_parameter(key, flat.get_shader_parameter(key))
	var meshes := model.instance.find_children("*", "MeshInstance3D", true, false)
	if model.instance is MeshInstance3D:
		meshes.append(model.instance)
	for g: MeshInstance3D in meshes:
		g.material_overlay = m
	for c in fx.get_children():
		if c is CanvasItem:
			(c as CanvasItem).visible = false
	var tw := model.instance.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter(&"progress", v), fx.progress, 1.0, maxf(fx.duration * (1.0 - fx.progress), 0.01))
	tw.tween_callback(func() -> void:
		for g: MeshInstance3D in meshes:
			# A later one may be on it already.
			if is_instance_valid(g) and g.material_overlay == m:
				g.material_overlay = null)
	return true

## Draws [param z] (a place that warns, then hurts) as a soft glow in its own colors, in place of its
## plain shape or its look's hard-edged area ([member MDS25DView.soft_zones]). Returns the glow.
func zone_from_2d(z: MDSCombatZone) -> Polygon2D:
	if not is_instance_valid(z) or not z.is_inside_tree() or z.size.x <= 0.0:
		return null
	var circle := z.shape == MDSCombatZone.Shape.CIRCLE
	var box := Vector2(z.size.x, z.size.x) if circle else z.size
	var glow := z.color
	var core := glow.lerp(Color.WHITE, 0.75)
	var area := z.get_look_node()
	if area:
		var look := area.material as ShaderMaterial
		if look and look.get_shader_parameter(&"glow_color") is Color:
			glow = look.get_shader_parameter(&"glow_color")
			core = look.get_shader_parameter(&"core_color")
		area.visible = false
	z.self_modulate.a = 0.0
	var spread := 1.0 + 2.0 * maxf(minf(box.x, box.y) * 0.25, 14.0) / minf(box.x, box.y)
	var m := ShaderMaterial.new()
	m.shader = ZONE
	m.set_shader_parameter(&"core_color", Color(core, 1.0))
	m.set_shader_parameter(&"glow_color", Color(glow, 1.0))
	m.set_shader_parameter(&"size", box)
	m.set_shader_parameter(&"spread", spread)
	m.set_shader_parameter(&"round", circle)
	m.set_shader_parameter(&"warn", 0.0)
	m.set_shader_parameter(&"burst", -1.0)
	m.set_shader_parameter(&"rise", -1.0 if z.anchor_top else 1.0)
	m.set_shader_parameter(&"seed", float(z.get_instance_id() % 997) * 0.013)
	var quad := Polygon2D.new()
	quad.name = "SoftZone"
	var h := box * 0.5 * spread
	quad.polygon = PackedVector2Array([-h, Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)])
	quad.material = m
	if not circle:
		quad.position = Vector2(0, box.y * 0.5 if z.anchor_top else (-box.y * 0.5 if z.anchor_bottom else 0.0))
	z.add_child(quad)
	var tw := quad.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter(&"warn", v), 0.0, 1.0, maxf(z.telegraph, 0.01))
	# A wave runs on for a while: it only dies down at its end.
	var going := func(v: float) -> void: m.set_shader_parameter(&"burst", v)
	tw.tween_method(going, 0.0, 0.2, maxf(z.active_time - 0.25, 0.01))
	tw.tween_method(going, 0.2, 0.9, clampf(z.active_time, 0.01, 0.25))
	return quad

## A puff of dust at [param at] (2D world px), [param amount] grains, [param deep] m in front of the play
## plane.
func dust(at: Vector2, amount := 10, color := DUST, deep := 0.0) -> CPUParticles3D:
	if not view or not parent:
		return null
	var b := CPUParticles3D.new()
	b.name = "Dust3D"
	b.one_shot = true
	b.explosiveness = 0.9
	b.amount = amount
	b.lifetime = 0.55
	b.direction = Vector3.UP
	b.spread = 80.0
	b.initial_velocity_min = 0.6
	b.initial_velocity_max = 1.6
	b.gravity = Vector3(0, -1.5, 0)
	b.damping_min = 1.5
	b.damping_max = 3.0
	b.scale_amount_min = 0.6
	b.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, color)
	grad.set_color(1, Color(color, 0.0))
	b.color_ramp = grad
	var q := SphereMesh.new()
	q.radius = 0.05
	q.height = 0.1
	q.radial_segments = 6
	q.rings = 3
	b.mesh = q
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b.material_override = m
	b.position = view.to_world(at, deep)
	_launch(b)
	return b

func _launch(b: CPUParticles3D) -> void:
	parent.add_child(b)
	b.emitting = true
	live += 1
	var t := b.get_tree().create_timer(b.lifetime + 0.2, false) if b.is_inside_tree() else null
	if t:
		t.timeout.connect(func() -> void:
			live -= 1
			if is_instance_valid(b):
				b.queue_free())

## Dust for the player's moves.
func watch_player(p: Node) -> void:
	if not p:
		return
	for s in [&"landed", &"jumped"]:
		if p.has_signal(s):
			var c := Callable(self, "_on_move").bind(p, s)
			if not p.is_connected(s, c):
				p.connect(s, c)

func _on_move(p: Node2D, what: StringName) -> void:
	if not is_instance_valid(p):
		return
	dust(_feet(p), 14 if what == &"landed" else 8, DUST, _deep(p))

## Dust while the player runs on the ground, now and then.
func tick(p: Node2D, delta: float) -> void:
	if not p or not is_instance_valid(p) or not p is CharacterBody2D:
		return
	var body := p as CharacterBody2D
	if body.is_on_floor() and absf(body.velocity.x) > 160.0:
		_run_left -= delta
		if _run_left <= 0.0:
			_run_left = RUN_DUST_EVERY
			dust(_feet(p), 4, DUST, _deep(p))
	else:
		_run_left = 0.0

## How deep [param p] is drawn (m).
func _deep(p: Node2D) -> float:
	return MDS25DModel.depth_of(p, view.pixels_per_metre) if view else 0.0

static func _feet(p: Node2D) -> Vector2:
	for c in p.get_children():
		if c is CollisionShape2D and c.shape:
			var r := (c.shape as Shape2D).get_rect()
			return p.global_transform * ((c as Node2D).transform * Vector2(r.get_center().x, r.end.y))
	return p.global_position
