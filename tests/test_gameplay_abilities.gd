extends "res://tests/test_case.gd"
## Gameplay Kit, phase 3: every movement ability is a state the player can't enter before
## MDSWorldGame.grant_ability() and can after (double jump, wall jump, cling grip, dash, air dash,
## slide, ledge grab, climb, swim, glide, fly, grapple, ground pound), and works: the dash goes at
## dash_speed, the wall jump pushes away from the wall, the cling grip sticks to a wall, slides
## down it, jumps up it with a jump press toward the wall and hops over its top, fly takes off, flies
## and runs out, the glide falls slowly, the grapple pulls toward its point;
## super_attack makes attacks break reinforced walls; the ability popup shows the ability gained.

const Fixture := preload("res://tests/game_fixture.gd")

var game: MDSWorldGame
var player: MDSPlayer
var room: Node2D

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
	var popup := MDSAbilityPopup.new()
	popup.pause_game = false
	game.get_node("UI").add_child(popup)
	add_child(game)
	await game.room_loaded
	room = game.room_node
	_geometry()
	await physics_frames(10)
	await _double_jump()
	await _wall_jump()
	await _cling_grip()
	await _dash()
	await _air_dash()
	await _slide()
	await _ledge_grab()
	await _climb()
	await _swim()
	await _glide()
	await _fly()
	await _grapple()
	await _ground_pound()
	await _super_attack()
	check(popup.is_showing() and popup._name.text != "", "the ability popup shows the last ability gained (%s)" % popup._name.text)
	_release_all()
	game.queue_free()
	await get_tree().process_frame

## A wall, a ledge block, vines, a pool hanging in the air and a grapple ring in Garden_01.
func _geometry() -> void:
	_block(Rect2(300, 0, 40, 576))
	_block(Rect2(700, 400, 100, 176))
	var vines := MDSClimbable.new()
	vines.size = Vector2(40, 400)
	vines.position = Vector2(1000, 300)
	room.add_child(vines)
	var pool := MDSSwimZone.new()
	pool.size = Vector2(300, 200)
	pool.position = Vector2(500, 150)
	room.add_child(pool)
	var ring := MDSGrapplePoint.new()
	ring.position = Vector2(600, 260)
	room.add_child(ring)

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

## Puts the player at [param at] (room-local) in the air, falling at [param fall_speed], or standing.
func _put(at: Vector2, standing := false, fall_speed := 120.0) -> void:
	_release_all()
	player.buffer.clear()
	player.global_position = room.global_position + at
	player.velocity = Vector2(0, fall_speed)
	player.machine.force(&"Fall")
	if standing:
		await physics_frames(30)
	else:
		await physics_frames(1)
		player.velocity = Vector2(0, fall_speed)
	player.on_landed()
	player.coyote_left = 0.0

## Blocked before the ability is granted, entered after: [param setup] puts the player in the
## situation, [param state] is tried.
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

func _double_jump() -> void:
	var setup := func() -> void:
		await _put(Vector2(150, 300))
		player.buffer.press("jump")
	if await _gate("double_jump", &"Jump", setup):
		await physics_frames(1)
		check(player.velocity.y < 0.0 and player.air_jumps_left == player.config.max_air_jumps - 1, "an air jump rises, using up an air jump")
	_forget("double_jump")

func _wall_jump() -> void:
	var setup := func() -> void:
		await _put(Vector2(340 + player.body_size.x * 0.5 + 2, 300))
		Input.action_press(&"move_left")
	if await _gate("wall_jump", &"WallSlide", setup):
		await physics_frames(10)
		check(player.machine.is_in(&"WallSlide") and player.velocity.y <= player.config.wall_slide_speed + 0.5, "sliding down the wall slowly (%.0f)" % player.velocity.y)
		player.buffer.press("jump")
		await physics_frames(2)
		check(player.velocity.x > 0.0 and player.velocity.y < 0.0, "a wall jump kicks up and away from the wall (%s)" % player.velocity)
	_forget("wall_jump")

