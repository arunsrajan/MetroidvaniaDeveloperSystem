@tool
class_name MDS25DBordersRule
extends MDS25DRule
## A room kit's step ([MDS25DRule]) that frames the ground's cave rock with strips of dressed stone
## ([method MDS25DRoomKit.borders]). It builds nothing where the kit has
## [member MDS25DRoomKit.cave_inside] off or no [member MDS25DRoomKit.border_width].

func apply(ctx: MDS25DBuildContext) -> void:
	var kit := ctx.kit
	if kit.cave_inside and kit.border_width > 0.0:
		ctx.add_count(&"borders", kit._borders(ctx.root, ctx.solids, ctx.style, ctx.mapping, ctx.cuts, ctx.stone_material))

## The strips as one mesh, "Borders"; how many there are.
static func build(kit: MDS25DRoomKit, root: Node3D, solids: Array, style: MDS25DRoomStyle, mapping: MDS25DMapping, cuts: PackedFloat64Array, mat: Material) -> int:
	var st := MDS25DRoomKit._tool()
	var list := kit.borders(solids)
	var front := style.depth_front + kit.border_out
	# The rim on the ground's sides reaches as far back as the border is wide.
	var rim := minf(kit.border_width / mapping.ppm, style.depth_back + style.depth_front)
	for b: Dictionary in list:
		var z0 := -style.depth_back if b.top else style.depth_front - rim
		MDS25DRoomBuilder.add_prism(st, b.polygon, mapping, z0, front, kit.stone_color, kit.top_color, true, cuts)
	MDS25DRoomKit._commit(root, st, "Borders", mat)
	return list.size()
