extends "res://tests/mcp_test_case.gd"
## The MCP fight tools: the same document the Fight editor edits.

func _run() -> void:
	start_server()
	await _in_a_scene()
	await _in_a_file()
	await _in_a_boss()
	await _styles_and_library()
	await _looks()
	end_server()

func _in_a_scene() -> void:
	var path := WORK + "/e/enemy.tscn"
	await ok("mds_scene_create", {"path": path, "class": "MDSMoveEnemy"})
	var empty: Dictionary = await ok("mds_fight_get", {"scene": path})
	check(empty.target == "MDSMoveEnemy", "a fighter: %s" % empty)
	await refused("mds_fight_get", {"scene": path, "node": "Nobody"}, "not_a_fighter")
	await refused("mds_fight_edit", {"scene": path, "op": "from_recipe", "recipe": MDSMoveRecipes.RECIPES[0]}, "fight_not_changed")
	check(empty.moves[0].path == "", "the root's path is empty: %s" % empty.moves[0])
	var slots: Dictionary = empty.moves[0].slots
	check(not slots.is_empty(), "and it says what it holds: %s" % empty.moves[0])
	var slot: String = slots.keys()[0]
	var from: Dictionary = await ok("mds_fight_edit", {"scene": path, "op": "add", "parent": "", "slot": slot, "move": {"class": "MDSMoveWait", "set": {"seconds": 2.0}}})
	check(from.moves == 2, "a move goes in: %s" % from)
	var fight: Dictionary = await ok("mds_fight_get", {"scene": path})
	check(fight.moves.size() == 2 and fight.moves[1]["class"] == "MDSMoveWait", "and stays: %s" % fight)
	check(fight.moves[1].values.get("seconds") == 2, "with its values: %s" % fight.moves[1])
	check(fight.has("checks"), "the editor's checks come with it")

func _in_a_file() -> void:
	var path := WORK + "/f/move.tres"
	await ok("mds_resource_create", {"path": path, "class": "MDSMoveSequence", "set": {"moves": [{"class": "MDSMoveWait", "set": {"seconds": 1.0}}]}})
	var one: Dictionary = await ok("mds_fight_get", {"file": path})
	check(one.moves.size() == 2, "a sequence and its move: %s" % one)
	var added: Dictionary = await ok("mds_fight_edit", {"file": path, "op": "add", "parent": "", "slot": "moves", "index": 0, "move": {"class": "MDSMoveWait", "set": {"seconds": 2.0}}})
	check(added.moves == 3, "one more: %s" % added)
	var read: MDSMoveSequence = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 2 and is_equal_approx((read.moves[0] as MDSMoveWait).seconds, 2.0), "the file has it, first")
	await refused("mds_fight_edit", {"file": path, "op": "add", "parent": "", "slot": "nothing", "move": {"class": "MDSMoveWait"}}, "fight_not_changed")
	await refused("mds_fight_edit", {"file": path, "op": "add", "parent": "", "slot": "moves", "move": {"class": "MDSItemData"}}, "fight_not_changed")
	var got: Dictionary = await ok("mds_fight_get", {"file": path})
	var second: String = got.moves[2].path
	await ok("mds_fight_edit", {"file": path, "op": "set", "path": second, "set": {"seconds": 3.0}})
	read = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(is_equal_approx((read.moves[1] as MDSMoveWait).seconds, 3.0), "set changes a move")
	await ok("mds_fight_edit", {"file": path, "op": "reorder", "parent": "", "slot": "moves", "order": [1, 0]})
	read = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(is_equal_approx((read.moves[0] as MDSMoveWait).seconds, 3.0), "reorder changes the order")
	await refused("mds_fight_edit", {"file": path, "op": "reorder", "parent": "", "slot": "moves", "order": [0, 0]}, "fight_not_changed")
	await ok("mds_fight_edit", {"file": path, "op": "copy", "path": second})
	read = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 3, "copy adds one: %d" % read.moves.size())
	await ok("mds_fight_edit", {"file": path, "op": "add_condition", "path": second, "list": "when", "condition_kind": "PLAYER_NEAR"})
	read = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.any(func(m: MDSMove) -> bool: return not m.when.is_empty()), "a condition went on")
	await ok("mds_fight_edit", {"file": path, "op": "remove_condition", "path": second, "list": "when", "index": 0})
	await ok("mds_fight_edit", {"file": path, "op": "remove", "path": second})
	read = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 2, "remove takes one away: %d" % read.moves.size())
	await refused("mds_fight_edit", {"file": path, "op": "remove", "path": "nobody"}, "fight_not_changed")
	await ok("mds_undo", {})
	read = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 3, "undo brings it back")