func _cling_grip() -> void:
	var wall_x := 340 + player.body_size.x * 0.5 + 2
	var setup := func() -> void:
		await _put(Vector2(wall_x, 300))
		Input.action_press(&"move_left")
	if await _gate("cling_grip", &"WallCling", setup):
		var cling := player.machine.get_node(^"WallCling") as MDSPlayerWallClingState
		# Toward the wall, jump not held: sliding down slowly.
		await physics_frames(10)
		var y := player.global_position.y
		await physics_frames(10)
		var slid := player.global_position.y - y
		check(player.machine.is_in(&"WallCling") and slid > 1.0 and slid < player.config.cling_slide_speed * 0.4, "not climbing, it slides down the wall slowly (%.1f px)" % slid)
		check(cling.doing == &"slide", "and plays the slide animation (%s)" % cling.doing)
		# Toward the wall, a jump press: a jump up the wall, then gripping again where it tops out.
		var y0 := player.global_position.y
		var x0 := player.global_position.x
		player.buffer.press("jump")
		await physics_frames(3)
		check(player.machine.is_in(&"WallCling") and player.velocity.y < 0.0 and cling.doing == &"climb", "left (toward the wall) and jump jumps up the wall, still on it, with the climb animation (%s, %s)" % [player.velocity, cling.doing])
		var top := player.global_position.y
		var out := 0.0
		for i in 60:
			await physics_frames(1)
			top = minf(top, player.global_position.y)
			out = maxf(out, player.global_position.x - x0)
			if cling.doing != &"climb":
				break
		var rise := y0 - top
		var want := pow(player.config.cling_hop_velocity, 2.0) / (2.0 * player.config.gravity)
		check(player.machine.is_in(&"WallCling") and rise > want * 0.7 and rise < want * 1.3, "the jump rises about speed² / 2g (%.0f px of %.0f)" % [rise, want])
		var arc := player.config.cling_hop_arc
		check(out > arc * 0.7 and out < arc * 1.3, "it arcs out from the wall on the way up (%.1f px of %.0f)" % [out, arc])
		check(cling.doing != &"climb" and absf(player.global_position.x - x0) < 2.0 and player.touching_wall(-1), "and at its top it is back against the wall, gripping it (%s, %.1f px out)" % [cling.doing, player.global_position.x - x0])
		# Holding jump doesn't keep it going: each jump needs a press.
		Input.action_press(&"jump")
		await physics_frames(45)
		y = player.global_position.y
		await physics_frames(20)
		check(player.machine.is_in(&"WallCling") and player.global_position.y >= y, "jump held doesn't jump again (%.0f px)" % (player.global_position.y - y))
		Input.action_release(&"jump")
		# Two presses: two jumps, higher each time.
		y = player.global_position.y
		for n in 2:
			player.buffer.press("jump")
			await physics_frames(30)
		check(player.machine.is_in(&"WallCling") and player.global_position.y < y - want * 1.2, "a jump after a jump climbs further (%.0f px)" % (y - player.global_position.y))
		# Stopping: sliding down again.
		await physics_frames(10)
		y = player.global_position.y
		await physics_frames(10)
		check(player.machine.is_in(&"WallCling") and player.global_position.y > y, "stopping, it slides down again")
		# Down: sliding down fast.
		Input.action_press(&"move_down")
		y = player.global_position.y
		await physics_frames(10)
		check(player.machine.is_in(&"WallCling") and player.global_position.y > y + 20.0, "down slides down fast (%.0f px)" % (player.global_position.y - y))
		Input.action_release(&"move_down")
		# Up alone doesn't climb any more.
		Input.action_press(&"move_up")
		y = player.global_position.y
		await physics_frames(10)
		check(player.global_position.y >= y, "up alone doesn't climb")
		Input.action_release(&"move_up")
		# A jump press not toward the wall kicks off.
		Input.action_release(&"move_left")
		player.buffer.press("jump")
		await physics_frames(2)
		check(not player.machine.is_in(&"WallCling") and player.velocity.x > 0.0 and player.velocity.y < 0.0, "jump without pressing toward the wall kicks up and away from it without wall jump (%s)" % player.velocity)
		# Jumping onto the wall sticks, pressing nothing.
		_release_all()
		cling.regrip_at = 0
		await _put(Vector2(wall_x + 4, 300))
		player.velocity = Vector2(-200, -80)
		await physics_frames(6)
		check(player.machine.is_in(&"WallCling"), "flying into the wall in the air grips it, pressing nothing (%s)" % player.machine.get_state())
		# With cling_on_touch off, only pressing toward it grips.
		player.config.cling_on_touch = false
		await _put(Vector2(wall_x, 300))
		await physics_frames(3)
		check(not player.machine.is_in(&"WallCling"), "with cling_on_touch off, touching isn't enough")
		player.config.cling_on_touch = true
		await _put(Vector2(wall_x, 300))
		Input.action_press(&"move_left")
		await physics_frames(5)
		Input.action_release(&"move_left")
		Input.action_press(&"move_right")
		await physics_frames(3)
		check(not player.machine.is_in(&"WallCling"), "pressing away lets go")
		_release_all()
		cling.regrip_at = 0
		await _put(Vector2(700 - player.body_size.x * 0.5 - 2, 470))
		Input.action_press(&"move_right")
		var gripped := false
		for i in 120:
			await physics_frames(1)
			if player.machine.is_in(&"WallCling") and not gripped:
				gripped = true
			if gripped and player.machine.is_in(&"WallCling") and i % 20 == 0:
				player.buffer.press("jump")
			if gripped and not player.machine.is_in(&"WallCling"):
				break
		_release_all()
		await physics_frames(40)
		var at := player.global_position - room.global_position
		check(player.is_on_floor() and at.y < 400.0 and at.x > 700.0 and at.x < 800.0, "jumping past the top of a wall hops up onto it (%s)" % at)
		game.grant_ability("wall_jump")
		await _put(Vector2(wall_x, 300))
		Input.action_press(&"move_left")
		await physics_frames(5)
		check(player.machine.is_in(&"WallCling"), "with wall jump too, the grip comes before the slide")
		Input.action_release(&"move_left")
		player.buffer.press("jump")
		await physics_frames(1)
		check(player.machine.is_in(&"WallJump"), "and jump off it is a wall jump")
		game.abilities.erase("wall_jump")
	_forget("cling_grip")
	await physics_frames(20)

