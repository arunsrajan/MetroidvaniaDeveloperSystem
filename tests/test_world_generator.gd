extends "res://tests/test_case.gd"
## Several connected areas generated at once (MDSWorldGenerator): the abilities shared out between
## the areas, each area opening off an earlier one through a locked door into its start, every
## room reachable from the first area's start, the same world for the same seed, and the whole
## world one undo step. Each area hands out every ability it was given, even in a style that
## rarely locks with abilities, so the world is finished on the first try.

func _run() -> void:
	_plan()
	_world()
	_same_seed()
	_beside_other_rooms()
	_all_handed_out()
	await _dialog()

func _plan() -> void:
	var gen := MDSWorldGenerator.new()
	gen.area_count = 3
	gen.abilities = ["dash", "wall_jump", "double_jump", "grapple", "swim"]
	gen.held = ["glide"]
	gen.styles = ["interlocked"]
	gen.seed_value = 4
	var plan := gen.make_plan()
	check(plan.size() == 3, "the plan has one entry per area")
	var found: Array = []
	for e: Dictionary in plan:
		found.append_array(Array(e.found))
	check(found == ["dash", "wall_jump", "double_jump", "grapple", "swim"], "every ability is handed out once, in order")
	check(plan[0].found.size() == 2 and plan[1].found.size() == 2 and plan[2].found.size() == 1, "the abilities are shared out evenly, earlier areas first")
	check(Array(plan[2].held) == ["glide", "dash", "wall_jump", "double_jump", "grapple"], "an area knows what the player has on arriving: what they started with and what earlier areas hand out")
	check(plan[0].parent == -1 and plan[0].requires.is_empty(), "the first area opens off nothing")
	check(plan[1].parent == 0 and Array(plan[1].requires) == ["wall_jump"] and Array(plan[2].requires) == ["grapple"], "the door into an area needs the last ability the area before it hands out")
	check(plan[0].style == "interlocked" and plan[1].style == "interlocked" and plan[2].style == "flowing", "styles come from the list, then alternate Flowing and Interlocked")

func _make(seed: int) -> Array:
	var world := MDSWorld.new()
	var gen := MDSWorldGenerator.new()
	gen.area_count = 3
	gen.seed_value = seed
	return [world, gen.generate(world, Vector2i.ZERO)]

func _world() -> void:
	var made := _make(2)
	var world: MDSWorld = made[0]
	var r: Dictionary = made[1]
	check(r.ok and r.areas.size() == 3, "three areas are laid out")
	if not r.ok:
		print("  ", r.issues)
		return
	var names: Array = []
	var total := 0
	for a: Dictionary in r.areas:
		names.append(a.name)
		total += world.get_area_rooms(a.name).size()
	check(names.size() == 3 and names[0] != names[1] and names[1] != names[2] and names[0] != names[2], "each area has its own name")
	check(total == r.rooms.size() and world.get_room_ids().size() == r.rooms.size(), "every new room belongs to one of the areas")
	check(world.get_start_room() == r.start and world.get_room_area(r.start) == r.areas[0].name, "the world starts in the first area")
	var doors_ok := true
	var into_start := true
	for i in range(1, r.areas.size()):
		var a: Dictionary = r.areas[i]
		var e: Dictionary = a.entry
		if world.get_room_area(e.from) != a.parent or world.get_room_area(e.to) != a.name:
			doors_ok = false
		var locked := false
		for g in world.get_gates(e.from):
			var gate := world.get_gate(e.from, g)
			if str(gate.get("to", "")) == e.to and Array(gate.get("requires", [])) == e.requires:
				locked = true
		if not locked or e.requires.is_empty():
			doors_ok = false
		var node: Dictionary = world.get_room_value(e.to, "gen", {})
		if str(node.get("kind", "")) != "start":
			into_start = false
	check(doors_ok, "each later area is joined to the area it opens off by a door that needs an ability")
	check(into_start, "the door leads into the new area's start")
	var check_r := MDSWorldGenerator.check_world(world, r.rooms, r.start)
	check(check_r.unreached.is_empty(), "every room of the world is reached from the start: it can be finished")
	var gained: Array = check_r.gained
	check(gained.has("dash") and gained.has("grapple"), "the play-through picks up the abilities of every area")
	var gen_value: Dictionary = (world.get_areas()[r.areas[2].name] as Dictionary).get("gen", {})
	check(gen_value.get("world", {}).get("parent", "") == r.areas[2].parent, "each area remembers the world it was made with")
	check(world.undo() and world.get_room_ids().is_empty() and world.get_areas().is_empty(), "the whole world is one undo step")

func _same_seed() -> void:
	var a: Dictionary = _make(5)[1]
	var b: Dictionary = _make(5)[1]
	var same: bool = a.ok and b.ok and a.rooms == b.rooms and a.start == b.start
	if same:
		for i in a.areas.size():
			same = same and a.areas[i].name == b.areas[i].name and a.areas[i].entry == b.areas[i].entry
	check(same, "the same seed makes the same world")
	var c: Dictionary = _make(6)[1]
	check(c.ok and (c.rooms != a.rooms or c.areas[0].name != a.areas[0].name), "another seed makes another world")

