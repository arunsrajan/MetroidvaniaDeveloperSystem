@tool
@icon("res://addons/MDS25D/icons/mds25d_wind_run.svg")
class_name MDS25DWindRun
extends Node2D
## A run ahead of a wall of wind (or water, sand, fire: give it other colours): once
## [member starts_when] is met and the player stands at the start, a wall comes after them along
## [member points], and they have to reach the end before it. Caught, they are hurt, put back at the
## start, and it begins again; at the end [member flag] is set and it never comes again.
##
## The way is a line of points in the room (px from this node; the first is the start, on the ground).
## It can turn and climb. The wall goes at [member speed], and faster while the player is far ahead
## ([member catch_up]), so it is always close behind. The rest of the room is the room's own:
## platforms, currents, hazards.
##
## A boss that lets a wind loose: [code]starts_when = ["boss:Old Pike"][/code]. Sounds: the bank's
## events [code]wind_run_start[/code], [code]wind_run[/code] (a loop) and [code]wind_run_end[/code].

signal started
signal caught
signal finished

const GALE := preload("res://addons/MDS25D/shaders/painted/mds25d_gale.gdshader")

enum Run { WAITING, WARNING, RUNNING, DONE }

## The way, px from this node.
@export var points := PackedVector2Array([Vector2.ZERO, Vector2(2400, 0)]):
	set(v):
		points = v
		_curve = null
		queue_redraw()
## MDS conditions for it to come ([code]boss:Old Pike[/code], [code]flag:bell_rung[/code]). Empty: from the start.
@export var starts_when: PackedStringArray = []
## The story flag set at the end. It never comes again once that is set.
@export var flag := "":
	set(value):
		flag = value
		# Tells MDS's reachability checks (quests, gates) that this flag can be earned here.
		if flag.strip_edges().is_empty():
			if has_meta(&"mds_grants"):
				remove_meta(&"mds_grants")
		else:
			set_meta(&"mds_grants", PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)]))
## The player this close to the start (px) sets it off.
@export_range(10.0, 4000.0, 1.0) var start_reach := 260.0
## Seconds of warning (the ground shakes) before it comes.
@export_range(0.0, 10.0, 0.05) var warning := 1.2
## How far behind the start it begins (px).
@export_range(0.0, 4000.0, 1.0) var head_start := 520.0
## How fast it comes (px/s).
@export_range(10.0, 3000.0, 1.0) var speed := 270.0
## How much faster it comes while the player is more than [member head_start] ahead (1: never faster).
@export_range(1.0, 6.0, 0.05) var catch_up := 1.9
@export_range(0, 99) var damage := 1
@export_group("Look")
@export var color := Color(0.93, 0.90, 0.84, 0.85)
@export var crest_color := Color(1.0, 0.98, 0.92)
## How tall and how deep along the way the wall is (m).
@export var wall_size := Vector2(20.0, 26.0)
@export_range(0.0, 30.0, 0.5) var shake := 5.0

var state: Run = Run.WAITING
## How far along the way its front is (px).
var front := 0.0
var _curve: Curve2D
var _time := 0.0
var _wall: Node3D
var _mats: Array[ShaderMaterial] = []
var _shown := 0.0
var _kit: MDSGameplay
var _shake_in := 0.0
var _loop: RefCounted

## The way as a curve, in the room's px.
func get_curve() -> Curve2D:
	if not _curve:
		_curve = Curve2D.new()
		for p in points:
			_curve.add_point(p)
	return _curve

func get_length() -> float:
	return get_curve().get_baked_length()

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_kit = MDSGameplay.find_from(self)
	if is_done():
		state = Run.DONE

func _exit_tree() -> void:
	if is_instance_valid(_wall):
		_wall.queue_free()
	_wall = null
	_stop_sound()

func is_done() -> bool:
	return not flag.is_empty() and _kit != null and bool(_kit.get_flag(flag))

func _player() -> MDSPlayer:
	return get_tree().get_first_node_in_group(&"player") as MDSPlayer

## How far along the way [param at] (world px) is.
func progress_of(at: Vector2) -> float:
	return get_curve().get_closest_offset(to_local(at))

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var p := _player()
	match state:
		Run.WAITING:
			if p and points.size() > 1 and not is_done() and p.global_position.distance_to(to_global(points[0])) < start_reach and (starts_when.is_empty() or (_kit and _kit.are_met(starts_when))):
				begin()
		Run.WARNING:
			_time -= delta
			_quake(delta, 0.6)
			if _time <= 0.0:
				state = Run.RUNNING
				var game := _kit.get_game() if _kit else null
				if MDSSfx.instance and game:
					_loop = MDSSfx.instance.play_loop(&"wind_run", p if p else self)
		Run.RUNNING:
			if not p:
				return
			if p.health and p.health.is_dead():
				_reset()
				return
			var at := progress_of(p.global_position)
			front += speed * (catch_up if at - front > head_start else 1.0) * delta
			_quake(delta, 1.0 - clampf((at - front) / 900.0, 0.0, 0.8))
			if at >= get_length() - 24.0:
				_finish()
			elif front > at + 12.0:
				_catch(p)

