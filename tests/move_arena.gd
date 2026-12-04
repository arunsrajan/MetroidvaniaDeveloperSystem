extends "res://tests/test_case.gd"
## A walled room with a player for move tests: test_move_library, test_combat_styles and
## test_new_moves extend this.

const ROOM := Rect2(0, 0, 1600, 720)
const FLOOR_Y := 720.0

var stage: Node2D
var player: CharacterBody2D
var player_hurt: MDSHurtbox
var player_hits := 0

func clear_stage() -> void:
	if is_instance_valid(stage):
		stage.queue_free()
		stage = null

func make_stage(player_at := Vector2(500, FLOOR_Y - 40.0)) -> void:
	clear_stage()
	await get_tree().process_frame
	stage = Node2D.new()
	stage.name = "Stage"
	add_child(stage)
	wall(Rect2(-100, FLOOR_Y, ROOM.size.x + 200.0, 100))
	wall(Rect2(-100, -100, ROOM.size.x + 200.0, 100))
	wall(Rect2(-100, -100, 100, FLOOR_Y + 200.0))
	wall(Rect2(ROOM.size.x, -100, 100, FLOOR_Y + 200.0))
	player = CharacterBody2D.new()
	player.name = "Player"
	player.add_to_group(&"player")
	player.collision_layer = 0
	player.collision_mask = MDSGameplaySetup.bit("world")
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(30, 60)
	shape.shape = box
	player.add_child(shape)
	var h := MDSHealth.new()
	h.name = "Health"
	h.stats = MDSCombatStats.make(100000)
	h.iframe_time = 0.0
	player.add_child(h)
	player_hurt = MDSHurtbox.make(MDSHurtbox.Team.PLAYER, Vector2(30, 60))
	player_hits = 0
	player.add_child(player_hurt)
	player_hurt.hurt.connect(func(_i: MDSDamageInfo) -> void: player_hits += 1)
	stage.add_child(player)
	player.global_position = player_at

func wall(r: Rect2) -> void:
	var b := StaticBody2D.new()
	b.collision_layer = MDSGameplaySetup.bit("world")
	var cs := CollisionShape2D.new()
	var s := RectangleShape2D.new()
	s.size = r.size
	cs.shape = s
	b.add_child(cs)
	stage.add_child(b)
	b.global_position = r.get_center()

## A boss that does nothing until it is given a move with [method MDSMoveState.pending].
func idle_boss(at := Vector2(1100, FLOOR_Y - 50.0)) -> MDSMoveBoss:
	var b := MDSMoveBoss.new()
	b.name = "Boss"
	b.phases = [MDSMovePhase.of(1.0, MDSMoveWait.of(60.0))]
	stage.add_child(b)
	b.global_position = at
	b.home = at
	b.fight._context().arena = ROOM
	b.health.invulnerable = false
	b.start_fight()
	return b

## A still enemy holding a context, to run a move on by hand.
func holder(at := Vector2(1000, FLOOR_Y - 40.0)) -> MDSMoveEnemy:
	var e := MDSMoveEnemy.new()
	e.name = "Holder"
	e.moves = MDSMoveWait.of(60.0)
	e.wait_to_see = false
	stage.add_child(e)
	e.global_position = at
	e.home = at
	return e

## Runs [param move] on [param ctx] until it ends or [param frames] pass: the frames it took.
func run_move(move: MDSMove, ctx: MDSMoveContext, frames := 300, each := Callable()) -> int:
	move.begin(ctx)
	var used := 0
	for i in frames:
		used += 1
		if ctx.step(move, 1.0 / 60.0) != MDSMove.Status.RUNNING:
			break
		if each.is_valid():
			each.call()
		await get_tree().physics_frame
	move.end(ctx)
	return used

func count(kind: Script) -> int:
	var n := 0
	if not is_instance_valid(stage):
		return n
	for c in stage.get_children():
		if is_instance_of(c, kind) and not c.is_queued_for_deletion():
			n += 1
	return n

## The errors MDSFightCheck finds in [param phases] or [param root].
func errors(phases: Array, root: Object = null) -> Array:
	return MDSFightCheck.check(phases, root).filter(func(f: Dictionary) -> bool: return f["level"] == MDSFightCheck.Level.ERROR)
