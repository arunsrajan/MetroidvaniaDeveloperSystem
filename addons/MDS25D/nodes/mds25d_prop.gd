@tool
@icon("res://addons/MDS25D/icons/mds25d_prop.svg")
class_name MDS25DProp
extends Node2D
## A 3D prop placed in a 2D room: a tree, a rock, a crystal, your own 3D scene. Put it where it
## stands (its origin is the prop's foot) and set how far behind or in front of the play plane it
## is ([member depth]). It is only for looks: nothing collides with it, and the 2D game ignores it.
## In 2D it draws an outline in the editor and nothing in the game; [MDS25DView] shows it in 3D.
##
## [member scene] is any 3D scene (a .glb or .gltf, or a scene of your own); without one it is the
## built-in [member kind] ([constant MDS25DShapes.PROPS]). [member scatter] places several copies
## along [member scatter_width], each a little different, for a row of grass or a stand of trees.

const GROUP := &"mds25d_prop"

## A 3D scene to show. Empty: the built-in [member kind].
@export var scene: PackedScene:
	set(v):
		scene = v
		queue_redraw()
@export_enum("tree", "pine", "bush", "rock", "pillar", "crystal", "mushroom", "crate", "grass", "lantern", "stalagmite", "arch", "gear", "cog", "water_wheel") var kind := "tree":
	set(v):
		kind = v
		queue_redraw()
## How tall it is (px, like the 2D world). With a [member scene]: its height is scaled to this
## (0: as the scene is, 1 m = 1 m).
@export_range(0.0, 2048.0, 1.0, "or_greater") var size := 128.0:
	set(v):
		size = v
		queue_redraw()
## How far it stands in front of (+) or behind (-) the play plane (m).
@export_range(-30.0, 10.0, 0.05) var depth := -1.5
## Its color (transparent: the built-in prop's own).
@export var color := Color(0, 0, 0, 0)
## Turns it around its up axis (degrees).
@export_range(-180.0, 180.0, 1.0) var turn := 0.0
## Leans it toward the camera (+) or away from it (-), about its foot (degrees), as the camera sees it
## whichever way it is turned.
@export_range(-90.0, 90.0, 1.0) var lean := 0.0
## Leans it to the right (+) or the left (-), about its foot (degrees), as the camera sees it.
@export_range(-90.0, 90.0, 1.0) var lean_side := 0.0:
	set(v):
		lean_side = v
		queue_redraw()
## Turns it (degrees a second; + anticlockwise as the camera sees it; 0 still): a built-in
## machine ([constant MDS25DShapes.MACHINES]) turns its wheel about the hub; a [member scene] turns
## its part named [constant MDS25DShapes.SPIN_PART], or the whole scene about its origin.
@export_range(-720.0, 720.0, 1.0, "or_greater", "or_less") var spin := 0.0
## Makes it glow with MDS-SRP's glow (and Godot's).
@export var glow := false
@export var glow_color := Color(1.0, 0.85, 0.5)
@export_range(0.0, 16.0, 0.1) var glow_energy := 1.5
@export_group("Animation")
## Plays the animations made in its [member scene] (clips baked in Blender: leaves in the wind, a
## flag), all at once, looping ([MDS25DSceneAnimations]); the room's controls (pause, speed) cover
## them too. Off: they stand still.
@export var animations := true
## How fast they play (1 as made).
@export_range(0.0, 4.0, 0.05, "or_greater") var animation_speed := 1.0
## Starts each copy of a scatter at a different point of its clips, so a row doesn't sway as one.
@export var animation_offset := true
@export_group("Scatter")
## How many copies, spread over [member scatter_width] (1: just this one).
@export_range(1, 64) var scatter := 1:
	set(v):
		scatter = maxi(v, 1)
		queue_redraw()
## How wide a row the copies spread over (px), centred on the node.
@export_range(0.0, 8192.0, 1.0) var scatter_width := 256.0:
	set(v):
		scatter_width = v
		queue_redraw()
