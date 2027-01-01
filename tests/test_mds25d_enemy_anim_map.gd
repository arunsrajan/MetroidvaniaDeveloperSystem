extends "res://tests/test_case.gd"
## The Animation map of an MDS25DModel under an enemy or a boss:
## - MDSEnemy.state_names(): the states it will make, read in the editor without changing it;
## - MDSEnemy.fight_animation_names(): the animation names its fight moves ask for;
## - the map lists those states, and the moves under Fight moves, each with an fps box;
## - a fight move playing on the model steps at its own frames a second.

const Anims := preload("res://tests/test_mds25d_model_anims.gd")

func _run() -> void:
	_states()
	_fight_names()
	_map()
	await _move_fps()

func _states() -> void:
	var e := MDSMoveEnemy.new()
	check(e.state_names() == PackedStringArray(["Waiting", "Fight", "Hurt", "Dead"]), "a move enemy's states, read before it has a state machine (%s)" % e.state_names())
	check(e.resume_state == &"", "...leaving resume_state as it was")
	e.wait_to_see = false
	check(e.state_names() == PackedStringArray(["Fight", "Hurt", "Dead"]), "...no Waiting when it doesn't wait to see the player")
	e.free()
	var b := MDSMoveBoss.new()
	check(b.state_names() == PackedStringArray(["Dormant", "Idle", "Stagger", "Dead", "Hurt"]), "a move boss's states (%s)" % b.state_names())
	check(b.fight == null, "...leaving its fight state as it was")
	b.free()
	var w := MDSWalker.new()
	check(w.state_names() == PackedStringArray(["Patrol", "Turn", "Chase", "Attack", "Hurt", "Dead"]), "a walker's states (%s)" % w.state_names())
	w.free()

func _fight_names() -> void:
	var e := MDSMoveEnemy.new()
	var lunge := MDSMoveDash.new()
	lunge.animation = &"lunge"
	e.moves = MDSMoveKit.seq([MDSMoveKit.pick([MDSMoveStrike.new(), lunge]), MDSMoveWait.of(0.5)])
	var names := e.fight_animation_names()
	check(names == PackedStringArray(["strike", "lunge", "wait"]), "a move enemy's moves give their animation names, a move's own over its kind (%s)" % names)
	e.moves = null
	e.style = "blade_dancer"
	check(not e.fight_animation_names().is_empty(), "...a style's moves when it has none of its own (%s)" % e.fight_animation_names())
	e.free()
	var b := MDSMoveBoss.new()
	var slam := MDSMoveStrike.new()
	slam.animation = &"slam"
	b.phases = [MDSMovePhase.of(1.0, MDSMoveKit.seq([slam, MDSMoveWait.of(1.0)]), 1.0, MDSMoveDash.new())]
	check(b.fight_animation_names() == PackedStringArray(["slam", "wait", "dash"]), "a boss's phases give theirs, its opening too (%s)" % b.fight_animation_names())
	b.on_death = MDSMoveSummon.new()
	check(b.fight_animation_names().has("summon"), "...and what it does when it dies (%s)" % b.fight_animation_names())
	b.on_death = null
	b.phases = []
	b.recipe = "showman"
	var shown := b.fight_animation_names()
	check(not shown.is_empty() and b.phases.is_empty(), "...a recipe's, without setting the boss up (%s)" % shown)
	b.free()

func _prop(m: Object, name: String) -> Dictionary:
	for p in m.get_property_list():
		if p.name == name:
			return p
	return {}

func _map() -> void:
	var e := MDSMoveEnemy.new()
	var lunge := MDSMoveDash.new()
	lunge.animation = &"lunge"
	e.moves = MDSMoveKit.seq([MDSMoveStrike.new(), lunge])
	var m := MDS25DModel.new()
	e.add_child(m)
	m.model = Anims.make_model()
	check(m.movement_states() == PackedStringArray(["Waiting", "Fight", "Hurt", "Dead"]), "under a move enemy the map lists its own states (%s)" % m.movement_states())
	check(_prop(m, "animation_map/Patrol").is_empty() and _prop(m, "animation_map/Attack").is_empty(), "...not a walker's, and no Attack row")
	check(m.fight_moves() == PackedStringArray(["strike", "lunge"]), "its fight moves are listed (%s)" % m.fight_moves())
	var names: Array = m.get_property_list().map(func(p: Dictionary) -> String: return p.name)
	var at := names.find("Fight moves")
	check(at >= 0 and names[at + 1] == "animation_map/moves/strike" and names[at + 2] == "animation_map/moves/strike fps", "...under Fight moves, each with an animation and an fps box")
	m.set(&"animation_map/moves/lunge", "Runner|Sprint")
	m.set(&"animation_map/moves/lunge fps", 15)
	m.set(&"animation_map/Fight", "Runner|Breathing")
	check(m.animations == {"lunge": "Runner|Sprint", "Fight": "Runner|Breathing"}, "a move's pick is kept by its animation name (%s)" % m.animations)
	check(m.animation_fps_by_state == {"lunge": 15}, "...and its frames a second")
	check(m.get(&"animation_map/moves/lunge") == "Runner|Sprint" and m.get(&"animation_map/moves/lunge fps") == 15, "...and read back")
	check(not "lunge" in m.movement_states(), "a mapped move stays out of the states")
	e.free()

	var b := MDSMoveBoss.new()
	var mb := MDS25DModel.new()
	b.add_child(mb)
	check(not _prop(mb, "animation_map/Dormant fps").is_empty() and not _prop(mb, "animation_map/Stagger fps").is_empty(), "under a move boss its own states have fps boxes, the built-in figure's too")
	b.free()

func _move_fps() -> void:
	var body := Anims.FakeBody.new()
	add_child(body)
	var m := MDS25DModel.new()
	m.model = Anims.make_model()
	m.animations = {"Idle": "Runner|Breathing", "lunge": "Runner|Sprint"}
	m.animation_fps_by_state = {"lunge": 10}
	body.add_child(m)
	RenderingServer.frame_pre_draw.disconnect(m._on_pre_draw)
	m.set_process(false)
	var ap := m.player
	var lunge := MDSMoveDash.new()
	lunge.animation = &"lunge"
	m._on_move_started(lunge, &"lunge", 0.5, 0.25)
	check(ap.current_animation == "Runner|Sprint", "the move plays its mapped animation (%s)" % ap.current_animation)
	var start := ap.current_animation_position
	m.sync(0.06)
	check(is_equal_approx(ap.current_animation_position, start), "a move at its own 10 a second holds the pose for less than 0.1 s")
	m.sync(0.04)
	check(ap.current_animation_position > start + 0.01, "...and moves on after a whole frame (%s)" % ap.current_animation_position)
	m._on_move_ended(lunge)
	body.queue_free()
	await get_tree().process_frame
