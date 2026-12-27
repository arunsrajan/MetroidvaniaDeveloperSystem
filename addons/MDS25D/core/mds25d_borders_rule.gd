@tool
class_name MDS25DBordersRule
extends MDS25DRule
## A room kit's step ([MDS25DRule]) that frames the ground's cave rock with strips of dressed stone
## ([method MDS25DRoomKit.borders]). It builds nothing where the kit has
## [member MDS25DRoomKit.cave_inside] off or no [member MDS25DRoomKit.border_width].

func get_id() -> String:
	return "borders"

func apply(ctx: MDS25DBuildContext) -> void:
	var kit := ctx.kit
	if kit.cave_inside and kit.border_width > 0.0:
		ctx.add_count(&"borders", kit._borders(ctx.root, ctx.solids, ctx.style, ctx.mapping, ctx.cuts, ctx.stone_material))

## The strips as one mesh, "Borders"; how many there are.
static func build(ctx: MDS25DBuildContext, mat: Material) -> int:
	var kit := ctx.kit
	var style := ctx.style
	var mapping := ctx.mapping
	var cuts := ctx.cuts
	var st := MDS25DRoomKit._tool()
	var list := ctx.borders()
	var front := style.depth_front + kit.border_out
	# The rim on the ground's sides reaches as far back as the border is wide.
	var rim := minf(kit.border_width / mapping.ppm, style.depth_back + style.depth_front)
	for b: Dictionary in list:
		var z0 := -style.depth_back if b.top else style.depth_front - rim
		var r := MDS25DRoomBuilder._rect(b.polygon)
		var p := ctx.piece("borders", b.get("node"), b.get("at", r.position), Vector2(r.get_center().x, r.end.y), front, r, Vector2(z0, front), false, "stone border")
		MDS25DRoomBuilder.add_prism(ctx.tool(p, st, mat), b.polygon, mapping, z0, front, kit.stone_color, kit.top_color, true, cuts)
	MDS25DRoomKit._commit(ctx.root, st, "Borders", mat)
	return list.size()
