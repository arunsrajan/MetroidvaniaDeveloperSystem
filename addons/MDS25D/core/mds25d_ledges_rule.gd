@tool
class_name MDS25DLedgesRule
extends MDS25DRule
## A room kit's step ([MDS25DRule]) that runs a ledge along the front edge of every floor and
## platform ([method MDS25DRoomKit.top_edges]), or repeats [member MDS25DRoomKit.ledge_scene] along
## it. It builds nothing where the kit has [member MDS25DRoomKit.ledges] off.

func get_id() -> String:
	return "ledges"

func apply(ctx: MDS25DBuildContext) -> void:
	var kit := ctx.kit
	if kit.ledges:
		ctx.add_count(&"ledges", kit._ledges(ctx.root, ctx.solids, ctx.style, ctx.mapping, ctx.cuts, ctx.stone_material, ctx.rng))

## The ledges as one mesh, "Ledges", or as pieces; how many there are.
static func build(ctx: MDS25DBuildContext, mat: Material, rng: RandomNumberGenerator) -> int:
	var kit := ctx.kit
	var mapping := ctx.mapping
	var cuts := ctx.cuts
	var st := MDS25DRoomKit._tool()
	var n := 0
	for e: Dictionary in ctx.top_edges():
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		var z: float = e.z
		if kit.ledge_scene:
			var length := kit.ledge_height * 6.0
			var count := maxi(1, roundi(a.distance_to(b) / length))
			for i in count:
				var p0 := a.lerp(b, float(i) / count)
				var p1 := a.lerp(b, float(i + 1) / count)
				var one := Rect2(p0.x, minf(p0.y, p1.y), p1.x - p0.x, kit.ledge_height)
				var made := ctx.piece("ledges", e.get("node"), p0, Vector2(one.get_center().x, one.end.y), z, one, Vector2(z - 0.3, z + kit.ledge_out), false, "ledge")
				var had := ctx.root.get_child_count()
				kit._place(ctx.root, kit.ledge_scene, Rect2(p0.x, minf(p0.y, p1.y), p1.x - p0.x, kit.ledge_height), z - 0.3, z + kit.ledge_out, mapping, atan2(p1.y - p0.y, p1.x - p0.x))
				ctx.keep(made, had)
				n += 1
			continue
		var down := Vector2(0.0, kit.ledge_height)
		var box := Rect2(a, Vector2.ZERO).expand(b)
		box.size.y += kit.ledge_height * 1.55
		var made := ctx.piece("ledges", e.get("node"), a, Vector2(box.get_center().x, box.end.y), z, box, Vector2(z - 0.35, z + kit.ledge_out), false, "ledge")
		var to := ctx.tool(made, st, mat)
		# The ledge: a strip under the edge, standing out in front, its top just over the floor.
		var lip := Vector2(0.0, -2.0)
		MDS25DRoomBuilder.add_prism(to, PackedVector2Array([a + lip, b + lip, b + down, a + down]), mapping, z - 0.35, z + kit.ledge_out, kit.ledge_color, kit.ledge_color.lightened(0.15), true, cuts)
		var under := kit.ledge_height * 0.55
		if kit.band_color.a > 0.0:
			MDS25DRoomBuilder.add_prism(to, PackedVector2Array([a + down, b + down, b + down + Vector2(0, under), a + down + Vector2(0, under)]), mapping, z - 0.3, z + kit.ledge_out * 0.5, kit.band_color, kit.band_color, true, cuts)
		# Blocks under the ledge, like the ends of beams.
		var block := maxf(6.0, kit.ledge_height * 0.7)
		var gap := block * 2.2
		var length := a.distance_to(b)
		var t := gap * 0.5 + rng.randf() * gap * 0.3
		while kit.ledge_blocks and t + block < length - 2.0:
			var p := a.lerp(b, t / length) + down + (Vector2(0, under) if kit.band_color.a > 0.0 else Vector2.ZERO)
			MDS25DRoomBuilder.add_prism(to, MDSGeometry.rect_polygon(Rect2(p, Vector2(block, under))), mapping, z - 0.25, z + kit.ledge_out * 0.7, kit.ledge_color.darkened(0.12), kit.ledge_color, true, cuts)
			t += gap
		n += 1
	MDS25DRoomKit._commit(ctx.root, st, "Ledges", mat)
	return n
