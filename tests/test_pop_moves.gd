extends "res://tests/test_case.gd"
## The Prince of Persia moves: a wall run up a wall (hopping over its top, kicking off it, one a
## landing but always one up the wall across) and along an MDSRunWall over a pit; swinging on an
## MDSSwingPoint bar or rope (a pendulum the player pumps, let go of with jump or down); the
## shadow (left behind, returned to, gone on a room change or when it fades); slowed time
## (everything slowed but the player, ending after its time with a cooldown, and a hit-stop
## coming back to it); and the thrown weapon that comes back (out to its range or a wall, back
## to the hand, hitting on both legs, one out at a time, aimed up). Each is blocked before its
## ability is granted.

const Fixture := preload("res://tests/game_fixture.gd")

var game: MDSWorldGame
var player: MDSPlayer
var room: Node2D
var bar: MDSSwingPoint
var rope: MDSSwingPoint
var run_wall: MDSRunWall

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	Fixture.build()
	game = Fixture.make_game()
	game.remove_child(game.player)
	game.player.free()
	var kit := MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	player = load(MDSPlayer.SCENE).instantiate()
	game.add_child(player)
	game.player = player
	add_child(game)
	await game.room_loaded
	room = game.room_node
	_geometry()
	await physics_frames(10)
	_parts()
	await _wall_run_up()
	await _wall_run_over_top()
	await _wall_run_along()
	await _swing_bar()
	await _swing_rope()
	await _shadow()
	await _slow_time()
	await _throw()
	_release_all()
	Engine.time_scale = 1.0
	game.queue_free()
	await get_tree().process_frame

## A tall wall, a short block, a run wall, a bar and a rope in Garden_01.
func _geometry() -> void:
	_block(Rect2(100, 0, 40, 576))
	_block(Rect2(400, 420, 80, 156))
	run_wall = MDSRunWall.new()
	run_wall.size = Vector2(300, 140)
	run_wall.position = Vector2(800, 260)
	room.add_child(run_wall)
	bar = MDSSwingPoint.new()
	bar.position = Vector2(300, 150)
	room.add_child(bar)
	rope = MDSSwingPoint.new()
	rope.kind = MDSSwingPoint.Kind.ROPE
	rope.length = 140.0
	rope.position = Vector2(1000, 80)
	room.add_child(rope)

func _block(r: Rect2) -> void:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	b.add_child(cs)
	room.add_child(b)

func _release_all() -> void:
	for a in MDSGameplaySetup.ACTIONS:
		Input.action_release(a)

## Puts the player at [param at] (room-local) in the air with [param velocity], or standing.
func _put(at: Vector2, standing := false, velocity := Vector2(0, 120)) -> void:
	_release_all()
	player.buffer.clear()
	player.global_position = room.global_position + at
	player.velocity = velocity
	player.machine.force(&"Fall")
	if standing:
		await physics_frames(30)
	else:
		await physics_frames(1)
		player.global_position = room.global_position + at
		player.velocity = velocity
	player.on_landed()
	player.coyote_left = 0.0

## Blocked before the ability is granted, entered after.
func _gate(ability: String, state: StringName, setup: Callable) -> bool:
	await setup.call()
	var before := player.machine.transition_to(state)
	check(not before, "%s: no %s before the ability is granted" % [ability, state])
	game.grant_ability(ability)
	await setup.call()
	var after := player.machine.transition_to(state)
	check(after, "%s: %s once it is granted (in %s)" % [ability, state, player.machine.get_state()])
	return after

func _forget(ability: String) -> void:
	game.abilities.erase(ability)
	_release_all()

func _local() -> Vector2:
	return player.global_position - room.global_position

