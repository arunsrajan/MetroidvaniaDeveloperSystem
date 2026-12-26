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
## the model has it. Without a model it shows a simple jointed figure posed from the state (an
## enemy shows the built-in 3D creature of its look, [MDS25DCreature]), so a game is playable in
## 2.5D before any 3D art exists.
##
## Names are found loosely, as [MDS25DModelCheck] finds them: any case, and a name that starts or
## ends with the state ("run_loop", "Armature|Idle") plays for it.
##
## Attacks: with an [MDSAttackController] on the body (the player's), each attack plays the
## animation named for its id in [member animations] (else "Attack"), sped up or slowed so its
## [code]hit[/code] marker lands as the hitbox comes out ([MDS25DAttackTiming]); the built-in
## figure swings in time with the attack's frames.
##
## Fight moves: an enemy or boss fighting with moves ([MDSMove], set in the Fight editor) tells
## each move it starts ([signal MDSEnemy.move_started]). Its animation ([member MDSMove.animation],
## else the move's kind: "strike", "dash", "beam"...), mapped in [member animations] or found by
## name, plays for as long as the move runs, sped up or slowed so its hit marker lands with the
## move's blow (its windup or telegraph). A move the model has no animation for keeps the state's.
## A knight or boss creature swings in time with it. Who stands on a platform that goes out of the play
## plane ([MDSInDepth]: a pendulum swinging toward the camera) is carried out and in with it, leaning as it
## does, and comes back on leaving it ([member leave_time]). [member attachments] hang things from the
## model's bones or the figure's hands (a sword, a lantern).

## The 3D scene shown. Empty: the built-in figure.
@export var model: PackedScene:
	set(v):
		model = v
		_names_of = null
		if is_inside_tree():
			rebuild()
		notify_property_list_changed()
## State -> animation of the model's AnimationPlayer (state names as the body's state machine has them).
## With a model, the inspector's [b]Animation map[/b] lists each movement state with a dropdown of the
## model's own animations (those embedded in its .fbx, .glb, .gltf or .blend) to pick from.
@export var animations: Dictionary = {}:
	set(v):
		animations = v
		_found.clear()
		shown_state = &""
## A movement state's animation (Idle, Run, Fall, WallSlide...) plays again from its start when it
## ends, even when the model's file doesn't mark it to loop (most exports don't).
@export var loop_moves := true
## Frames a second the model's animation is shown at: 0 moves it smoothly every frame drawn; 8 to 12
## holds each pose for a moment, as hand-drawn animation does. The built-in figure follows it too.
@export_range(0, 60, 1) var animation_fps := 0:
	set(v):
		animation_fps = maxi(v, 0)
		_anim_clock = 0.0
		_apply_playback()
## A state's own frames a second (state name -> fps; "Attack" for every attack), over
## [member animation_fps] while that state shows. A state left out, or at 0, uses [member animation_fps].
## The inspector's [b]Animation map[/b] sets it, beside each state's animation.
@export var animation_fps_by_state: Dictionary = {}:
	set(v):
		animation_fps_by_state = v
		_apply_playback()
## How fast the model's animations play (1: as made, 0.5: half as fast).
@export_range(0.05, 4.0, 0.05) var animation_speed := 1.0:
	set(v):
		animation_speed = maxf(v, 0.01)
		_apply_playback()
