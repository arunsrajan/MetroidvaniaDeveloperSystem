@tool
class_name MDS25DSpace
extends RefCounted
## How MDS's 2D world (pixels, y down) maps onto the 3D world of MDS 2.5D (metres, y up).
## The play plane is z = 0: a 2D point (x, y) is drawn at (x / ppm, -y / ppm, 0) in 3D, so a body
## that walks on the 2D floor walks on the front of the 3D floor. Positive z is toward the camera,
## negative z is behind the play plane (walls, background).

## Pixels in one metre unless a view sets its own ([member MDS25DView.pixels_per_metre]).
const DEFAULT_PPM := 64.0

## The 3D point a 2D point is drawn at, [param depth] metres in front of (+) or behind (-) the play plane.
static func to_3d(p: Vector2, ppm := DEFAULT_PPM, depth := 0.0) -> Vector3:
	return Vector3(p.x / ppm, -p.y / ppm, depth)

## The 2D point (px) that a 3D point lies over on the play plane (its depth is dropped).
static func to_2d(p: Vector3, ppm := DEFAULT_PPM) -> Vector2:
	return Vector2(p.x * ppm, -p.y * ppm)

## A 2D length (px) in metres.
static func metres(px: float, ppm := DEFAULT_PPM) -> float:
	return px / ppm

## Where a 2D view looks: the centre (px), the zoom and the rotation drawn by [param canvas_xf]
## (a viewport's canvas transform) on a screen of [param size] px.
## Returns {centre: Vector2, zoom: float, rotation: float, height: float (px of world on screen, top to bottom)}.
static func view_of(canvas_xf: Transform2D, size: Vector2) -> Dictionary:
	var inv := canvas_xf.affine_inverse()
	var zoom := canvas_xf.get_scale().y
	if zoom <= 0.0:
		zoom = 1.0
	return {
		"centre": inv * (size * 0.5),
		"zoom": zoom,
		"rotation": canvas_xf.get_rotation(),
		"height": size.y / zoom,
	}

## How far a perspective camera with a vertical field of view of [param fov] degrees stands from the
## play plane to see [param height_m] metres of it from top to bottom.
static func distance_for(height_m: float, fov: float) -> float:
	return (height_m * 0.5) / tan(deg_to_rad(clampf(fov, 1.0, 170.0)) * 0.5)
