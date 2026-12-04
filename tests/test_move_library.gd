extends "res://tests/move_arena.gd"
## The move library: every move builds at every power, is named and described, passes the Fight
## editor's checks and runs on a boss without leaving the room; random_one runs one of its moves,
## each of them in time, never the same twice in a row.

## Which half of the moves to run in a room (two scenes share the work: test_move_library_b sets 1).
@export var part := 0

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	if part == 0:
		_lists()
		_builds()
		await _random_one()
	await _runs()
	clear_stage()
	await get_tree().process_frame

func _lists() -> void:
	var ids := MDSMoveLibrary.IDS
	check(ids.size() == 101, "101 moves (%d)" % ids.size())
	check(MDSMoveLibrary.NAMES.size() == ids.size() and MDSMoveLibrary.INFO.size() == ids.size(), "a name and a description for each")
	check(MDSMoveLibrary.CATEGORY_NAMES.size() == MDSMoveLibrary.CATEGORIES.size(), "a name for each category")
	var seen := {}
	for id in ids:
		check(not seen.has(id), "%s once" % id)
		seen[id] = true
	for c in MDSMoveLibrary.CATEGORIES:
		var n := MDSMoveLibrary.ids_in(c).size()
		check(n == (1 if c == "random" else 10), "%s has its moves (%d)" % [c, n])
	check(MDSMoveLibrary.category_of("random_one") == "random", "random_one is random")
	check(MDSMoveLibrary.make("no_such_move") == null, "no move for an unknown id")

func _builds() -> void:
	for id in MDSMoveLibrary.IDS:
		for power in 3:
			var m := MDSMoveLibrary.make(id, power)
			if not check(m != null, "%s builds at power %d" % [id, power]):
				continue
			check(m.title == id, "%s is named by its id" % id)
			if id == MDSMoveLibrary.RANDOM_ONE:
				continue
			var found := errors([], m)
			check(found.is_empty(), "%s at power %d passes the checks (%s)" % [id, power, found])
	# Each make is a fresh copy.
	check(MDSMoveLibrary.make("quick_slash") != MDSMoveLibrary.make("quick_slash"), "a new copy each time")
	var empty := MDSMoveLibrary.make("random_one")
	check(empty is MDSMovePick and (empty as MDSMovePick).moves.is_empty(), "random_one starts empty")

func _random_one() -> void:
	await make_stage()
	var ids := ["quick_slash", "leap_slam", "fan_spread"]
	var pick := MDSMoveLibrary.random_of(ids)
	check(pick.title == "random_one" and pick.moves.size() == 3 and pick.mode == MDSMovePick.Mode.RANDOM and pick.no_repeat, "random_of holds the moves, at random")
	check(errors([], pick).is_empty(), "random_one passes the checks")
	var e := holder()
	await physics_frames(1)
	var ctx := MDSMoveContext.new(e)
	var counts := {}
	var last: MDSMove = null
	var repeats := 0
	for i in 60:
		var chosen := pick.choose(ctx)
		if chosen == last:
			repeats += 1
		last = chosen
		counts[chosen.title] = int(counts.get(chosen.title, 0)) + 1
	check(counts.size() == 3, "every move is picked in time (%s)" % counts)
	check(repeats == 0, "never the same one twice in a row (%d)" % repeats)
	# Run once: exactly one of them runs.
	var started := []
	for m in pick.moves:
		m.when = []
	pick.begin(ctx)
	for m in pick.moves:
		if ctx.memory(m).get(&"running", false):
			started.append(m.title)
	pick.end(ctx)
	check(started.size() == 1, "one move runs at a time (%s)" % [started])

func _runs() -> void:
	var hurt := 0
	var stuck := []
	var strays := []
	var missed := []
	var ids := MDSMoveLibrary.IDS.slice(0, 50) if part == 0 else MDSMoveLibrary.IDS.slice(50, 100)
	for id in ids:
		await make_stage(Vector2(960, FLOOR_Y - 40.0))
		var b := idle_boss()
		await physics_frames(2)
		var move := MDSMoveLibrary.make(id, 1)
		move.when = []
		b.fight._stop_current()
		b.fight.pending(move)
		var left_room := false
		var ended := false
		for i in 900:
			await get_tree().physics_frame
			if not ROOM.grow(90.0).has_point(b.global_position):
				left_room = true
			if i > 2 and b.fight._current != move:
				ended = true
				break
		if not ended:
			stuck.append(id)
		if left_room:
			strays.append(id)
		# What it fired is still on its way.
		await physics_frames(45)
		if player_hits > 0:
			hurt += 1
		else:
			missed.append(id)
		b.health.take_damage(1000000.0)
		await physics_frames(4)
		var zones := 0
		for c in stage.get_children():
			if c is MDSCombatZone and (c as MDSCombatZone).source == b and not c.is_queued_for_deletion():
				zones += 1
		check(zones == 0, "%s: what it left goes when it dies (%d)" % [id, zones])
	check(stuck.is_empty(), "every move ends (stuck: %s)" % [stuck])
	check(strays.is_empty(), "every move stays in the room (left: %s)" % [strays])
	check(hurt >= ids.size() / 2, "most moves hurt a player standing near (%d of %d)" % [hurt, ids.size()])
	print("  %d of %d moves hurt the player; not: %s" % [hurt, ids.size(), missed])
