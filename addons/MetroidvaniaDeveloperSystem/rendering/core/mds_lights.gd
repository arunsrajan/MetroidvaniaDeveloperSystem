class_name MDSLights
extends RefCounted
## The [MDSLight]s of a scene: what the [MDSPipeline] sends to its [MDSLightPass] each frame, and
## how lit a point is for gameplay ([method light_at]), worked out on the CPU so it works with
## any renderer.

## Floats per light sent to the GPU: position (screen px), radius (px), energy, color, falloff,
## shadows (1/0), 3 unused.
const STRIDE := 12
## The most lights sent (those nearest the screen's middle win); see [method cap_at].
const MAX := 256

## The most lights sent at [param quality]: 64 at Low, 128 at Medium, 256 at High and Ultra.
static func cap_at(quality: int) -> int:
	match quality:
		MDSPipelineAsset.Quality.LOW:
			return 64
		MDSPipelineAsset.Quality.MEDIUM:
			return 128
	return MAX

## The time lights flicker by: the running pipeline's (fixed in tests), else the clock.
static func time_of(tree: SceneTree) -> float:
	var p := MDSPipeline.get_active(tree) if tree else null
	if p and p.fixed_time >= 0.0:
		return p.fixed_time
	return Time.get_ticks_msec() / 1000.0

## How much light reaches [param world_point]: the sum of every visible light's share there (0
## none; 1 about full brightness). Not counting ambient light, shadows or light shapes.
static func light_at(tree: SceneTree, world_point: Vector2, time := -1.0) -> float:
	if tree == null:
		return 0.0
	if time < 0.0:
		time = time_of(tree)
	var sum := 0.0
	for n in tree.get_nodes_in_group(MDSLight.GROUP):
		var l := n as MDSLight
		if l and l.counts_for_gameplay and l.is_visible_in_tree():
			sum += l.light_at(world_point, time)
	return sum

## The lights for the GPU: [param canvas] is the canvas transform (world -> screen), [param screen]
## the screen size. Lights off the screen are left out; with more than [param most] (at most
## [constant MAX]), the nearest the middle. Returns {"data": PackedFloat32Array, "count": int,
## "shadowed": int}.
static func collect(tree: SceneTree, canvas: Transform2D, screen: Vector2, time: float, most := MAX) -> Dictionary:
	most = clampi(most, 0, MAX)
	var found: Array = []
	var zoom := canvas.get_scale().x
	var middle := screen / 2.0
	for n in tree.get_nodes_in_group(MDSLight.GROUP):
		var l := n as MDSLight
		if l == null or not l.is_visible_in_tree() or l.energy <= 0.0:
			continue
		var s := l.global_transform.get_scale().abs()
		var r := l.radius * maxf(s.x, s.y) * zoom
		var at := canvas * l.global_position
		if at.x < -r or at.y < -r or at.x > screen.x + r or at.y > screen.y + r:
			continue
		found.append([at.distance_squared_to(middle), l, at, r])
	if found.size() > most:
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		found.resize(most)
	var data := PackedFloat32Array()
	var shadowed := 0
	for f: Array in found:
		var l: MDSLight = f[1]
		var at: Vector2 = f[2]
		data.append_array([at.x, at.y, f[3], l.energy_at(time), l.color.r, l.color.g, l.color.b, l.falloff,
			1.0 if l.shadows else 0.0, 0.0, 0.0, 0.0])
		if l.shadows:
			shadowed += 1
	return {"data": data, "count": found.size(), "shadowed": shadowed}
