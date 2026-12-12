extends Node2D
## A small, still scene for the GPU tests (320 x 180): a sky, far hills on a depth layer, trees,
## the ground, glowing orbs, a light-shaft source, a bent strip of air and an outlined figure.
## Nothing moves and nothing reads the clock, so every frame is the same.

const SIZE := Vector2(320, 180)

var sky: Polygon2D
var far: MDSDepthLayer
var orbs: Array[Node2D] = []
var figure: Node2D
var ray_source: MDSGodRaySource
var camera: Camera2D

func _ready() -> void:
	# The sky: the farthest depth layer, without fog (so it looks the same with or without bands).
	var sky_layer := MDSDepthLayer.new()
	sky_layer.name = "Sky"
	sky_layer.depth = 1.0
	sky_layer.max_fog = 0.0
	sky_layer.desaturate = 0.0
	sky_layer.use_look_fog = false
	add_child(sky_layer)
	sky = _poly([Vector2(-200, -100), Vector2(SIZE.x + 200, -100), Vector2(SIZE.x + 200, 130), Vector2(-200, 130)],
		[Color(0.10, 0.14, 0.32), Color(0.10, 0.14, 0.32), Color(0.45, 0.55, 0.75), Color(0.45, 0.55, 0.75)])
	sky_layer.add_child(sky)
	far = MDSDepthLayer.new()
	far.name = "Far"
	far.depth = 0.7
	far.use_look_fog = false
	add_child(far)
	var hills := PackedVector2Array([Vector2(-200, 140)])
	for i in 13:
		hills.append(Vector2(-200 + i * 60, 95 + (i % 3) * 12 - (i % 2) * 18))
	hills.append(Vector2(560, 140))
	far.add_child(_poly(hills, [], Color(0.25, 0.45, 0.35)))
	for x in [40.0, 120.0, 210.0, 285.0]:
		var trunk := _poly(_rect(Vector2(x - 3, 90), Vector2(6, 50)), [], Color(0.12, 0.08, 0.06))
		add_child(trunk)
		add_child(_poly(_circle(Vector2(x, 85), 22.0, 16), [], Color(0.10, 0.35, 0.18)))
	add_child(_poly(_rect(Vector2(-200, 140), Vector2(SIZE.x + 400, 60)), [], Color(0.08, 0.10, 0.07)))
	for p in [Vector2(70, 60), Vector2(165, 110), Vector2(250, 50)]:
		var holder := Node2D.new()
		add_child(holder)
		var orb := _poly(_circle(p, 5.0, 12), [], Color(3.0, 3.2, 3.6))
		holder.add_child(orb)
		MDSRenderLayers.mark_emissive(orb)
		orbs.append(orb)
	# A strip of bent air (a constant direction map: +x).
	var bend := Node2D.new()
	add_child(bend)
	var strip := _poly(_rect(Vector2(180, 120), Vector2(60, 20)), [], Color(0.85, 0.5, 0.5, 1.0))
	bend.add_child(strip)
	MDSRenderLayers.mark_distortion(strip)
	figure = Node2D.new()
	figure.name = "Figure"
	add_child(figure)
	var body := _poly(_rect(Vector2(95, 118), Vector2(10, 22)), [], Color(0.80, 0.78, 0.95))
	figure.add_child(body)
	MDSRenderLayers.mark_outline(body)
	ray_source = MDSGodRaySource.new()
	ray_source.position = Vector2(250, 30)
	add_child(ray_source)
	camera = Camera2D.new()
	camera.position = SIZE / 2.0
	add_child(camera)
	camera.make_current()

## Adds a foreground depth layer (bushes in front of the gameplay, depth -0.3).
func add_near() -> MDSDepthLayer:
	var near := MDSDepthLayer.new()
	near.name = "Near"
	near.depth = -0.3
	near.use_look_fog = false
	add_child(near)
	near.add_child(_poly(_circle(Vector2(20, 175), 45.0, 20), [], Color(0.05, 0.22, 0.10)))
	near.add_child(_poly(_circle(Vector2(300, 180), 38.0, 20), [], Color(0.08, 0.25, 0.12)))
	return near

static func _poly(points: PackedVector2Array, colors: Array, color := Color.WHITE) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	if not colors.is_empty():
		p.vertex_colors = PackedColorArray(colors)
	return p

static func _rect(at: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([at, at + Vector2(size.x, 0), at + size, at + Vector2(0, size.y)])

static func _circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out
