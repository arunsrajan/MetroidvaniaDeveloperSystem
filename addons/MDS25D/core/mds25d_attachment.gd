@tool
class_name MDS25DAttachment
extends Resource
## Something held or worn by an [MDS25DModel]: a sword in the hand, a lantern on the hip, a hat.
## It hangs from a point of the model: a bone of the model's skeleton (by name), or, on the
## built-in figure, one of [constant MDS25DFigure.POINTS] (hand_r, hand_l, head, torso, hips,
## foot_r, foot_l). It can show only in some states (a sword drawn only while attacking).

## The 3D scene held. Empty: a built-in [member shape].
@export var scene: PackedScene
## The built-in shape when there is no scene.
@export_enum("sword", "spear", "shield", "lantern", "hat", "orb") var shape := "sword"
## The bone, or the figure's point, it hangs from.
@export var point := "hand_r"
## Moves and turns it from that point (m, degrees), and sizes it.
@export var offset := Vector3.ZERO
@export var rotation_degrees := Vector3.ZERO
@export_range(0.05, 20.0, 0.01, "or_greater") var scale := 1.0
## Shows only in these states (empty: always).
@export var states: PackedStringArray = []
## Shows only once the one holding it has this ability (a weapon found on the way; empty: always).
@export var needs_ability := ""
## Its color (the built-in shapes).
@export var color := Color(0.75, 0.78, 0.82)
## Glows (MDS-SRP's glow), like a lit lantern or a magic blade.
@export var glow := false
@export var glow_color := Color(1.0, 0.85, 0.5)

## The 3D of it, [param height] metres the size of the one holding it.
func make(height: float) -> Node3D:
	var n: Node3D
	if scene:
		var inst := scene.instantiate()
		n = inst as Node3D
		if not n and inst:
			inst.free()
	if not n:
		n = _shape(height)
	var holder := Node3D.new()
	holder.name = "Attachment"
	holder.add_child(n)
	n.position = offset
	n.rotation_degrees = rotation_degrees
	n.scale *= scale
	if glow:
		MDS25DGlow.mark(n, glow_color, 2.0)
	return holder

func _shape(h: float) -> Node3D:
	var S := MDS25DShapes
	var root := Node3D.new()
	root.name = shape.capitalize()
	var m := S.mat(color, 0.35)
	match shape:
		"sword":
			root.add_child(S.mesh(S.box(Vector3(h * 0.04, h * 0.5, h * 0.015)), m, Vector3(0, -h * 0.3, 0)))
			root.add_child(S.mesh(S.box(Vector3(h * 0.14, h * 0.03, h * 0.04)), S.mat(color.darkened(0.4)), Vector3(0, -h * 0.04, 0)))
		"spear":
			root.add_child(S.mesh(S.cylinder(h * 0.015, h * 0.015, h * 1.1, 6), S.mat(Color(0.45, 0.32, 0.2)), Vector3(0, -h * 0.2, 0)))
			root.add_child(S.mesh(S.gem(h * 0.07, h * 0.18), m, Vector3(0, -h * 0.8, 0)))
		"shield":
			root.add_child(S.mesh(S.cylinder(h * 0.16, h * 0.16, h * 0.03, 12), m, Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
		"lantern":
			root.add_child(S.mesh(S.box(Vector3(h * 0.08, h * 0.1, h * 0.08)), S.mat(glow_color, 0.3, glow_color, 2.5), Vector3(0, -h * 0.08, 0)))
		"hat":
			root.add_child(S.mesh(S.cylinder(h * 0.13, h * 0.13, h * 0.02, 12), m, Vector3(0, h * 0.08, 0)))
			root.add_child(S.mesh(S.cylinder(h * 0.07, h * 0.08, h * 0.12, 12), m, Vector3(0, h * 0.14, 0)))
		"orb":
			root.add_child(S.mesh(S.sphere(h * 0.06), S.mat(glow_color, 0.2, glow_color, 2.5), Vector3(0, -h * 0.05, 0)))
	return root

## Whether [param body] (the one holding it) has what it needs ([member needs_ability]).
func is_owned_by(body: Node) -> bool:
	return needs_ability.strip_edges().is_empty() or (body != null and body.has_method(&"has_ability") and bool(body.call(&"has_ability", needs_ability)))

## Whether it shows in [param state].
func shows_in(state: StringName) -> bool:
	return states.is_empty() or states.has(String(state))
