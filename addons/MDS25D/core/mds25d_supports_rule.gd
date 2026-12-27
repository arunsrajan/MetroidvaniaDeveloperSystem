@tool
class_name MDS25DSupportsRule
extends MDS25DRule
## A room kit's step ([MDS25DRule]) that makes each one-way platform a room to walk inside: pillars
## under and above it ([method MDS25DRoomKit.frames]), arches between them and a wall behind. It
## builds nothing where the kit has [member MDS25DRoomKit.supports] off.

func get_id() -> String:
	return "supports"

func apply(ctx: MDS25DBuildContext) -> void:
	var kit := ctx.kit
	if kit.supports:
		ctx.add_count(&"supports", kit._supports(ctx.root, ctx.solids, ctx.style, ctx.mapping, ctx.cuts, ctx.lit_material, ctx.rock_material if kit.cave_inside else ctx.far_material))

## The pillars and arches as one mesh, "Supports", and the walls as another, "InnerWalls"; how many
## pillars there are. Later rules find the pillars as the result [code]pillars[/code], their places
## reserved.
static func build(ctx: MDS25DBuildContext, mat: Material, wall_mat: Material) -> int:
	var kit := ctx.kit
	var root := ctx.root
	var mapping := ctx.mapping
	var cuts := ctx.cuts
	var st := MDS25DRoomKit._tool()
	var walls := MDS25DRoomKit._tool()
	var pillars: Array = []
	var z := kit.pillar_depths(ctx.style)
	var w := kit.support_width
	var band := clampf(w * 0.6, 8.0, 28.0)
	for f: Dictionary in ctx.frames():
		var r: Rect2 = f.rect
		var xs: PackedFloat64Array = f.xs
		var bottoms: PackedFloat64Array = f.bottoms
		var under := r.end.y + (kit.ledge_height if kit.ledges else 0.0)
		for k in xs.size():
			if bottoms[k] > under + 4.0:
				kit._pillar(root, st, xs[k], under, bottoms[k], z, mapping, cuts)
				pillars.append(Rect2(xs[k] - w * 0.5, under, w, bottoms[k] - under))
		# The wall at the back of the room under the platform.
		var xl := xs[0]
		var xr := xs[xs.size() - 1]
		# Only where both edge pillars stand on the same floor: a room, not a slanted sheet.
		if kit.inner_walls and bottoms[0] > under and bottoms[xs.size() - 1] > under and absf(bottoms[0] - bottoms[xs.size() - 1]) <= kit.support_width:
			var wall := PackedVector2Array([Vector2(xl, under), Vector2(xr, under), Vector2(xr, bottoms[xs.size() - 1]), Vector2(xl, bottoms[0])])
			# What stands on the floor behind it would not show.
			ctx.reserve(MDS25DRoomBuilder._rect(wall), Vector2(minf(-ctx.style.depth_back, z.x - 0.15), z.x))
			MDS25DRoomBuilder.add_prism(walls, wall, mapping, z.x - 0.15, z.x, kit.inner_color, kit.inner_color, true, cuts)
		# Arches between the pillars under the platform, as an arcade holding it up.
		for k in xs.size() - 1:
			if bottoms[k] <= under or bottoms[k + 1] <= under:
				continue
			var ua := Rect2(xs[k] + w * 0.5, under, xs[k + 1] - xs[k] - w, minf(bottoms[k], bottoms[k + 1]) - under)
			if ua.size.x > w and ua.size.y > w * 2.0:
				kit._arch(st, ua, z, mapping, cuts)
		# Above: the two edge pillars, a lintel across them and an arch under it.
		var top: float = f.top
		if top == -INF:
			continue
		var lintel := Rect2(xl - w * 0.8, top, xr - xl + w * 1.6, band)
		kit._pillar(root, st, xl, lintel.end.y, r.position.y, z, mapping, cuts)
		kit._pillar(root, st, xr, lintel.end.y, r.position.y, z, mapping, cuts)
		for x: float in [xl, xr]:
			pillars.append(Rect2(x - w * 0.5, lintel.end.y, w, r.position.y - lintel.end.y))
		MDS25DRoomBuilder.add_prism(st, MDSGeometry.rect_polygon(lintel), mapping, z.x - 0.05, z.y + 0.05, kit.ledge_color, kit.top_color, true, cuts)
		kit._arch(st, Rect2(xl + w * 0.5, lintel.end.y, xr - xl - w, r.position.y - lintel.end.y), z, mapping, cuts)
	MDS25DRoomKit._commit(root, st, "Supports", mat)
	MDS25DRoomKit._commit(root, walls, "InnerWalls", wall_mat)
	var built: Array = pillars.map(func(p: Rect2) -> Dictionary: return {"rect": p, "depth": z})
	ctx.publish(&"pillars", ctx.result(&"pillars", []) + built)
	for p: Rect2 in pillars:
		ctx.reserve(p, z)
	return pillars.size()
