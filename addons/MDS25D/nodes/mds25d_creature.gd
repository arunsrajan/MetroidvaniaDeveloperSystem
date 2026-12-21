@tool
class_name MDS25DCreature
extends Node3D
## The built-in 3D enemies of [MDS25DModel]: one for each built-in enemy look
## ([enum MDSEnemy.Look]: crawler, bat, turret, beetle, worm, knight) and one for bosses, in the
## enemy's own color and size, moving with its state (walking legs, flapping wings, a turning
## barrel, a crawling worm, a knight's swing). So every enemy of a game is 3D before it has a
## model. It faces +z in its own space and stands on y = 0.
##
## Creatures of the same kind, size and color share their meshes and materials: the first is made,
## the others copy it ([method warm] makes one ahead). A new creature then needs no new shaders,
## so a room full of enemies shows at once, as the player goes through a door.

const KINDS := ["crawler", "bat", "turret", "beetle", "worm", "knight", "boss"]

@export_enum("crawler", "bat", "turret", "beetle", "worm", "knight", "boss") var kind := "crawler"
## Its size (m): x across (its length, nose to tail), y tall.
@export var size := Vector2(0.6, 0.55)
@export var color := Color(0.72, 0.36, 0.3)

## Parts that move: legs, wings, segments, the barrel, the weapon arm.
var parts: Dictionary = {}
var state: StringName = &""
var cycle := 0.0
var _built := false

## kind|size|color -> a creature's body as made, kept to copy ([method build]).
static var _made: Dictionary = {}
## Where the bodies kept to copy wait, unseen (made by [method warm]).
static var _shelf: Node3D

## The kind for an enemy node: boss, else its look.
static func kind_for(enemy: Node) -> String:
	if enemy is MDSBoss or enemy.is_in_group(&"boss"):
		return "boss"
	var look: Variant = enemy.get(&"look")
	if look is int and look >= 0 and look < 6:
		return KINDS[look]
	return "crawler"

func _ready() -> void:
	build()

func build() -> void:
	if _built:
		return
	_built = true
	var key := key_of(kind, size, color)
	var kept: Variant = _made.get(key)
	if is_instance_valid(kept) and kind not in ["knight", "boss"]:
		var copy := (kept as Node3D).duplicate() as Node3D
		copy.visible = true
		add_child(copy)
		_find_parts(copy)
		return
	_make()
	if kind not in ["knight", "boss"]:
		_keep(key, (parts.root as Node3D).duplicate() as Node3D)

## The key creatures that share their meshes and materials have in common.
static func key_of(p_kind: String, p_size: Vector2, p_color: Color) -> String:
	return "%s|%.3f,%.3f|%s" % [p_kind, p_size.x, p_size.y, p_color.to_html()]

## Makes the body of a creature of [param p_kind], [param p_size] and [param p_color] ahead, unseen
## under [param under] (the 3D world), so the first one shown needs nothing new. True when it was
## made now.
static func warm(p_kind: String, p_size: Vector2, p_color: Color, under: Node3D) -> bool:
	if p_kind in ["knight", "boss"] or is_instance_valid(_made.get(key_of(p_kind, p_size, p_color))):
		return false
	var c := MDS25DCreature.new()
	c.kind = p_kind
	c.size = p_size
	c.color = p_color
	c.build()
	c.free()
	if under and (not is_instance_valid(_shelf) or not _shelf.is_inside_tree()):
		_shelf = Node3D.new()
		_shelf.name = "CreatureShelf"
		under.add_child(_shelf)
	var kept: Node3D = _made.get(key_of(p_kind, p_size, p_color))
	if kept and is_instance_valid(_shelf) and not kept.get_parent():
		_shelf.add_child(kept)
	return true

## Whether a creature of [param p_kind], [param p_size] and [param p_color] is made, to copy.
static func is_warm(p_kind: String, p_size: Vector2, p_color: Color) -> bool:
	return is_instance_valid(_made.get(key_of(p_kind, p_size, p_color)))

## Forgets the bodies kept to copy.
static func clear_made() -> void:
	for n: Variant in _made.values():
		_drop(n)
	_made.clear()