func _parts() -> void:
	check(player.machine.has_state(&"WallRun") and player.machine.has_state(&"Swing"), "the player has the WallRun and Swing states")
	check(player.powers is MDSPlayerPowers, "and its powers (shadow, slowed time)")
	for a in ["shadow", "time", "throw"]:
		check(InputMap.has_action(a) and a in player.buffer.actions, "the %s action is set up and buffered" % a)
	for id in ["wall_run", "swing", "shadow", "slow_time", "throw"]:
		var data := game.get_node("Gameplay").call(&"get_ability_data", id) as MDSAbilityData
		check(data != null and data.id == id and data.display_name != "", "the %s ability has its data" % id)
	var built := MDSPlayer.build()
	check(built.machine.has_node(^"WallRun") and built.machine.has_node(^"Swing") and built.powers is MDSPlayerPowers, "a player built in code has them too")
	built.free()
	# A player scene saved before these states existed gets them, and its machine knows them.
	var old: MDSPlayer = load(MDSPlayer.SCENE).instantiate()
	(old.get_node("InputBuffer") as MDSInputBuffer).actions = PackedStringArray(["jump", "dash", "attack", "special", "grapple"])
	for n in [&"WallRun", &"Swing"]:
		var st := old.get_node("StateMachine").get_node(NodePath(n))
		st.get_parent().remove_child(st)
		st.free()
	add_child(old)
	var added := old.machine.states.get(&"WallRun") as MDSPlayerState
	check(added != null and old.machine.states.has(&"Swing") and added.player == old, "an older player scene gets the new states, and its machine runs them")
	check(["fly", "shadow", "time", "throw"].all(func(a: String) -> bool: return a in old.buffer.actions), "...and its input buffer the new presses")
	old.queue_free()
	var placed := {}
	for k in ["swing_bar", "swing_rope", "run_wall"]:
		placed[k] = MDSRoomObjects.gameplay_object(k, Vector2(300, 0), 500.0)
	check(placed.swing_bar is MDSSwingPoint and (placed.swing_bar as MDSSwingPoint).kind == MDSSwingPoint.Kind.BAR
		and (placed.swing_rope as MDSSwingPoint).kind == MDSSwingPoint.Kind.ROPE and placed.run_wall is MDSRunWall, "the Room view places swing bars, ropes and run walls")
	check((placed.swing_bar as Node2D).position.y < 500.0 - player.body_size.y * 2.0, "a placed bar hangs above head height")
	for n in placed.values():
		(n as Node).free()

# --- Wall run ---------------------------------------------------------------------------------------

func _beside_wall(rise := -300.0) -> Callable:
	return func() -> void:
		await _put(Vector2(140 + player.body_size.x * 0.5 + 2, 300), false, Vector2(0, rise))
		Input.action_press(&"move_left")

func _wall_run_up() -> void:
	var run := player.machine.get_node(^"WallRun") as MDSPlayerWallRunState
	if not await _gate("wall_run", &"WallRun", _beside_wall()):
		_forget("wall_run")
		return
	check(run.mode == MDSPlayerWallRunState.Mode.UP and player.facing == -1, "rising beside a wall, pressing toward it: a run up it")
	check_near(player.velocity.y, -player.config.wall_run_speed, 1.0, "at wall_run_speed")
	var y := player.global_position.y
	await physics_frames(12)
	check(player.machine.is_in(&"WallRun") and player.global_position.y < y - 60.0, "running up the wall (%.0f px)" % (y - player.global_position.y))
	await physics_frames(int(player.config.wall_run_time * 60.0))
	check(not player.machine.is_in(&"WallRun"), "and it ends after wall_run_time (%s)" % player.machine.get_state())
	# Used up: not again up the same wall before landing.
	await _beside_wall().call()
	run.up_used = true
	run.last_side = -1
	check(not player.machine.transition_to(&"WallRun"), "one run up a wall a landing")
	run.last_side = 1
	check(player.machine.transition_to(&"WallRun"), "but the wall across can be run up at once")
	run.refill()
	# The kick: up and away.
	await _beside_wall().call()
	player.machine.transition_to(&"WallRun")
	await physics_frames(4)
	player.buffer.press("jump")
	await physics_frames(2)
	check(player.velocity.x > 0.0 and player.velocity.y < 0.0 and not player.machine.is_in(&"WallRun"), "jump kicks off the wall, up and away (%s)" % player.velocity)
	# Pressing away lets go.
	await _beside_wall().call()
	player.machine.transition_to(&"WallRun")
	await physics_frames(3)
	Input.action_release(&"move_left")
	Input.action_press(&"move_right")
	await physics_frames(2)
	check(not player.machine.is_in(&"WallRun"), "pressing away lets go")
	_release_all()
	for i in 90:
		await physics_frames(1)
		if player.is_on_floor():
			break
	await physics_frames(2)
	check(not run.up_used, "landing gives the run back")
	# The edge of a platform jumped through is no wall, so a jump past it isn't cut short.
	var thin := MDSPlatform.new()
	thin.size = Vector2(128, 16)
	thin.position = Vector2(620, 300)
	room.add_child(thin)
	var beside := Vector2(620 - 64 - player.body_size.x * 0.5 - 2, 300)
	await _put(beside, false, Vector2(0, -60))
	check(not player.touching_wall(1), "a one-way platform's edge is no wall")
	thin.one_way = false
	await _put(beside, false, Vector2(0, -60))
	check(player.touching_wall(1), "...a solid one's is")
	thin.queue_free()
	await physics_frames(2)

