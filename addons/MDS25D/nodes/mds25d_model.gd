@tool
@icon("res://addons/MDS25D/icons/mds25d_model.svg")
class_name MDS25DModel
extends Node
## A 3D look for a 2D character. Add it under an [MDSPlayer], an [MDSEnemy] or any 2D body: every
## frame, right before drawing, its 3D model stands where the body stands (feet on the play plane),
## turns to the body's facing, and plays the animation of the body's state. The 2D body still does
## all of the moving, colliding and fighting.
##
## [member model] is any 3D scene (a .glb or .gltf import, or a scene of your own) with an
## AnimationPlayer; [member animations] maps MDS states (Idle, Run, Jump, Fall, WallSlide, Dash,
## LedgeGrab, Attack...) to its animation names, and a state left out plays one of the same name if
## the model has it. Without a model it shows a simple jointed figure posed from the state, so a
## game is playable in 2.5D before any 3D art exists.

## The 3D scene shown. Empty: the built-in figure.
@export var model: PackedScene:
	set(v):
		model = v
		if is_inside_tree():
			rebuild()
## State -> animation of the model's AnimationPlayer (state names as the body's state machine has them).
@export var animations: Dictionary = {}
## How tall the model is drawn (px). 0: the height of the body's collision shape.
@export var height := 0.0
## Moves the model (px, facing right) from the feet of the body.
@export var offset := Vector2.ZERO
## How far in front of (+) or behind (-) the play plane it stands (m).
@export var depth := 0.0
## Seconds to turn around when the body's facing changes.
@export_range(0.0, 1.0, 0.01) var turn_time := 0.12
## Hides the body's 2D drawing (its Visual) while the model shows.
@export var hide_2d_visual := true
## Off: the model art faces left (-x) in its own scene.
@export var model_faces_right := true
@export_group("Built-in figure")
@export var color := Color("#d9a441")
@export var limb_color := Color("#8a5a2b")
## Makes the figure (or the model's meshes) glow with MDS-SRP's glow, when it runs over 3D.
@export var glow := false
@export var glow_color := Color(1.0, 0.85, 0.5)
@export_range(0.0, 16.0, 0.1) var glow_energy := 2.0

## The model shown (a Node3D outside the 2D tree's transform).
var instance: Node3D
## The model's AnimationPlayer (null: none).
var player: AnimationPlayer
## The state shown last.
var shown_state: StringName = &""
var _body: Node2D
var _view: MDS25DView
var _yaw := 0.0
var _figure: MDS25DFigure
var _hidden_visual: CanvasItem