func _fly() -> void:
	var setup := func() -> void:
		await _put(Vector2(500, 540), true)
		player.on_landed()
		player.buffer.press("fly")
	if await _gate("fly", &"Fly", setup):
		var fly := player.machine.get_node(^"Fly") as MDSPlayerFlyState
		check_near(player.fly_left, player.config.fly_time, 0.05, "a flight starts with fly_time (%.2f s)" % player.fly_left)
		Input.action_press(&"move_up")
		var y := player.global_position.y
		await physics_frames(30)
		check(player.machine.is_in(&"Fly") and player.global_position.y < y - 60.0, "it takes off from the ground and flies up (%.0f px)" % (y - player.global_position.y))
		Input.action_release(&"move_up")
		Input.action_press(&"move_right")
		var x := player.global_position.x
		await physics_frames(20)
		check(player.global_position.x > x + 40.0 and absf(player.velocity.y) < 5.0, "and across, with no gravity (%s)" % player.velocity)
		Input.action_release(&"move_right")
		var left := player.fly_left
		check(left < player.config.fly_time - 0.5, "flying uses up the flight (%.2f s left)" % left)
		player.buffer.press("fly")
		await physics_frames(2)
		check(player.machine.is_in(&"Fall") and is_equal_approx(player.fly_left, left), "the fly button again ends it, keeping what is left (%.2f s)" % player.fly_left)
		# Running out, high up: falls, with the ending animation first.
		await _put(Vector2(500, 60), false, 0.0)
		player.fly_left = fly.ending_time + 0.1
		player.buffer.press("fly")
		await physics_frames(2)
		check(player.machine.is_in(&"Fly"), "a flight goes on with what is left")
		await physics_frames(10)
		check(fly.is_ending(), "the end of the flight plays the ending animation")
		await physics_frames(45)
		check(not player.machine.is_in(&"Fly") and player.fly_left <= 0.0, "it runs out after fly_time and the player falls (%s)" % player.machine.get_state())
		player.buffer.press("fly")
		await physics_frames(2)
		check(not player.machine.is_in(&"Fly"), "no flying again before landing")
		for i in 120:
			await physics_frames(1)
			if player.is_on_floor():
				break
		await physics_frames(2)
		check_near(player.fly_left, player.config.fly_time, 0.05, "landing fills the flight again")
	_forget("fly")
	await physics_frames(10)

func _dash() -> void:
	var setup := func() -> void:
		await _put(Vector2(500, 540), true)
		player.dash_cooldown_left = 0.0
		player.facing = 1
		player.buffer.press("dash")
	if await _gate("dash", &"Dash", setup):
		await physics_frames(2)
		check_near(player.velocity.x, player.config.dash_speed, 1.0, "the dash goes at dash_speed")
	await physics_frames(20)
	_forget("dash")

