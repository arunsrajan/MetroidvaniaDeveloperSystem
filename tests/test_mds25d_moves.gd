extends "res://tests/test_case.gd"
## The player's moves of MDS 2.5D: [MDS25DAirJumpState] jumps in the air while still rising, for the
## same air jumps; [MDS25DWallKickState] lets a wall jump come a moment late; [MDS25DSafeGround] and
## [MDS25DArenaKeep] look after where the player ends up.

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
	player = load(MDSPlayer.SCENE).instantiate()
	var air := MDS25DAirJumpState.new()
	air.name = "AirJump"
	player.get_node("StateMachine").add_child(air)
	var kick := MDS25DWallKickState.new()
	kick.name = "WallKick"
	player.get_node("StateMachine").add_child(kick)
	game.add_child(player)
	game.player = player
	add_child(game)
	await game.room_loaded
	room = game.room_node
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(40, 576)
	cs.shape = shape
	cs.position = Vector2(320, 288)
	b.add_child(cs)
	room.add_child(b)
	await physics_frames(5)
	await _air_jump()
	await _wall_kick(kick)
	await _safe_ground()
	await _arena_keep()
	_put(Vector2.ZERO)
	game.queue_free()
	await get_tree().process_frame

func _put(at: Vector2) -> void:
	for a in MDSGameplaySetup.ACTIONS:
		Input.action_release(a)
	player.buffer.clear()
	player.global_position = room.global_position + at
	player.velocity = Vector2(0, 60)
	player.machine.force(&"Fall")
	player.on_landed()
	player.coyote_left = 0.0

## In the air, rising from a jump off the ground.
func _rise() -> void:
	_put(Vector2(160, 300))
	Input.action_press(&"jump")
	await physics_frames(2)
	player.on_landed()
	player.coyote_left = 0.0
	player.buffer.clear()
	player.machine.force(&"Jump", {"keep_velocity": true})
	player.velocity = Vector2(0, -300)
	await physics_frames(3)

func _air_jump() -> void:
	await _rise()
	player.buffer.press("jump")
	await physics_frames(2)
	check(player.machine.is_in(&"Jump") and player.velocity.y > -300.0, "no jump in the air without the ability (%.0f)" % player.velocity.y)
	game.grant_ability("double_jump")
	await _rise()
	var before := player.velocity.y
	player.buffer.press("jump")
	await physics_frames(2)
	check(player.machine.is_in(&"AirJump") and player.velocity.y < before - 40.0, "with it, a jump while still rising (%.0f, then %.0f)" % [before, player.velocity.y])
	check(player.air_jumps_left == player.config.max_air_jumps - 1, "...which spends an air jump")
	while player.air_jumps_left > 0:
		player.air_jumps_left -= 1
	player.velocity.y = -200.0
	player.buffer.press("jump")
	await physics_frames(2)
	check(player.velocity.y >= -200.0, "...and none is left after the last")
	game.abilities.erase("double_jump")

func _wall_kick(kick: MDS25DWallKickState) -> void:
	game.grant_ability("wall_jump")
	var at := Vector2(340 + player.body_size.x * 0.5 + 2, 200)
	for wait: int in [2, 20]:
		_put(at)
		Input.action_press(&"move_left")
		await physics_frames(10)
		check(player.machine.is_in(&"WallSlide"), "on the wall")
		Input.action_release(&"move_left")
		Input.action_press(&"move_right")
		await physics_frames(wait)
		check(player.machine.is_in(&"Fall"), "...and off it")
		player.buffer.press("jump")
		await physics_frames(2)
		if wait * get_physics_process_delta_time() < kick.grace:
			check(player.machine.is_in(&"WallJump") and player.velocity.y < 0.0 and player.velocity.x > 0.0, "a jump pressed just after leaving a wall kicks off it (%s)" % player.velocity)
		else:
			check(player.machine.is_in(&"Fall"), "too late, it doesn't")
	game.abilities.erase("wall_jump")

func _safe_ground() -> void:
	var ledge := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(160, 40)
	cs.shape = shape
	ledge.add_child(cs)
	ledge.position = Vector2(700, 300)
	room.add_child(ledge)
	var keep := MDS25DSafeGround.new()
	player.add_child(keep)
	var top := room.global_position + Vector2(700, 280 - player.body_size.y * 0.5)
	var edge := top + Vector2(80 + player.body_size.x * 0.5 - 2, 0)
	_put(edge - room.global_position)
	player.velocity = Vector2.ZERO
	await physics_frames(2)
	check(not keep.holds(edge) and keep.holds(top), "a toe on a ledge isn't safe ground, its middle is")
	player.safe_position = edge
	await physics_frames(2)
	check(player.safe_position.x < edge.x - 8.0 and keep.holds(player.safe_position), "the spot moves in from the edge (%.0f px)" % (edge.x - player.safe_position.x))
	player.respawn_to_safe_ground()
	await physics_frames(20)
	check(player.is_on_floor() and player.global_position.y < top.y + 6.0, "put back there, the player stands")
	var stood := player.safe_position
	var streams := player.game.stream_rooms if player.game else false
	player.global_position = top - Vector2(0, 150)
	player.velocity = Vector2.ZERO
	await physics_frames(2)
	player.safe_position = player.global_position # as when a room loads
	await physics_frames(2)
	check(not player.is_on_floor() and absf(player.safe_position.y - top.y) < 6.0, "a room entered in the air: back to the ground below (%.0f px off)" % (player.safe_position.y - top.y))
	if player.game:
		player.game.stream_rooms = true
		keep._stood = stood
		player.safe_position = player.global_position
		await physics_frames(1)
		check(player.safe_position == stood, "...or, where rooms stream, to where the player last stood")
		player.game.stream_rooms = streams
	keep.queue_free()

func _arena_keep() -> void:
	var at := Vector2(3000, 300)
	var boss := MDSBoss.new()
	boss.boss_name = "Keeper"
	boss.uses_gravity = false
	boss.position = at + Vector2(200, 0)
	room.add_child(boss)
	var door := MDSArenaDoor.new()
	door.size = Vector2(56, 200)
	door.position = at - Vector2(300, 0)
	room.add_child(door)
	var arena := MDSBossArena.new()
	arena.position = at
	arena.size = Vector2(400, 300)
	arena.boss = boss
	arena.doors = [door] as Array[MDSArenaDoor]
	var keep := MDS25DArenaKeep.new()
	keep.patience = 0.1
	arena.add_child(keep)
	room.add_child(arena)
	var space := room.get_world_2d().direct_space_state
	var over := PhysicsRayQueryParameters2D.create(room.to_global(at - Vector2(0, 500)), room.to_global(at - Vector2(600, 500)), MDSGameplaySetup.bit("world"))
	_put(at)
	arena.start()
	await physics_frames(4)
	check(arena.fighting and door.is_closed and not space.intersect_ray(over).is_empty(), "in the fight there is no way over the closed door")
	for i in 20:
		_put(at - Vector2(500, 0))
		player.velocity = Vector2.ZERO
		await physics_frames(1)
	check(keep.waiting and not door.is_closed and space.intersect_ray(over).is_empty(), "outside all the same, the player finds it open")
	_put(at)
	await physics_frames(4)
	check(not keep.waiting and door.is_closed and not space.intersect_ray(over).is_empty(), "...and shut again once inside")
	arena.fighting = false
	await physics_frames(4)
	check(space.intersect_ray(over).is_empty(), "after the fight nothing is left of it")
	for n: Node in [arena, door, boss]:
		n.queue_free()
	await physics_frames(2)
