@tool
@icon("res://addons/MDS25D/icons/mds25d_hushed.svg")
class_name MDS25DHushed
extends Node2D
## A creature held in glass: put an [MDSEnemy] under this node and in 3D it is grey, inside a dull
## glass shell. Each hit cracks the shell further; when the enemy falls the shell bursts, and the
## creature inside it is free: it stands there in full colour, then runs or flies off, or stays to
## live in the room ([member after]). Beating it frees it, so nothing is killed.
##
## The enemy fights as any other. Give it [code]respawn = NEVER[/code] and it stays free: each time
## the room loads the freed animal is there instead (with [member stays]), wandering near where it
## was and hopping aside as the player comes. Bosses work the same.
##
## Freed, it sets the story flag [member flag] and adds one to the flag [member counter]
## (conditions such as [code]flag:freed>=20[/code] count them: a second ending). Sounds: the bank's
## events [code]hush_crack[/code] and [code]hush_break[/code].
##
## The painted character shader ([code]mds25d_painted_character[/code]) shows the grey; a model with
## another material keeps its colours inside the glass.

## The shell burst and the creature is free.
signal freed
## A hit cracked the shell, to [param share] of the way (0 to 1).
signal cracked(share: float)

const GLASS := preload("res://addons/MDS25D/shaders/painted/mds25d_glass.gdshader")
const HUSH := &"mds25d_hush"
const CRACK := &"mds25d_crack"

enum After { WANDER, RUN_OFF, FLY_OFF, STAND }

## The freed creature's 3D scene. Empty: the enemy's own model.
@export var model: PackedScene
## How tall the freed creature is drawn (px; 0: as the enemy's model).
@export_range(0.0, 2000.0, 1.0) var height := 0.0
## What it does once free: WANDER about the room, RUN_OFF or FLY_OFF out of sight, or STAND there.
@export var after: After = After.WANDER
## It lives on in the room from then on (each time the room loads).
@export var stays := true
## How far to each side of its place it wanders (px).
@export_range(0.0, 4000.0, 1.0) var wander := 220.0
## How fast it walks, runs or flies when free (px/s).
@export_range(0.0, 2000.0, 1.0) var speed := 90.0
## A story flag set when it is freed. Empty: none.
@export var flag := ""
## A story flag that counts everything freed. Empty: none.
@export var counter := "freed"
@export_group("Glass")
@export var glass_color := Color(0.42, 0.46, 0.60, 0.34)
@export var light_color := Color(1.0, 0.84, 0.55)
## How far the glass stands off the creature (1: at its edges).
@export_range(0.5, 3.0, 0.01) var glass_size := 1.12
## How far in front of (+) or behind (-) the play plane the freed creature walks (m).
@export_range(-10.0, 10.0, 0.05) var free_depth := -0.7

## The enemy inside (null once it is free).
var enemy: MDSEnemy
var is_free := false
var _shell: MeshInstance3D
var _glass: ShaderMaterial
var _model: MDS25DModel
var _size := Vector3.ONE
var _crack := 0.0
var _crack_to := 0.0
var _body: Node3D ## the freed creature
var _anim: AnimationPlayer
var _at := Vector2.ZERO ## its feet, 2D world px
var _way := 1
var _yaw := 0.0
var _rest := 1.2
var _going := 0.0
var _leaving := false
var _colour := 0.0
var _playing := ""

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	for c in get_children():
		if c is MDSEnemy:
			enemy = c
	if enemy and not enemy.is_queued_for_deletion():
		enemy.hurt.connect(_on_hurt)
		enemy.died.connect(_on_died)
	else:
		enemy = null
		is_free = true
		if stays and after != After.RUN_OFF and after != After.FLY_OFF:
			_make_free.call_deferred(global_position, 1.0)

func _exit_tree() -> void:
	for n: Node in [_shell, _body]:
		if is_instance_valid(n):
			n.queue_free()
	_shell = null
	_body = null

func _view() -> MDS25DView:
	return MDS25DView.find(get_tree()) if is_inside_tree() else null

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if enemy and is_instance_valid(enemy):
		if not _shell:
			_make_shell()
		_follow()
		if not is_equal_approx(_crack, _crack_to):
			_crack = move_toward(_crack, _crack_to, delta * 2.5)
			_shell.set_instance_shader_parameter(CRACK, _crack)
	elif _body and is_instance_valid(_body):
		_live(delta)

# --- Held -----------------------------------------------------------------------------------------