## Starts the wall now.
func begin() -> void:
	state = Run.WARNING
	_time = warning
	front = -head_start
	MDSSfx.play(&"wind_run_start", self)
	started.emit()

func _catch(p: MDSPlayer) -> void:
	caught.emit()
	_reset()
	var start := to_global(points[0]) + Vector2(0, -p.get_body_height() * 0.5 - 2.0)
	var kept := p.checkpoint_position
	p.set_checkpoint(start)
	if damage > 0 and p.health:
		var info := MDSDamageInfo.new()
		info.amount = damage
		info.source = self
		info.respawn = true
		if p.health.apply_damage(info) <= 0:
			p.respawn_to_safe_ground()
	else:
		p.respawn_to_safe_ground()
	p.checkpoint_position = kept

func _reset() -> void:
	state = Run.WAITING
	front = -head_start
	_stop_sound()

func _finish() -> void:
	state = Run.DONE
	if _kit and not flag.is_empty():
		_kit.set_flag(flag, true)
	_stop_sound()
	MDSSfx.play(&"wind_run_end", self)
	finished.emit()

func _stop_sound() -> void:
	if _loop and _loop.has_method(&"end"):
		_loop.call(&"end")
	_loop = null

func _quake(delta: float, share: float) -> void:
	_shake_in -= delta
	if shake <= 0.0 or _shake_in > 0.0:
		return
	_shake_in = 0.18
	var game := _kit.get_game() if _kit else null
	if game and game.room_camera and game.room_camera.has_method(&"shake"):
		game.room_camera.call(&"shake", shake * share, 0.25)

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var want := 1.0 if state == Run.RUNNING else 0.0
	if state == Run.DONE and _shown > 0.0:
		front += speed * 1.5 * delta # it sweeps on past, thinning out
	_shown = move_toward(_shown, want, delta * (1.2 if want > 0.0 else 0.7))
	if _shown <= 0.0:
		if _wall:
			_wall.visible = false
		return
	if not _wall:
		_make_wall()
	if not _wall:
		return
	_wall.visible = true
	for m in _mats:
		m.set_shader_parameter(&"shown", _shown)
	var view := MDS25DView.find(get_tree())
	var c := get_curve()
	var s := clampf(front, 0.0, get_length())
	var here := c.sample_baked(s)
	var ahead := c.sample_baked(minf(s + 40.0, get_length()))
	var behind := c.sample_baked(maxf(s - 40.0, 0.0))
	var way := (ahead - behind).normalized()
	here += way * (front - s) # before the start and past the end it goes straight on
	_wall.transform = Transform3D(Basis(Vector3.BACK, Vector2(way.x, -way.y).angle()), view.to_world(to_global(here)))

func _make_wall() -> void:
	var view := MDS25DView.find(get_tree())
	if not view or not view.root3d:
		return
	_wall = Node3D.new()
	_wall.name = "%s_Wall" % name
	_mats.clear()
	for i in 4:
		var q := QuadMesh.new()
		q.size = Vector2(wall_size.x, wall_size.y)
		var m := ShaderMaterial.new()
		m.shader = GALE
		m.set_shader_parameter(&"body", color)
		m.set_shader_parameter(&"crest", crest_color)
		m.set_shader_parameter(&"speed", 1.0 + i * 0.23)
		_mats.append(m)
		var c := MeshInstance3D.new()
		c.mesh = q
		c.material_override = m
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Its front edge on the line, each sheet a little further back and deeper in.
		c.position = Vector3(-wall_size.x * 0.5 + 1.0 - i * 1.1, 0.0, [1.0, 0.35, -1.6, -3.6][i])
		_wall.add_child(c)
	var p := CPUParticles3D.new()
	p.name = "Torn"
	p.amount = 90
	p.lifetime = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.0, wall_size.y * 0.35, 1.8)
	p.position.x = -3.0
	p.direction = Vector3(1, 0.4, 0)
	p.spread = 35.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 13.0
	p.gravity = Vector3(-4, 1.5, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.16, 0.16)
	var m2 := StandardMaterial3D.new()
	m2.albedo_texture = MDS25DAir.picture("petal")
	m2.albedo_color = crest_color
	m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q2.material = m2
	p.mesh = q2
	_wall.add_child(p)
	view.root3d.add_child(_wall)

func _draw() -> void:
	if not Engine.is_editor_hint() or points.size() < 2:
		return
	draw_polyline(points, Color(0.55, 0.65, 0.95), 4.0)
	draw_arc(points[0], start_reach, 0.0, TAU, 48, Color(0.55, 0.65, 0.95, 0.5), 2.0)
	draw_circle(points[-1], 14.0, Color(0.6, 0.95, 0.6))
