@tool
class_name MDSStampCollision
extends RefCounted
## Stamps that collide: a rock or ledge piece placed as a stamp can be solid ground or a one-way
## platform. The shape is traced from the opaque part of the stamp's region, so it follows the
## piece's outline (cached per texture and region).
##
## A colliding stamp is a Sprite2D with the [MDSSolidStamp] script and the
## [constant META] metadata ("solid" or "platform"); the script builds the body when the stamp
## enters the tree, so it collides in the game as well as in the editor. [method set_mode] turns
## it on or off.

## Metadata of a stamp: "solid" or "platform" (none when missing).
const META := &"mds_stamp_collision"
const MODES: PackedStringArray = ["none", "solid", "platform"]
const SCRIPT_PATH := "res://addons/MetroidvaniaDeveloperSystem/nodes/mds_solid_stamp.gd"
## How far (px) the traced outline may stray from the pixels: fewer points.
const EPSILON := 2.5
## Pixels at least this opaque count as solid.
const ALPHA := 0.5
## Collision layer and mask of the bodies (the terrain's, as in [MDSFreeformStyle]).
const LAYER := 1
const MASK := 1
const ONE_WAY_MARGIN := 16.0

static var _cache := {}

## "none", "solid" or "platform".
static func mode_of(sprite: Node) -> String:
	if not sprite or not sprite.has_meta(META):
		return "none"
	var m := str(sprite.get_meta(META))
	return m if m in MODES else "none"

## Makes [param sprite] (a stamp) solid, a one-way platform, or not colliding ("none"). Its
## body is built at once when it is in the tree.
static func set_mode(sprite: Sprite2D, mode: String) -> void:
	if not mode in MODES:
		push_error("MDSStampCollision: no collision mode \"%s\" (%s)." % [mode, ", ".join(MODES)])
		return
	clear(sprite)
	if mode == "none":
		if sprite.has_meta(META):
			sprite.remove_meta(META)
		if sprite.get_script() and sprite.get_script().resource_path == SCRIPT_PATH:
			_swap_script(sprite, null)
		return
	if not sprite.get_script() or sprite.get_script().resource_path != SCRIPT_PATH:
		_swap_script(sprite, load(SCRIPT_PATH))
	sprite.set_meta(META, mode)
	if sprite.is_inside_tree():
		apply(sprite)

## Changing a node's script drops its metadata on some versions: kept across the change.
static func _swap_script(sprite: Sprite2D, script: Script) -> void:
	var meta := {}
	for k in sprite.get_meta_list():
		meta[k] = sprite.get_meta(k)
	sprite.set_script(script)
	for k in meta:
		if not sprite.has_meta(k):
			sprite.set_meta(k, meta[k])

## Builds (again) the collision body of [param sprite] from its mode, texture and region.
static func apply(sprite: Sprite2D) -> void:
	clear(sprite)
	var mode := mode_of(sprite)
	if mode == "none" or not sprite.texture:
		return
	var region := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO, sprite.texture.get_size())
	var polys := polygons(sprite.texture, region)
	if polys.is_empty():
		return
	var body := StaticBody2D.new()
	body.name = "StampBody"
	body.collision_layer = LAYER
	body.collision_mask = MASK
	# Same place as the drawn region.
	var at := sprite.offset - (region.size / 2.0 if sprite.centered else Vector2.ZERO)
	for poly: PackedVector2Array in polys:
		var col := CollisionPolygon2D.new()
		var moved := PackedVector2Array()
		for p in poly:
			moved.append(p + at)
		col.polygon = moved
		col.one_way_collision = mode == "platform"
		col.one_way_collision_margin = ONE_WAY_MARGIN
		body.add_child(col)
	body.set_meta(&"mds_part", true)
	sprite.add_child(body, false, Node.INTERNAL_MODE_BACK)

## Removes the body [method apply] built.
static func clear(sprite: Node) -> void:
	for c in sprite.get_children(true):
		if c.has_meta(&"mds_part") and c is StaticBody2D:
			sprite.remove_child(c)
			c.free()

## The body [method apply] built, or null.
static func body_of(sprite: Node) -> StaticBody2D:
	for c in sprite.get_children(true):
		if c.has_meta(&"mds_part") and c is StaticBody2D:
			return c
	return null

## Outlines of the opaque part of [param region] of [param texture], region-local (0,0 = the
## region's top left). Cached.
static func polygons(texture: Texture2D, region: Rect2) -> Array[PackedVector2Array]:
	var key := "%d|%s" % [texture.get_instance_id(), region]
	if _cache.has(key):
		return _cache[key]
	var out: Array[PackedVector2Array] = []
	var img := texture.get_image()
	if img:
		if img.is_compressed():
			img.decompress()
		var r := Rect2i(region).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x > 1 and r.size.y > 1:
			var part := img.get_region(r)
			var bits := BitMap.new()
			bits.create_from_image_alpha(part, ALPHA)
			for poly in bits.opaque_to_polygons(Rect2i(Vector2i.ZERO, part.get_size()), EPSILON):
				if poly.size() >= 3 and absf(_area(poly)) > 16.0:
					var moved := PackedVector2Array()
					for p in poly:
						moved.append(p + Vector2(r.position - Vector2i(region.position)))
					out.append(moved)
	_cache[key] = out
	return out

## Forgets the traced outlines (after a sheet was redrawn).
static func clear_cache() -> void:
	_cache.clear()

static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5