## How tall the model is drawn (px). 0: the height of the body's collision shape.
@export var height := 0.0
## Moves the model (px, facing right) from the feet of the body.
@export var offset := Vector2.ZERO
## How far in front of (+) or behind (-) the play plane it stands (m).
@export var depth := 0.0
## Turns the model this many degrees from straight sideways toward the camera, whichever way it faces,
## so a face, a scarf or a weapon can be read from the side.
@export_range(0.0, 90.0, 0.5) var toward_camera := 0.0
## How brightly it flashes as it is hurt (0: not at all), with the painted character shader
## ([code]mds25d_painted_character[/code]) or any with the instance value [code]mds25d_flash[/code].
@export_range(0.0, 1.0, 0.05) var hurt_flash := 0.85
## Seconds to turn around when the body's facing changes.
@export_range(0.0, 1.0, 0.01) var turn_time := 0.12
## Seconds the model takes from one plane of the room to another ([MDSPlane]): the player's, or that of
## an enemy that comes after them ([member MDSEnemy.follows_planes]).
@export_range(0.0, 1.0, 0.01) var plane_time := 0.2
## Seconds it takes to come back to the play plane from a platform that had carried it out of it; on the
## ground it is there three times as soon.
@export_range(0.0, 3.0, 0.01) var leave_time := 0.55
## Hides the body's 2D drawing (its Visual) while the model shows.
@export var hide_2d_visual := true
## Off: the model art faces left (-x) in its own scene.
@export var model_faces_right := true
## Things held or worn (a sword, a shield, a lantern), each hanging from a bone or a figure's point.
@export var attachments: Array[MDS25DAttachment] = []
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
## How much of an enemy shows while it stands in a plane in front of the player's (1: all of it).
@export_range(0.05, 1.0, 0.05) var away_alpha := 0.4
## The plane of the room the player's model is in or on its way to, and how deep it is now.
var _plane := 0
var _plane_room: Node
var _plane_to := 0.0
var _plane_at := 0.0
var _plane_known := false
var _alpha := 1.0
## The platform that carries it in depth (its id; 0: none), how deep it is now (x, m) and how it leans with
## it (y, rad), and how far that is from where it should be as it gets on or off.
var _ride_by := 0
var _ride_at := Vector2.ZERO
var _ride_off := Vector2.ZERO
var _ride_left := 0.0 ## 1 .. 0
## The state shown last.
var shown_state: StringName = &""
var _body: Node2D
var _view: MDS25DView
var _yaw := 0.0
var _figure: MDS25DFigure
var _creature: MDS25DCreature
var _hidden_visual: CanvasItem
var _hid_self := false
var _hidden_more: Array[CanvasItem] = []
## The attack shown, and how long it has run (s).
var _attack: MDSAttackData
var _attack_time := 0.0
var _controller: Node
## Fight moves running, each [move, animation played ("": none), seconds, hit seconds, time run].
var _moves: Array = []
## Wanted name -> the model's animation found for it ("": none), for this model.
var _found := {}
## Attachments made: [MDS25DAttachment, Node3D].
var _attached: Array = []
## Time not yet shown while [member animation_fps] holds a pose (s).
var _anim_clock := 0.0
## The model whose animation names [method model_animations] read, and those names.
var _names_of: PackedScene
var _names := PackedStringArray()
var _flash := 0.0
var _flash_shown := 0.0
var _flashes: Array[GeometryInstance3D] = []
var _health: MDSHealth

## Movement states that loop ([member loop_moves]).
const LOOPING_STATES: Array[StringName] = [&"Idle", &"Run", &"Fall", &"Crouch", &"WallSlide", &"WallCling",
	&"WallRun", &"Climb", &"Swim", &"Glide", &"Fly", &"Swing", &"LedgeGrab", &"Rest", &"Grapple", &"Patrol", &"Chase"]
## States listed in the inspector's Animation map for a body that isn't the player.
const ENEMY_STATES: Array[StringName] = [&"Idle", &"Patrol", &"Chase", &"Run", &"Jump", &"Fall", &"Attack", &"Hurt", &"Dead"]
## The inspector's Animation map: one property per state, "animation_map/<state>".
const MAP_PREFIX := "animation_map/"
## The Animation map's choice for a state left to be found by name.
const BY_NAME := "(by name)"
## The Animation map's frames-a-second setting for a state: "animation_map/<state> fps".
const FPS_SUFFIX := " fps"
## The Animation map's fight moves: "animation_map/moves/<animation name>" (and " fps").
const MOVES_PREFIX := "animation_map/moves/"

