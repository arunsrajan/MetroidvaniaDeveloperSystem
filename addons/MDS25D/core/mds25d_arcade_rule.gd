@tool
class_name MDS25DArcadeRule
extends MDS25DRule
## A room kit's step ([MDS25DRule]) that stands rows of arches behind the play plane
## ([method MDS25DRoomKit.arches]). It builds nothing where the kit has
## [member MDS25DRoomKit.arcade] off, or for a room of no size.

func get_id() -> String:
	return "arcade"

func apply(ctx: MDS25DBuildContext) -> void:
	var kit := ctx.kit
	if kit.arcade and ctx.bounds.has_area():
		ctx.add_count(&"arches", kit._arcade(ctx.root, ctx.bounds, ctx.style, ctx.mapping, ctx.cuts, ctx.far_material))

## The arches as one mesh, "Arcade", or as pieces; how many there are.
static func build(ctx: MDS25DBuildContext, mat: Material) -> int:
	var kit := ctx.kit
	var style := ctx.style
	var mapping := ctx.mapping
	var cuts := ctx.cuts
	var st := MDS25DRoomKit._tool()
	var z1 := -style.depth_back - kit.arcade_depth
	var z0 := z1 - kit.arcade_thickness
	var color := kit.arcade_color.lerp(kit.haze_color, kit.haze * 0.5)
	var trim := color.darkened(0.15)
	var list := kit.arches(ctx.bounds)
	for a: Dictionary in list:
		var r: Rect2 = a.rect
		var made := ctx.piece("arcade/arch", null, r.position, Vector2(r.get_center().x, r.end.y), (z0 + z1) * 0.5, r, Vector2(z0, z1), false, "far arch")
		if kit.arch_scene:
			var had := ctx.root.get_child_count()
			kit._place(ctx.root, kit.arch_scene, r, z0, z1, mapping)
			ctx.keep(made, had)
			continue
		var to := ctx.tool(made, st, mat, false)
		var band := clampf(kit.arch_height * 0.08, 6.0, 40.0)
		var o: Rect2 = a.opening
		var radius := minf(o.size.x * 0.5, r.size.y - band * 2.0)
		var spring := r.position.y + band + radius
		# The pier on the left, its capital, and the wall over the arch.
		MDS25DRoomBuilder.add_prism(to, MDSGeometry.rect_polygon(Rect2(r.position.x, r.position.y, kit.pier_width, r.size.y)), mapping, z0, z1, color, color, true, cuts)
		MDS25DRoomBuilder.add_prism(to, MDSGeometry.rect_polygon(Rect2(r.position.x - band * 0.3, spring - band * 0.6, kit.pier_width + band * 0.6, band * 0.6)), mapping, z0, z1 + 0.12, trim, trim, true, cuts)
		var cx := o.position.x + o.size.x * 0.5
		var over := PackedVector2Array([Vector2(o.position.x, spring), Vector2(o.position.x, r.position.y), Vector2(o.end.x, r.position.y), Vector2(o.end.x, spring)])
		for i in range(1, 16):
			var t := PI * float(i) / 16.0
			over.append(Vector2(cx + cos(t) * o.size.x * 0.5, spring - sin(t) * radius))
		MDS25DRoomBuilder.add_prism(to, over, mapping, z0, z1, color, color, true, cuts)
		# The band along the top of the row.
		MDS25DRoomBuilder.add_prism(to, MDSGeometry.rect_polygon(Rect2(r.position.x, r.position.y, r.size.x, band)), mapping, z0, z1 + 0.18, trim, trim.lightened(0.1), true, cuts)
	# The last pier, on the right of the last arch of each row.
	if not kit.arch_scene:
		var right := 0.0
		for a: Dictionary in list:
			right = maxf(right, (a.rect as Rect2).end.x)
		for a: Dictionary in list:
			var r: Rect2 = a.rect
			if is_equal_approx(r.end.x, right):
				var pier := Rect2(r.end.x, r.position.y, kit.pier_width, r.size.y)
				var made := ctx.piece("arcade/pier", null, pier.position, Vector2(pier.get_center().x, pier.end.y), (z0 + z1) * 0.5, pier, Vector2(z0, z1), false, "far pier")
				MDS25DRoomBuilder.add_prism(ctx.tool(made, st, mat, false), MDSGeometry.rect_polygon(pier), mapping, z0, z1, color, color, true, cuts)
	MDS25DRoomKit._commit(ctx.root, st, "Arcade", mat, false)
	return list.size()