func _in_a_boss() -> void:
	var path := WORK + "/e/boss.tscn"
	await ok("mds_scene_create", {"path": path, "class": "MDSMoveBoss"})
	var one: Dictionary = await ok("mds_fight_get", {"scene": path})
	check(one.target == "MDSMoveBoss", "a boss: %s" % one)
	await ok("mds_fight_edit", {"scene": path, "op": "from_recipe", "recipe": MDSMoveRecipes.RECIPES[0]})
	var two: Dictionary = await ok("mds_fight_get", {"scene": path})
	check(two.get("phases", []).size() >= 1 and not two.read_only, "a recipe gives phases, to change: %s" % [two.get("phases")])
	await ok("mds_fight_edit", {"scene": path, "op": "add_phase"})
	var last: int = two.phases.size()
	var added: Dictionary = await ok("mds_fight_get", {"scene": path, "phase": last})
	check(added.phases.size() == last + 1 and added.phase == last, "another phase: %s" % [added.phases])
	check(two.moves.size() > 1, "a phase holds a fight: %d" % two.moves.size())
	await ok("mds_fight_edit", {"scene": path, "op": "remove_phase", "index": last})
	var left: Dictionary = await ok("mds_fight_get", {"scene": path})
	check(left.phases.size() == last, "one goes: %s" % [left.phases])
	var no_editor: Dictionary = await call_mcp("mds_fight_live", {})
	check(no_editor.has("_error"), "seeing a running game needs the editor: %s" % no_editor)

