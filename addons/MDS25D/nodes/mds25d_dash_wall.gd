@tool
@icon("res://addons/MDS25D/icons/mds25d_dash_wall.svg")
class_name MDS25DDashWall
extends MDSBreakable
## A wall the player breaks by dashing into it: dried clay, thin ice, old glass. It is an
## [MDSBreakable] (it stays broken, is saved, counts for the map's checks) that attacks don't hurt:
## while the player is in one of the states [member moves] and about to run into it, it breaks and the
## dash goes on through. Set [member size] and give it a look with an [MDS25DObject].

## A dash broke it. [param way]: the direction of the dash (-1 left, 1 right).
signal dashed_through(way: int)

## The player's states that break it.
@export var moves: PackedStringArray = ["Dash", "AirDash"]
## How far ahead of the player the wall gives way (px): a little more than a dash goes in a frame.
@export_range(4.0, 128.0, 1.0) var reach := 26.0

func _init() -> void:
	super()
	kind = "dash"
	requires = ["dash"]

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or is_queued_for_deletion():
		return
	var p := get_tree().get_first_node_in_group(&"player") as MDSPlayer
	if not p or not p.machine or not p.machine.current or not moves.has(String(p.machine.current.name)):
		return
	var way := signf(p.velocity.x)
	if way == 0.0 or not _meets(p, way):
		return
	# Out of the way at once: the dash must not feel it.
	collision_layer = 0
	dashed_through.emit(int(way))
	break_now()

func _meets(p: MDSPlayer, way: float) -> bool:
	var body := Rect2(p.global_position - p.body_size * 0.5, p.body_size)
	body = body.expand(Vector2(p.global_position.x + way * (p.body_size.x * 0.5 + reach), p.global_position.y))
	return body.intersects(Rect2(global_position - size * 0.5, size))
