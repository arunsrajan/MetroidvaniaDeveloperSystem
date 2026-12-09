extends "res://tests/test_case.gd"
## The dungeon generator's first stage: missions (MDSDungeonMission), world missions
## (MDSWorldMission) and their locks and checks (MDSDungeonLocks). Many seeds of three kinds of
## mission must all be finishable; the checks must catch what they are for; seeds give the same
## mission every time, pinned by golden fingerprints.

## Seeds made of each kind of mission. The plan asks for 1,000; pass a number after "--" to
## change it (godot --headless --path . res://tests/test_dungeon_mission.tscn -- 1000).
const SEEDS := 1000

## Fingerprints of [method _fingerprint] for seed 7 of each kind: a change to the generator that
## alters what a seed gives must bump MDSDungeonMission.VERSION (keeping the old branch) and these.
const GOLDEN := {"small": "321bccb2e76f", "large": "21b48d80a420", "world": "a93c93bacd55"}


func _run() -> void:
	_catches_softlock()
	_catches_key_problems()
	_catches_bypass()
	_start_abilities()
	_deterministic()
	_golden()
	_many_seeds()


func _small() -> MDSDungeonMission:
	var m := MDSDungeonMission.new()
	m.rooms = 16
	m.abilities = ["dash", "double_jump"]
	m.keys = 1
	return m


func _large() -> MDSDungeonMission:
	var m := MDSDungeonMission.new()
	m.rooms = 32
	m.abilities = ["dash", "wall_jump", "double_jump"]
	m.keys = 2
	m.loops = 0.4
	m.secrets = 2
	m.shops = 2
	return m


func _world() -> MDSDungeonMission:
	var w := MDSWorldMission.new()
	w.areas = [
		{"name": "Hollow Cavern", "biome": "cavern", "size": 10},
		{"name": "Mossy Overgrowth", "biome": "overgrown", "size": 12},
		{"name": "Drowned Grotto", "biome": "flooded", "size": 12},
	]
	w.abilities = ["dash", "wall_jump", "double_jump"]
	w.keys = 1
	return w


func _kinds() -> Dictionary:
	return {"small": _small, "large": _large, "world": _world}


## A short, stable fingerprint of a mission.
func _fingerprint(mission: Dictionary) -> String:
	return JSON.stringify(mission).md5_text().substr(0, 12)


## A mission written by hand: [roles], [[a, b, requires, one_way]].
func _hand(roles: Array, links: Array, goal: int, locks: PackedStringArray = []) -> MDSDungeonMission:
	var m := MDSDungeonMission.new()
	for r: String in roles:
		m._add_node(r, 0, 0)
	for l: Array in links:
		m._add_edge(l[0], l[1], l[2], "path", l[3])
	m.entrance = 0
	m.goal = goal
	m.locks = locks
	m.min_payoff = 0
	m.saves_every = 99
	return m


func _catches_softlock() -> void:
	# 0 entrance - 1 - one-way drop to 2 - 3 goal; 2 also leads to 4, a dead end with no way back.
	var m := _hand(["entrance", "normal", "normal", "goal", "normal"],
		[[0, 1, [], false], [1, 2, [], true], [2, 3, [], false], [1, 4, [], true]], 3)
	var r := MDSDungeonLocks.verify(m)
	check(not r.ok, "a one-way drop into a dead end fails the check")
	check("R4" in r.softlocks, "the stranded room is named (%s)" % [r.softlocks])
	# The same with a way back up from the dead end passes.
	m._add_edge(4, 1, [], "path")
	r = MDSDungeonLocks.verify(m)
	check(r.softlocks.is_empty(), "a way back clears the softlock (%s)" % [r.issues])


func _catches_key_problems() -> void:
	# The key behind its own door: the goal is never reached.
	var m := _hand(["entrance", "normal", "treasure", "goal"],
		[[0, 1, ["item:key_1"], false], [1, 2, [], false], [1, 3, [], false]], 3, PackedStringArray(["item:key_1"]))
	m.nodes[2].grants = ["item:key_1"]
	m.holders["item:key_1"] = 2
	var r := MDSDungeonLocks.verify(m)
	check(not r.ok and "the goal is never reached" in r.issues, "a key behind its own door is caught (%s)" % [r.issues])
	# One key, two doors.
	m = _hand(["entrance", "treasure", "normal", "normal", "goal"],
		[[0, 1, [], false], [0, 2, ["item:key_1"], false], [0, 3, ["item:key_1"], false], [3, 4, [], false]], 4, PackedStringArray(["item:key_1"]))
	m.nodes[1].grants = ["item:key_1"]
	m.holders["item:key_1"] = 1
	r = MDSDungeonLocks.verify(m)
	check(not r.ok and "item:key_1 opens 2 doors (one wanted)" in r.issues, "a key for two doors is caught (%s)" % [r.issues])