func _air_dash() -> void:
	var setup := func() -> void:
		await _put(Vector2(500, 250))
		player.dash_cooldown_left = 0.0
		player.buffer.press("dash")
	if await _gate("air_dash", &"AirDash", setup):
		await physics_frames(2)
		check(absf(player.velocity.x) > player.config.max_run_speed and player.velocity.y == 0.0 and player.air_dashes_left == player.config.air_dashes - 1, "straight across the air, one air dash used")
	await physics_frames(20)
	_forget("air_dash")

func _slide() -> void:
	var setup := func() -> void:
		await _put(Vector2(500, 540), true)
		Input.action_press(&"move_down")
		player.buffer.press("dash")
	var hurt := player.hurtbox.get_node(^"Shape") as CollisionShape2D
	var tall: float = hurt.shape.size.y
	var foot: float = hurt.position.y + tall * 0.5
	if await _gate("slide", &"Slide", setup):
		await physics_frames(2)
		check(is_equal_approx(hurt.shape.size.y, tall * 0.5) and hurt.position.y - hurt.shape.size.y * 0.5 >= 0.0, "...and so is its hurtbox, so it slides under a blade (%.0f of %.0f)" % [hurt.shape.size.y, tall])
		check(is_equal_approx(player.get_body_height(), 0.5) and absf(player.velocity.x) > player.config.max_run_speed, "the slide is half as tall and fast")
	_release_all()
	await physics_frames(40)
	check(is_equal_approx(player.get_body_height(), 1.0), "standing again after it")
	check(is_equal_approx(hurt.shape.size.y, tall) and is_equal_approx(hurt.position.y + hurt.shape.size.y * 0.5, foot), "...hurtbox and all")
	_forget("slide")

func _ledge_grab() -> void:
	var setup := func() -> void:
		await _put(Vector2(700 - player.body_size.x * 0.5 - 2, 420))
		Input.action_press(&"move_right")
	if await _gate("ledge_grab", &"LedgeGrab", setup):
		await physics_frames(5)
		check(player.machine.is_in(&"LedgeGrab") and player.velocity == Vector2.ZERO, "hanging on the ledge")
		Input.action_press(&"move_up")
		await physics_frames(30)
		check(player.global_position.y < room.global_position.y + 400.0 and player.global_position.x > room.global_position.x + 700.0, "and up onto it (%s)" % (player.global_position - room.global_position))
	_release_all()
	# A ceiling too low to stand under: no edge to climb.
	_block(Rect2(700, 400 - player.body_size.y * 0.8 - 40, 100, 40))
	await physics_frames(2)
	await _put(Vector2(700 - player.body_size.x * 0.5 - 2, 420))
	Input.action_press(&"move_right")
	var caught := false
	for i in 30:
		await physics_frames(1)
		caught = caught or player.machine.is_in(&"LedgeGrab")
	check(not caught, "no hanging on a ledge with no room to stand on it")
	room.get_child(-1).free()
	_release_all()
	_forget("ledge_grab")
	await physics_frames(20)

func _climb() -> void:
	var setup := func() -> void:
		await _put(Vector2(1000, 300))
		await physics_frames(2)
		Input.action_press(&"move_up")
	if await _gate("climb", &"Climb", setup):
		var y := player.global_position.y
		await physics_frames(10)
		check(player.global_position.y < y - 5.0 and player.machine.is_in(&"Climb"), "climbing up the vines")
	_forget("climb")
	await physics_frames(40)

func _swim() -> void:
	var setup := func() -> void:
		await _put(Vector2(500, 150), false, 0.0)
		await physics_frames(2)
	if await _gate("swim", &"Swim", setup):
		Input.action_press(&"move_up")
		var y := player.global_position.y
		await physics_frames(10)
		check(player.global_position.y < y and player.machine.is_in(&"Swim"), "swimming up in the water")
	_forget("swim")
	await physics_frames(40)

func _glide() -> void:
	var setup := func() -> void:
		await _put(Vector2(150, 100), false, 300.0)
		Input.action_press(&"jump")
		player.buffer.clear()
	if await _gate("glide", &"Glide", setup):
		await physics_frames(30)
		check(player.velocity.y <= player.config.glide_fall_speed + 0.5 and player.machine.is_in(&"Glide"), "gliding down slowly (%.0f)" % player.velocity.y)
		# The options' "Glide: press to toggle": a press starts it, jump isn't held, a press ends it.
		MDSPlayerGlideState.toggled = true
		await _put(Vector2(150, 100), false, 300.0)
		check(not player.machine.transition_to(&"Glide"), "toggled glide: not without a press")
		player.buffer.press("jump")
		check(player.machine.transition_to(&"Glide"), "toggled glide: a jump press starts it")
		await physics_frames(20)
		check(player.machine.is_in(&"Glide") and not Input.is_action_pressed(&"jump"), "and it goes on with jump let go")
		player.buffer.press("jump")
		await physics_frames(2)
		check(player.machine.is_in(&"Fall"), "the next press ends it (%s)" % player.machine.get_state())
		MDSPlayerGlideState.toggled = false
	_forget("glide")
	await physics_frames(40)

