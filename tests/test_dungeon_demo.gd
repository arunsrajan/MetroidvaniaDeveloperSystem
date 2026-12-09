extends "res://tests/test_case.gd"
## The dungeon demo (examples/dungeon_demo), the generator's populated world, played headless
## in its own game scene (Gameplay Kit, requirements enforced). A scripted walk goes from the
## start the way a player would: in each room it takes what is there (abilities, the key, the
## treasure), breaks the secret wall, beats the boss; then it heads for the nearest room it can
## get into that it hasn't cleared, through gates whose requirements it meets, going back through
## earlier rooms when a new ability opens a way behind it. It moves by putting the player on a
## pickup or in a gate (the room check, test_dungeon_interiors, says the player gets there).
##
## It checks: every locked gate turns the player back before its ability or key is found, and
## its barrier is shut; once found, the barrier opens and the gate lets the player through;
## each ability and the key is picked up; the walk goes back through rooms it had left; the
## boss falls and its barrier opens; the goal and every room are reached.

const BUILDER := "res://examples/dungeon_demo/build_dungeon_demo.gd"
const WORLD := "res://examples/dungeon_demo/dungeon_demo.mdsworld.json"
const GAME_SCENE := "res://examples/dungeon_demo/game.tscn"
const SPEED := 4
## Rooms entered before the walk counts as lost.
const MOVE_LIMIT := 600

var game: MDSWorldGame
var world: MDSWorld
var player: CharacterBody2D
var kit: MDSGameplay
var _ticks_before := 60
var _blocked: Array = []

## Rooms entered, in order.
var walked: Array[String] = []
## Locked gates ("room/gate") tried before their requirement was met, and seen to hold.
var held: Dictionary = {}
## Locked gates crossed once their barrier was open.
var crossed: Dictionary = {}
## Rooms entered again after a new ability or key was found.
var backtracked: Dictionary = {}


func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	if not FileAccess.file_exists(WORLD) or not FileAccess.file_exists(GAME_SCENE):
		load(BUILDER).build_all()
	world = MDSWorld.load_world(WORLD)
	check(world != null and world.get_room_ids().size() > 20, "the dungeon demo loads (%d rooms)" % (world.get_room_ids().size() if world else 0))
	if not world:
		return
	_contents()
	await _walk()


## What the generator put in the rooms: the pickups of what the rooms grant, a barrier on each
## locked gate, the boss.
func _contents() -> void:
	var abilities := 0
	var keys := 0
	var barriers := 0
	var locked := 0
	var bosses := 0
	for id in world.get_room_ids():
		var root := (load(world.get_scene_path(id)) as PackedScene).instantiate()
		for n in root.find_children("*", "", true, false):
			if n is MDSAbilityPickup:
				abilities += 1
			elif n is MDSPickup and (n as MDSPickup).item and (n as MDSPickup).item.category == MDSItemData.Category.KEY:
				keys += 1
			elif n is MDSGateBarrier:
				barriers += 1
			elif n is MDSBoss:
				bosses += 1
		root.free()
		for g in world.get_gates(id):
			if not (world.get_gate(id, g).get("requires", []) as Array).is_empty():
				locked += 1
	check(abilities == 3, "the three abilities are in the rooms that grant them (%d)" % abilities)
	check(keys == 1, "the key is in its room (%d)" % keys)
	check(barriers == locked and locked > 0, "a barrier on each of the %d locked gates (%d)" % [locked, barriers])
	check(bosses == 1, "one boss (%d)" % bosses)


