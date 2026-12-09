extends "res://tests/test_case.gd"
## The dungeon generator's second stage: missions laid out on the paint grid (MDSDungeonLayout).
## Rooms never overlap each other, the box's edge or cells already taken; every passage of the
## mission gets a door (or a corridor of doors) between rooms that touch; the laid-out map still
## passes the mission's checks (no lock skipped by a corridor); seeds give the same layout.

## Missions laid out of each kind. Pass a number after "--" to change it.
const SEEDS := 200
## Fingerprints of seed 7 of each kind (see test_dungeon_mission.gd's GOLDEN).
const GOLDEN := {"dungeon": "24f06edc2256", "world": "c109e7ab21f2"}


func _run() -> void:
	_doors_where_rooms_touch()
	_avoids_taken()
	_deterministic()
	_golden()
	_many_seeds()


func _dungeon(seed_value: int) -> Dictionary:
	var m := MDSDungeonMission.new()
	m.seed_value = seed_value
	m.rooms = 20
	m.abilities = ["dash", "double_jump"]
	m.keys = 1
	return m.generate().mission


func _world(seed_value: int) -> Dictionary:
	var w := MDSWorldMission.new()
	w.seed_value = seed_value
	w.areas = [
		{"name": "Hollow Cavern", "biome": "cavern", "size": 12},
		{"name": "Mossy Overgrowth", "biome": "overgrown", "size": 14},
		{"name": "Drowned Grotto", "biome": "flooded", "size": 14},
	]
	w.abilities = ["dash", "wall_jump", "double_jump"]
	w.keys = 1
	return w.generate().mission


func _kinds() -> Dictionary:
	return {"dungeon": [_dungeon, Rect2i(0, 0, 40, 24)], "world": [_world, Rect2i(0, 0, 120, 80)]}


## What is wrong with layout [param res] of [param mission] in [param box] off [param taken].
func _problems(mission: Dictionary, res: Dictionary, box: Rect2i, taken: Dictionary = {}) -> PackedStringArray:
	var out: PackedStringArray = []
	var cells: Dictionary = {}
	for n: Dictionary in res.nodes:
		if not res.rooms.has(n.id):
			out.append("room %d has no place" % n.id)
			continue
		var r: Rect2i = res.rooms[n.id]
		if not box.encloses(r):
			out.append("room %d is outside the box" % n.id)
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				var c := Vector2i(x, y)
				if cells.has(c):
					out.append("rooms %d and %d overlap at %s" % [cells[c], n.id, c])
				if taken.has(c):
					out.append("room %d is on a taken cell %s" % [n.id, c])
				cells[c] = n.id
	for i in mission.edges.size():
		if (not res.edge_doors.has(i) or res.edge_doors[i].is_empty()) and not i in res.dropped:
			out.append("passage %d has no door" % i)
	for i: int in res.dropped:
		if not mission.edges[i].kind in ["loop", "shortcut", "area"]:
			out.append("passage %d (%s) was dropped" % [i, mission.edges[i].kind])
	for d: Dictionary in res.doors:
		var ra: Rect2i = res.rooms.get(d.a, Rect2i())
		var rb: Rect2i = res.rooms.get(d.b, Rect2i())
		if not ra.has_point(d.cell_a) or not rb.has_point(d.cell_b) or (d.cell_a - d.cell_b).length_squared() != 1:
			out.append("door %d-%d isn't between its rooms (%s %s)" % [d.a, d.b, d.cell_a, d.cell_b])
	return out


func _doors_where_rooms_touch() -> void:
	var mission := _dungeon(1)
	var res := MDSDungeonLayout.new().layout(mission, Rect2i(0, 0, 40, 24))
	var problems := _problems(mission, res, Rect2i(0, 0, 40, 24))
	check(res.ok and problems.is_empty(), "a dungeon is laid out with a door for every passage (%s)" % [problems])
	var report := MDSDungeonLocks.verify(MDSDungeonLayout.as_mission(mission, res))
	var lock_issues := Array(report.issues).filter(func(s: String) -> bool: return not s.contains("from a save"))
	check(lock_issues.is_empty(), "the laid-out map keeps the mission's locks (%s)" % [lock_issues])


func _avoids_taken() -> void:
	var taken: Dictionary = {}
	for x in range(14, 22):
		for y in range(0, 24):
			taken[Vector2i(x, y)] = true
	var box := Rect2i(0, 0, 60, 24)
	var mission := _dungeon(2)
	var res := MDSDungeonLayout.new().layout(mission, box, taken)
	var problems := _problems(mission, res, box, taken)
	check(res.ok and problems.is_empty(), "rooms keep off cells other rooms take (%s)" % [problems])