func _make_shell() -> void:
	var view := _view()
	for c in enemy.get_children():
		if c is MDS25DModel:
			_model = c
	if not view or not view.root3d or not _model or not _model.instance:
		return
	set_hush(_model.instance, 1.0)
	var box := MDS25DModel._aabb(_model.instance.get_child(0)) if _model.instance.get_child_count() > 0 else AABB()
	var scaled := box.size * (_model.instance.get_child(0) as Node3D).scale if box.size.y > 0.001 else Vector3(1, 1, 1)
	_size = scaled.max(Vector3.ONE * 0.2) * glass_size
	_shell = MeshInstance3D.new()
	_shell.name = "%s_Glass" % name
	_shell.mesh = shell_mesh(hash(String(name)))
	_glass = ShaderMaterial.new()
	_glass.shader = GLASS
	_glass.set_shader_parameter(&"glass", glass_color)
	_glass.set_shader_parameter(&"light", light_color)
	_shell.material_override = _glass
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.root3d.add_child(_shell)
	_shell.set_instance_shader_parameter(CRACK, 0.0)
	_follow()

func _follow() -> void:
	if not _shell or not is_instance_valid(_model) or not _model.instance:
		return
	var xf := _model.instance.global_transform
	_shell.global_transform = Transform3D(xf.basis.orthonormalized().scaled_local(_size), xf.origin + Vector3(0, _size.y * 0.5 / glass_size, 0))
	_shell.visible = _model.instance.visible

## Sets how grey (0 to 1) every mesh under [param node] is, for the painted character shader.
static func set_hush(node: Node, share: float) -> void:
	for g in node.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).set_instance_shader_parameter(HUSH, share)

## A faceted shell one metre across, knocked a little out of round by [param seed].
static func shell_mesh(seed := 0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var s := SphereMesh.new()
	s.radial_segments = 11
	s.rings = 6
	s.radius = 0.5
	s.height = 1.0
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var knocked := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i: int in a[Mesh.ARRAY_INDEX]:
		var key := v[i].snapped(Vector3.ONE * 0.001)
		if not knocked.has(key):
			knocked[key] = key * rng.randf_range(0.9, 1.12)
		st.add_vertex(knocked[key])
	st.generate_normals()
	return st.commit()

func _on_hurt(_info: MDSDamageInfo) -> void:
	if not enemy or not enemy.health:
		return
	_crack_to = clampf(1.0 - float(enemy.health.current) / maxf(enemy.health.get_max(), 1.0), 0.0, 1.0) * 0.9
	cracked.emit(_crack_to)
	MDSSfx.play(&"hush_crack", enemy)
	_burst(6, 0.5)

# --- Free -----------------------------------------------------------------------------------------

func _on_died() -> void:
	is_free = true
	var at := _model.feet() if is_instance_valid(_model) else enemy.global_position
	MDSSfx.play(&"hush_break", enemy)
	_burst(46, 1.0)
	if _shell:
		_shell.queue_free()
		_shell = null
	if height <= 0.0 and is_instance_valid(_model):
		height = _model.get_height()
	if not model and is_instance_valid(_model):
		model = _model.model if _model.model else (_view().enemy_model_for(enemy) if _view() else null)
	if is_instance_valid(_model) and _model.instance:
		_model.instance.hide()
		_model.process_mode = Node.PROCESS_MODE_DISABLED
		_model.hide_2d_visual = false
		_model.queue_free()
	_way = enemy.facing
	enemy = null
	var kit := MDSGameplay.find_from(self)
	if kit:
		if not flag.is_empty():
			kit.set_flag(flag, true)
		if not counter.is_empty():
			kit.set_flag(counter, int(kit.get_flag(counter, 0)) + 1)
	_make_free(at, 0.0)
	_leaving = after == After.RUN_OFF or after == After.FLY_OFF
	freed.emit()

## Shards of glass flying off where the creature is.
func _burst(amount: int, force: float) -> void:
	var view := _view()
	if not view or not view.root3d or not _shell:
		return
	var p := CPUParticles3D.new()
	p.name = "Shards"
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = _size.y * 0.4
	p.direction = Vector3(0, 0.6, 0.5)
	p.spread = 120.0
	p.initial_velocity_min = 1.6 * force
	p.initial_velocity_max = 5.5 * force
	p.gravity = Vector3(0, -9.0, 0)
	p.angular_velocity_min = -500.0
	p.angular_velocity_max = 500.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	var tri := SurfaceTool.new()
	tri.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector3 in [Vector3(-0.09, -0.05, 0), Vector3(0.08, -0.06, 0), Vector3(0.01, 0.11, 0.02)]:
		tri.add_vertex(q)
	tri.generate_normals()
	p.mesh = tri.commit()
	p.material_override = _glass
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.root3d.add_child(p)
	p.global_position = _shell.global_position
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)

