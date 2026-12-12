@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSWaterSurface
extends Node2D
## Water an [MDSWaterPass] draws: the world mirrored in its surface, bent and tinted below it
## (deeper is darker; [member clarity] is how far you see), a bright line along the surface that
## glows through bloom, ripples, and caustic light. The rectangle starts at the node: its top
## edge is the surface, [member size] wide and deep.
##
## Ripples: [method splash] (or [method splash_at] from anywhere) kicks the surface, which then
## settles (a row of springs). An [MDSSwimZone] splashes when the player goes in or out; rain or
## a falling rock can call it too. Without a pipeline Look with a water pass nothing draws: use
## [MDSWater] for water that works everywhere.

const GROUP := &"mds_water_surface"
## The most surfaces a frame (the nearest the screen's middle).
const MAX := 8
## Floats per surface sent to the GPU (see [method surface_data]).
const STRIDE := 24
## Ripple heights sent per surface (resampled from [member columns]).
const COLS := 128

## Width and depth of the water (px).
@export var size := Vector2(480, 160):
	set(v):
		size = v
		queue_redraw()
## Color the water tints what is under it (alpha: how much).
@export var tint := Color(0.55, 0.85, 0.95, 0.6)
## Color far down, where you can't see through any more.
@export var deep_color := Color(0.03, 0.12, 0.22)
## How far down you see (px): deeper than this, mostly [member deep_color].
@export_range(4.0, 2000.0) var clarity := 90.0
## How much the surface mirrors what is above it (0 not at all).
@export_range(0.0, 1.0) var reflection := 0.45
## How far what is below is bent (px).
@export_range(0.0, 16.0) var refraction := 3.0
## Brightness of the line along the surface (above 1 glows through bloom).
@export_range(0.0, 8.0) var surface_glow := 1.6
@export var surface_color := Color(0.85, 0.97, 1.0)
## Thickness of the surface line (px).
@export_range(0.5, 8.0) var line_width := 1.5
## Height of the always-moving swell (px).
@export_range(0.0, 16.0) var wave_height := 1.5
## Caustic light under the surface (0 none).
@export_range(0.0, 2.0) var caustics := 0.35
@export_group("Ripples")
## Springs along the surface (more: finer ripples).
@export_range(16, 256) var columns := 96
## How hard each column springs back.
@export_range(1.0, 400.0) var stiffness := 120.0
## How quickly ripples die out (per second).
@export_range(0.0, 20.0) var damping := 2.5
## How much each column pulls on its neighbours (ripples travel).
@export_range(0.0, 0.5) var spread := 0.25
## The tallest a ripple gets (px).
@export_range(1.0, 64.0) var max_height := 14.0

var heights := PackedFloat32Array() ## px, down positive
var speeds := PackedFloat32Array()

func _ready() -> void:
	add_to_group(GROUP)
	_reset_columns()

func _reset_columns() -> void:
	heights.resize(columns)
	speeds.resize(columns)
	heights.fill(0.0)
	speeds.fill(0.0)

func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint():
		step(delta)

## Kicks the surface at world x [param world_x]: [param strength] px/s down (negative: up, a
## body leaving the water), spread over a few columns.
func splash(world_x: float, strength: float) -> void:
	if heights.size() != columns:
		_reset_columns()
	var local := (world_x - global_position.x) / maxf(size.x * global_scale.x, 1.0)
	var c := int(local * columns)
	for o in range(-2, 3):
		var i := c + o
		if i >= 0 and i < columns:
			speeds[i] += strength * (1.0 - absf(o) / 3.0)

## Splashes the surface under [param world_point] (within [param reach] px of it), if any.
## Returns the surface, or null.
static func splash_at(tree: SceneTree, world_point: Vector2, strength: float, reach := 48.0) -> MDSWaterSurface:
	if tree == null:
		return null
	for n in tree.get_nodes_in_group(GROUP):
		var s := n as MDSWaterSurface
		if s and s.is_visible_in_tree():
			var r := s.get_world_rect()
			if world_point.x >= r.position.x and world_point.x <= r.end.x and absf(world_point.y - r.position.y) <= reach:
				s.splash(world_point.x, strength)
				return s
	return null