static func _drop(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	if (n as Node).is_inside_tree():
		(n as Node).queue_free()
	else:
		(n as Node).free()

static func _keep(key: String, body: Node3D) -> void:
	_drop(_made.get(key))
	body.visible = false
	_made[key] = body
	if is_instance_valid(_shelf) and _shelf.is_inside_tree():
		_shelf.add_child(body)

## Finds the parts that move in a copied body (by their names).
func _find_parts(root: Node3D) -> void:
	parts.root = root
	match kind:
		"crawler", "beetle":
			var legs: Array = []
			for i in 6:
				var l := root.get_node_or_null("Leg%d" % i)
				if l:
					legs.append(l)
			parts.legs = legs
		"bat":
			parts["wing-1"] = root.get_node("Wing-1")
			parts["wing1"] = root.get_node("Wing1")
		"turret":
			parts.head = root.get_node("Head")
		"worm":
			var segs: Array = []
			for i in 6:
				var g := root.get_node_or_null("Seg%d" % i)
				if g:
					segs.append(g)
			parts.segments = segs

func _make() -> void:
	var S := MDS25DShapes
	var w := size.x
	var h := size.y
	var body := S.mat(color, 0.6)
	var dark := S.mat(color.darkened(0.45), 0.7)
	var eye := S.mat(Color(1.0, 0.95, 0.7), 0.3, Color(1.0, 0.9, 0.5), 2.0)
	# The creature is built facing +x (its length), then turned to face +z like the figure.
	var root := Node3D.new()
	root.name = "Body"
	root.rotation.y = -PI * 0.5
	add_child(root)
	parts.root = root
	match kind:
		"crawler", "beetle":
			var shell := S.mesh(S.sphere(0.5, 14, 7), body, Vector3(0, h * 0.5, 0), Vector3.ZERO, Vector3(w, h * 0.8, w * 0.7))
			if kind == "beetle":
				shell.scale.y = h * 1.0
				root.add_child(S.mesh(S.cylinder(0.0, h * 0.08, h * 0.45, 6), dark, Vector3(w * 0.5, h * 0.75, 0), Vector3(0, 0, -1.0)))
			root.add_child(shell)
			root.add_child(S.mesh(S.sphere(h * 0.07), eye, Vector3(w * 0.42, h * 0.6, h * 0.12)))
			root.add_child(S.mesh(S.sphere(h * 0.07), eye, Vector3(w * 0.42, h * 0.6, -h * 0.12)))
			var legs: Array = []
			for i in 3:
				for side in [-1.0, 1.0]:
					var pivot := Node3D.new()
					pivot.name = "Leg%d" % legs.size()
					pivot.position = Vector3(lerpf(-w * 0.3, w * 0.3, i * 0.5), h * 0.35, side * w * 0.25)
					root.add_child(pivot)
					pivot.add_child(S.mesh(S.cylinder(h * 0.03, h * 0.025, h * 0.45, 5), dark, Vector3(0, -h * 0.15, side * h * 0.12), Vector3(side * 0.6, 0, 0)))
					legs.append(pivot)
			parts.legs = legs
		"bat":
			root.add_child(S.mesh(S.sphere(h * 0.32, 12, 6), body, Vector3(0, h * 0.5, 0)))
			root.add_child(S.mesh(S.sphere(h * 0.05), eye, Vector3(h * 0.27, h * 0.58, h * 0.1)))
			root.add_child(S.mesh(S.sphere(h * 0.05), eye, Vector3(h * 0.27, h * 0.58, -h * 0.1)))
			for side in [-1.0, 1.0]:
				var pivot := Node3D.new()
				pivot.name = "Wing%d" % int(side)
				pivot.position = Vector3(0, h * 0.55, side * h * 0.2)
				root.add_child(pivot)
				var wing := S.mesh(S.box(Vector3(w * 0.5, 0.02, w * 0.75)), dark, Vector3(0, 0, side * w * 0.38))
				pivot.add_child(wing)
				parts["wing%d" % int(side)] = pivot
			for side in [-1.0, 1.0]:
				root.add_child(S.mesh(S.cylinder(0.0, h * 0.06, h * 0.16, 4), dark, Vector3(0, h * 0.82, side * h * 0.12)))
		"turret":
			root.add_child(S.mesh(S.cylinder(w * 0.45, w * 0.5, h * 0.4, 12), dark, Vector3(0, h * 0.2, 0)))
			var head := Node3D.new()
			head.name = "Head"
			head.position.y = h * 0.55
			root.add_child(head)
			head.add_child(S.mesh(S.sphere(w * 0.32, 12, 6), body))
			head.add_child(S.mesh(S.cylinder(h * 0.08, h * 0.1, w * 0.55, 8), dark, Vector3(w * 0.35, 0, 0), Vector3(0, 0, PI * 0.5)))
			head.add_child(S.mesh(S.sphere(h * 0.06), eye, Vector3(w * 0.2, h * 0.12, 0)))
			parts.head = head
		"worm":
			var segs: Array = []
			var n := 6
			for i in n:
				var r := h * lerpf(0.42, 0.25, float(i) / n)
				var seg := S.mesh(S.sphere(r, 10, 5), body if i % 2 == 0 else S.mat(color.lightened(0.1), 0.6), Vector3(lerpf(w * 0.4, -w * 0.5, float(i) / (n - 1)), r, 0))
				seg.name = "Seg%d" % i
				root.add_child(seg)
				segs.append(seg)
			root.add_child(S.mesh(S.sphere(h * 0.06), eye, Vector3(w * 0.4 + h * 0.3, h * 0.55, h * 0.12)))
			root.add_child(S.mesh(S.sphere(h * 0.06), eye, Vector3(w * 0.4 + h * 0.3, h * 0.55, -h * 0.12)))
			parts.segments = segs
		"knight", "boss":
			var f := MDS25DFigure.new()
			f.height = h
			f.color = color
			f.limb_color = color.darkened(0.4)
			f.rotation.y = PI * 0.5 # the figure faces +z; the body is built facing +x
			f._build()
			root.add_child(f)
			parts.figure = f
			var metal := S.mat(color.lightened(0.25).lerp(Color(0.7, 0.72, 0.75), 0.5), 0.35)
			# A helmet, and a sword in the leading hand.
			f.head.add_child(S.mesh(S.box(Vector3(h * 0.24, h * 0.16, h * 0.24)), metal, Vector3(0, h * 0.03, 0)))
			var sword := S.mesh(S.box(Vector3(h * 0.04, h * 0.5, h * 0.02)), metal, Vector3(0, -h * 0.5, h * 0.12), Vector3(PI * 0.5, 0, 0))
			sword.name = "Sword"
			f.arm_r.add_child(sword)
			if kind == "boss":
				var horn := S.mat(Color(0.92, 0.88, 0.78), 0.5)
				for side in [-1.0, 1.0]:
					f.head.add_child(S.mesh(S.cylinder(0.0, h * 0.04, h * 0.22, 6), horn, Vector3(side * h * 0.12, h * 0.14, 0), Vector3(0, 0, -side * 0.6)))
				var glare := S.mat(Color(1.0, 0.3, 0.2), 0.3, Color(1.0, 0.25, 0.15), 3.0)
				f.head.add_child(S.mesh(S.sphere(h * 0.025), glare, Vector3(h * 0.04, h * 0.02, h * 0.1)))
				f.head.add_child(S.mesh(S.sphere(h * 0.025), glare, Vector3(-h * 0.04, h * 0.02, h * 0.1)))
				# A cloak behind it.
				f.torso.add_child(S.mesh(S.box(Vector3(h * 0.34, h * 0.5, h * 0.03)), S.mat(color.darkened(0.6)), Vector3(0, h * 0.15, -h * 0.12), Vector3(0.15, 0, 0)))
		_:
			root.add_child(S.mesh(S.box(Vector3(w, h, w * 0.6)), body, Vector3(0, h * 0.5, 0)))

## Poses it for [param p_state] (its state machine's state), moving at [param velocity] (px/s).
func pose(p_state: StringName, velocity: Vector2, delta: float, attack_progress := -1.0) -> void:
	build()
	if p_state != state:
		state = p_state
		cycle = 0.0
	cycle += maxf(delta, 0.0)
	var t := cycle
	var s := String(state)
	var dead := s == "Dead"
	var hurt := s in ["Hurt", "Stagger", "Stunned"]
	var moving := absf(velocity.x) > 10.0
	var root := parts.root as Node3D
	root.rotation.z = (minf(t * 5.0, 1.0) * PI * 0.5) if dead else (sin(t * 30.0) * 0.08 if hurt else 0.0)
	match kind:
		"crawler", "beetle":
			var k := 0
			for leg: Node3D in parts.legs:
				leg.rotation.y = sin(t * (14.0 if moving else 2.0) + k * PI * 0.5) * (0.5 if moving else 0.05)
				k += 1
		"bat":
			var flap := sin(t * 14.0) * 0.8
			(parts["wing-1"] as Node3D).rotation.x = flap
			(parts["wing1"] as Node3D).rotation.x = -flap
			root.position.y = sin(t * 7.0) * size.y * 0.08
		"turret":
			var head := parts.head as Node3D
			var aim := velocity.angle() if velocity.length() > 1.0 else 0.0
			if s in ["Shoot", "Attack", "Fire"] or attack_progress >= 0.0:
				head.scale = Vector3.ONE * (1.0 + 0.08 * sin(minf(maxf(attack_progress, t * 4.0), 1.0) * PI))
			else:
				head.scale = Vector3.ONE
			head.rotation.z = lerp_angle(head.rotation.z, -aim * 0.0, 0.2)
		"worm":
			var k := 0
			for seg: MeshInstance3D in parts.segments:
				seg.position.z = sin(t * (8.0 if moving else 2.0) - k * 0.9) * size.y * 0.15
				k += 1
		"knight", "boss":
			var f := parts.figure as MDS25DFigure
			var fs := &"Run" if moving and not (dead or hurt) else p_state
			if attack_progress >= 0.0 or s in ["Swipe", "Attack", "Slam", "Strike"]:
				fs = &"Attack"
			f.pose(fs, velocity, delta, attack_progress)
