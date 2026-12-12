extends RefCounted
## The GPU tests' boss fight (see gpu_cases.gd): the boss moves demo's Showman fight played in a
## real window for a number of physics steps, then held still for the picture. Only with
## --fixed-fps 60, so the fight takes the same steps on each run.

const BOSS_DEMO := "res://examples/boss_moves_demo/game.tscn"
const BOSS_ROOM := "Showman"

## Whether every frame is a sixtieth of a second (--fixed-fps 60), looked at over a few frames.
static func _fixed_fps(node: Node) -> bool:
	return await load("res://tests/gpu/run_gpu.gd").call(&"frames_fixed", node)

## Plays the boss moves demo's Showman fight for [param ticks] physics steps in place of the
## fixture's picture, then pauses the game for the picture.
static func play(fixture: Node, _pipeline: Object, ticks: int) -> void:
	seed(57)
	MDSGameplaySetup.ensure_runtime_actions()
	for c in fixture.get_children():
		if c is CanvasItem or c is CanvasLayer:
			c.set(&"visible", false)
	(fixture.get(&"camera") as Camera2D).enabled = false
	var game := (load(BOSS_DEMO) as PackedScene).instantiate() as MDSWorldGame
	game.starting_room = BOSS_ROOM
	game.load_on_start = false
	game.fade_time = 0.0
	game.save_file = "user://gpu_boss_fight_save.json"
	game.exploration_file = ""
	fixture.add_child(game)
	await game.room_loaded
	# A still camera on the whole arena, in place of the one that follows the player.
	var rc := game.get_node_or_null(^"RoomCamera")
	if rc:
		rc.process_mode = Node.PROCESS_MODE_DISABLED
	# The arena floor, 800 x 450 px of it, where the player and the boss fight.
	var room := Rect2(game.world.get_origin(BOSS_ROOM), game.world.get_room_bounds(BOSS_ROOM).size)
	var view := fixture.get_viewport().get_visible_rect().size
	var cam := Camera2D.new()
	cam.position = Vector2(room.get_center().x, room.end.y - 250.0)
	cam.zoom = Vector2.ONE * (view.x / 800.0)
	fixture.add_child(cam)
	cam.make_current()
	fixture.set_meta(&"fixed_fps", await _fixed_fps(fixture))
	if game.player.get(&"health"):
		game.player.health.invulnerable = true
	for i in ticks:
		await fixture.get_tree().physics_frame
	# The fight, not the screens over it (the HUD, the map, the area's title).
	for layer in game.find_children("*", "CanvasLayer", true, false):
		if layer.get_children().any(func(n: Node) -> bool: return n is Control):
			(layer as CanvasLayer).visible = false
	fixture.get_tree().paused = true

static func check(fixture: Node, _pipeline: Object) -> String:
	fixture.get_tree().paused = false
	if not fixture.get_meta(&"fixed_fps", false):
		return "run with --fixed-fps 60: the fight must take the same steps on each run"
	var game: MDSWorldGame = null
	for c in fixture.get_children():
		if c is MDSWorldGame:
			game = c
	if not game or game.current_room != BOSS_ROOM or not game.room_node:
		return "the demo did not load %s" % BOSS_ROOM
	var boss := game.room_node.get_node_or_null(^"Boss") as Node2D
	var arena := game.room_node.get_node_or_null(^"Arena") as MDSBossArena
	if not boss or not arena or not arena.fighting:
		return "the fight did not start"
	var cam := fixture.get_viewport().get_camera_2d()
	if not cam:
		return "no camera"
	var view_size := fixture.get_viewport().get_visible_rect().size / cam.zoom
	var view := Rect2(cam.get_screen_center_position() - view_size / 2.0, view_size)
	if not view.grow(32.0).has_point(boss.global_position):
		return "the boss is not on screen (%s, the view %s)" % [boss.global_position, view]
	return ""

