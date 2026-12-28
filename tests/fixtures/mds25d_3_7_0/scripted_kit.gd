@tool
extends MDS25DRoomKit
## A game's own kit from 3.7.0: it dresses rooms as the built-in one does, then hangs a banner of its
## own over the room, and gives every pillar a wider foot.

@export var banner_color := Color("#a03c3c")

func dress(solids: Array, bounds: Rect2, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts := PackedFloat64Array()) -> Node3D:
	var root := super.dress(solids, bounds, style, mapping, cuts)
	var st := _tool()
	var banner := Rect2(bounds.get_center().x - 40.0, bounds.position.y + 60.0, 80.0, 220.0)
	MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(banner), mapping, -1.2, -1.1, banner_color, banner_color, true, cuts)
	_commit(root, st, "Banner", material(style))
	return root

func _pillar(root: Node3D, st: SurfaceTool, x: float, top: float, bottom: float, z: Vector2, mapping: MDS25DMapping, cuts: PackedFloat64Array) -> void:
	super._pillar(root, st, x, top, bottom, z, mapping, cuts)
	var foot := Rect2(x - support_width, bottom - 8.0, support_width * 2.0, 8.0)
	MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(foot), mapping, z.x - 0.1, z.y + 0.1, banner_color, banner_color, true, cuts)