func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.connect(_on_pre_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	if _hidden_visual and is_instance_valid(_hidden_visual):
		_hidden_visual.visible = true
	_hidden_visual = null

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	rebuild()

## The 2D body followed: the parent.
func get_body() -> Node2D:
	return get_parent() as Node2D

## Makes the model again (after [member model] changed).
func rebuild() -> void:
	if instance:
		instance.queue_free()
	instance = null
	player = null
	_figure = null
	shown_state = &""
	_body = get_body()
	if not _body:
		return
	var h_m := get_height() / _ppm()
	if model:
		var inst := model.instantiate()
		instance = inst as Node3D
		if not instance:
			inst.free()
			push_warning("MDS25DModel: the model of %s is not a 3D scene." % _body.name)
			return
		var aabb := _aabb(instance)
		if aabb.size.y > 0.0001:
			instance.scale = Vector3.ONE * (h_m / aabb.size.y)
		player = instance.find_children("*", "AnimationPlayer", true, false).pop_front() as AnimationPlayer
	else:
		_figure = MDS25DFigure.new()
		_figure.color = color
		_figure.limb_color = limb_color
		_figure.height = h_m
		_figure._build()
		instance = _figure
	instance.name = "Model3D"
	var holder := Node3D.new()
	holder.name = "%s_3D" % _body.name
	holder.add_child(instance)
	if not model_faces_right and model:
		instance.rotation.y = PI
	if glow:
		MDS25DGlow.mark(holder, glow_color, glow_energy)
	# A Node3D under this (non-3D) node sits in the 3D world by its own transform.
	add_child(holder, false, Node.INTERNAL_MODE_FRONT)
	instance = holder
	_yaw = _target_yaw()
	_hide_visual()
	sync()

func _hide_visual() -> void:
	if not hide_2d_visual or not _body:
		return
	var v := _body.get_node_or_null(^"Visual") as CanvasItem
	if v and v.visible:
		v.visible = false
		_hidden_visual = v

## The model's height in px: [member height], else the body's collision shape.
func get_height() -> float:
	if height > 0.0:
		return height
	var b := get_body()
	if b:
		if b.get(&"body_size") is Vector2:
			return (b.get(&"body_size") as Vector2).y
		for c in b.get_children():
			if c is CollisionShape2D and c.shape:
				return (c.shape as Shape2D).get_rect().size.y * absf((c as Node2D).scale.y)
	return 64.0

## Where the feet are, in the 2D world (px).
func feet() -> Vector2:
	var b := get_body()
	if not b:
		return Vector2.ZERO
	for c in b.get_children():
		if c is CollisionShape2D and c.shape:
			var r := (c.shape as Shape2D).get_rect()
			var bottom := (c as Node2D).transform * Vector2(r.get_center().x, r.end.y)
			return b.global_transform * bottom
	return b.global_position + Vector2(0, get_height() * 0.5)

func _ppm() -> float:
	if not _view or not is_instance_valid(_view):
		_view = MDS25DView.find(get_tree()) if is_inside_tree() else null
	return _view.pixels_per_metre if _view else MDS25DSpace.DEFAULT_PPM

func _facing() -> int:
	var b := get_body()
	if not b:
		return 1
	var f: Variant = b.get(&"facing")
	if f is int or f is float:
		return 1 if f >= 0 else -1
	return 1 if b.scale.x >= 0.0 else -1

func _target_yaw() -> float:
	# Facing right the model looks along +x (yaw 90 deg: a model's front is +z).
	return PI * 0.5 if _facing() > 0 else -PI * 0.5

## The body's state (its state machine's current state), or "".
func get_state() -> StringName:
	var b := get_body()
	if not b:
		return &""
	var m: Variant = b.get(&"machine")
	if m is Object and (m as Object).has_method(&"get_state"):
		return (m as Object).call(&"get_state")
	return &""

func _on_pre_draw() -> void:
	if not Engine.is_editor_hint():
		sync()

## Puts the model on the body now.
func sync(delta := -1.0) -> void:
	if not instance or not _body or not is_instance_valid(_body):
		return
	var ppm := _ppm()
	var dt := delta if delta >= 0.0 else get_process_delta_time()
	var target := _target_yaw()
	if turn_time <= 0.0 or dt <= 0.0:
		_yaw = target
	else:
		_yaw = lerp_angle(_yaw, target, clampf(dt / turn_time * 3.0, 0.0, 1.0))
	var at := feet() + Vector2(offset.x * _facing(), offset.y)
	instance.transform = Transform3D(Basis(Vector3.UP, _yaw), MDS25DSpace.to_3d(at, ppm, depth))
	instance.visible = _body.is_visible_in_tree()
	var state := get_state()
	var vel: Vector2 = _body.get(&"velocity") if _body.get(&"velocity") is Vector2 else Vector2.ZERO
	if _figure:
		_figure.pose(state, vel, dt)
	elif player and state != shown_state:
		var anim := String(animations.get(state, animations.get(String(state), state)))
		if player.has_animation(anim):
			player.play(anim, 0.12)
	shown_state = state

static func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		var vi := c as VisualInstance3D
		var xf := Transform3D.IDENTITY
		var at: Node = vi
		while at and at != n:
			if at is Node3D:
				xf = (at as Node3D).transform * xf
			at = at.get_parent()
		var box := xf * vi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