func _wall_run_over_top() -> void:
	# The short block's right side: its top is at 420.
	await _put(Vector2(480 + player.body_size.x * 0.5 + 2, 470), false, Vector2(0, -200))
	Input.action_press(&"move_left")
	check(player.machine.transition_to(&"WallRun"), "a run up the short block")
	var on_top := false
	for i in 90:
		await physics_frames(1)
		if player.is_on_floor():
			on_top = _local().y < 420.0
			break
	await physics_frames(6)
	check(on_top and player.is_on_floor() and _local().x < 480.0, "running past its top hops up onto it (%s)" % _local())
	_release_all()

func _wall_run_along() -> void:
	var run := player.machine.get_node(^"WallRun") as MDSPlayerWallRunState
	var into := func() -> void:
		await _put(Vector2(670, 250), false, Vector2(0, 0))
		Input.action_press(&"move_right")
	await into.call()
	check(player.machine.transition_to(&"WallRun") and run.mode == MDSPlayerWallRunState.Mode.SIDE, "pressing right on a run wall: a run along it")
	var start := _local()
	await physics_frames(20)
	check(player.machine.is_in(&"WallRun") and _local().x > start.x + 80.0 and absf(_local().y - start.y) < 30.0, "running along it, holding up (%s from %s)" % [_local(), start])
	await physics_frames(int(player.config.wall_run_side_time * 60.0))
	check(not player.machine.is_in(&"WallRun"), "dropping off after wall_run_side_time (%s)" % player.machine.get_state())
	check(not player.machine.transition_to(&"WallRun") or run.mode != MDSPlayerWallRunState.Mode.SIDE, "one run along a run wall a landing")
	run.refill()
	await into.call()
	player.machine.transition_to(&"WallRun")
	await physics_frames(5)
	player.buffer.press("jump")
	await physics_frames(2)
	check(player.velocity.x > 0.0 and player.velocity.y < 0.0, "jump kicks off it, on and up (%s)" % player.velocity)
	# Caught near its bottom edge, the run climbs onto the wall's middle and goes on.
	run.refill()
	await _put(Vector2(670, 326), false, Vector2(0, 0))
	Input.action_press(&"move_right")
	player.machine.transition_to(&"WallRun")
	await physics_frames(20)
	check(player.machine.is_in(&"WallRun") and _local().y < 300.0 and _local().y > 250.0, "caught near its bottom edge, the run climbs onto its middle (%s)" % _local())
	await physics_frames(32)
	check(player.machine.is_in(&"WallRun"), "and goes on along it (%s)" % _local())
	run.refill()
	await _put(Vector2(500, 250), false, Vector2(0, 0))
	Input.action_press(&"move_right")
	check(not player.machine.transition_to(&"WallRun"), "no run in the air off the run wall")
	_forget("wall_run")
	await physics_frames(30)

# --- Swing ------------------------------------------------------------------------------------------

## Under the bar, hands on it, moving right.
func _under_bar() -> void:
	await _put(Vector2(300, 150 + player.body_size.y * 0.5 + 2), false, Vector2(260, 0))