func _catches_bypass() -> void:
	# Region 1 is behind a dash door, but a passage from the entrance skips it.
	var m := _hand(["entrance", "treasure", "normal", "goal"],
		[[0, 1, [], false], [0, 2, ["dash"], false], [2, 3, [], false]], 3, PackedStringArray(["dash"]))
	m.nodes[1].grants = ["dash"]
	m.nodes[2].region = 1
	m.nodes[3].region = 1
	m.region_locks = PackedStringArray(["", "dash"])
	m.holders["dash"] = 1
	var r := MDSDungeonLocks.verify(m)
	check(r.ok, "the mission without the bypass passes (%s)" % [r.issues])
	m._add_edge(0, 3, [], "loop")
	r = MDSDungeonLocks.verify(m)
	check(not r.ok and "region 1 is reached without dash (through R3)" in r.issues, "a passage that skips a lock is caught (%s)" % [r.issues])


func _start_abilities() -> void:
	var m := _small()
	m.seed_value = 3
	m.start_abilities = ["dash"]
	var res := m.generate()
	check(res.ok, "a mission with a starting ability passes (%s)" % [res.report.issues])
	check(not "dash" in res.mission.locks, "an ability the player starts with is no lock")


func _deterministic() -> void:
	for kind: String in _kinds():
		var a: MDSDungeonMission = _kinds()[kind].call()
		var b: MDSDungeonMission = _kinds()[kind].call()
		a.seed_value = 42
		b.seed_value = 42
		check(JSON.stringify(a.generate().mission) == JSON.stringify(b.generate().mission), "%s: the same seed gives the same mission" % kind)
		b.seed_value = 43
		check(JSON.stringify(a.generate().mission) != JSON.stringify(b.generate().mission), "%s: another seed gives another mission" % kind)


func _golden() -> void:
	for kind: String in _kinds():
		var m: MDSDungeonMission = _kinds()[kind].call()
		m.seed_value = 7
		var got := _fingerprint(m.generate().mission)
		if str(GOLDEN[kind]).is_empty():
			print("  golden %s: %s" % [kind, got])
		else:
			check(got == GOLDEN[kind], "%s: seed 7 still gives the pinned mission (%s, pinned %s)" % [kind, got, GOLDEN[kind]])


func _many_seeds() -> void:
	var n := SEEDS
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			n = int(a)
	for kind: String in _kinds():
		var t0 := Time.get_ticks_msec()
		var failed: Array = []
		var attempts := 0
		var rooms_min := 1 << 30
		var rooms_max := 0
		var weak_payoff := 0
		var no_revisit := 0
		var off_size := 0
		var spheres_min := 1 << 30
		for s in n:
			var m: MDSDungeonMission = _kinds()[kind].call()
			m.seed_value = s
			var res := m.generate()
			attempts += int(res.attempts)
			if not res.ok:
				failed.append("%d: %s" % [s, res.report.issues])
				continue
			var rep: Dictionary = res.report
			rooms_min = mini(rooms_min, int(rep.rooms))
			rooms_max = maxi(rooms_max, int(rep.rooms))
			spheres_min = mini(spheres_min, rep.spheres.size())
			for a in rep.payoff:
				if int(rep.payoff[a]) < m.min_payoff:
					weak_payoff += 1
			if kind == "world":
				var w: Dictionary = res.world
				if int(rep.revisits) < 2:
					no_revisit += 1
				for i in range(1, w.areas.size()):
					if w.areas[i].entered_with.is_empty():
						failed.append("%d: area %d is entered through no locked door" % [s, i])
				for i in w.areas.size():
					var asked: int = m.areas[i].size
					if absi(int(w.areas[i].rooms) - asked) > maxi(2, asked / 3):
						off_size += 1
		print("  %s: %d seeds in %d ms, %.2f attempts each, %d to %d rooms, %d spheres or more" % [kind, n, Time.get_ticks_msec() - t0, float(attempts) / n, rooms_min, rooms_max, spheres_min])
		check(failed.is_empty(), "%s: every seed gives a finishable mission (%d failed%s)" % [kind, failed.size(), (", first " + str(failed[0])) if not failed.is_empty() else ""])
		check(weak_payoff == 0, "%s: every ability opens at least min_payoff earlier doors (%d short)" % [kind, weak_payoff])
		var locks_n: int = _kinds()[kind].call().abilities.size() + _kinds()[kind].call().keys
		check(spheres_min >= locks_n + 1, "%s: one sphere per lock at least (fewest %d, want %d)" % [kind, spheres_min, locks_n + 1])
		if kind == "world":
			check(no_revisit == 0, "world: at least two areas are visited in more than one sphere (%d seeds short)" % no_revisit)
			check(off_size == 0, "world: each area's room count is within a third of its size (%d areas off)" % off_size)