func _grapple() -> void:
	var setup := func() -> void:
		await _put(Vector2(480, 440))
		player.buffer.press("grapple")
	if await _gate("grapple", &"Grapple", setup):
		var d := player.global_position.distance_to(room.global_position + Vector2(600, 260))
		await physics_frames(4)
		check(player.global_position.distance_to(room.global_position + Vector2(600, 260)) < d - 40.0, "pulled toward the grapple ring")
		await _row_of_rings()
	_forget("grapple")
	await physics_frames(40)

## One ring above another: the next pull goes on up, not back to the ring just let go of.
func _row_of_rings() -> void:
	var state := player.machine.states[&"Grapple"] as MDSPlayerGrappleState
	var low := room.global_position + Vector2(600, 260)
	await _put(Vector2(600, 300))
	player.buffer.press("grapple")
	check(player.machine.transition_to(&"Grapple") and state.target.global_position == low, "a pull to the ring")
	await physics_frames(10)
	check(player.machine.get_state() != &"Grapple" and player.global_position.distance_to(low) < MDSPlayerGrappleState.LET_GO, "...which it reaches and lets go of")
	check(state.find_point() != null and state.find_point().global_position == low, "with no other ring, it can take the same one again")
	var high := MDSGrapplePoint.new()
	high.position = Vector2(600, 90)
	room.add_child(high)
	check(state.find_point() == high, "with one above, the next pull goes up to that")
	var beside := MDSGrapplePoint.new()
	beside.position = Vector2(600, 400)
	room.add_child(beside)
	check(state.find_point() == high, "...also with one below that is nearer")
	await _put(Vector2(600, 500), true)
	check(player.is_on_floor() and state.find_point() == beside, "on the ground it starts anew: the nearest")
	high.free()
	beside.free()

func _ground_pound() -> void:
	var setup := func() -> void:
		await _put(Vector2(500, 200))
		Input.action_press(&"move_down")
		player.buffer.press("dash")
	if await _gate("ground_pound", &"GroundPound", setup):
		await physics_frames(1)
		check_near(player.velocity.y, player.config.ground_pound_speed, 1.0, "slamming down at ground_pound_speed")
	_forget("ground_pound")
	await physics_frames(40)

func _super_attack() -> void:
	player.global_position = room.global_position + Vector2(500, 540)
	player.facing = 1
	await physics_frames(20)
	var wall := MDSBreakable.new()
	wall.kind = "reinforced"
	wall.size = Vector2(40, 100)
	room.add_child(wall)
	wall.global_position = player.global_position + Vector2(50, -20)
	await physics_frames(2)
	var info := MDSDamageInfo.make(1)
	info.breaks = PackedStringArray(["wall"])
	check(not wall.can_break_with(info), "a plain attack doesn't break a reinforced wall")
	var attacks := player.attacks as MDSAttackController
	attacks.start(attacks.ground_combo[0])
	await physics_frames(attacks.ground_combo[0].startup_frames + 2)
	check(not attacks.hitbox.extra_breaks.has("reinforced"), "without super_attack the attack doesn't list reinforced")
	attacks.cancel()
	check(attacks.is_armed() and attacks.can_attack(), "with no required_ability the player can attack")
	attacks.required_ability = "old_blade"
	check(not attacks.is_armed() and not attacks.can_attack(), "a weapon it hasn't found: it can't")
	game.grant_ability("old_blade")
	check(attacks.is_armed() and attacks.can_attack(), "once it has it, it can")
	attacks.required_ability = ""
	await physics_frames(30)
	check(is_instance_valid(wall) and not wall.is_queued_for_deletion(), "and the wall stands after the swing")
	game.grant_ability("super_attack")
	attacks.start(attacks.ground_combo[0])
	await physics_frames(attacks.ground_combo[0].startup_frames + 2)
	check(attacks.hitbox.extra_breaks.has("reinforced"), "with super_attack it does")
	await physics_frames(6)
	check(not is_instance_valid(wall) or wall.is_queued_for_deletion(), "and the swing breaks the reinforced wall")
