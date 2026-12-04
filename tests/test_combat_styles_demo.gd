extends "res://tests/test_case.gd"
## The combat styles demo (examples/combat_styles_demo, built by build_combat_styles_demo.gd),
## played: the gallery's enemies take their styles, and each arena's boss fights in its own, stays
## in the room and can be won.

const DEMO := "res://examples/combat_styles_demo"
const Builder := preload("res://examples/combat_styles_demo/build_combat_styles_demo.gd")

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	var world := MDSWorld.get_cached(DEMO + "/combat_styles_demo.mdsworld.json")
	check(world != null, "the world loads")
	if not world:
		return
	check(world.get_room_ids().size() == MDSCombatStyles.STYLE_IDS.size() + 1, "a gallery and a room for each style")
	var game := (load(DEMO + "/game.tscn") as PackedScene).instantiate() as MDSWorldGame
	game.save_file = TMP + "/combat_styles_demo_save.json"
	game.exploration_file = TMP + "/combat_styles_demo_exploration.json"
	add_child(game)
	await game.room_loaded
	game.player.health.invulnerable = true
	await physics_frames(5)
	check(game.current_room == Builder.GALLERY, "it starts in the gallery")
	var styled := 0
	for c in game.room_node.get_children():
		if c is MDSMoveEnemy and MDSCombatStyles.has((c as MDSMoveEnemy).style) and (c as MDSMoveEnemy).moves != null:
			styled += 1
	check(styled == MDSCombatStyles.STYLE_IDS.size(), "every style's enemy is there with its moves (%d)" % styled)
	for style in MDSCombatStyles.STYLE_IDS:
		await _fight(game, style)
	game.queue_free()
	await get_tree().process_frame

func _fight(game: MDSWorldGame, style: String) -> void:
	var id := Builder.room_of(style)
	game.load_room(id, "left1")
	await game.room_loaded
	game.player.health.invulnerable = true
	await physics_frames(10)
	var boss := game.room_node.get_node_or_null("Boss") as MDSMoveBoss
	check(boss != null, "%s has its boss" % id)
	if not boss:
		return
	var arena := game.room_node.get_node("Arena") as MDSBossArena
	check(arena.fighting and boss.fighting, "%s: the fight starts when the player is there" % id)
	check(boss.style == style and not boss.phases.is_empty(), "%s: it fights in its style" % id)
	await physics_frames(120)
	var room := Rect2(game.world.get_origin(id), Builder.ROOM).grow(60.0)
	check(room.has_point(boss.global_position), "%s: it stays in the room (%s)" % [id, boss.global_position])
	var hit := MDSDamageInfo.make(99999)
	hit.ignores_iframes = true
	boss.health.apply_damage(hit)
	await physics_frames(3)
	for partner in boss.partners:
		if is_instance_valid(partner) and not partner.dying:
			partner.health.apply_damage(hit)
	await physics_frames(3)
	check(arena.won and game.is_boss_defeated(boss.boss_name), "%s can be won" % id)
