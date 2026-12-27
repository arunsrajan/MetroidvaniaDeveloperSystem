@tool
class_name MDS25DBakedRoom
extends Node3D
## The root of a room baked to a scene ([MDS25DRoomBake]): the 3D that was built from the room's collision,
## in the room's own space, shown as the room's [constant MDS25DView.ROOM_SCENE_KEY]. What it keeps here tells
## whether it still fits the room. Your own 3D scenes for rooms don't have it, so baking never writes them.

## What the room was built from, to tell when that changes ([method MDS25DRoomBake.inputs]).
@export var inputs := ""
## A check of the file itself: one edited by hand since is left alone.
@export var content := ""
@export var ppm := 0.0
## The room (px, from its origin).
@export var span := Rect2()
## How the room bends in 3D (m, from its origin): see [method MDS25DRoomBake.shape_of].
@export var shape := PackedVector3Array()

const _TEXTURE := &"mds25d_builtin"

func _notification(what: int) -> void:
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		give_textures(self)

## Takes the kits' built-in stone and rock out of the materials under [param root], so each file needn't
## hold them. [method give_textures] puts them back.
static func take_textures(root: Node) -> void:
	for m in _materials(root):
		if m.albedo_texture and m.albedo_texture == MDS25DRoomKit._stone:
			m.set_meta(_TEXTURE, "stone")
			m.albedo_texture = null
		elif m.albedo_texture and m.albedo_texture == MDS25DRoomKit._rock:
			m.set_meta(_TEXTURE, "rock")
			m.albedo_texture = null

static func give_textures(root: Node) -> void:
	for m in _materials(root):
		if not m.albedo_texture and m.has_meta(_TEXTURE):
			m.albedo_texture = MDS25DRoomKit.builtin_rock() if m.get_meta(_TEXTURE) == "rock" else MDS25DRoomKit.builtin_stone()

static func _materials(root: Node) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	for n in [root] + root.find_children("*", "GeometryInstance3D", true, false):
		if n is GeometryInstance3D and (n as GeometryInstance3D).material_override is StandardMaterial3D:
			out.append((n as GeometryInstance3D).material_override)
	return out

## Makes [param root] the owner of all under it, so that it is saved; a scene in it stays that scene.
static func own_all(root: Node) -> void:
	var stack: Array = root.get_children()
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		n.owner = root
		if n.scene_file_path.is_empty():
			stack.append_array(n.get_children())
