@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_secret_cover.svg")
class_name MDSSecretCover
extends Area2D
## A cover over a hidden place: the foreground in front of it fades away as the player walks in,
## and stays gone (kept in the save with [method MDSWorldGame.store_object]). It has no collision:
## the player walks through it, and it only notices them.
##
## The cover is a rect of [member size], centred on the node. When the game runs, it takes over the
## room's foreground inside that rect: the Foreground layer's tiles, and the foreground shapes,
## stamps, animated objects, free tiles and pictures whose middle is in it (with
## [member take_foreground]), and fades them with its own children (sprites, polygons...). In the
## Room view, select foreground tiles or shapes and press **Make secret cover** to place one over
## them.
##
## It counts as a secret toward completion ([MDSCollectibles]), and the Gameplay Kit's sounds play
## [code]secret_found[/code] when it opens.

## Emitted when the player finds it (not when it starts open after a load).
signal revealed

## Its size (px), centred on the node.
@export var size := Vector2(192, 128):
	set(v):
		size = v
		queue_redraw()
## Takes the room's foreground inside its rect when the game runs, to fade it.
@export var take_foreground := true
## Seconds the fade takes.
@export var fade_time := 0.4
## How see-through it is once found (0: gone).
@export_range(0.0, 1.0) var revealed_alpha := 0.0

var is_revealed := false
## The tiles it took from the Foreground layer (null: none).
var tiles: TileMapLayer

func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	collision_layer = 0
	collision_mask = MDSGameplaySetup.player_detect_mask()
	monitorable = false
	if z_index == 0:
		z_index = MDSRoomPainter.LAYER_Z["Foreground"]
	if get_children().filter(func(c: Node) -> bool: return c is CollisionShape2D or c is CollisionPolygon2D).is_empty():
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new()
		r.size = size
		cs.shape = r
		add_child(cs)
	if take_foreground:
		_take_foreground.call_deferred()
	var game := MDSWorldGame.instance
	if game and game.is_object_stored(game.object_id(self)):
		is_revealed = true
		modulate.a = revealed_alpha
		visible = revealed_alpha > 0.0
		return
	body_entered.connect(_on_body_entered)

## Opens it now (fading) and remembers it.
func reveal() -> void:
	if is_revealed:
		return
	is_revealed = true
	var game := MDSWorldGame.instance
	if game:
		game.store_object(self)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", revealed_alpha, maxf(fade_time, 0.01))
	if revealed_alpha <= 0.0:
		tw.tween_callback(func() -> void: visible = false)
	revealed.emit()

## Its rect in its own axes.
func get_effect_rect() -> Rect2:
	return Rect2(-size * 0.5, size)

## Its rect in [param node]'s axes.
func rect_in(node: Node2D) -> Rect2:
	var xf := node.global_transform.affine_inverse() * global_transform
	return MDSGeometry.bounds(xf * PackedVector2Array([-size * 0.5, Vector2(size.x, -size.y) * 0.5, size * 0.5, Vector2(-size.x, size.y) * 0.5]))

func _on_body_entered(body: Node) -> void:
	if body.is_in_group(&"player"):
		reveal()

## Moves the room's foreground inside its rect under it, so it fades with it.
func _take_foreground() -> void:
	var root := owner if owner is Node2D else get_parent()
	if not root:
		return
	for n in root.find_children("Foreground", "TileMapLayer", true, false):
		if n != tiles and not is_ancestor_of(n):
			_take_tiles(n as TileMapLayer)
	var items := root.find_child("MDSItems", true, false)
	if not items:
		return
	var picks: Array[Node2D] = []
	for g in ["FreeformFront", "StampsForeground", "AnimatedForeground", "Tiles", "Pictures"]:
		var group := items.get_node_or_null(g)
		if not group:
			continue
		for c in group.get_children():
			if c is Node2D and _is_foreground(c, g) and _covers(c):
				picks.append(c)
	for c in picks:
		var z := (c.get_parent() as Node2D).z_index + c.z_index if c.get_parent() is Node2D else c.z_index
		var xf := c.global_transform
		c.get_parent().remove_child(c)
		add_child(c)
		c.global_transform = xf
		c.z_index = z - z_index

func _is_foreground(node: Node, group: String) -> bool:
	if group == "Tiles":
		return str(node.get_meta(MDSRoomPainter.PIECE_META, "")) == "Foreground"
	if group == "Pictures":
		return (node as Node2D).z_index >= MDSRoomPainter.LAYER_Z["Foreground"]
	return true

func _covers(node: Node2D) -> bool:
	var outline := MDSRoomPainter.item_outline(node)
	if outline.is_empty():
		return Rect2(global_position - size * 0.5, size).has_point(node.global_position)
	var parent := node.get_parent() as Node2D
	var g := (parent.global_transform if parent else Transform2D.IDENTITY) * MDSGeometry.bounds(outline).get_center()
	return Rect2(global_position - size * 0.5, size).has_point(g)

func _take_tiles(layer: TileMapLayer) -> void:
	var r := rect_in(layer)
	var lo := layer.local_to_map(r.position)
	var hi := layer.local_to_map(r.end)
	var cells: Array[Vector2i] = []
	for y in range(mini(lo.y, hi.y), maxi(lo.y, hi.y) + 1):
		for x in range(mini(lo.x, hi.x), maxi(lo.x, hi.x) + 1):
			var c := Vector2i(x, y)
			if layer.get_cell_source_id(c) != -1 and r.has_point(layer.map_to_local(c)):
				cells.append(c)
	if cells.is_empty():
		return
	if not tiles:
		tiles = TileMapLayer.new()
		tiles.name = "CoverTiles"
		tiles.tile_set = layer.tile_set
		add_child(tiles)
		tiles.global_transform = layer.global_transform
		tiles.z_index = layer.z_index - z_index
	for c in cells:
		tiles.set_cell(c, layer.get_cell_source_id(c), layer.get_cell_atlas_coords(c), layer.get_cell_alternative_tile(c))
		layer.erase_cell(c)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var r := get_effect_rect()
	draw_rect(r, Color(0.55, 0.4, 0.75, 0.18))
	var c := Color(0.75, 0.6, 1.0, 0.9)
	var step := 12.0
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var n := int(a.distance_to(b) / step)
		for k in range(0, n, 2):
			draw_line(a.lerp(b, float(k) / n), a.lerp(b, float(mini(k + 1, n)) / n), c, 2.0)
	draw_string(ThemeDB.fallback_font, r.position + Vector2(6, 16), "Secret", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c)
