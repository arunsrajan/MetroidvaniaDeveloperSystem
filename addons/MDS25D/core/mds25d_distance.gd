class_name MDS25DDistance
extends Node3D
## The far distance behind the rooms: the 3D scene an [MDS25DAtmosphere] names as its
## [member MDS25DAtmosphere.backdrop] (hills, a skyline, a sleeping giant), made once for a whole
## area. It goes along with the camera by [member MDS25DAtmosphere.backdrop_follow], so it moves
## slower than the rooms do however large the area is, and one fades into the next as the atmosphere
## changes. [MDS25DView] keeps one. Its clips play, looping, and follow the view's animations.

## Scenes shown now: PackedScene -> {node, anchor, follow, share}.
var shown := {}

## Shows the backdrop of [param to], [param t] of the way from that of [param from] (either may be
## null, or have none).
func use(from: MDS25DAtmosphere, to: MDS25DAtmosphere, t: float) -> void:
	var want := {}
	if from and from.backdrop and t < 1.0:
		want[from.backdrop] = [from, 1.0 - t]
	if to and to.backdrop:
		want[to.backdrop] = [to, t if not want.has(to.backdrop) else 1.0]
	for s: PackedScene in shown.keys():
		if not want.has(s):
			(shown[s].node as Node).queue_free()
			shown.erase(s)
	for s: PackedScene in want:
		var look := want[s][0] as MDS25DAtmosphere
		if not shown.has(s):
			var n := s.instantiate() as Node3D
			if not n:
				continue
			add_child(n)
			for g in n.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for ap in n.find_children("*", "AnimationPlayer", true, false):
				_play(ap as AnimationPlayer)
			shown[s] = {"node": n, "share": -1.0}
		var one: Dictionary = shown[s]
		one.anchor = look.backdrop_anchor
		one.follow = look.backdrop_follow
		var share := clampf(float(want[s][1]), 0.0, 1.0)
		if not is_equal_approx(share, one.share):
			one.share = share
			for g in (one.node as Node).find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).transparency = 1.0 - share

## Goes along with the camera, which looks at [param at] (metres in the 3D world).
func follow(at: Vector3) -> void:
	for s: PackedScene in shown:
		var one: Dictionary = shown[s]
		(one.node as Node3D).position = place_of(one.anchor, one.follow, at)

## Where a backdrop made to stand at [param anchor] (metres, down is +) is while the camera looks at
## [param at].
static func place_of(anchor: Vector2, by: Vector2, at: Vector3) -> Vector3:
	return Vector3(lerpf(anchor.x, at.x, by.x), lerpf(-anchor.y, at.y, by.y), 0.0)

func _play(ap: AnimationPlayer) -> void:
	for a in ap.get_animation_list():
		if a != &"RESET":
			ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var names := Array(ap.get_animation_list()).filter(func(a: StringName) -> bool: return a != &"RESET")
	# One player for each clip, so all of them play at once.
	for i in names.size():
		var p := ap
		if i > 0:
			p = AnimationPlayer.new()
			ap.get_parent().add_child(p)
			p.root_node = p.get_path_to(ap.get_node(ap.root_node))
			var lib := AnimationLibrary.new()
			lib.add_animation(names[i], ap.get_animation(names[i]))
			p.add_animation_library(&"", lib)
		p.play(names[i])