func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.connect(_on_pre_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	if _hidden_visual and is_instance_valid(_hidden_visual):
		_hidden_visual.visible = true
	_hidden_visual = null
	for v in _hidden_more:
		if is_instance_valid(v):
			v.visible = true
	_hidden_more.clear()
	if _hid_self and _body and is_instance_valid(_body):
		_body.self_modulate.a = 1.0
	_hid_self = false
	_watch_attacks(null)
	_watch_moves(null)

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
	_creature = null
	_attached.clear()
	_found.clear()
	_moves.clear()
	shown_state = &""
	_watch_moves(null)
	_body = get_body()
	if not _body:
		return
	var h_m := get_height() / _ppm()
	var shown := model
	var view := _get_view()
	if not shown and view:
		shown = view.enemy_model_for(_body)
	if shown:
		var inst := shown.instantiate()
		instance = inst as Node3D
		if not instance:
			inst.free()
			push_warning("MDS25DModel: the model of %s is not a 3D scene." % _body.name)
			return
		var aabb := _aabb(instance)
		if aabb.size.y > 0.0001:
			instance.scale = Vector3.ONE * (h_m / aabb.size.y)
		player = instance.find_children("*", "AnimationPlayer", true, false).pop_front() as AnimationPlayer
		_apply_playback()
	elif _body is MDSEnemy or _body.is_in_group(&"enemy"):
		_creature = MDS25DCreature.new()
		var spec := creature_spec(_body, height, _ppm(), color)
		_creature.kind = spec.kind
		_creature.size = spec.size
		_creature.color = spec.color
		_creature.build()
		instance = _creature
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
	if not model_faces_right and shown:
		instance.rotation.y = PI
	_attach(h_m)
	if glow:
		MDS25DGlow.mark(holder, glow_color, glow_energy)
	if view and view.art_style:
		view.art_style.apply(holder)
	# A Node3D under this (non-3D) node sits in the 3D world by its own transform.
	add_child(holder, false, Node.INTERNAL_MODE_FRONT)
	instance = holder
	_yaw = _target_yaw()
	_hide_visual()
	_watch_attacks(_find_controller())
	_watch_moves(_body if _body.has_signal(&"move_started") else null)
	_watch_health.call_deferred()
	sync()

## Hears the body being hurt, for [member hurt_flash].
func _watch_health() -> void:
	_flashes.clear()
	if hurt_flash <= 0.0 or not instance or not is_instance_valid(_body):
		return
	for g in instance.find_children("*", "GeometryInstance3D", true, false):
		_flashes.append(g)
	var h := MDSHealth.of(_body)
	if h and h != _health:
		_health = h
		h.damaged.connect(func(_info: MDSDamageInfo) -> void: _flash = hurt_flash)

func _show_flash(dt: float) -> void:
	if _flash <= 0.0 and _flash_shown <= 0.0:
		return
	_flash_shown = _flash
	_flash = move_toward(_flash, 0.0, dt * 6.0)
	for g in _flashes:
		if is_instance_valid(g):
			g.set_instance_shader_parameter(&"mds25d_flash", _flash_shown)

## Hides the body's own drawing: its "Visual" child, an enemy's sprite, and what an enemy draws
## itself (MDSEnemy draws its shape in [code]_draw[/code]).
func _hide_visual() -> void:
	if not hide_2d_visual or not _body:
		return
	var v := _body.get_node_or_null(^"Visual") as CanvasItem
	if v and v.visible:
		v.visible = false
		_hidden_visual = v
	var spr: Variant = _body.get(&"sprite")
	if spr is CanvasItem and (spr as CanvasItem).visible and spr != v:
		(spr as CanvasItem).visible = false
		_hidden_more.append(spr)
	if _body is MDSEnemy and not _hid_self:
		_body.self_modulate.a = 0.0
		_hid_self = true

## Hangs [member attachments] on the model, [param h_m] metres tall.
func _attach(h_m: float) -> void:
	for a in attachments:
		if not a:
			continue
		var at := attach_point(a.point)
		if not at:
			push_warning("MDS25DModel: %s has no bone or point named %s." % [_body.name, a.point])
			continue
		var n := a.make(h_m)
		at.add_child(n)
		_attached.append([a, n])

## The node attachments hang from at [param point]: the figure's point, else a bone of the model's
## skeleton (a [BoneAttachment3D] is made for it). Null if there is neither.
func attach_point(p_point: String) -> Node3D:
	var fig: MDS25DFigure = _figure
	if not fig and _creature:
		fig = _creature.parts.get("figure")
	if fig:
		return fig.point(p_point)
	if not instance:
		return null
	for sk in instance.find_children("*", "Skeleton3D", true, false):
		var skel := sk as Skeleton3D
		if skel.find_bone(p_point) >= 0:
			var ba := BoneAttachment3D.new()
			ba.name = "Attach_%s" % p_point
			ba.bone_name = p_point
			skel.add_child(ba)
			return ba
	return null

func _find_controller() -> Node:
	if not _body:
		return null
	for c in _body.get_children():
		if c is MDSAttackController:
			return c
	return null

func _watch_attacks(c: Node) -> void:
	if _controller and is_instance_valid(_controller):
		if _controller.attack_started.is_connected(_on_attack_started):
			_controller.attack_started.disconnect(_on_attack_started)
		if _controller.attack_ended.is_connected(_on_attack_ended):
			_controller.attack_ended.disconnect(_on_attack_ended)
	_controller = c
	if c:
		c.attack_started.connect(_on_attack_started)
		c.attack_ended.connect(_on_attack_ended)

var _move_source: Node

func _watch_moves(b: Node) -> void:
	if _move_source and is_instance_valid(_move_source):
		if _move_source.is_connected(&"move_started", _on_move_started):
			_move_source.disconnect(&"move_started", _on_move_started)
		if _move_source.is_connected(&"move_ended", _on_move_ended):
			_move_source.disconnect(&"move_ended", _on_move_ended)
	_move_source = b
	if b:
		b.connect(&"move_started", _on_move_started)
		b.connect(&"move_ended", _on_move_ended)

## The model's animation for [param wanted] (a state, an attack id, a move's animation): mapped in
## [member animations] or found by name ([method MDS25DModelCheck.anim_for]); "" when it has none.
func find_animation(wanted: StringName) -> String:
	if not player or wanted == &"":
		return ""
	if _found.has(wanted):
		return _found[wanted]
	var key := String(wanted)
	var name := ""
	var mapped: Variant = animations.get(wanted, animations.get(key))
	if mapped != null and player.has_animation(String(mapped)):
		name = String(mapped)
	elif player.has_animation(key):
		name = key
	else:
		var names: Array = []
		for a in player.get_animation_list():
			names.append(String(a))
		name = MDS25DModelCheck.anim_for(key.to_lower(), names, animations)
	_found[wanted] = name
	return name

## The fight move shown now (the last one started that the model animates), or null.
func get_move() -> MDSMove:
	for i in range(_moves.size() - 1, -1, -1):
		if _moves[i][1] != "" or not player:
			return _moves[i][0]
	return null

## How far through the move shown it is (0 to 1; -1 without one, or when its length isn't known).
func move_progress() -> float:
	var e := _shown_move()
	if e.is_empty() or float(e[2]) <= 0.0:
		return -1.0
	return clampf(float(e[4]) / float(e[2]), 0.0, 1.0)

func _shown_move() -> Array:
	for i in range(_moves.size() - 1, -1, -1):
		var e: Array = _moves[i]
		if e[1] != "" or (not player and float(e[3]) > 0.0):
			return e
	return []

func _on_move_started(move: MDSMove, anim: StringName, seconds: float, hit_seconds: float) -> void:
	_on_move_ended(move)
	var name := find_animation(anim)
	_moves.append([move, name, seconds, hit_seconds, 0.0])
	if name != "":
		# Timed to the move's blow, so animation_speed (the player's speed_scale) is taken back out.
		player.play(name, 0.08, MDS25DAttackTiming.speed_for_move(player.get_animation(name), seconds, hit_seconds) / player.speed_scale)
		shown_state = &"Move"
	elif not player and hit_seconds > 0.0 and seconds > 0.0 and _creature:
		var f: Variant = _creature.parts.get("figure")
		if f is MDS25DFigure:
			(f as MDS25DFigure).attack_windup = clampf(hit_seconds / seconds, 0.05, 0.9)

func _on_move_ended(move: MDSMove) -> void:
	for i in range(_moves.size() - 1, -1, -1):
		if _moves[i][0] == move:
			var was_shown: bool = _moves[i][1] != ""
			_moves.remove_at(i)
			if was_shown and _shown_move().is_empty():
				shown_state = &""
			return

## The attack shown now, or null.
func get_attack() -> MDSAttackData:
	return _attack

## How far through the attack shown it is (0 to 1; -1 without one).
func attack_progress() -> float:
	return MDS25DAttackTiming.progress(_attack, _attack_time) if _attack else -1.0

func _on_attack_started(a: MDSAttackData) -> void:
	_attack = a
	_attack_time = 0.0
	if _figure:
		_figure.attack_windup = MDS25DAttackTiming.windup(a)
	if player:
		var anim := attack_animation(a)
		if not anim.is_empty():
			player.play(anim, 0.05, MDS25DAttackTiming.speed_for(player.get_animation(anim), a) / player.speed_scale)
			shown_state = &"Attack"

func _on_attack_ended(_a: MDSAttackData) -> void:
	_attack = null
	shown_state = &""

## The model's animation for [param a]: the one mapped to its id, else "Attack" (mapped or not);
## "" when the model has none.
func attack_animation(a: MDSAttackData) -> String:
	if not player or not a:
		return ""
	for key in [a.id, "Attack"]:
		var name := find_animation(StringName(key))
		if name != "":
			return name
	return ""

## The model's height in px: [member height], else the body's collision shape.
func get_height() -> float:
	return height_of(get_body(), height)

## The built-in creature an enemy [param body] gets ([MDS25DCreature]): {kind, size (m), color}.
## [param p_height] is the model's [member height] (0: the body's), [param fallback] its color.
static func creature_spec(body: Node, p_height: float, ppm: float, fallback: Color) -> Dictionary:
	var h := height_of(body, p_height)
	var bs: Variant = body.get(&"body_size")
	var px: Vector2 = bs if bs is Vector2 else Vector2(h, h)
	var bc: Variant = body.get(&"body_color")
	return {"kind": MDS25DCreature.kind_for(body), "size": Vector2(px.x, h) / ppm, "color": bc if bc is Color else fallback}

## The height in px of a model of [param b]: [param p_height] when set, else the body's size or collision shape.
static func height_of(b: Node, p_height := 0.0) -> float:
	if p_height > 0.0:
		return p_height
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

func _get_view() -> MDS25DView:
	if not _view or not is_instance_valid(_view):
		_view = MDS25DView.find(get_tree()) if is_inside_tree() else null
	return _view

func _ppm() -> float:
	var v := _get_view()
	return v.pixels_per_metre if v else MDS25DSpace.DEFAULT_PPM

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

## Sets the model's AnimationPlayer to [member animation_speed], and to step by hand when
## [member animation_fps] holds poses.
func _apply_playback() -> void:
	if not player or not is_instance_valid(player):
		return
	player.speed_scale = animation_speed
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if _steps() \
		else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

## Frames a second shown for [param state]: its own ([member animation_fps_by_state]) when set, else
## [member animation_fps]. 0: smooth.
func fps_for(state: StringName) -> int:
	var own := int(animation_fps_by_state.get(String(state), 0))
	return own if own > 0 else animation_fps

## Whether any state holds poses, so the AnimationPlayer is stepped by hand.
func _steps() -> bool:
	if animation_fps > 0:
		return true
	for v in animation_fps_by_state.values():
		if int(v) > 0:
			return true
	return false

## The animations in [member model] (embedded in its .fbx, .glb, .gltf or .blend, or in its own
## AnimationPlayer), as the inspector's Animation map offers them. Empty without a model.
func model_animations() -> PackedStringArray:
	if not model:
		return PackedStringArray()
	if _names_of != model:
		_names_of = model
		_names = MDS25DModelCheck.animation_names(model)
	return _names

## The states the inspector's Animation map lists: the player's ([constant MDSPlayer.STATE_NAMES]),
## an enemy's or boss's own ([method MDSEnemy.state_names]: Waiting and Fight for an [MDSMoveEnemy],
## Dormant, Idle and Stagger for an [MDSMoveBoss]...), else an enemy's usual ones and those its state
## machine has; then any other key already mapped that isn't one of its [method fight_moves].
func movement_states() -> PackedStringArray:
	var out := PackedStringArray()
	var b := get_parent()
	if b is MDSPlayer:
		out = MDSPlayer.STATE_NAMES.duplicate()
	elif b is MDSEnemy:
		out = (b as MDSEnemy).state_names()
	else:
		for st in ENEMY_STATES:
			out.append(String(st))
		var m: Variant = b.get(&"machine") if b else null
		if m is Object and (m as Object).get(&"states") is Dictionary:
			for st in (m as Object).get(&"states"):
				if not String(st) in out:
					out.append(String(st))
	var moves := fight_moves()
	for k in animations.keys() + animation_fps_by_state.keys():
		if not String(k) in out and not String(k) in moves:
			out.append(String(k))
	return out

## The animation names the body's fight moves ask for ([method MDSEnemy.fight_animation_names]),
## listed under [b]Fight moves[/b] in the Animation map; those that are also states left out.
func fight_moves() -> PackedStringArray:
	var b := get_parent()
	if not b is MDSEnemy:
		return PackedStringArray()
	var out := PackedStringArray()
	var states := (b as MDSEnemy).state_names()
	for n in (b as MDSEnemy).fight_animation_names():
		if not n in states:
			out.append(n)
	return out

func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	var names := model_animations()
	var choices := PackedStringArray([BY_NAME])
	for n in names:
		# An enum hint splits on "," and reads "name:value": such names can't be offered.
		if not "," in n and not ":" in n:
			choices.append(n)
	props.append({"name": "Animation map", "type": TYPE_NIL, "usage": PROPERTY_USAGE_GROUP, "hint_string": MAP_PREFIX})
	var states := movement_states()
	# Attacks of an attack controller (the player's): an enemy fighting with states or moves has none.
	if not get_parent() is MDSEnemy and not "Attack" in states:
		states.append("Attack")
	_map_rows(props, MAP_PREFIX, states, names, choices)
	var moves := fight_moves()
	if not moves.is_empty():
		props.append({"name": "Fight moves", "type": TYPE_NIL, "usage": PROPERTY_USAGE_SUBGROUP, "hint_string": MOVES_PREFIX})
		_map_rows(props, MOVES_PREFIX, moves, names, choices)
	return props

## One row each in the Animation map: the animation (only with a model: the built-in figure has none
## to pick) and its frames a second (always, the figure following them too).
static func _map_rows(props: Array[Dictionary], prefix: String, keys: PackedStringArray, names: PackedStringArray, choices: PackedStringArray) -> void:
	for st in keys:
		if not names.is_empty():
			props.append({"name": prefix + st, "type": TYPE_STRING, "hint": PROPERTY_HINT_ENUM,
				"hint_string": ",".join(choices), "usage": PROPERTY_USAGE_EDITOR})
		props.append({"name": prefix + st + FPS_SUFFIX, "type": TYPE_INT, "hint": PROPERTY_HINT_RANGE,
			"hint_string": "0,60,1", "usage": PROPERTY_USAGE_EDITOR})

## The state or move an Animation map property is for ("" for any other property).
static func _map_key(p: String) -> String:
	if p.begins_with(MOVES_PREFIX):
		return p.trim_prefix(MOVES_PREFIX)
	if p.begins_with(MAP_PREFIX):
		return p.trim_prefix(MAP_PREFIX)
	return ""

func _get(property: StringName) -> Variant:
	var key := _map_key(String(property))
	if key.is_empty():
		return null
	if key.ends_with(FPS_SUFFIX):
		return int(animation_fps_by_state.get(key.trim_suffix(FPS_SUFFIX), 0))
	return String(animations.get(key, BY_NAME))

func _set(property: StringName, value: Variant) -> bool:
	var st := _map_key(String(property))
	if st.is_empty():
		return false
	if st.ends_with(FPS_SUFFIX):
		var by := animation_fps_by_state.duplicate()
		var fps := clampi(int(value), 0, 60)
		if fps <= 0:
			by.erase(st.trim_suffix(FPS_SUFFIX))
		else:
			by[st.trim_suffix(FPS_SUFFIX)] = fps
		animation_fps_by_state = by
		return true
	var map := animations.duplicate()
	if String(value) == BY_NAME or String(value).is_empty():
		map.erase(st)
	else:
		map[st] = String(value)
	animations = map
	return true

func _fade_to(alpha: float, dt: float) -> void:
	if is_equal_approx(_alpha, alpha) or not instance:
		return
	_alpha = move_toward(_alpha, alpha, dt * 4.0 if dt > 0.0 else 1.0)
	for g in instance.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).transparency = 1.0 - _alpha