## One step of the ripples ([param dt] seconds, in steps of at most 1/60 s so it stays stable).
func step(dt: float) -> void:
	if heights.size() != columns:
		_reset_columns()
	var left := dt
	while left > 0.0:
		var h := minf(left, 1.0 / 60.0)
		left -= h
		for i in columns:
			speeds[i] += (-stiffness * heights[i] - damping * speeds[i]) * h
		var deltas := PackedFloat32Array()
		deltas.resize(columns)
		for i in columns:
			var pull := 0.0
			if i > 0:
				pull += heights[i - 1] - heights[i]
			if i < columns - 1:
				pull += heights[i + 1] - heights[i]
			deltas[i] = pull * spread * stiffness * h
		for i in columns:
			speeds[i] += deltas[i]
			heights[i] = clampf(heights[i] + speeds[i] * h, -max_height, max_height)

## The ripples' energy (springs and motion): it only ever goes down between splashes.
func energy() -> float:
	var e := 0.0
	for i in columns:
		e += 0.5 * stiffness * heights[i] * heights[i] + 0.5 * speeds[i] * speeds[i]
		if i > 0:
			var d := heights[i] - heights[i - 1]
			e += 0.5 * spread * stiffness * d * d
	return e

## The ripple height (px) at [param t] 0..1 across, from the columns.
func height_at(t: float) -> float:
	if heights.is_empty():
		return 0.0
	var f := clampf(t, 0.0, 1.0) * (heights.size() - 1)
	var i := int(f)
	return lerpf(heights[i], heights[mini(i + 1, heights.size() - 1)], f - i)

## The water's rectangle in the world (no rotation).
func get_world_rect() -> Rect2:
	var s := global_scale.abs()
	return Rect2(global_position, size * s)

## What the GPU gets for this surface on a screen where [param canvas] maps the world to it:
## [constant STRIDE] floats (rect: left, surface, right, bottom px; tint rgba; deep rgb, clarity;
## reflection, refraction, glow, caustics; wave height, zoom, line width, 0; surface rgb, 0...).
func surface_data(canvas: Transform2D) -> PackedFloat32Array:
	var r := get_world_rect()
	var zoom := canvas.get_scale().x
	var a := canvas * r.position
	var b := canvas * r.end
	var v := PackedFloat32Array([a.x, a.y, b.x, b.y, tint.r, tint.g, tint.b, tint.a,
		deep_color.r, deep_color.g, deep_color.b, clarity * zoom,
		reflection, refraction * zoom, surface_glow, caustics,
		wave_height * zoom, zoom, line_width * zoom, 0.0,
		surface_color.r, surface_color.g, surface_color.b, 0.0])
	return v

## The ripples resampled to [constant COLS] heights in screen px.
func screen_heights(zoom: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(COLS)
	for i in COLS:
		out[i] = height_at(i / float(COLS - 1)) * global_scale.y * zoom
	return out

## The surfaces of [param tree] on the screen: {"data": surfaces then heights (MAX x STRIDE
## floats, then COLS for each surface found), "count": int}.
static func collect(tree: SceneTree, canvas: Transform2D, screen: Vector2) -> Dictionary:
	var found: Array = []
	for n in tree.get_nodes_in_group(GROUP):
		var s := n as MDSWaterSurface
		if s == null or not s.is_visible_in_tree():
			continue
		var r := s.get_world_rect()
		var a := canvas * r.position
		var b := canvas * r.end
		if b.x < 0.0 or a.x > screen.x or a.y > screen.y or b.y < 0.0:
			continue
		var mid := (a + b) / 2.0
		found.append([mid.distance_squared_to(screen / 2.0), s.get_instance_id(), s])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	if found.size() > MAX:
		found.resize(MAX)
	var surf := PackedFloat32Array()
	var hts := PackedFloat32Array()
	var zoom := canvas.get_scale().x
	for f: Array in found:
		var s: MDSWaterSurface = f[2]
		surf.append_array(s.surface_data(canvas))
		hts.append_array(s.screen_heights(zoom))
	surf.resize(MAX * STRIDE)
	surf.append_array(hts)
	return {"data": surf, "count": found.size()}

func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(Vector2.ZERO, size), Color(tint.r, tint.g, tint.b, 0.25))
		draw_line(Vector2.ZERO, Vector2(size.x, 0.0), surface_color, 2.0)