func _swing_bar() -> void:
	var swing := player.machine.get_node(^"Swing") as MDSPlayerSwingState
	if not await _gate("swing", &"Swing", _under_bar):
		_forget("swing")
		return
	var pivot := bar.global_position
	check_near(player.global_position.distance_to(pivot), swing.radius, 2.0, "the hands on the bar, the player below it")
	check(swing.speed > 0.0, "keeping the speed it came in with (%.2f rad/s)" % swing.speed)
	var top := 0.0
	var back := false
	for i in 60:
		await physics_frames(1)
		top = maxf(top, swing.angle)
		back = back or swing.angle < -0.05
	check(player.machine.is_in(&"Swing") and top > 0.3 and back, "it swings out and back like a pendulum (top %.2f rad)" % top)
	# Pumping: higher swings.
	swing.angle = 0.0
	swing.speed = 2.0
	var still := 0.0
	for i in 120:
		await physics_frames(1)
		still = maxf(still, swing.angle)
	swing.angle = 0.0
	swing.speed = 2.0
	var pumped := 0.0
	for i in 120:
		Input.action_press(&"move_right" if swing.speed > 0.0 else &"move_left")
		Input.action_release(&"move_left" if swing.speed > 0.0 else &"move_right")
		await physics_frames(1)
		pumped = maxf(pumped, swing.angle)
	_release_all()
	check(pumped > still + 0.2, "left and right pump it higher (%.2f rad, %.2f without)" % [pumped, still])
	check(pumped <= deg_to_rad(player.config.swing_max_angle) + 0.01, "never past swing_max_angle")
	# Letting go with jump at speed: flung on and up.
	swing.angle = 0.0
	swing.speed = 4.0
	await physics_frames(1)
	player.buffer.press("jump")
	await physics_frames(1)
	check(player.machine.is_in(&"Jump") and player.velocity.x > 100.0 and player.velocity.y < -player.config.swing_jump_boost * 0.5, "jump lets go with the swing's speed and a push up (%s)" % player.velocity)
	check(not swing.can_enter(), "a swing doesn't catch the player again at once")
	# Down drops off.
	await physics_frames(30)
	await _under_bar()
	player.machine.transition_to(&"Swing")
	await physics_frames(3)
	Input.action_press(&"move_down")
	await physics_frames(2)
	check(player.machine.is_in(&"Fall"), "down drops off it")
	await physics_frames(30)
	await _under_bar()
	Input.action_press(&"move_down")
	check(not player.machine.transition_to(&"Swing"), "and with down held it doesn't catch")
	_release_all()

func _swing_rope() -> void:
	var swing := player.machine.get_node(^"Swing") as MDSPlayerSwingState
	await physics_frames(30)
	# Hands on the rope halfway down it.
	await _put(Vector2(1000, 150 + player.body_size.y * 0.5 + 2), false, Vector2(-200, 0))
	check(player.machine.transition_to(&"Swing"), "a rope catches the player anywhere along it")
	check_near(swing.radius, 70.0 + player.body_size.y * 0.5 + 2.0, 3.0, "held where the hands caught it (%.0f px from its top)" % swing.radius)
	check(swing.speed < 0.0, "swinging the way it came in (left)")
	await physics_frames(20)
	check(player.machine.is_in(&"Swing") and swing.angle < -0.1, "swinging out on the rope (%.2f rad)" % swing.angle)
	var line := swing.get(&"_rope") as Line2D
	check(line != null and line.is_visible_in_tree() and player.visual.is_ancestor_of(line), "the held rope is drawn with the player's look")
	player.visual.visible = false
	check(not line.is_visible_in_tree(), "so a view that hides the look (a 3D one) hides the rope too")
	player.visual.visible = true
	# Flung hard, a rope stops short of level, where a bar goes on round.
	swing.angle = 0.0
	swing.speed = 9.0
	var widest := 0.0
	for i in 40:
		await physics_frames(1)
		widest = maxf(widest, absf(swing.angle))
	check(widest <= deg_to_rad(player.config.swing_rope_max_angle) + 0.01 and widest > deg_to_rad(player.config.swing_rope_max_angle) - 0.05, "a rope never goes past swing_rope_max_angle (%.0f degrees)" % rad_to_deg(widest))
	Input.action_press(&"move_down")
	await physics_frames(2)
	_forget("swing")
	await physics_frames(40)

