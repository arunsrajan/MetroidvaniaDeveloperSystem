@tool
class_name MDS25DCamera
extends Camera3D
## A Camera3D that sees exactly what the 2D camera of its viewport sees. Right before every frame is
## drawn it reads the viewport's canvas transform (where [MDSRoomCamera] or any Camera2D put the
## view: centre, zoom, room transitions, shake) and places itself so the play plane (z = 0) lines up
## with the 2D picture pixel for pixel. Things behind the plane (z < 0) then move slower than the
## play plane as the view scrolls, with real perspective, and things in front move faster.
## It reads the transform of the viewport it is in, so a copy inside another viewport that shares
## the 2D world (MDS-SRP's world layer) follows that viewport and never drifts from it.
## [MDS25DView] makes these; a hand-made one works too.

## Pixels in one metre (the same as the [MDS25DView]).
@export var pixels_per_metre := MDS25DSpace.DEFAULT_PPM
## How wide the perspective is, top to bottom (degrees). Small: flat, like a long lens; large: deep.
## The camera stands as far back as it needs to keep the play plane at its 2D size.
@export_range(5.0, 100.0, 0.5) var view_angle := 30.0
## Follow the 2D view by itself, right before each frame is drawn. Off: call [method sync].
@export var follow := true
## Also follow in the editor (for previews).
@export var follow_in_editor := false
## With an orthographic projection: how far it looks down at the play plane (degrees). The world
## it sees must be stretched up to match ([member mapping]: [MDS25DView] does it).
@export_range(0.0, 60.0, 0.5) var tilt := 0.0

## Where the 2D world is drawn in 3D (null: [MDS25DSpace], straight and not stretched). Its bends
## turn the camera; its tilt is the camera's [member tilt] when orthographic.
var mapping: MDS25DMapping

## The view it copied last: {centre, zoom, rotation, height}, see [method MDS25DSpace.view_of].
var last_view := {}
## How far it is still from where it should be, after the play plane took another bend ([method ease_in]).
var _off := Transform3D.IDENTITY
var _ease_time := 0.0
var _ease_left := 0.0

func _ready() -> void:
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = 0.05

func _enter_tree() -> void:
	if not RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.connect(_on_pre_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)

func _process(delta: float) -> void:
	_ease_left = maxf(_ease_left - delta, 0.0)

## The play plane has another shape from now on (the room gone into bends another way): goes over to
## where that puts it in [param seconds], from [param from], where it saw the same place before.
func ease_in(from: Transform3D, seconds: float) -> void:
	_ease_left = 0.0
	sync()
	_off = transform.affine_inverse() * from
	_ease_time = maxf(seconds, 0.001)
	_ease_left = seconds
	sync()

func _on_pre_draw() -> void:
	if follow and is_inside_tree() and (follow_in_editor or not Engine.is_editor_hint()):
		sync()

## Places the camera on the 2D view of its viewport now.
func sync() -> void:
	var vp := get_viewport()
	if not vp:
		return
	sync_to(vp.canvas_transform, vp.get_visible_rect().size)

## Places the camera to see what [param canvas_xf] shows on a screen of [param screen] px.
func sync_to(canvas_xf: Transform2D, screen: Vector2) -> void:
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var v := MDS25DSpace.view_of(canvas_xf, screen)
	last_view = v
	var ppm := maxf(pixels_per_metre, 0.001)
	var height_m: float = v.height / ppm
	keep_aspect = Camera3D.KEEP_HEIGHT
	var ortho := projection == Camera3D.PROJECTION_ORTHOGONAL
	var map := mapping
	if map:
		map.ppm = ppm
		map.tilt = tilt if ortho else 0.0
	var at: Vector3 = map.to_world(v.centre) if map else MDS25DSpace.to_3d(v.centre, ppm)
	var b := Basis.IDENTITY
	if map and map.has_bends():
		b = Basis(Vector3.UP, map.heading_at((v.centre as Vector2).x))
	if ortho and tilt > 0.0:
		b = b * Basis(Vector3.RIGHT, -deg_to_rad(tilt))
	# The 2D view's rotation turns the picture; a Camera2D rotated by r shows the world turned by -r.
	b = b * Basis(Vector3.BACK, v.rotation)
	var dist: float
	if ortho:
		size = height_m
		dist = maxf(height_m, 10.0)
	else:
		fov = view_angle
		dist = MDS25DSpace.distance_for(height_m, view_angle)
	far = dist + maxf(200.0, height_m * 20.0)
	transform = Transform3D(b, at + b.z * dist)
	if _ease_left > 0.0:
		transform *= _off.interpolate_with(Transform3D.IDENTITY, smoothstep(0.0, 1.0, 1.0 - _ease_left / _ease_time))

## How far the camera stands from the play plane (m).
func get_distance() -> float:
	var map := mapping
	var c: Vector2 = last_view.get("centre", Vector2.ZERO)
	var at: Vector3 = map.to_world(c) if map else MDS25DSpace.to_3d(c, pixels_per_metre)
	return position.distance_to(at)
