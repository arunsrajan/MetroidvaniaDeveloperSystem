@tool
class_name MDSParallaxLayer
extends Resource
## One layer of an [MDSParallaxBackground]: a sky, a silhouette drawn by a shader (mountains,
## hills, a forest, a city, ruins, cave rock, dunes), clouds, a fog band, stars, or your own
## picture repeated sideways. Layers further back move less as the camera moves
## ([member scroll_scale]).

## How a [member collision] outline collides: solid ground, a ledge jumped up through, or not at all.
enum Collide { SOLID, ONE_WAY, OFF }
enum Kind { SKY, MOUNTAINS, HILLS, FOREST, CITY, RUINS, CAVE, DUNES, CLOUDS, FOG, STARS, PICTURE }
## The MDS-SRP depth band the layer is drawn in (see [MDSDepthCompositePass]): Auto puts
## foreground layers in Near and background layers moving at under [constant FAR_SCROLL] of the
## room's speed in Far; the rest stay with the world.
enum Band { AUTO, FAR, WORLD, NEAR }
## Background layers scrolling slower than this are in the Far band (Auto).
const FAR_SCROLL := 0.75

## The depth band it is drawn in with MDS-SRP (blurred and fogged apart from the world by a Look
## with an [MDSDepthCompositePass]); see [enum Band].
@export var band: Band = Band.AUTO:
	set(v):
		band = v
		emit_changed()
@export var kind: Kind = Kind.MOUNTAINS:
	set(v):
		kind = v
		emit_changed()
## The silhouette's color (the stars', the clouds' shadow; a picture is multiplied by it).
@export var color := Color(0.16, 0.14, 0.25):
	set(v):
		color = v
		emit_changed()
## Snow on peaks, lit windows, the crest's rim, the clouds' light; the sky's top.
@export var color_top := Color(0.9, 0.9, 1.0):
	set(v):
		color_top = v
		emit_changed()
## The haze at the silhouette's base; the sky's bottom.
@export var color_bottom := Color(0.5, 0.4, 0.5):
	set(v):
		color_bottom = v
		emit_changed()
## How much the layer moves with the room: 0 stays on the screen (infinitely far), 1 moves with
## the room. Usually smaller vertically.
@export var scroll_scale := Vector2(0.2, 0.1):
	set(v):
		scroll_scale = v
		emit_changed()
## Where its features stand, as a share of the background's height (0 top, 1 bottom). A
## foreground layer's ([member MDSParallaxBackground.foreground_layers]) is a share of the room's
## height: 1 is the room's bottom edge, 0 its top.
@export_range(-1.0, 2.0) var horizon := 0.75:
	set(v):
		horizon = v
		emit_changed()
## How tall its features rise (px).
@export_range(0.0, 4000.0) var height := 220.0:
	set(v):
		height = v
		emit_changed()
## How wide its features are (px).
@export_range(10.0, 8000.0) var feature_size := 420.0:
	set(v):
		feature_size = v
		emit_changed()
## Jagged peaks, lit windows, star count...
@export_range(0.0, 1.0) var roughness := 0.5:
	set(v):
		roughness = v
		emit_changed()
## The silhouette runs on down to the bottom of the view.
@export var fill_below := true:
	set(v):
		fill_below = v
		emit_changed()
## The air between the layer and the viewer: toward [member color_bottom] near the base.
@export_range(0.0, 1.0) var haze := 0.3:
	set(v):
		haze = v
		emit_changed()
@export_range(0.0, 1.0) var alpha := 1.0:
	set(v):
		alpha = v
		emit_changed()
## Hangs from [member horizon] instead of standing on it: the silhouette mirrored (a picture's top
## edge on it, the picture the right way up), [member fill_below] filling above. For a
## foreground's top edge: foliage, roots, stalactites.
@export var hang := false:
	set(v):
		hang = v
		emit_changed()
## Drift (px/s): clouds sailing by.
@export_range(-400.0, 400.0) var autoscroll := 0.0:
	set(v):
		autoscroll = v
		emit_changed()
## Varies the layer: a generated kind's shapes, and a picture's copies when it has variety (see
## the Picture variety group). Two layers with the same picture and other seeds look different.
@export var seed_value := 0:
	set(v):
		seed_value = v
		emit_changed()
## Adds its light to what is behind it instead of covering it: glows, light shafts, sun rays,
## fog that brightens. Black stays see-through.
@export var blend_add := false:
	set(v):
		blend_add = v
		emit_changed()