func _styles_and_library() -> void:
	var styles: Dictionary = await ok("mds_catalog", {"kind": "combat_styles"})
	check(styles["items"].size() == 20 and styles["items"][0].has("info") and styles["items"][0].has("moves"), "the combat styles, with what they do: %s" % [styles["items"][0]])
	var library: Dictionary = await ok("mds_catalog", {"kind": "move_library"})
	check(library["items"].size() == MDSMoveLibrary.IDS.size() and library["items"][0].has("category"), "the move library: %d" % library["items"].size())
	# A style for a boss and for an enemy.
	var boss := WORK + "/s/boss.tscn"
	await ok("mds_scene_create", {"path": boss, "class": "MDSMoveBoss"})
	await ok("mds_fight_edit", {"scene": boss, "op": "from_style", "style": "storm_herald"})
	var fight: Dictionary = await ok("mds_fight_get", {"scene": boss})
	check(fight.get("phases", []).size() == 4 and not fight.read_only, "a boss style gives its phases, to change: %s" % [fight.get("phases")])
	var enemy := WORK + "/s/enemy.tscn"
	await ok("mds_scene_create", {"path": enemy, "class": "MDSMoveEnemy"})
	await refused("mds_fight_edit", {"scene": enemy, "op": "from_style", "style": "nobody"}, "bad_arguments")
	await ok("mds_fight_edit", {"scene": enemy, "op": "from_style", "style": "gunslinger"})
	fight = await ok("mds_fight_get", {"scene": enemy})
	check(fight.moves.size() > 3 and not fight.read_only, "an enemy its light version: %d moves" % fight.moves.size())
	# Library moves added by id, and a random one of several.
	var file := WORK + "/s/seq.tres"
	await ok("mds_resource_create", {"path": file, "class": "MDSMoveSequence"})
	await ok("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"library": "leap_slam", "power": 2}})
	await ok("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"random_of": ["quick_slash", "fan_spread"]}})
	await refused("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"library": "no_such_move"}}, "fight_not_changed")
	await refused("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"random_of": ["quick_slash"]}}, "fight_not_changed")
	var read: MDSMoveSequence = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 2 and read.moves[0].title == "leap_slam", "a library move goes in by its id")
	check(read.moves[1] is MDSMovePick and (read.moves[1] as MDSMovePick).moves.size() == 2 and read.moves[1].title == MDSMoveLibrary.RANDOM_ONE, "and a random one of several")
	# A fighting-game move by its id; switched off and back on; removed keeping what it holds.
	await ok("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"library": "zig_zag_slam"}})
	await ok("mds_fight_edit", {"file": file, "op": "set", "path": "moves.0", "set": {"enabled": false}})
	read = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 3 and read.moves[2].title == "zig_zag_slam" and not read.moves[0].enabled, "a move switched off")
	var got: Dictionary = await ok("mds_fight_get", {"file": file})
	check(got.moves[1].values.get("enabled") == false, "and it says so: %s" % [got.moves[1].values])
	await ok("mds_fight_edit", {"file": file, "op": "all_on"})
	read = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves[0].enabled, "all on")
	await ok("mds_fight_edit", {"file": file, "op": "remove", "path": "moves.1", "keep_children": true})
	read = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves.size() == 4 and read.moves[1].title == "quick_slash" and read.moves[3].title == "zig_zag_slam", "removed keeping what it held: %s" % [read.moves.map(func(m: MDSMove) -> String: return m.title)])

func _looks() -> void:
	var looks: Dictionary = await ok("mds_catalog", {"kind": "move_looks"})
	check(looks["items"].size() == MDSMoveLook.PRESETS.size() and looks["items"][2]["look"].get("area") == "fire" and looks.get("shots", []).has("acid_bubble"), "the look presets, with the areas and shots: %s" % [looks["items"][2]])
	var file := WORK + "/s/looks.tres"
	await ok("mds_resource_create", {"path": file, "class": "MDSMoveSequence"})
	await ok("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"library": "acid_spit"}})
	await ok("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"library": "quick_slash", "look": "ice"}})
	await refused("mds_fight_edit", {"file": file, "op": "add", "parent": "", "slot": "moves", "move": {"library": "quick_slash", "look": "plaid"}}, "fight_not_changed")
	var got: Dictionary = await ok("mds_fight_get", {"file": file})
	var by_path := {}
	for m: Dictionary in got.moves:
		by_path[m.path] = m
	check(by_path["moves.0"].get("look", {}).get("preset") == "acid" and by_path["moves.1"].get("look", {}).get("preset") == "ice", "library moves come in their looks, or the one asked for: %s" % [by_path["moves.1"].get("look")])
	await ok("mds_fight_edit", {"file": file, "op": "set_look", "path": "", "look": {"preset": "lava", "shot": "rock", "glow": "#ff8800"}})
	await refused("mds_fight_edit", {"file": file, "op": "set_look", "path": "", "look": {"area": "plasma"}}, "fight_not_changed")
	await ok("mds_fight_edit", {"file": file, "op": "share_look", "path": ""})
	var read: MDSMoveSequence = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.look and read.look.area == "lava" and read.look.shot == "rock", "a look set by a spec: %s" % [read.look.spec() if read.look else null])
	check(read.moves.all(func(m: MDSMove) -> bool: return m.look == null), "and shared: its moves gave up their own")
	await ok("mds_fight_edit", {"file": file, "op": "set", "path": "moves.0", "set": {"look": "void", "enabled": true}})
	read = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves[0].look and read.moves[0].look.preset == "void", "set takes a look too")
	await ok("mds_fight_edit", {"file": file, "op": "set_look", "path": "moves.0", "look": {"preset": "none"}})
	read = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
	check(read.moves[0].look == null, "none takes it away")
