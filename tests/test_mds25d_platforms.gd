extends "res://tests/test_case.gd"
## Platforms in MDS 2.5D: one that stays is built into the room's stone; one that moves, crumbles or comes and goes
## is not (its ledge would stay behind), and has an [MDS25DObject] that travels, shakes and vanishes with it.

func _run() -> void:
	_in_the_stone()
	await _looks()

func _add(p: MDSPlatform, to: Node, at: Vector2) -> MDSPlatform:
	p.size = Vector2(128, 16)
	p.position = at
	to.add_child(p)
	return p

func _in_the_stone() -> void:
	var room := Node2D.new()
	add_child(room)
	var still := _add(MDSPlatform.new(), room, Vector2(100, 100))
	for p: MDSPlatform in [MDSMovingPlatform.new(), MDSCrumblingPlatform.new(), MDSTimedPlatform.new()]:
		_add(p, room, Vector2(400, 100))
		check(MDS25DObject.kind_of(p) == "platform", "%s is an object of its own" % p.platform_kind())
	check(MDS25DObject.kind_of(still).is_empty(), "one that stays is not")
	var built := MDS25DRoomBuilder.collect(room, MDS25DRoomStyle.new())
	check(built.size() == 1 and built[0].node == still, "only the one that stays is built into the room (%d)" % built.size())
	var clip := MDS25DClipBodies.new()
	var ridden := MDSMovingPlatform.new()
	clip.add_child(ridden)
	check(MDS25DObject.kind_of(ridden).is_empty(), "one that the room's own animation moves is drawn by the room")
	clip.free()
	room.free()

func _look_of(p: MDSPlatform) -> MDS25DObject:
	var o := MDS25DObject.new()
	p.add_child(o)
	o.sync(0.0)
	return o

func _looks() -> void:
	var m := MDSMovingPlatform.new()
	m.points = PackedVector2Array([Vector2.ZERO, Vector2(400, 0)])
	m.speed = 400.0
	m.wait = 0.0
	_add(m, self, Vector2(64, 64))
	var o := _look_of(m)
	check(o.instance != null and o.moving != null and m.self_modulate.a == 0.0, "a moving platform is shown in 3D, and not in 2D")
	var from := o.instance.position
	for i in 20:
		await get_tree().physics_frame
	o.sync(0.0)
	check(o.instance.position.x > from.x + 0.2, "it travels (%.2f m)" % (o.instance.position.x - from.x))
	check_near(o.instance.position.x, m.global_position.x / MDS25DSpace.DEFAULT_PPM, 0.001, "and is where the platform is")
	var c := _add(MDSCrumblingPlatform.new(), self, Vector2(400, 64)) as MDSCrumblingPlatform
	o = _look_of(c)
	c.shake = Vector2(2, 0)
	o.sync(0.0)
	check(o.moving.visible and o.moving.position.x > 0.0, "a crumbling one shakes")
	c.crumble()
	o.sync(0.0)
	check(not o.moving.visible, "is gone once it has broken")
	c.restore()
	o.sync(0.0)
	check(o.moving.visible, "and back once it is whole")
	var t := _add(MDSTimedPlatform.new(), self, Vector2(700, 64))
	o = _look_of(t)
	t.set_solid(false)
	o.sync(0.0)
	check(not o.moving.visible and o.instance.visible, "a timed one that is away leaves only the marks of where it will be")
	var other := Node2D.new()
	add_child(other)
	o = MDS25DObject.new()
	o.kind = "platform"
	other.add_child(o)
	o.sync(0.0)
	check(o.instance != null, "the kind can be given to something that is no platform")
	for n: Node in [m, c, t, other]:
		n.queue_free()
	await get_tree().process_frame