func _walk() -> void:
	var packed := load(GAME_SCENE) as PackedScene
	game = packed.instantiate()
	game.load_on_start = false
	game.save_file = TMP + "/dungeon_demo_run.json"
	game.exploration_file = ""
	game.fade_time = 0.0
	game.gate_cooldown = 0.0
	if game.room_camera:
		game.room_camera.transition_time = 0.0
		game.room_camera.room_transition = MDSRoomCamera.Transition.CUT
	if FileAccess.file_exists(game.save_file):
		DirAccess.remove_absolute(game.save_file)
	add_child(game)
	await game.room_loaded
	player = game.player
	kit = MDSGameplay.find(game)
	if kit:
		kit.show_ability_popups = false
	check(player != null and kit != null and game.current_room == world.get_start_room(), "the game starts in %s with the kit's player" % world.get_start_room())
	if not player or not kit:
		return
	game.transition_blocked.connect(func(t: Dictionary, missing: PackedStringArray) -> void: _blocked.append([t, missing]))
	_ticks_before = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = _ticks_before * SPEED
	Engine.time_scale = SPEED
	await _step(5)

	var cleared: Dictionary = {}
	var found_at: Dictionary = {} # thing found -> the number of rooms walked then
	var left_room: Dictionary = {} # room -> rooms walked when it was last left
	walked.append(game.current_room)
	var stuck := ""
	while walked.size() < MOVE_LIMIT:
		var here := game.current_room
		for thing in await _clear_room(here):
			found_at[thing] = walked.size()
		cleared[here] = true
		var route := _route_to_next(cleared)
		if route.is_empty():
			break
		for gate: String in route:
			var from := game.current_room
			await _try_locked_gates(from)
			if not await _cross(gate):
				stuck = "%s/%s" % [from, gate]
				break
			left_room[from] = walked.size()
			var to := game.current_room
			# Back in a room it had left, with something found since: backtracking.
			if left_room.has(to) and found_at.values().any(func(at: int) -> bool: return at > int(left_room[to])):
				backtracked[to] = true
			walked.append(to)
		if not stuck.is_empty():
			break
	_end_speed()

	var all := world.get_room_ids()
	var missing := all.filter(func(id: String) -> bool: return not cleared.has(id))
	check(stuck.is_empty(), "the walk never fails to cross a gate it may cross (%s)" % stuck)
	for a in ["dash", "double_jump", "wall_jump"]:
		check(game.has_ability(a), "the walk picks up %s (in %s)" % [a, _room_granting(a)])
	check(game.is_condition_met("item:key_1"), "the walk picks up the key (in %s)" % _room_granting("item:key_1"))
	var locked := _locked_gates()
	var never_held := locked.filter(func(k: String) -> bool: return not held.has(k))
	check(locked.size() > 0 and held.size() >= mini(locked.size(), 3), "locked gates turn the player back before their ability or key is found (%d of %d tried and held: %s)" % [held.size(), locked.size(), held.keys()])
	var shut_ok := held.values().all(func(v: bool) -> bool: return v)
	check(shut_ok, "each of those gates' barriers was shut then")
	var never_crossed := locked.filter(func(k: String) -> bool: return not crossed.has(k))
	check(never_crossed.is_empty(), "every locked gate's barrier opens and the walk goes through it (not: %s)" % [never_crossed])
	check(crossed.values().all(func(v: bool) -> bool: return v), "each barrier was open when its gate was crossed")
	check(backtracked.size() >= 2, "the walk goes back through earlier rooms once it has a new ability (%d rooms: %s)" % [backtracked.size(), backtracked.keys()])
	var boss_name := _boss_name()
	check(game.is_boss_defeated(boss_name), "the boss %s falls" % boss_name)
	check(missing.is_empty(), "the walk reaches every one of the %d rooms (%d entries; not: %s)" % [all.size(), walked.size(), missing])
	print("  walked %d rooms, %d locked gates held then crossed, backtracked through %d" % [walked.size(), crossed.size(), backtracked.size()])
	game.queue_free()
	await get_tree().process_frame
	get_tree().paused = false


## Takes what is in the current room: pickups, the secret wall, the boss. Returns what was
## found (ability ids and "item:<id>").
func _clear_room(id: String) -> Array:
	var found: Array = []
	_protect()
	var room := game.room_node
	if not room:
		return found
	for n in room.find_children("*", "", true, false):
		if n is MDSBreakable and not (n as MDSBreakable).is_queued_for_deletion():
			(n as MDSBreakable).break_now()
	for n in room.find_children("*", "", true, false):
		if n is MDSBoss and is_instance_valid(n):
			await _beat(n as MDSBoss)
	for n in room.find_children("*", "Area2D", true, false):
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if n is MDSAbilityPickup or n is MDSPickup:
			var what: String = (n as MDSAbilityPickup).get_ability_id() if n is MDSAbilityPickup else (n as MDSPickup).get_grant()
			await _put_player((n as Node2D).global_position)
			await _step(6)
			if not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
				found.append(what)
			else:
				check(false, "%s: %s is picked up when the player touches it" % [id, what])
	return found


## The boss fight: the player walks into the arena (its doors shut, the fight starts), and the
## boss takes enough hits to fall.
func _beat(boss: MDSBoss) -> void:
	for a in game.room_node.find_children("*", "Area2D", true, false):
		if a is MDSBossArena:
			await _put_player((a as Node2D).global_position)
			await _step(10)
	var health := boss.get_health_component()
	for i in 40:
		if not is_instance_valid(boss) or health.is_dead():
			break
		health.take_damage(5)
		await _step(20)
	await _step(30)