func _fingerprint(res: Dictionary) -> String:
	var rooms: Array = []
	for id in res.rooms:
		rooms.append([id, res.rooms[id]])
	rooms.sort()
	var doors: Array = []
	for d: Dictionary in res.doors:
		doors.append([d.a, d.b, d.cell_a, d.cell_b])
	return var_to_str([rooms, doors]).md5_text().substr(0, 12)


func _deterministic() -> void:
	for kind: String in _kinds():
		var make: Callable = _kinds()[kind][0]
		var box: Rect2i = _kinds()[kind][1]
		var mission: Dictionary = make.call(5)
		var a := MDSDungeonLayout.new().layout(mission, box)
		var b := MDSDungeonLayout.new().layout(mission, box)
		check(_fingerprint(a) == _fingerprint(b), "%s: the same mission and seed give the same layout" % kind)
		var other := MDSDungeonLayout.new()
		other.seed_value = 1
		check(_fingerprint(a) != _fingerprint(other.layout(mission, box)), "%s: another layout seed gives another layout" % kind)


func _golden() -> void:
	for kind: String in _kinds():
		var make: Callable = _kinds()[kind][0]
		var got := _fingerprint(MDSDungeonLayout.new().layout(make.call(7), _kinds()[kind][1]))
		if str(GOLDEN[kind]).is_empty():
			print("  golden %s: %s" % [kind, got])
		else:
			check(got == GOLDEN[kind], "%s: seed 7 still gives the pinned layout (%s, pinned %s)" % [kind, got, GOLDEN[kind]])


func _many_seeds() -> void:
	var n := SEEDS
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			n = int(a)
	for kind: String in _kinds():
		var make: Callable = _kinds()[kind][0]
		var box: Rect2i = _kinds()[kind][1]
		var t0 := Time.get_ticks_msec()
		var failed: Array = []
		var broken: Array = []
		var lock_broken: Array = []
		var far_saves := 0
		var corridors := 0
		var dropped := 0
		var astray := 0
		var rooms_seen := 0
		var attempts := 0
		for s in n:
			var mission: Dictionary = make.call(s)
			var res := MDSDungeonLayout.new().layout(mission, box)
			attempts += int(res.attempts)
			if not res.ok:
				failed.append("%d: unplaced %s, missing %s" % [s, res.unplaced, res.missing])
			var problems := _problems(mission, res, box)
			if res.ok and not problems.is_empty():
				broken.append("%d: %s" % [s, problems[0]])
			if res.ok:
				corridors += res.nodes.size() - mission.nodes.size()
				dropped += res.dropped.size()
				for room: Dictionary in mission.nodes:
					rooms_seen += 1
					var abox: Rect2i = res.area_boxes[int(room.area)]
					if not abox.has_point(res.rooms[room.id].get_center()):
						astray += 1
				var report := MDSDungeonLocks.verify(MDSDungeonLayout.as_mission(mission, res))
				for issue: String in report.issues:
					if issue.contains("from a save"):
						far_saves += 1
					else:
						lock_broken.append("%d: %s" % [s, issue])
		print("  %s: %d layouts in %d ms, %.2f attempts each, %d failed, %d loop passages dropped, %.2f corridor rooms each, %d with a save too far" % [kind, n, Time.get_ticks_msec() - t0, float(attempts) / n, failed.size(), dropped, float(corridors) / maxi(1, n - failed.size()), far_saves])
		print("    %.1f%% of rooms outside their area's share of the box" % (100.0 * astray / maxi(1, rooms_seen)))
		check(astray * 8 < rooms_seen, "%s: fewer than 1 room in 8 is outside its area's share of the box (%d of %d)" % [kind, astray, rooms_seen])
		check(dropped * 100 < n * 15, "%s: a loop passage is dropped in fewer than 15%% of layouts (%d in %d)" % [kind, dropped, n])
		check(failed.size() * 100 < n, "%s: fewer than 1%% of layouts fail (%d of %d%s)" % [kind, failed.size(), n, (", first " + str(failed[0])) if not failed.is_empty() else ""])
		check(broken.is_empty(), "%s: a layout that says ok has no overlap and a door for every passage (%s)" % [kind, broken.slice(0, 3)])
		check(lock_broken.is_empty(), "%s: laid-out maps keep the mission's locks and stay finishable (%s)" % [kind, lock_broken.slice(0, 3)])
