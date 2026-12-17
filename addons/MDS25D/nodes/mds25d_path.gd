@tool
@icon("res://addons/MDS25D/icons/mds25d_path.svg")
class_name MDS25DPath
extends Node2D
## A depth path for MDS 2.5D: put one in a room and the room's play plane bends in 3D where you
## say, so a corridor turns into the screen (or out of it) while the game still plays left to
## right in 2D. The 3D ground, characters, props and the camera follow the bend; the 2D physics
## doesn't change at all.
##
## Each bend is a Vector3 in [member bends]: x is where it is (px from this node, along the room),
## y how far it turns (degrees: positive into the screen, negative out of it) and z how wide the
## turn is (its radius, px; 0: 256). Bends are drawn in the editor as lines with their angle.
## [MDS25DView] uses the path of the room the player is in.

const GROUP := &"mds25d_path"

@export var bends: PackedVector3Array = PackedVector3Array():
	set(v):
		bends = v
		queue_redraw()

func _enter_tree() -> void:
	add_to_group(GROUP)

## The path in [param room] (the first), or null.
static func find_in(room: Node) -> MDS25DPath:
	if not room:
		return null
	if room is MDS25DPath:
		return room
	for c in room.find_children("*", "Node2D", true, false):
		if c is MDS25DPath:
			return c
	return null

## The bends with x in the 2D world (px).
func world_bends() -> Array:
	var out: Array = []
	var x0 := global_position.x if is_inside_tree() else position.x
	for b in bends:
		out.append(Vector3(x0 + b.x, b.y, b.z))
	return out

## Adds a bend at [param x] px (from the node) turning by [param angle] degrees.
func add_bend(x: float, angle: float, radius := 256.0) -> void:
	var list := bends
	list.append(Vector3(x, angle, radius))
	bends = list

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var col := Color(0.55, 0.85, 1.0, 0.85)
	for b in bends:
		var r := b.z if b.z > 0.0 else 256.0
		var half := r * deg_to_rad(absf(b.y)) * 0.5
		draw_line(Vector2(b.x, -400), Vector2(b.x, 400), col, 2.0)
		draw_rect(Rect2(b.x - half, -400, half * 2.0, 800), Color(col, 0.08))
		var arrow := Vector2(48, 0).rotated(deg_to_rad(-b.y))
		draw_line(Vector2(b.x, 0), Vector2(b.x, 0) + arrow, col, 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(b.x + 6, -8), "%+.0f°" % b.y, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
