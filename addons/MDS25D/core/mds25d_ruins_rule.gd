@tool
class_name MDS25DRuinsRule
extends MDS25DRule
## A room kit's step ([MDS25DRule]) that scatters broken stone far behind the arcade, or your own
## [member MDS25DRoomKit.ruin_scenes]. It builds nothing where the kit has
## [member MDS25DRoomKit.ruins] off, or for a room of no size.

func get_id() -> String:
	return "ruins"

func apply(ctx: MDS25DBuildContext) -> void:
	var kit := ctx.kit
	if kit.ruins and ctx.bounds.has_area():
		ctx.add_count(&"ruins", kit._ruins(ctx.root, ctx.bounds, ctx.style, ctx.mapping, ctx.cuts, ctx.far_material, ctx.rng))

## The ruins as one mesh, "Ruins", or as pieces; how many there are.
static func build(ctx: MDS25DBuildContext, mat: Material, rng: RandomNumberGenerator) -> int:
	var kit := ctx.kit
	var bounds := ctx.bounds
	var style := ctx.style
	var mapping := ctx.mapping
	var cuts := ctx.cuts
	var st := MDS25DRoomKit._tool()
	var count := roundi(bounds.size.x / 1000.0 * kit.ruin_density)
	var near := -style.depth_back - kit.arcade_depth - kit.arcade_thickness - kit.ruin_depth
	var span := maxf(kit.ruin_depth_far - kit.ruin_depth, 0.0)
	for i in count:
		var depth := near - rng.randf() * span
		var far := (span > 0.0) and (near - depth) / span > 0.5
		var color := kit.ruin_color.lerp(kit.haze_color, kit.haze * (0.75 if far else 0.55))
		var x := bounds.position.x + rng.randf() * bounds.size.x
		var size := Vector2(rng.randf_range(80.0, 220.0), rng.randf_range(160.0, 640.0))
		var y := bounds.end.y - rng.randf() * bounds.size.y * 0.6
		var thick := rng.randf_range(0.8, 2.4)
		if not kit.ruin_scenes.is_empty():
			var scene: PackedScene = kit.ruin_scenes[rng.randi() % kit.ruin_scenes.size()]
			if scene:
				var place := Rect2(x - size.x * 0.5, y - size.y, size.x, size.y)
				var made := ctx.piece("ruins", null, Vector2(x, y), Vector2(x, y), depth - thick * 0.5, place, Vector2(depth - thick, depth), true, "ruin")
				var had := ctx.root.get_child_count()
				kit._place(ctx.root, scene, place, depth - thick, depth, mapping, rng.randf_range(-0.4, 0.4))
				ctx.keep(made, had)
			continue
		var poly: PackedVector2Array
		match rng.randi() % 3:
			0: # A broken column: its top snapped off at a slant.
				var w := size.x * 0.45
				var cut := rng.randf_range(0.1, 0.3) * size.y
				poly = PackedVector2Array([Vector2(x - w, y), Vector2(x + w, y), Vector2(x + w, y - size.y + cut), Vector2(x + w * 0.2, y - size.y + cut * 0.4), Vector2(x - w * 0.3, y - size.y), Vector2(x - w, y - size.y + cut * 0.7)])
			1: # A big block, tumbled.
				var b := Rect2(-size.x * 0.6, -size.x * 0.45, size.x * 1.2, size.x * 0.9)
				poly = Transform2D(rng.randf_range(-0.6, 0.6), Vector2(x, y - size.y * 0.4)) * MDSGeometry.rect_polygon(b)
			_: # A piece of arch, hanging in the air.
				poly = PackedVector2Array()
				var r := size.x * 0.9
				var c := Vector2(x, y - size.y * 0.5)
				var turn := rng.randf_range(-0.8, 0.8)
				for k in 9:
					var t := turn + PI * k / 8.0 * 0.6
					poly.append(c + Vector2(cos(t), -sin(t)) * r)
				for k in range(8, -1, -1):
					var t := turn + PI * k / 8.0 * 0.6
					poly.append(c + Vector2(cos(t), -sin(t)) * r * 0.62)
		var box := MDS25DRoomBuilder._rect(poly)
		var p := ctx.piece("ruins", null, Vector2(x, y), Vector2(box.get_center().x, box.end.y), depth - thick * 0.5, box, Vector2(depth - thick, depth), true, "ruin")
		MDS25DRoomBuilder.add_prism(ctx.tool(p, st, mat, false), poly, mapping, depth - thick, depth, color, color.lightened(0.08), true, cuts)
	MDS25DRoomKit._commit(ctx.root, st, "Ruins", mat, false)
	return count
