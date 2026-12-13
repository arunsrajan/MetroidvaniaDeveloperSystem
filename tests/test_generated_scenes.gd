extends "res://tests/test_case.gd"
## Generated dungeons made playable (MDSGeneratedScenes): every room of a generated area gets a
## scene with a cave and the objects its place in the plan calls for (benches in save rooms,
## pickups for abilities and keys, levers, a boss arena with its boss, barriers on locked doors),
## standing on floors the player reaches, then passes the room check. Building again replaces
## what it placed; the same seed makes the same rooms.

const DIR := TMP + "/generated_scenes"

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var world := MDSWorld.new()
	var gen := MDSDungeonGenerator.new()
	gen.profile = MDSStyleProfile.flowing()
	gen.seed_value = 3
	var report := gen.generate(world, "The Spirit Grove")
	var ids: Array[String] = []
	ids.assign(report.rooms)
	check(report.ok and ids.size() >= 8, "a generated area to build (%d rooms)" % ids.size())
	var path_for := func(id: String) -> String: return DIR + "/" + id.to_snake_case() + ".tscn"
	var boss_id: String = report.room_of["boss"] if report.room_of.has("boss") else ""
	var hub_fills := MDSGeneratedScenes.room_fills(world, report.room_of["start"], {"paths": true})
	check(hub_fills.paths == true and hub_fills.cave.style == gen.profile.interior_hub, "a room is painted in the cave style of its place in the plan (%s)" % [hub_fills])
	check(boss_id.is_empty() or MDSGeneratedScenes.room_fills(world, boss_id).cave.style == gen.profile.interior_boss, "the boss room in the boss interior")
	var t := Time.get_ticks_msec()
	var built := MDSGeneratedScenes.build(world, ids, path_for, {"paths": true}, null, 3, self)
	check(built.failed.is_empty() and built.generated.size() == ids.size() and built.made.size() == ids.size(), "every room gets a painted scene (%s) in %d ms" % [built.failed, Time.get_ticks_msec() - t])
	var counts := {}
	var wanted := {}
	var missing: Array = []
	var scanner := MDSSceneScanner.new()
	var grants_match := true
	for id in ids:
		for want: Dictionary in MDSGeneratedScenes.objects_for(world, id):
			wanted[want.kind] = int(wanted.get(want.kind, 0)) + 1
		wanted["barrier"] = int(wanted.get("barrier", 0)) + MDSGeneratedScenes.barriers_for(world, id).size()
		for p: Dictionary in built.placed.get(id, []):
			counts[p.kind] = int(counts.get(p.kind, 0)) + 1
		var path := world.get_scene_path(id)
		load_fresh(path)
		var meta := scanner.analyze_scene_any(path)
		var room_grants: Array = world.get_room_value(id, "grants", [])
		var found: Array = Array(meta.get("grants", PackedStringArray()))
		for g in room_grants:
			if not found.has(g):
				grants_match = false
				missing.append("%s: %s" % [id, g])
	check(not wanted.is_empty() and counts == wanted, "each room has the objects its place calls for (%s, wanted %s)" % [counts, wanted])
	check(wanted.get("bench", 0) >= 2 and wanted.get("boss", 0) == 1 and wanted.get("ability", 0) >= 1 and wanted.get("barrier", 0) >= 2, "benches, a boss, abilities and locked doors among them")
	check(grants_match, "the scenes grant what the map says each room grants (%s)" % [missing])
	# The objects add no problems: a room the check finds fault with has the same faults with its
	# objects taken out (its cave's own), and the report lists them as Issues would.
	var added: Array = []
	var cave_only := 0
	for id in built.issues:
		var with_objects: Array = built.issues[id].map(func(i: Dictionary) -> String: return i.message)
		var dp := MDSRoomPainter.open(world.get_scene_path(id))
		MDSGeneratedScenes._remove_placed(dp.root)
		dp.dirty = true
		dp.save()
		dp.free_instance()
		var bare: Array = MDSGeneratedScenes.check_room(world, id, self).map(func(i: Dictionary) -> String: return i.message)
		cave_only += bare.size()
		for m in with_objects:
			if not bare.has(m):
				added.append(m)
		MDSGeneratedScenes.place_objects(world, id, null, self)
	check(added.is_empty(), "placing the objects makes no room fail the room check (%s; %d issue(s) of the caves themselves are reported)" % [added.slice(0, 6), cave_only])
	# The check is the game player's (its jump from the movement config), routes included: from
	# every door to every other, and back out from every floor the player drops onto.
	var stuck := 0
	for id in built.issues:
		stuck += built.issues[id].filter(func(i: Dictionary) -> bool: return i.kind in ["route", "pit", "unreachable"]).size()
	print("  %d of %d rooms with issues, %d of them about getting through; margins %s" % [built.issues.size(), ids.size(), stuck, built.margins])
	check(built.issues.size() * 4 <= ids.size(), "at least three rooms in four pass the room check, routes and all (%d of %d have issues: %s)" % [built.issues.size(), ids.size(), built.issues.keys()])
	check(built.issues.values().all(func(list: Array) -> bool: return list.all(func(i: Dictionary) -> bool: return i.kind in ["route", "pit"])), "and what's left is only a way through or out missing, no blocked doorway or exit out of reach")
	# The boss room.
	var boss_room: String = ids.filter(func(id: String) -> bool: return world.get_room_value(id, "type", "") == "boss")[0]
	var boss_scene := (load_fresh(world.get_scene_path(boss_room)) as PackedScene).instantiate()
	var arena := _find(boss_scene, func(n: Node) -> bool: return n is MDSBossArena) as MDSBossArena
	check(arena and arena.boss and arena.boss.get_parent() == arena and not arena.boss.boss_name.is_empty(), "the boss room's arena holds its boss (%s)" % [arena.boss.boss_name if arena and arena.boss else "none"])
	boss_scene.free()
	# A locked door.
	var locked := ""
	var locked_gate := ""
	for id in ids:
		var b := MDSGeneratedScenes.barriers_for(world, id)
		if not b.is_empty():
			locked = id
			locked_gate = b[0].gate
			break
	var locked_scene := (load_fresh(world.get_scene_path(locked)) as PackedScene).instantiate()
	var barrier := _find(locked_scene, func(n: Node) -> bool: return n is MDSGateBarrier and n.get_parent() is MDSGate and n.get_parent().get_gate_name() == locked_gate) as MDSGateBarrier
	check(barrier and barrier.get_child_count() == 1 and barrier.get_child(0) is CollisionShape2D, "a locked door's barrier stands under its gate, with a collision shape")
	locked_scene.free()
	# Keys are key items.
	var key_room := ""
	for id in ids:
		if MDSGeneratedScenes.objects_for(world, id).any(func(w: Dictionary) -> bool: return w.kind == "key"):
			key_room = id
	if not key_room.is_empty():
		var key_scene := (load_fresh(world.get_scene_path(key_room)) as PackedScene).instantiate()
		var key := _find(key_scene, func(n: Node) -> bool: return n is MDSPickup) as MDSPickup
		check(key and key.item.category == MDSItemData.Category.KEY and key.get_grant().begins_with("item:"), "a key is a key item")
		key_scene.free()
	# Again: replaced, not added.
	var first: Dictionary = built.placed.duplicate(true)
	var again := MDSGeneratedScenes.build(world, ids, path_for, {"paths": true}, null, 3, self)
	var same := true
	for id in ids:
		var a: Array = first.get(id, [])
		var b: Array = again.placed.get(id, [])
		if a.size() != b.size():
			same = false
			continue
		for i in a.size():
			if a[i].kind != b[i].kind or not (a[i].pos as Vector2).is_equal_approx(b[i].pos):
				same = false
	check(same, "building again replaces its objects in the same places")
	var dupes := 0
	for id in ids:
		var scene := (load_fresh(world.get_scene_path(id)) as PackedScene).instantiate()
		var n := _count(scene, func(x: Node) -> bool: return x.has_meta(MDSGeneratedScenes.META))
		if n != (first.get(id, []) as Array).size():
			dupes += 1
		scene.free()
	check(dupes == 0, "with no copies left behind (%d rooms differ)" % dupes)
	# Objects placed by hand stay.
	var hand_room := ids[0]
	var hp := MDSRoomPainter.open(world.get_scene_path(hand_room))
	var sign := Node2D.new()
	sign.name = "MySign"
	hp.root.add_child(sign)
	sign.owner = hp.root
	hp.dirty = true
	hp.save()
	hp.free_instance()
	MDSGeneratedScenes.place_objects(world, hand_room, null, self)
	var kept := (load_fresh(world.get_scene_path(hand_room)) as PackedScene).instantiate()
	check(kept.get_node_or_null("MySign") != null, "objects placed by hand are kept")
	kept.free()
	_cleanup(DIR)

func _find(node: Node, test: Callable) -> Node:
	if test.call(node):
		return node
	for c in node.get_children():
		var f := _find(c, test)
		if f:
			return f
	return null

func _count(node: Node, test: Callable) -> int:
	var n := 1 if test.call(node) else 0
	for c in node.get_children():
		n += _count(c, test)
	return n

func _cleanup(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "/" + f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
