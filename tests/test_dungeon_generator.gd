extends "res://tests/test_case.gd"
## The dungeon generator's third stage: a laid-out mission committed to a world
## (MDSDungeonGenerator). The world validates with no errors and no stray gates; the panel's
## analysis reaches the goal and finds no room locked away; gates carry the passages' locks and
## one-ways; one undo takes it all back; generating again keeps the rooms a designer has taken
## over, byte for byte, and replaces the rest.

## Dungeons and worlds generated of each kind. Pass a number after "--" to change it.
const SEEDS := 30


func _run() -> void:
	_dungeon()
	_gates_carry_locks()
	_one_undo()
	_world()
	_reroll_keeps_owned()
	_deterministic()
	_many_seeds()


func _new_world() -> MDSWorld:
	var w := MDSWorld.new()
	w.data.name = "Test"
	return w


func _dungeon_gen(seed_value: int) -> MDSDungeonGenerator:
	var g := MDSDungeonGenerator.new()
	g.seed_value = seed_value
	g.rooms = 20
	g.abilities = ["dash", "double_jump"]
	g.keys = 1
	return g


func _world_gen(seed_value: int) -> MDSDungeonGenerator:
	var g := MDSDungeonGenerator.new()
	g.seed_value = seed_value
	g.areas = [{"biome": "cavern", "size": 12}, {"biome": "overgrown", "size": 14}, {"name": "Drowned Grotto", "biome": "flooded", "size": 14}]
	g.abilities = ["dash", "wall_jump", "double_jump"]
	g.keys = 1
	return g