func _beside_other_rooms() -> void:
	var world := MDSWorld.new()
	var cell := world.get_paint_cell()
	world.add_room("Old", Rect2(Vector2.ZERO, cell * Vector2(12, 8)), 0, "Old Town")
	world.set_start_room("Old")
	var gen := MDSWorldGenerator.new()
	gen.area_count = 2
	gen.seed_value = 3
	var r := gen.generate(world, Vector2i(0, 0))
	var old_cells := world.get_room_cells("Old")
	var overlap := false
	for id: String in r.rooms:
		for c in world.get_room_cells(id):
			if old_cells.has(c):
				overlap = true
	check(r.ok and not overlap, "a world made over other rooms leaves them alone")
	check(world.get_start_room() == "Old", "a world that has a start room keeps it")
	world.add_room("Rock", Rect2(cell * 500.0, cell * 200.0), 0, "Old Town") # no free space there
	var bad := MDSWorldGenerator.new()
	bad.area_count = 2
	bad.attempts = 2
	var before := world.get_room_ids().size()
	var undo_before := world.can_undo()
	var failed := bad.generate(world, Vector2i(520, 520))
	check(not failed.ok and not failed.issues.is_empty() and world.get_room_ids().size() == before, "a world that can't be made writes nothing and says why")
	check(world.can_undo() == undo_before, "and leaves no undo step behind")

func _all_handed_out() -> void:
	# Screens locks only some doors with abilities; on its own its plan may hand out none.
	var planner := MDSProgressionGenerator.new()
	planner.profile = MDSStyleProfile.preset("screens")
	planner.abilities = ["dash", "wall_jump"]
	var given_alone := 0
	var given_all := 0
	for s in 12:
		planner.seed_value = s
		planner.give_all = false
		given_alone += _abilities_in(planner.generate())
		planner.give_all = true
		given_all += _abilities_in(planner.generate())
	check(given_alone < 24 and given_all == 24, "a world's area plan hands out every ability it was given (alone %d of 24, in a world %d)" % [given_alone, given_all])
	var gen := MDSWorldGenerator.new()
	gen.area_count = 3
	gen.styles = ["screens"]
	gen.seed_value = 3
	var world := MDSWorld.new()
	var r := gen.generate(world)
	check(r.ok and r.attempts == 1, "a Screens world is finished on the first try (%d tries)" % r.attempts)
	var gained: Array = r.check.get("gained", [])
	for a: Dictionary in r.areas:
		for ability in a.found:
			check(ability in gained, "%s is handed out in %s" % [ability, a.name])

func _abilities_in(plan: MDSProgressionGraph) -> int:
	var n := 0
	for id in plan.get_node_ids():
		for g in plan.get_node(id).grants:
			if not str(g).begins_with("item:") and not str(g).begins_with("flag:"):
				n += 1
	return n

func _dialog() -> void:
	var world := MDSWorld.new()
	var d := MDSWorldGenerateDialog.new()
	add_child(d)
	d.setup(world, Vector2i(0, 0), 0)
	await get_tree().process_frame
	check(d.get_area_count() == 3 and _area_lines(d) == 3, "the dialog starts on three areas and says what each hands out")
	d.set_area_count(4)
	check(_area_lines(d) == 4 and d.get_area_style(3) == "interlocked", "more areas add rows, alternating the styles")
	d.set_area_count(2)
	d.set_area_style(1, "flowing")
	d.set_area_name(0, "The Low Road")
	d.set_abilities(["dash"], ["wall_jump"])
	d.set_seed(11)
	d.set_room_count(10)
	var gen := d.make_generator()
	check(gen.area_count == 2 and gen.styles == ["flowing", "flowing"] and gen.names[0] == "The Low Road" and gen.names[1] == "", "the generator takes the areas' styles and names")
	check(Array(gen.abilities) == ["dash"] and Array(gen.held) == ["wall_jump"] and gen.seed_value == 11 and gen.room_count == 10, "and the abilities, seed and rooms")
	check("keys and levers only" in d.get_info() and "needs Dash" in d.get_info(), "an area left with no ability says so, and the door into it names what it needs: %s" % d.get_info())
	var got: Array = []
	d.generated.connect(func(r: Dictionary) -> void: got.append(r))
	d.set_make_scenes(false)
	var r := d.generate_now()
	check(r.ok and got.size() == 1 and got[0].make_scenes == false, "Generate lays the world out and hands the report on")
	check(r.ok and r.areas[0].name == "The Low Road" and world.get_area_rooms("The Low Road").size() > 0, "the first area takes the name given")
	check(r.ok and r.areas[1].found.is_empty() and r.check.unreached.is_empty(), "an area with no ability of its own, only keys and levers, still makes a world that can be finished")
	d.queue_free()

## The info's lines about the areas ("1. Flowing, hands out ..."), not those about the preview.
func _area_lines(d: MDSWorldGenerateDialog) -> int:
	return Array(d.get_info().split("\n")).filter(func(l: String) -> bool: return l.length() > 1 and l[0].is_valid_int() and l[1] == ".").size()