func _make_free(at: Vector2, colour: float) -> void:
	var view := _view()
	if not model or not view or not view.root3d or not is_inside_tree():
		return
	_at = at
	_colour = colour
	var inst := model.instantiate() as Node3D
	if not inst:
		return
	_body = Node3D.new()
	_body.name = "%s_Free" % name
	_body.add_child(inst)
	var box := MDS25DModel._aabb(inst)
	var h := height if height > 0.0 else 64.0
	if box.size.y > 0.0001:
		inst.scale = Vector3.ONE * (h / view.pixels_per_metre / box.size.y)
	_anim = inst.find_children("*", "AnimationPlayer", true, false).pop_front() as AnimationPlayer
	view.root3d.add_child(_body)
	if view.art_style:
		view.art_style.apply(_body)
	set_hush(_body, 1.0 - colour)
	_yaw = PI * 0.5 * _way
	if colour >= 1.0:
		_rest = randf() * 3.0
		_at.x += randf_range(-wander, wander) * 0.5
		_at = _ground_at(_at.x, _at.y)
	_play("Idle")
	_place()

func _live(delta: float) -> void:
	if _colour < 1.0:
		_colour = minf(_colour + delta * 1.8, 1.0)
		set_hush(_body, 1.0 - _colour)
	var walking := false
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0 and not _leaving and after == After.WANDER:
			_going = randf_range(0.8, 2.6)
			var home := global_position.x
			_way = (1 if _at.x < home else -1) if absf(_at.x - home) > wander * 0.6 else (1 if randf() < 0.5 else -1)
	elif _leaving:
		walking = true
		_go(delta, 2.6)
		var view := _view()
		var far := view and view.camera and absf(_at.x / view.pixels_per_metre - view.camera.global_position.x) > 26.0
		if far or (after == After.FLY_OFF and _at.y < global_position.y - 1600.0):
			_body.queue_free()
			_body = null
			return
	elif after == After.WANDER:
		_going -= delta
		walking = _go(delta, 1.0)
		if _going <= 0.0 or not walking:
			_rest = randf_range(1.2, 4.5)
	_yaw = lerp_angle(_yaw, PI * 0.5 * _way, clampf(delta * 7.0, 0.0, 1.0))
	_play(("Fly" if after == After.FLY_OFF and _leaving else "Run") if walking else "Idle")
	_place()

func _go(delta: float, times: float) -> bool:
	if after == After.FLY_OFF and _leaving:
		_at += Vector2(_way * speed * times, -speed * times * 0.8) * delta
		return true
	var next := _ground_at(_at.x + _way * speed * times * delta, _at.y)
	if absf(next.y - _at.y) > 60.0 * maxf(delta * 60.0, 1.0) or next.y == INF:
		_way = -_way
		return _leaving
	_at = next
	return true

## The floor under (x, y), or a little above it.
func _ground_at(x: float, y: float) -> Vector2:
	var w := get_world_2d()
	if not w:
		return Vector2(x, y)
	var q := PhysicsRayQueryParameters2D.create(Vector2(x, y - 90.0), Vector2(x, y + 260.0), MDSGameplaySetup.bit("world"))
	var hit := w.direct_space_state.intersect_ray(q)
	return Vector2(x, (hit.position as Vector2).y) if not hit.is_empty() else Vector2(x, INF)

func _place() -> void:
	var view := _view()
	if not view or not _body or _at.y == INF:
		return
	_body.transform = Transform3D(view.basis_at(_at.x) * Basis(Vector3.UP, _yaw), view.to_world(_at, free_depth))

func _play(wanted: String) -> void:
	if not _anim or _playing == wanted:
		return
	_playing = wanted
	var names: Array = Array(_anim.get_animation_list()).map(func(n: Variant) -> String: return String(n))
	for w: String in [wanted, "Run" if wanted == "Fly" else "Walk", "Idle"]:
		var n := MDS25DModelCheck.anim_for(w.to_lower(), names, {})
		if n != "":
			_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			_anim.play(n, 0.2)
			return