## How much deeper or nearer a copy may be (m), and how much bigger or smaller (fraction).
@export_range(0.0, 10.0, 0.05) var scatter_depth := 0.5
@export_range(0.0, 0.9, 0.01) var scatter_size := 0.25
## How much more each copy may lean, every way (degrees): fallen columns, a crooked row of posts.
@export_range(0.0, 90.0, 1.0) var scatter_lean := 0.0
## Makes a different scatter.
@export var seed := 0

func _enter_tree() -> void:
	add_to_group(GROUP)

## Where each copy stands: [{at: Vector2 (2D world px), depth, size (px), turn, lean, lean_side (deg), seed}].
func placements() -> Array:
	var out: Array = []
	var origin := global_position if is_inside_tree() else position
	if scatter <= 1:
		out.append({"at": origin, "depth": depth, "size": size, "turn": turn, "lean": lean, "lean_side": lean_side, "seed": seed})
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed) + 17
	for i in scatter:
		var x := lerpf(-scatter_width * 0.5, scatter_width * 0.5, (float(i) + rng.randf_range(0.2, 0.8)) / scatter)
		out.append({"at": origin + Vector2(x, 0), "depth": depth + rng.randf_range(-scatter_depth, scatter_depth),
			"size": size * (1.0 + rng.randf_range(-scatter_size, scatter_size)), "turn": turn + rng.randf_range(-180.0, 180.0), "seed": seed + i})
	# Drawn after the rest, so a scatter_lean leaves where the copies stand as it was.
	for c: Dictionary in out:
		c.lean = clampf(lean + rng.randf_range(-scatter_lean, scatter_lean), -90.0, 90.0)
		c.lean_side = clampf(lean_side + rng.randf_range(-scatter_lean, scatter_lean), -90.0, 90.0)
	return out

## The lean of a copy, in the camera's frame: [param forward] toward the camera (+), [param side]
## to the right (+), both degrees, about the foot.
static func lean_basis(forward: float, side: float) -> Basis:
	return Basis(Vector3.FORWARD, deg_to_rad(side)) * Basis(Vector3.RIGHT, deg_to_rad(forward))

## One copy in 3D, [param ppm] pixels to a metre, its own space (stands on y = 0, faces +z).
func make_3d(ppm: float, copy: Dictionary) -> Node3D:
	var height_m: float = float(copy.size) / maxf(ppm, 0.001)
	var n: Node3D
	if scene:
		var inst := scene.instantiate()
		n = inst as Node3D
		if not n:
			if inst:
				inst.free()
			n = MDS25DShapes.prop("crate", height_m, Color.MAGENTA)
		else:
			if height_m > 0.0:
				var b := MDS25DShapes.bounds_of(n)
				if b.size.y > 0.0001:
					n.scale *= height_m / b.size.y
			var anims := MDS25DSceneAnimations.attach(n, {"play": animations, "speed": animation_speed}, null, false)
			if anims and animations and animation_offset and scatter > 1:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(int(copy.seed)) + 5
				for c in anims.clips():
					anims.seek(c, rng.randf() * anims.length(c))
					anims.play(c)
	else:
		n = MDS25DShapes.prop(kind, maxf(height_m, 0.05), color, int(copy.seed))
	if glow:
		MDS25DGlow.mark(n, glow_color, glow_energy)
	if not is_zero_approx(spin):
		var part := n.find_child(MDS25DShapes.SPIN_PART, true, false) as Node3D
		MDS25DShapes.set_spin(part if part else n, spin)
	return n

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var col := Color(0.55, 1.0, 0.6, 0.8)
	for c in placements():
		var at: Vector2 = (c.at as Vector2) - (global_position if is_inside_tree() else position)
		var h: float = c.size
		var w := h * (1.0 if kind in ["crate", "arch", "bush", "rock", "grass", "gear", "cog", "water_wheel"] else 0.5)
		var a := deg_to_rad(float(c.get("lean_side", 0.0)))
		var box := PackedVector2Array([Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), Vector2(w * 0.5, -h), Vector2(-w * 0.5, -h)])
		for i in box.size():
			box[i] = at + box[i].rotated(a)
		draw_colored_polygon(box, Color(col, 0.08))
		box.append(box[0])
		draw_polyline(box, col, 1.5)
	draw_string(ThemeDB.fallback_font, Vector2(-20, 14), "3D %s" % ("scene" if scene else kind), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