## Where the body's plane of the room is ([MDSPlane]), gone to in [member plane_time] seconds.
func _plane_depth(dt: float) -> float:
	var to := 0.0
	var p := _body as MDSPlayer
	if p:
		var index := MDSPlane.current(p.gameplay)
		var room: Node = p.game.room_node if p.game and is_instance_valid(p.game.room_node) else p.get_parent()
		if index != _plane or room != _plane_room:
			_plane_to = MDSPlane.depth_of(room, index)
			_plane = index
			_plane_room = room
		to = _plane_to
	else:
		var own := MDSPlane.of(_body)
		var en := _body as MDSEnemy
		to = own.depth if own else 0.0
		if en and en.own_plane >= 0:
			if en.own_plane != _plane or not _plane_known:
				_plane = en.own_plane
				_plane_to = MDSPlane.depth_of(en._room(), _plane)
			to = _plane_to
		if en and en.gameplay and (own or en.own_plane >= 0):
			# In front of a player who is one plane back: they are seen through it.
			var p_at := MDSPlane.depth_of(en._room(), MDSPlane.current(en.gameplay))
			_fade_to(away_alpha if to > p_at + 0.1 else 1.0, dt)
		if not _plane_known:
			_plane_known = true
			_plane_at = to
	_plane_at = move_toward(_plane_at, to, maxf(absf(to - _plane_at), 0.5) * clampf(dt / maxf(plane_time, 0.001) * 3.0, 0.0, 1.0))
	return _plane_at