@export_group("Picture")
## Kind PICTURE: your art, its bottom edge on the horizon, repeated sideways.
@export var picture: Texture2D:
	set(v):
		picture = v
		emit_changed()
@export_range(0.05, 20.0) var picture_scale := 1.0:
	set(v):
		picture_scale = v
		emit_changed()
@export var repeat_x := true:
	set(v):
		repeat_x = v
		emit_changed()
## The picture's middle on the background's middle (with the camera there) instead of its left
## edge on x = 0: a picture drawn once ([member repeat_x] off) stands centred in the room.
@export var center_picture := false:
	set(v):
		center_picture = v
		emit_changed()
@export_group("Picture variety")
## Each copy of the picture (one per repeat, or the only one) is varied at random by
## [member seed_value]: the same seed always gives the same copies, another seed others. All 0 (and
## [member vary_flip] off): every copy as drawn.
## [br]Mirrors about half the copies.
@export var vary_flip := false:
	set(v):
		vary_flip = v
		emit_changed()
## Space between copies, up to this share of the picture's width (0: side by side).
@export_range(0.0, 4.0) var vary_gap := 0.0:
	set(v):
		vary_gap = v
		emit_changed()
## Moves each copy up or down by up to this many pixels.
@export_range(0.0, 2000.0) var vary_height := 0.0:
	set(v):
		vary_height = v
		emit_changed()
## Makes each copy bigger or smaller by up to this share (0.3: 70% to 130%).
@export_range(0.0, 0.9) var vary_size := 0.0:
	set(v):
		vary_size = v
		emit_changed()
## Makes each copy lighter or darker, and a little warmer or cooler, by up to this much.
@export_range(0.0, 1.0) var vary_tint := 0.0:
	set(v):
		vary_tint = v
		emit_changed()

@export_group("Collision")
## Closed outlines that become the room's terrain, drawn in the Parallax tester. A picture's are in
## its own pixels (from its top-left corner), another kind's in pixels from x 0 and its horizon.
## Terrain does not scroll: give the layer a [member scroll_scale] of 1 to stay with it. Repeated
## along the room with [member repeat_x] (a picture without variety).
@export var collision: Array[PackedVector2Array] = []:
	set(v):
		collision = v
		emit_changed()
## How each of the [member collision] outlines collides ([enum Collide]); one not listed is solid.
@export var collision_modes: PackedInt32Array = []:
	set(v):
		collision_modes = v
		emit_changed()

## How outline [param n] of [member collision] collides.
func collision_mode(n: int) -> Collide:
	return clampi(collision_modes[n], 0, Collide.OFF) as Collide if n >= 0 and n < collision_modes.size() else Collide.SOLID

## Makes outline [param n] collide as [param mode].
func set_collision_mode(n: int, mode: Collide) -> void:
	var modes: PackedInt32Array = []
	for k in collision.size():
		modes.append(mode if k == n else collision_mode(k))
	collision_modes = modes

## Adds outline [param points] (the layer's own coordinates).
func add_collision(points: PackedVector2Array, mode := Collide.SOLID) -> void:
	var shapes: Array[PackedVector2Array] = collision.duplicate()
	shapes.append(points)
	collision = shapes
	set_collision_mode(shapes.size() - 1, mode)

func remove_collision(n: int) -> void:
	var modes: PackedInt32Array = []
	for k in collision.size():
		if k != n:
			modes.append(collision_mode(k))
	var shapes: Array[PackedVector2Array] = collision.duplicate()
	shapes.remove_at(n)
	collision = shapes
	collision_modes = modes

## Whether any copy of the picture is varied.
func is_varied() -> bool:
	return vary_flip or vary_gap > 0.0 or vary_height > 0.0 or vary_size > 0.0 or vary_tint > 0.0

## A layer of [param p_kind] with [param settings] (property name -> value).
static func make(p_kind: Kind, settings: Dictionary = {}) -> MDSParallaxLayer:
	var l := MDSParallaxLayer.new()
	l.kind = p_kind
	for k in settings:
		l.set(k, settings[k])
	return l

## The render-layer bit of [param layer]'s band ([member band]); [param front]: a foreground layer.
static func band_bit(layer: MDSParallaxLayer, front: bool) -> int:
	match layer.band:
		Band.FAR:
			return MDSRenderLayers.FAR
		Band.WORLD:
			return MDSRenderLayers.WORLD
		Band.NEAR:
			return MDSRenderLayers.NEAR
	if front:
		return MDSRenderLayers.NEAR
	return MDSRenderLayers.FAR if layer.scroll_scale.x < FAR_SCROLL else MDSRenderLayers.WORLD