## Tries the current room's locked gates whose requirements aren't met yet: the player is
## turned back, and the barrier is shut. Each is tried once.
func _try_locked_gates(id: String) -> void:
	for g: String in world.get_gates(id):
		var key := "%s/%s" % [id, g]
		var reqs: Array = world.get_gate(id, g).get("requires", [])
		if reqs.is_empty() or held.has(key) or _met(reqs) or str(world.get_gate(id, g).get("to", "")).is_empty():
			continue
		var barrier := _barrier(g)
		_blocked.clear()
		var gate := _gate_node(g)
		if not gate:
			continue
		await _put_player(gate.global_position)
		await _step(4)
		var stayed := game.current_room == id
		held[key] = stayed and barrier != null and not barrier.is_open and not _blocked.is_empty()
		if not stayed:
			check(false, "%s: the locked gate let the player through without %s" % [key, reqs])
			return
		await _put_player(_room_middle())


## Crosses gate [param g] of the current room. Returns whether the player came out in the room
## beyond. A locked gate's barrier is checked open first.
func _cross(g: String) -> bool:
	var id := game.current_room
	var gate_data := world.get_gate(id, g)
	var to := str(gate_data.get("to", ""))
	var reqs: Array = gate_data.get("requires", [])
	if not reqs.is_empty():
		var barrier := _barrier(g)
		await _step(2)
		crossed["%s/%s" % [id, g]] = barrier != null and barrier.is_open
	var gate := _gate_node(g)
	if not gate:
		return false
	await _put_player(gate.global_position)
	for i in 30:
		await _step()
		if game.current_room == to:
			await _step(3)
			return true
	return false


## The gates to walk through, from the current room, to the nearest room not cleared yet that
## can be entered with what the player has (a breadth-first search on the map).
func _route_to_next(cleared: Dictionary) -> Array:
	var start := game.current_room
	var prev := {start: null}
	var queue: Array = [start]
	while not queue.is_empty():
		var id: String = queue.pop_front()
		if not cleared.has(id):
			var route: Array = []
			var at := id
			while prev[at] != null:
				route.push_front(prev[at][1])
				at = prev[at][0]
			return route
		var gates := world.get_gates(id).keys()
		gates.sort()
		for g: String in gates:
			var gate := world.get_gate(id, g)
			var to := str(gate.get("to", ""))
			if to.is_empty() or prev.has(to) or not world.has_room(to):
				continue
			if not _met(gate.get("requires", [])):
				continue
			prev[to] = [id, g]
			queue.append(to)
	return []


func _met(reqs: Array) -> bool:
	return reqs.all(func(r: Variant) -> bool: return game.is_condition_met(str(r)))


func _barrier(g: String) -> MDSGateBarrier:
	var node := game.room_node.find_child("Barrier_" + g, true, false) if game.room_node else null
	return node as MDSGateBarrier


func _gate_node(g: String) -> MDSGate:
	if not game.room_node:
		return null
	for n in game.room_node.find_children("*", "", true, false):
		if n is MDSGate and (n as MDSGate).get_gate_name() == g:
			return n
	return null


func _locked_gates() -> Array:
	var out: Array = []
	for id in world.get_room_ids():
		for g in world.get_gates(id):
			var gate := world.get_gate(id, g)
			if not (gate.get("requires", []) as Array).is_empty() and not str(gate.get("to", "")).is_empty():
				out.append("%s/%s" % [id, g])
	return out


func _room_granting(grant: String) -> String:
	for id in world.get_room_ids():
		if (world.get_room_value(id, "grants", []) as Array).has(grant):
			return id
	return "?"


func _boss_name() -> String:
	for id in world.get_room_ids():
		var b := str(world.get_room_value(id, "boss", ""))
		if not b.is_empty():
			return b
	return ""


func _room_middle() -> Vector2:
	return game.get_room_bounds().get_center()


func _put_player(at: Vector2) -> void:
	player.global_position = at
	player.velocity = Vector2.ZERO
	await _step()


## Keeps the walk from being cut short by the enemies it walks past.
func _protect() -> void:
	var health: MDSHealth = player.get("health") as MDSHealth
	if health:
		health.heal_full()
		health.grant_iframes(3600.0)


func _step(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame
		var paused_at := Time.get_ticks_msec()
		while get_tree().paused and Time.get_ticks_msec() - paused_at < 3000:
			await get_tree().physics_frame
		if get_tree().paused:
			get_tree().paused = false


func _end_speed() -> void:
	Engine.physics_ticks_per_second = _ticks_before
	Engine.time_scale = 1.0
