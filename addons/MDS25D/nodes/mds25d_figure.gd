@tool
class_name MDS25DFigure
extends Node3D
## The built-in 3D figure of [MDS25DModel]: a jointed body (hips, torso, head, two arms, two legs)
## posed from an MDS state each frame, so a character can be seen in 2.5D before it has a model.
## It faces +z in its own space and stands on y = 0, [member height] metres tall.

@export var height := 1.0
@export var color := Color("#d9a441")
@export var limb_color := Color("#8a5a2b")

var hips: Node3D
var torso: Node3D
var head: MeshInstance3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
## The share of an attack spent winding up (its startup frames over all its frames).
var attack_windup := 0.2
## The pose shown: the state, and how far its cycle has run (s).
var state: StringName = &""
var cycle := 0.0
var _body_mat: StandardMaterial3D
var _limb_mat: StandardMaterial3D

func _ready() -> void:
	_build()

func _build() -> void:
	if hips:
		return
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = color
	_body_mat.roughness = 0.6
	_limb_mat = StandardMaterial3D.new()
	_limb_mat.albedo_color = limb_color
	_limb_mat.roughness = 0.7
	var h := height
	var leg := h * 0.45
	hips = Node3D.new()
	hips.name = "Hips"
	hips.position.y = leg
	add_child(hips)
	torso = Node3D.new()
	torso.name = "Torso"
	hips.add_child(torso)
	var chest := _capsule(h * 0.14, h * 0.36, _body_mat)
	chest.position.y = h * 0.18
	torso.add_child(chest)
	head = MeshInstance3D.new()
	head.name = "Head"
	var s := SphereMesh.new()
	s.radius = h * 0.1
	s.height = h * 0.2
	head.mesh = s
	head.material_override = _body_mat
	head.position.y = h * 0.44
	torso.add_child(head)
	# The nose: which way it looks.
	var nose := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(h * 0.05, h * 0.04, h * 0.08)
	nose.mesh = b
	nose.material_override = _limb_mat
	nose.position = Vector3(0, 0, h * 0.1)
	head.add_child(nose)
	arm_l = _limb(torso, Vector3(h * 0.16, h * 0.34, 0), h * 0.34, h * 0.045, "ArmL")
	arm_r = _limb(torso, Vector3(-h * 0.16, h * 0.34, 0), h * 0.34, h * 0.045, "ArmR")
	leg_l = _limb(hips, Vector3(h * 0.07, 0, 0), leg, h * 0.06, "LegL")
	leg_r = _limb(hips, Vector3(-h * 0.07, 0, 0), leg, h * 0.06, "LegR")

