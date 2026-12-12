@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSLookVolume
extends Node2D
## Changes some settings of the running Look near a place, blending them in as the camera comes
## close: a warm clearing in a cold wood, mist over a marsh, a dark corner (like a Unity Volume).
## Its [member override] lists what changes. Inside its rectangle ([member size], centred on the
## node) it applies fully, and fades out over [member blend_distance] pixels around it. Several
## volumes stack in [member priority] order. Needs no physics.
##
## A volume changes numbers; to swap passes (add heat haze where there was none), use an
## [MDSPipelineZone] instead.

const GROUP := &"mds_look_volume"

## What it changes.
@export var override: MDSLookOverride
## The rectangle where it applies fully, centred on the node (scaled and turned with it).
@export var size := Vector2(256, 256):
	set(v):
		size = v.max(Vector2.ZERO)
		queue_redraw()
## How far around the rectangle it fades out, in pixels (0: a hard edge).
@export_range(0.0, 2048.0, 1.0) var blend_distance := 128.0:
	set(v):
		blend_distance = maxf(v, 0.0)
		queue_redraw()
## How much of it applies at most (0..1).
@export_range(0.0, 1.0, 0.01) var weight := 1.0
## Volumes of higher priority apply after (over) lower ones.
@export var priority := 0
## Applies everywhere, wherever the camera is (a whole room's grade).
@export var global_volume := false:
	set(v):
		global_volume = v
		queue_redraw()

func _ready() -> void:
	add_to_group(GROUP)

## How much it applies with the camera centred on [param world_point] (0..1).
func weight_at(world_point: Vector2) -> float:
	if not is_visible_in_tree() or override == null:
		return 0.0
	if global_volume:
		return weight
	return weight * falloff(distance_to_rect(world_point), blend_distance)

## Pixels from [param world_point] to the rectangle (0 inside), measured in the world.
func distance_to_rect(world_point: Vector2) -> float:
	var local := to_local(world_point)
	var half := size / 2.0
	var outside := (local.abs() - half).max(Vector2.ZERO)
	var s := global_transform.get_scale().abs()
	return (outside * s).length()

## 1 inside, falling smoothly to 0 at [param dist] = [param blend].
static func falloff(dist: float, blend: float) -> float:
	if dist <= 0.0:
		return 1.0
	if blend <= 0.0:
		return 0.0
	return 1.0 - smoothstep(0.0, 1.0, dist / blend)

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var c := Color(0.55, 0.85, 1.0, 0.9)
	if global_volume:
		draw_string(ThemeDB.fallback_font, Vector2(-40, 0), "Look volume (global)", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
		return
	var r := Rect2(-size / 2.0, size)
	draw_rect(r, Color(c, 0.08))
	draw_rect(r, c, false, 2.0)
	if blend_distance > 0.0:
		var s := global_transform.get_scale().abs()
		var grow := Vector2(blend_distance / maxf(s.x, 0.001), blend_distance / maxf(s.y, 0.001))
		draw_rect(r.grow_individual(grow.x, grow.y, grow.x, grow.y), Color(c, 0.45), false, 1.0)
