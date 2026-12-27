@tool
class_name MDS25DPieceEdit
extends Resource
## What was changed by hand on one piece a room kit made (a pillar, a ledge, a tree), kept in the
## room's [MDS25DRoomEdits] and done again each time the room is built ([MDS25DPieceBook]). The piece
## is known by the rule that makes it and what it stands on, so painting elsewhere in the room, or
## moving the platform under it, keeps the change on it.

## The piece's name: its rule, the 2D node it stands on and where on it.
@export var id := ""
@export_group("Which piece")
## What it is: the rule that makes it, and which of its pieces ([code]supports/pillar[/code]).
@export var what := ""
## What a person calls it ([code]tree[/code]).
@export var label := ""
## The 2D node it stands on, from the room's root ("": the room itself).
@export var on := ""
## Where it stands on that, in the node's own space (px).
@export var point := Vector2.ZERO
## Which one, where several of a kind stand on one point (from 1).
@export var nth := 1
## The middle of its foot, in the room (px), and how deep that is (m), as it was made.
@export var place := Vector2.ZERO
@export var depth := 0.0
## How wide and tall it was made (px).
@export var size := Vector2.ZERO
@export_group("Changes")
## Moved right and down by this (px).
@export var move := Vector2.ZERO
## Moved toward the camera by this (m; below 0: away).
@export var move_depth := 0.0
## Turned about its own axis (degrees).
@export_range(-360.0, 360.0, 0.5) var turn := 0.0
## Leaning to the right (degrees).
@export_range(-180.0, 180.0, 0.5) var lean := 0.0
@export_range(0.05, 20.0, 0.01) var scale := 1.0
## Not shown.
@export var hidden := false
## Another thing in its place: a 3D scene's path, or a built-in prop as [code]prop:rock[/code].
@export var swap := ""
## Stays as it is, where it is, whatever the biome, its settings or Shuffle make from now on.
@export var locked := false
## How it looked when it was locked.
@export var kept: PackedScene
## Marks one locking from the next, to tell a bake that is out of date.
@export var kept_key := ""

## Whether it changes nothing.
func is_plain() -> bool:
	return move == Vector2.ZERO and is_zero_approx(move_depth) and is_zero_approx(turn) and is_zero_approx(lean) \
			and is_equal_approx(scale, 1.0) and not hidden and not locked and swap.is_empty()

## Where a piece with its foot at [param foot] (px) and [param z] (m) goes.
func target(map: MDS25DMapping, foot: Vector2, z: float) -> Transform3D:
	var own := Basis(Vector3.BACK, -deg_to_rad(lean)) * Basis(Vector3.UP, deg_to_rad(turn)) * Basis.from_scale(Vector3.ONE * scale)
	return map.place_at(foot + move, z + move_depth) * Transform3D(own, Vector3.ZERO)

## What to call it in a list: "Tree at 320, 480".
func title() -> String:
	return title_of(what, label, place)

static func title_of(p_what: String, p_label: String, p_place: Vector2) -> String:
	var name := p_label if not p_label.is_empty() else p_what.get_slice("~", 0).replace("/", " ").replace("_", " ")
	return "%s at %d, %d" % [name.left(1).to_upper() + name.substr(1), roundi(p_place.x), roundi(p_place.y)]
