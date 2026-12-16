extends SceneTree
## Builds sunken_gardens_tileset.tres, the pack's TileSet for MDS's tile-based rooms (the Hybrid
## style's default tiles): four terrains from tiles/terrain.png (Garden limestone, Garden ruin,
## Deep ground and the Garden wall behind them), side-matched like Mossgrove's, with full-tile
## collision on the solid ones, and the decorations from tiles/decor.png tagged with mds_kind
## for Auto-decorate. Run tools/tiles.py first.
##
##   godot --headless --path . --script res://asset_packs/sunken_gardens/tools/build_tileset.gd

const PACK := "res://asset_packs/sunken_gardens"
const TERRAINS := [
	{"name": "Garden limestone", "solid": true, "color": "#a8a070"},
	{"name": "Garden ruin", "solid": true, "color": "#4f7a45"},
	{"name": "Deep ground", "solid": true, "color": "#2a2620"},
	{"name": "Garden wall", "solid": false, "color": "#1c2a20"},
]

func _initialize() -> void:
	var path := PACK + "/sunken_gardens_tileset.tres"
	var err := ResourceSaver.save(build(), path)
	print("tileset: ", error_string(err))
	quit(0 if err == OK else 1)

func build() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(32, 32)
	ts.add_physics_layer()
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "mds_kind")
	ts.set_custom_data_layer_type(0, TYPE_STRING)
	var src := TileSetAtlasSource.new()
	src.resource_name = "Sunken Gardens terrain"
	src.texture = load(PACK + "/tiles/terrain.png")
	src.texture_region_size = Vector2i(32, 32)
	ts.add_source(src, 0)
	var sides := [TileSet.CELL_NEIGHBOR_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_SIDE, TileSet.CELL_NEIGHBOR_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_SIDE]
	var square := PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)])
	for i in TERRAINS.size():
		var t: Dictionary = TERRAINS[i]
		ts.add_terrain_set()
		ts.set_terrain_set_mode(i, TileSet.TERRAIN_MODE_MATCH_SIDES)
		ts.add_terrain(i)
		ts.set_terrain_name(i, 0, t.name)
		ts.set_terrain_color(i, 0, Color(t.color))
		var cells: Array = []
		for m in 16:
			cells.append([Vector2i(i * 5 + m % 4, m / 4), m, 1.0])
		for v in 4:
			cells.append([Vector2i(i * 5 + 4, v), 15, 0.3]) # plain fills, now and then
		for c in cells:
			src.create_tile(c[0])
			var td := src.get_tile_data(c[0], 0)
			td.terrain_set = i
			td.terrain = 0
			for b in 4:
				td.set_terrain_peering_bit(sides[b], 0 if int(c[1]) & (1 << b) else -1)
			td.probability = c[2]
			td.set_custom_data("mds_kind", "rock" if t.solid else "wall")
			if t.solid:
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, square)
	var decor := TileSetAtlasSource.new()
	decor.resource_name = "Sunken Gardens decor"
	decor.texture = load(PACK + "/tiles/decor.png")
	decor.texture_region_size = Vector2i(32, 32)
	ts.add_source(decor, 1)
	for line in FileAccess.get_file_as_string(PACK + "/tiles/decor_kinds.txt").split("\n", false):
		var p := line.split(" ")
		var at := Vector2i(int(p[0]), int(p[1]))
		decor.create_tile(at)
		decor.get_tile_data(at, 0).set_custom_data("mds_kind", p[2])
	return ts