## What is wrong with [param world] as the panel sees it: validator errors and warnings about
## gates, rooms the analysis can't reach or finds locked, and [param goal] not reached.
func _problems(world: MDSWorld, goal: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var graph := MDSGraph.from_world(world, {})
	var a := MDSAnalysis.new(graph, world, {}).run()
	for i: Dictionary in MDSWorldValidator.run(world, a, {}):
		var severity := int(i.get("severity", 0))
		var message := str(i.get("message", ""))
		if message.contains("has no scene yet"):
			continue
		if severity == MDSValidator.Severity.ERROR or str(i.get("category", "")) == MDSWorldValidator.CATEGORY_GATES:
			out.append(message)
	if not a.disconnected.is_empty():
		out.append("not connected: %s" % [a.disconnected])
	if not a.locked.is_empty():
		out.append("locked: %s" % [a.locked])
	if not a.sphere_of.has(goal):
		out.append("the goal %s isn't reached" % goal)
	return out


func _dungeon() -> void:
	var world := _new_world()
	var r := _dungeon_gen(1).generate(world, Rect2i(0, 0, 40, 24), 0, "The Sunken Keep")
	check(r.ok, "a dungeon is generated (%s)" % [r.issues])
	if not r.ok:
		return
	check(world.has_area("The Sunken Keep"), "its area is made")
	check(world.get_start_room() == r.entrance, "its entrance is the start room of an empty world")
	var all_marked := true
	for id: String in r.rooms.values():
		if world.get_room_area(id) != "The Sunken Keep" or world.get_room_value(id, "status", "") != "blockout" or not world.get_room_value(id, "generated", null) is Dictionary:
			all_marked = false
	check(all_marked, "every room is in the area, a blockout and marked as generated")
	check(world.get_room_ids().size() == r.rooms.size(), "the world has exactly the rooms made (%d, %d)" % [world.get_room_ids().size(), r.rooms.size()])
	check(world.get_room_value(r.goal, "type", "") == "transition", "the goal is a transition room")
	var bosses := world.get_room_ids().filter(func(id: String) -> bool: return world.get_room_value(id, "type", "") == "boss")
	check(bosses.size() == 1 and world.get_room_value(bosses[0], "boss", "") == "Boss", "one boss room, with its boss")
	check(world.get_areas()["The Sunken Keep"].get("dungeon", {}).get("seed", -1) == 1, "the area keeps how it was made")
	var problems := _problems(world, r.goal)
	check(problems.is_empty(), "the world validates and its goal is reached (%s)" % [problems])


func _gates_carry_locks() -> void:
	var world := _new_world()
	var r := _dungeon_gen(3).generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	if not r.ok:
		check(false, "seed 3 generates (%s)" % [r.issues])
		return
	var locked_gates := 0
	var landings := 0
	var one_way_sources := 0
	for id in world.get_room_ids():
		for gate_name: String in world.get_gates(id):
			var gate := world.get_gate(id, gate_name)
			if not gate.get("requires", []).is_empty():
				locked_gates += 1
			if gate.get("one_way", false):
				if str(gate.get("to", "")).is_empty():
					landings += 1
				else:
					one_way_sources += 1
	var mission: Dictionary = world.get_areas()["Keep"].dungeon.mission
	var locked_edges := 0
	var one_ways := 0
	for e: Dictionary in mission.edges:
		if not e.requires.is_empty():
			locked_edges += 1
		if e.one_way:
			one_ways += 1
	check(locked_gates >= locked_edges and locked_edges > 0, "each locked passage has a gate that needs its lock (%d gates, %d passages)" % [locked_gates, locked_edges])
	check(landings == one_way_sources and one_way_sources >= one_ways, "each one-way passage is a one-way gate and a landing that leads nowhere (%d, %d, %d passages)" % [one_way_sources, landings, one_ways])
	var keys := 0
	for id in world.get_room_ids():
		for grant in world.get_room_grants(id):
			if grant.begins_with("item:key"):
				keys += 1
	check(keys == 1, "the key is granted by one room (%d)" % keys)


func _one_undo() -> void:
	var world := _new_world()
	world.add_area("Elsewhere")
	world.add_room("Hall_01", Rect2(0, 0, 288, 162), 0, "Elsewhere")
	world.set_start_room("Hall_01")
	var before := JSON.stringify(world.data, "", true)
	var r := _dungeon_gen(4).generate(world, Rect2i(4, 0, 40, 24), 0, "Keep")
	check(r.ok and world.get_room_ids().size() > 1, "a dungeon is made next to a room")
	check(world.get_start_room() == "Hall_01", "the world's own start room stays")
	var overlap := false
	var hall := world.get_room_cells("Hall_01")
	for id: String in r.rooms.values():
		for c in world.get_room_cells(id):
			if hall.has(c):
				overlap = true
	check(not overlap, "no generated room covers the room that was there")
	world.undo()
	check(JSON.stringify(world.data, "", true) == before, "one undo takes the whole dungeon back")


func _world() -> void:
	var world := _new_world()
	var g := _world_gen(2)
	var r := g.generate_world(world, Rect2i(0, 0, 120, 80))
	check(r.ok, "a world of three areas is generated (%s)" % [r.issues])
	if not r.ok:
		return
	check(r.areas.size() == 3 and r.areas[2] == "Drowned Grotto" and not str(r.areas[0]).is_empty() and r.areas[0] != r.areas[1], "areas keep the names given and get new ones (%s)" % [r.areas])
	var counts := {}
	for id in world.get_room_ids():
		counts[world.get_room_area(id)] = int(counts.get(world.get_room_area(id), 0)) + 1
	check(counts.size() == 3, "rooms are in all three areas (%s)" % [counts])
	# Each area after the first is entered through a locked door from the one before.
	var entered := {}
	for id in world.get_room_ids():
		for gate_name: String in world.get_gates(id):
			var gate := world.get_gate(id, gate_name)
			var to := str(gate.get("to", ""))
			if not to.is_empty() and world.get_room_area(to) != world.get_room_area(id) and not gate.get("requires", []).is_empty():
				entered[world.get_room_area(to)] = true
	check(entered.has(r.areas[1]) and entered.has(r.areas[2]), "the later areas are entered through locked doors (%s)" % [entered.keys()])
	var problems := _problems(world, r.goal)
	check(problems.is_empty(), "the world validates and its goal is reached (%s)" % [problems])


func _reroll_keeps_owned() -> void:
	var world := _new_world()
	var first := _dungeon_gen(5).generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	if not first.ok:
		check(false, "seed 5 generates (%s)" % [first.issues])
		return
	var made: Array = first.rooms.values()
	var claimed: String = made[2]
	var edited: String = made[5]
	var untouched: String = made[7]
	world.set_room_value(claimed, "status", "art_pass")
	world.set_room_value(edited, "notes", "Moved the spikes up")
	check(MDSDungeonGenerator.is_owned(world, claimed) and MDSDungeonGenerator.is_owned(world, edited) and not MDSDungeonGenerator.is_owned(world, untouched), "a claimed room and an edited room are the designer's; an untouched one isn't")
	var keep := {}
	for id in [claimed, edited]:
		var room: Dictionary = world.data.rooms[id].duplicate(true)
		room.erase("gates")
		keep[id] = JSON.stringify(room, "", true)

	var again := _dungeon_gen(6).generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	check(again.ok, "the dungeon is generated again over it (%s)" % [again.issues])
	check(claimed in again.skipped and edited in again.skipped and not untouched in again.skipped, "the designer's rooms are skipped (%s)" % [again.skipped])
	var same := true
	for id: String in keep:
		var room: Dictionary = world.data.rooms.get(id, {}).duplicate(true)
		room.erase("gates")
		if JSON.stringify(room, "", true) != keep[id]:
			same = false
	check(same, "the designer's rooms are byte for byte as they were, gates aside")
	var old_left := made.filter(func(id: String) -> bool: return world.has_room(id) and not id in again.skipped and not id in again.rooms.values())
	check(old_left.is_empty(), "the other rooms made before are gone (%s)" % [old_left])
	var cells := {}
	var overlap := false
	for id in world.get_room_ids():
		for c in world.get_room_cells(id):
			if cells.has(c):
				overlap = true
			cells[c] = true
	check(not overlap, "the new rooms are laid out around the kept ones")

	var forced := _dungeon_gen(7)
	forced.force = [claimed]
	var third := forced.generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
	check(third.ok and claimed in third.removed and edited in third.skipped, "force replaces a room the designer has (%s, %s)" % [third.removed.has(claimed), third.skipped])


func _deterministic() -> void:
	var a := _new_world()
	var b := _new_world()
	_world_gen(9).generate_world(a, Rect2i(0, 0, 120, 80))
	_world_gen(9).generate_world(b, Rect2i(0, 0, 120, 80))
	check(JSON.stringify(a.data, "", true) == JSON.stringify(b.data, "", true), "the same seed makes the same world")


func _many_seeds() -> void:
	var n := SEEDS
	for arg in OS.get_cmdline_user_args():
		if arg.is_valid_int():
			n = int(arg)
	for kind in ["dungeon", "world"]:
		var t0 := Time.get_ticks_msec()
		var failed: Array = []
		var broken: Array = []
		for s in n:
			var world := _new_world()
			var r: Dictionary
			if kind == "dungeon":
				r = _dungeon_gen(s).generate(world, Rect2i(0, 0, 40, 24), 0, "Keep")
			else:
				r = _world_gen(s).generate_world(world, Rect2i(0, 0, 120, 80))
			if not r.ok:
				failed.append("%d: %s" % [s, r.issues])
				continue
			var problems := _problems(world, r.goal)
			if not problems.is_empty():
				broken.append("%d: %s" % [s, problems[0]])
		print("  %s: %d generated in %d ms, %d failed" % [kind, n, Time.get_ticks_msec() - t0, failed.size()])
		check(failed.is_empty(), "%s: every seed generates (%s)" % [kind, failed.slice(0, 3)])
		check(broken.is_empty(), "%s: every world validates and reaches its goal (%s)" % [kind, broken.slice(0, 3)])