# --- Shadow -----------------------------------------------------------------------------------------

func _shadow() -> void:
	var powers := player.powers as MDSPlayerPowers
	await _put(Vector2(600, 540), true)
	player.buffer.press("shadow")
	await physics_frames(2)
	check(not powers.has_shadow(), "shadow: none before the ability is granted")
	player.buffer.clear()
	game.grant_ability("shadow")
	var a := player.global_position
	player.buffer.press("shadow")
	await physics_frames(2)
	check(powers.has_shadow() and powers.shadow_position.distance_to(a) < 2.0 and is_instance_valid(powers.shadow), "the shadow button leaves the shadow where the player is")
	check(powers.shadow.is_inside_tree() and powers.shadow.get_child_count() > 0, "and it shows, a copy of the player")
	await _put(Vector2(900, 200), false, Vector2(150, 0))
	player.buffer.press("shadow")
	await physics_frames(1)
	check(player.global_position.distance_to(a) < 4.0 and player.velocity.length() < 1.0, "pressed again, the player is back at the shadow, at rest (%s)" % _local())
	check(not powers.has_shadow(), "and the shadow is gone")
	powers.place_shadow()
	powers._on_room_loaded("Garden_01")
	check(not powers.has_shadow(), "a room change takes the shadow away")
	powers.shadow_time = 0.2
	powers.place_shadow()
	await physics_frames(20)
	check(not powers.has_shadow(), "a shadow with shadow_time fades")
	powers.shadow_time = 0.0
	_forget("shadow")

# --- Slowed time ------------------------------------------------------------------------------------

func _slow_time() -> void:
	var powers := player.powers as MDSPlayerPowers
	var kit := game.get_node("Gameplay") as MDSGameplay
	powers.slow_duration = 1.0
	powers.slow_cooldown = 0.5
	await _put(Vector2(600, 540), true)
	player.buffer.press("time")
	await physics_frames(2)
	check(is_equal_approx(Engine.time_scale, 1.0), "slowed time: nothing before the ability is granted")
	player.buffer.clear()
	game.grant_ability("slow_time")
	# Running at full speed: how fast from a standstill.
	Input.action_press(&"move_right")
	await physics_frames(12)
	var normal := player.velocity.x
	var normal_x := _local().x
	await physics_frames(6)
	var normal_step := _local().x - normal_x
	_release_all()
	await _put(Vector2(600, 540), true)
	player.buffer.press("time")
	await physics_frames(1)
	check(powers.is_slowing() and is_equal_approx(Engine.time_scale, powers.slow_scale), "the time button slows the game (%.2f)" % Engine.time_scale)
	check_near(player.time_factor, 1.0 / powers.slow_scale, 0.01, "all but the player")
	var shot := MDSProjectile.fire(null, room, room.global_position + Vector2(300, 300), Vector2.RIGHT, MDSHitbox.Team.ENEMY, MDSAttackData.make("bolt", 1))
	shot.passes_walls = true
	Input.action_press(&"move_right")
	await physics_frames(12)
	check_near(player.velocity.x, normal, 6.0, "the player speeds up as fast as ever (%.0f, %.0f before)" % [player.velocity.x, normal])
	var x := _local().x
	var sx := shot.global_position.x
	await physics_frames(6)
	check_near(_local().x - x, normal_step, 3.0, "and covers as much ground a frame (%.1f px, %.1f before)" % [_local().x - x, normal_step])
	var shot_step := (shot.global_position.x - sx) / 6.0
	check_near(shot_step, 600.0 / 60.0 * powers.slow_scale, 0.6, "while a shot crawls (%.1f px a frame)" % shot_step)
	shot.queue_free()
	_release_all()
	# A hit-stop comes back to slowed time.
	kit.hitstop(60)
	check(Engine.time_scale < powers.slow_scale, "a hit-stop freezes it more")
	await get_tree().create_timer(0.15, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, powers.slow_scale), "and comes back to slowed time, not full speed (%.2f)" % Engine.time_scale)
	await physics_frames(int(powers.slow_duration * 60.0) + 2)
	check(not powers.is_slowing() and is_equal_approx(Engine.time_scale, 1.0) and is_equal_approx(player.time_factor, 1.0), "it ends after slow_duration")
	player.buffer.press("time")
	await physics_frames(1)
	check(not powers.is_slowing(), "and can't start again during the cooldown")
	await physics_frames(int(powers.slow_cooldown * 60.0) + 2)
	player.buffer.press("time")
	await physics_frames(1)
	check(powers.is_slowing(), "after the cooldown it can")
	player.buffer.press("time")
	await physics_frames(1)
	check(not powers.is_slowing() and is_equal_approx(Engine.time_scale, 1.0), "pressing it again ends it early")
	_forget("slow_time")
	Engine.time_scale = 1.0