## How deep a platform that carries the body has it ([MDSInDepth]; x, m), and how it leans (y, rad): along
## with the platform, but for a moment as it gets on, and coming back as it gets off.
func _ride(dt: float) -> Vector2:
	var to := Vector2(MDSInDepth.depth_of(_body) / _ppm(), MDSInDepth.lean_of(_body))
	var by := MDSInDepth.carrier_of(_body)
	if by != _ride_by:
		_ride_by = by
		_ride_off = _ride_at - to
		_ride_left = 1.0
	if _ride_left > 0.0:
		var whole := 0.12 if by != 0 else leave_time
		if by == 0 and _body is CharacterBody2D and (_body as CharacterBody2D).is_on_floor():
			whole /= 3.0
		_ride_left = maxf(_ride_left - dt / maxf(whole, 0.001), 0.0)
	_ride_at = to + _ride_off * smoothstep(0.0, 1.0, _ride_left)
	return _ride_at

## How deep it is drawn now (m; + in front of the play plane).
func get_depth() -> float:
	return depth + _plane_at + _ride_at.x

## How deep [param body] is drawn (m): its model's depth, else its own ([MDSInDepth]).
static func depth_of(body: Node2D, ppm: float) -> float:
	for c in body.get_children():
		if c is MDS25DModel:
			return (c as MDS25DModel).get_depth()
	return MDSInDepth.depth_of(body) / ppm