func _capsule(radius: float, length: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = maxf(length, radius * 2.0)
	mi.mesh = c
	mi.material_override = mat
	return mi

## A limb hanging from [param at] (its pivot), swinging around x (forward and back).
func _limb(parent: Node3D, at: Vector3, length: float, radius: float, p_name := "") -> Node3D:
	var pivot := Node3D.new()
	pivot.position = at
	if not p_name.is_empty():
		pivot.name = p_name
	parent.add_child(pivot)
	var m := _capsule(radius, length, _limb_mat)
	m.position.y = -length * 0.5
	pivot.add_child(m)
	# Its end (a hand, a foot), where attachments go.
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position.y = -length
	pivot.add_child(tip)
	return pivot

## The points things can be attached to ([MDS25DAttachment]): hand_r (the leading hand), hand_l,
## head, torso, hips, foot_r, foot_l.
const POINTS := ["hand_r", "hand_l", "head", "torso", "hips", "foot_r", "foot_l"]

## The node of attachment point [param point] ([constant POINTS]), or null.
func point(p_point: String) -> Node3D:
	_build()
	match p_point:
		"hand_r":
			return arm_r.get_node(^"Tip")
		"hand_l":
			return arm_l.get_node(^"Tip")
		"head":
			return head
		"torso":
			return torso
		"hips":
			return hips
		"foot_r":
			return leg_r.get_node(^"Tip")
		"foot_l":
			return leg_l.get_node(^"Tip")
	return null

## Every mesh of the figure (to mark it glowing).
func meshes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for c in find_children("*", "MeshInstance3D", true, false):
		out.append(c)
	return out

## Poses the figure for [param p_state] (an MDS state name), moving at [param velocity] (px/s).
## [param attack_progress] (0 to 1, -1: none) times an attack's swing to its frames: wound back
## through the startup, swinging through the active frames, following through after.
func pose(p_state: StringName, velocity: Vector2, delta: float, attack_progress := -1.0) -> void:
	_build()
	if p_state != state:
		state = p_state
		cycle = 0.0
	cycle += maxf(delta, 0.0)
	var speed := absf(velocity.x)
	var t := cycle
	var swing := 0.0 ## legs forward/back (rad)
	var arms := 0.0 ## arms forward/back (rad)
	var arms_up := 0.0 ## both arms raised (rad, forward)
	var lean := 0.0 ## torso pitch forward (rad)
	var crouch := 0.0 ## hips lowered (fraction of height)
	var tuck := 0.0 ## knees up (rad)
	var spin := 0.0 ## whole body roll (rad)
	match String(state):
		"Run":
			var f := 2.0 + speed / 120.0
			swing = sin(t * TAU * f * 0.5) * 0.8
			arms = -swing * 0.8
			lean = 0.18
		"Jump", "WallJump":
			tuck = 0.6
			arms_up = 1.2
		"Fall":
			swing = 0.3
			arms_up = 2.2
		"Crouch":
			crouch = 0.22
			lean = 0.4
			tuck = 0.9
		"WallSlide", "WallCling":
			arms_up = 2.6
			lean = -0.2
			tuck = 0.4
		"WallRun":
			# Running hard, up the wall or along it.
			var f := 3.5
			swing = sin(t * TAU * f * 0.5) * 1.0
			arms = -swing * 0.6
			arms_up = 0.5
			lean = 0.3
		"Swing":
			# Hanging from both hands, legs trailing the swing.
			arms_up = PI
			swing = clampf(-velocity.x / 900.0, -0.6, 0.6)
			tuck = 0.15
		"Dash", "AirDash", "Slide":
			lean = 0.7
			arms = -1.1
			swing = 0.9
		"LedgeGrab", "Climb":
			arms_up = 3.0
			swing = sin(t * 6.0) * 0.3 if String(state) == "Climb" else 0.0
		"LedgeClimb":
			arms_up = 2.4 - minf(t * 4.0, 1.0) * 1.4
			tuck = 0.8
		"Swim", "Glide", "Fly":
			lean = 1.2
			arms_up = 2.8
			swing = sin(t * 5.0) * 0.4
		"Attack":
			if attack_progress >= 0.0:
				arms_up = attack_swing(attack_progress, attack_windup)
			else:
				arms_up = 1.4 + sin(minf(t * 10.0, PI)) * 1.2
			lean = 0.25
		"GroundPound":
			tuck = 1.2
			crouch = 0.1
			arms_up = 0.4
		"Hurt":
			lean = -0.5
			arms_up = 1.0
		"Dead":
			spin = minf(t * 4.0, 1.0) * (PI * 0.5)
		"Rest":
			crouch = 0.25
			tuck = 1.3
		_:
			# Idle: breathing.
			crouch = sin(t * 2.0) * 0.01
			arms = sin(t * 2.0) * 0.05
	hips.position.y = height * (0.45 - crouch)
	torso.rotation.x = lean
	arm_l.rotation.x = -arms - arms_up
	arm_r.rotation.x = arms - arms_up
	leg_l.rotation.x = -swing - tuck
	leg_r.rotation.x = swing - tuck * 0.6
	rotation.z = spin

## How high the arms are (rad, forward) [param progress] of the way through an attack whose
## first [param windup] is winding up: raised back to the top, then swung down and through.
static func attack_swing(progress: float, windup: float) -> float:
	var w := clampf(windup, 0.01, 0.95)
	if progress < w:
		return lerpf(0.4, 3.0, smoothstep(0.0, 1.0, progress / w))
	var swing := clampf((progress - w) / maxf(1.0 - w, 0.01) * 2.5, 0.0, 1.0)
	return lerpf(3.0, 0.2, swing)