# --- Thrown weapon ----------------------------------------------------------------------------------

func _weapons() -> Array:
	return get_tree().get_nodes_in_group(MDSHitbox.GROUP).filter(func(n: Node) -> bool: return n is MDSReturningWeapon and not n.is_queued_for_deletion())

func _throw() -> void:
	var c := player.attacks as MDSAttackController
	await _put(Vector2(600, 540), true)
	player.facing = 1
	player.buffer.press("throw")
	await physics_frames(2)
	check(_weapons().is_empty(), "throw: nothing before the ability is granted")
	player.buffer.clear()
	game.grant_ability("throw")
	var foe := _dummy(room.global_position + Vector2(720, 540))
	var foe_health := foe.get_node("Health") as MDSHealth
	var hp := foe_health.current
	player.buffer.press("throw")
	await physics_frames(2)
	var w := c.thrown
	check(is_instance_valid(w) and _weapons().size() == 1, "the throw button throws the weapon")
	check(w.direction.x > 0.9, "forward, with nothing held")
	player.buffer.press("throw")
	await physics_frames(2)
	check(_weapons().size() == 1, "one out at a time")
	var far := 0.0
	var turned := false
	for i in 60:
		await physics_frames(1)
		if not is_instance_valid(w):
			break
		far = maxf(far, w.global_position.x - player.global_position.x)
		turned = turned or w.leg == MDSReturningWeapon.Leg.BACK
	check(turned and far > w.throw_range * 0.85 if is_instance_valid(w) else turned, "out to its range and back (%.0f px)" % far)
	var caught := false
	for i in 120:
		await physics_frames(1)
		if not is_instance_valid(w):
			caught = true
			break
	check(caught and not is_instance_valid(c.thrown), "the player catches it")
	check(hp - foe_health.current == 2, "it hits on the way out and on the way back (%d)" % (hp - foe_health.current))
	foe.queue_free()
	# Into the wall: back from there.
	await _put(Vector2(250, 540), true)
	player.facing = -1
	player.buffer.press("throw")
	await physics_frames(1)
	w = c.thrown
	var at_wall := [false]
	w.turned.connect(func(wall: bool) -> void: at_wall[0] = wall)
	await physics_frames(20)
	check(at_wall[0], "a wall turns it back before its range")
	for i in 120:
		await physics_frames(1)
		if not is_instance_valid(w):
			break
	# Aimed up.
	Input.action_press(&"move_up")
	player.buffer.press("throw")
	await physics_frames(1)
	check(is_instance_valid(c.thrown) and c.thrown.direction.y < -0.9, "aimed up with up held")
	_release_all()
	for i in 150:
		await physics_frames(1)
		if not is_instance_valid(c.thrown):
			break
	_forget("throw")

## A target: an MDSHealth and an enemy MDSHurtbox, as a body.
func _dummy(at: Vector2, hp := 10) -> CharacterBody2D:
	var d := CharacterBody2D.new()
	d.collision_layer = 0
	d.collision_mask = 0
	var h := MDSHealth.new()
	h.name = "Health"
	h.stats = MDSCombatStats.make(hp)
	h.iframe_time = 0.0
	d.add_child(h)
	var hb := MDSHurtbox.make(MDSHurtbox.Team.ENEMY, Vector2(40, 60))
	hb.name = "Hurtbox"
	d.add_child(hb)
	var kb := MDSKnockback.new()
	kb.name = "Knockback"
	d.add_child(kb)
	room.add_child(d)
	d.global_position = at
	return d