func _on_pre_draw() -> void:
	if not Engine.is_editor_hint():
		sync()

## Puts the model on the body now.
func sync(delta := -1.0) -> void:
	if not instance or not _body or not is_instance_valid(_body):
		return
	var ppm := _ppm()
	var view := _get_view()
	var dt := delta if delta >= 0.0 else get_process_delta_time()
	var target := _target_yaw()
	if turn_time <= 0.0 or dt <= 0.0:
		_yaw = target
	else:
		_yaw = lerp_angle(_yaw, target, clampf(dt / turn_time * 3.0, 0.0, 1.0))
	var at := feet() + Vector2(offset.x * _facing(), offset.y)
	var ride := _ride(dt)
	var deep := depth + _plane_depth(dt) + ride.x
	var where := view.to_world(at, deep) if view else MDS25DSpace.to_3d(at, ppm, deep)
	var b := view.basis_at(at.x) if view else Basis.IDENTITY
	var turned := _yaw - signf(sin(_yaw)) * deg_to_rad(toward_camera) * absf(sin(_yaw))
	instance.transform = Transform3D(b * Basis(Vector3.RIGHT, ride.y) * Basis(Vector3.UP, turned), where)
	_show_flash(maxf(dt, 0.0))
	# A player on a swing hangs from the hands, tilted with the swing.
	var swing := (_body as MDSPlayer).machine.current as MDSPlayerSwingState if _body is MDSPlayer and (_body as MDSPlayer).machine else null
	if swing:
		var hold := swing.hold_point()
		var pivot := view.to_world(hold, deep) if view else MDS25DSpace.to_3d(hold, ppm, deep)
		# The feet straight below the hands (the body hangs as far below them as it does now),
		# then turned with the swing: the 2D position is already round the arc, so it isn't used as is.
		var body := _body as Node2D
		var hang := hold + Vector2(0.0, hold.distance_to(body.global_position)) + (feet() - body.global_position) + Vector2(offset.x * _facing(), offset.y)
		var straight := view.to_world(hang, deep) if view else MDS25DSpace.to_3d(hang, ppm, deep)
		var tilt := b * Basis(Vector3.BACK, swing.angle)
		instance.transform = Transform3D(tilt * Basis(Vector3.UP, _yaw), pivot + tilt * (b.inverse() * (straight - pivot)))
	instance.visible = _body.is_visible_in_tree()
	# A body flickering while invulnerable (modulate) flickers in 3D too.
	if _body.modulate.a < 0.5:
		instance.visible = false
	var state := get_state()
	# With frames a second for what shows (the state's own, else animation_fps), the animation moves
	# on only in whole frames of 1/fps seconds.
	var anim_dt := dt
	var fps := fps_for(&"Attack" if _attack else state)
	# A fight move playing on the model steps at its own frames a second, when it has them.
	var shown := _shown_move()
	if not _attack and not shown.is_empty() and shown[0] is MDSMove:
		var own := int(animation_fps_by_state.get(String((shown[0] as MDSMove).animation_name()), 0))
		if own > 0:
			fps = own
	if fps > 0:
		var step := 1.0 / fps
		_anim_clock += maxf(dt, 0.0)
		anim_dt = floorf(_anim_clock / step + 0.0001) * step
		_anim_clock = maxf(_anim_clock - anim_dt, 0.0)
	else:
		_anim_clock = 0.0
	# Held still in time, or frozen: it stays as it is.
	var still := _body is MDSEnemy and (_body as MDSEnemy).is_still()
	if still:
		anim_dt = 0.0
	if player and player.active == still:
		player.active = not still
	if _attack:
		_attack_time += dt
	for e: Array in _moves if not still else []:
		e[4] = float(e[4]) + dt
	var moving := not _shown_move().is_empty()
	var vel: Vector2 = _body.get(&"velocity") if _body.get(&"velocity") is Vector2 else Vector2.ZERO
	var posing := (fps <= 0 or anim_dt > 0.0) and not still
	if _figure and posing:
		_figure.pose(&"Attack" if _attack else state, vel, anim_dt * animation_speed, attack_progress())
	elif _creature and posing:
		_creature.pose(state, vel, anim_dt * animation_speed, attack_progress() if _attack else move_progress())
	elif player and not _attack and not moving:
		if state != shown_state:
			var anim := find_animation(state)
			if anim != "":
				player.play(anim, 0.12)
		elif loop_moves and state in LOOPING_STATES and not player.is_playing():
			# The file's animation doesn't loop: start it again.
			var again := find_animation(state)
			if again != "":
				player.play(again)
	if player and _steps() and anim_dt > 0.0:
		player.advance(anim_dt)
	if not _attack and not moving:
		shown_state = state
	for pair in _attached:
		(pair[1] as Node3D).visible = (pair[0] as MDS25DAttachment).shows_in(&"Attack" if _attack else state) and (pair[0] as MDS25DAttachment).is_owned_by(_body)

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
