extends "res://tests/test_case.gd"
## Characters' animations: cutting spritesheets, the nearest animation for a missing one, the built-in
## look without any, and what enemies, bosses and the player show as they move, attack and are hurt.

const FLOOR_Y := 600.0
const WORK := TMP + "/character_animations"

var stage: Node2D

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	DirAccess.make_dir_recursive_absolute(WORK)
	_sheets()
	_resolve()
	_files()
	await _default_look()
	await _enemy_moves()
	await _fit()
	await _patterns()
	await _hurt_and_dead()
	await _boss()
	await _player()
	await _player_attacks()
	_document()
	_document_moves()
	await _dialog()
	if is_instance_valid(stage):
		stage.queue_free()
	await get_tree().process_frame

# --- Helpers --------------------------------------------------------------------------------------

func _texture(size := Vector2i(128, 64)) -> Texture2D:
	return ImageTexture.create_from_image(Image.create(size.x, size.y, false, Image.FORMAT_RGBA8))

func _sheet() -> MDSSpriteSheet:
	return MDSSpriteSheet.make(_texture(), Vector2i(32, 32))

## Four frames at 10 fps (0.4 s) for each key.
func _animations(keys: Array, timing := MDSAnimationClip.Timing.OWN_FPS) -> MDSCharacterAnimations:
	var a := MDSCharacterAnimations.new()
	var s := _sheet()
	a.sheets = [s]
	var clips: Array[MDSAnimationClip] = []
	for k: StringName in keys:
		clips.append(MDSAnimationClip.make(k, s, PackedInt32Array([0, 1, 2, 3]), 10.0, not MDSAnimationKeys.is_one_shot(k), timing))
	a.clips = clips
	return a

func _stage() -> void:
	if is_instance_valid(stage):
		stage.queue_free()
		await get_tree().process_frame
	stage = Node2D.new()
	add_child(stage)
	var b := StaticBody2D.new()
	b.collision_layer = MDSGameplaySetup.bit("world")
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(4000, 100)
	cs.shape = r
	b.add_child(cs)
	stage.add_child(b)
	b.position = Vector2(0, FLOOR_Y + 50.0)

func _enemy(moves: MDSMove, a: MDSCharacterAnimations) -> MDSMoveEnemy:
	var e := MDSMoveEnemy.new()
	e.moves = moves
	e.wait_to_see = false
	e.animations = a
	e.respawn = MDSEnemy.Respawn.ON_ROOM_LOAD
	stage.add_child(e)
	e.global_position = Vector2(0, FLOOR_Y - 20.0)
	return e

# --- Data -----------------------------------------------------------------------------------------

func _sheets() -> void:
	var s := _sheet()
	check(s.grid() == Vector2i(4, 2) and s.frame_count() == 8, "a 128x64 sheet of 32 px cells has 4x2 frames (%s)" % s.grid())
	check(s.region(5) == Rect2i(32, 32, 32, 32), "frames go left to right, then down (%s)" % s.region(5))
	check(s.region(8) == Rect2i() and s.region(-1) == Rect2i(), "there is no frame past the last or before the first")
	check(s.frame_at(Vector2(40, 40)) == 5 and s.frame_at(Vector2(400, 4)) == -1, "it finds the frame at a place")
	var spaced := MDSSpriteSheet.make(_texture(Vector2i(70, 36)), Vector2i(32, 32), Vector2i(2, 2), Vector2i(2, 2))
	check(spaced.frame_count() == 2 and spaced.region(1) == Rect2i(36, 2, 32, 32), "margin and separation are skipped (%s)" % spaced.region(1))
	var partial := MDSSpriteSheet.make(_texture(Vector2i(80, 40)), Vector2i(32, 32))
	check(partial.grid() == Vector2i(2, 1), "a cell that is cut off is no frame (%s)" % partial.grid())
	s.set_grid(8, 4)
	check(s.cell == Vector2i(16, 16), "columns and rows give the cell (%s)" % s.cell)
	check(s.row_frames(1) == PackedInt32Array([8, 9, 10, 11, 12, 13, 14, 15]), "a row's frames")
	check(MDSSpriteSheet.new().frame_count() == 0, "a sheet without a picture has no frames")

	var a := _animations([&"idle"])
	check(a.get_frames().get_frame_count(&"idle") == 4 and is_equal_approx(a.get_length(&"idle"), 0.4), "a clip becomes an animation")
	a.get_clip(&"idle").frames = PackedInt32Array([0, 99, -1])
	check(a.get_frames().get_frame_count(&"idle") == 1, "frames that aren't there are left out, and a change is seen")
	a.get_clip(&"idle").frames = PackedInt32Array([99])
	check(not a.is_usable(), "a clip without a frame is none")
	a.get_clip(&"idle").frames = PackedInt32Array([0])
	a.sheets[0].texture = null
	check(not a.is_usable(), "nor is one whose picture is missing")

	var own := MDSCharacterAnimations.new()
	var sf := SpriteFrames.new()
	sf.add_animation(&"run")
	sf.add_frame(&"run", _texture())
	sf.add_animation(&"twirl")
	sf.add_frame(&"twirl", _texture())
	own.frames = sf
	var c := MDSAnimationClip.new()
	c.key = &"strike"
	c.animation = &"twirl"
	own.clips = [c]
	check(own.has_key(&"run") and own.has_key(&"strike") and not own.has_key(&"default"), "SpriteFrames made in Godot work too")

func _resolve() -> void:
	var a := _animations([&"idle", &"dash"])
	check(a.resolve(&"air_dash") == &"dash", "an air dash shows the dash")
	check(a.resolve(&"nothing_like_it") == &"idle", "what isn't known shows idle")
	check(a.resolve(&"air_dash", false) == &"", "without a stand-in there is none")
	a.fallbacks = {"swim": "dash"}
	check(a.resolve(&"swim") == &"dash", "a character can say what stands in")
	a.fallbacks = {"a": "b", "b": "a"}
	check(a.resolve(&"a") == &"idle", "stand-ins going round in a circle end at idle")
	check(_animations([&"walk"]).resolve(&"dead") == &"walk", "without an idle, the first there is")
	check(_animations([&"attack"]).resolve(&"attack_slash_2") == &"attack", "any attack shows the attack")
	var only := _animations([&"idle"])
	for n in MDSPlayer.STATE_NAMES:
		check(only.resolve(MDSAnimationKeys.of_state(n)) == &"idle", "player state %s shows something" % n)
	for n in MDSAnimationKeys.MOVES:
		check(only.resolve(n) == &"idle", "move %s shows something" % n)
	check(MDSMoveStrike.new().animation_key() == &"strike" and MDSMoveCue.new().animation_key() == &"", "a move has the animation of its kind")
	for m: MDSMove in [MDSMoveSequence.new(), MDSMovePick.new(), MDSMoveRepeat.new(), MDSMoveParallel.new()]:
		check(m.animation_key() == &"", "a move that holds moves has none")
	for m: MDSMove in [MDSMoveStrike.new(), MDSMoveDash.new(), MDSMoveLeap.new(), MDSMoveFly.new(), MDSMoveVanish.new(), MDSMoveShoot.new(), MDSMoveZones.new(), MDSMoveSummon.new(), MDSMoveGuard.new(), MDSMoveWait.new()]:
		check(m.animation_key() in MDSAnimationKeys.MOVES, "%s is a kind of move" % m.animation_key())

func _files() -> void:
	var a := MDSCharacterAnimations.new()
	var s := MDSSpriteSheet.make(load("res://asset_packs/mossgrove/characters/player.png"), Vector2i(16, 16))
	a.sheets = [s]
	a.clips = [MDSAnimationClip.make(&"idle", s, PackedInt32Array([0, 1]))]
	var path := WORK + "/a.tres"
	check(ResourceSaver.save(a, path) == OK, "it saves")
	var back := load_fresh(path) as MDSCharacterAnimations
	check(back.get_frames().get_frame_count(&"idle") == 2, "and loads")
	back.clips[0].frames = PackedInt32Array([0])
	check(back.get_frames().get_frame_count(&"idle") == 1, "a loaded clip still tells of its changes")
	check(FileAccess.get_file_as_string(path).length() < 4000, "its pictures are linked, not packed into it")

# --- Enemies --------------------------------------------------------------------------------------

func _default_look() -> void:
	await _stage()
	var plain := _enemy(MDSMoveWait.of(1.0), null)
	var empty := _enemy(MDSMoveWait.of(1.0), MDSCharacterAnimations.new())
	await physics_frames(3)
	check(not plain.sprite and not plain.has_node(^"Visual") and not plain.shows_animations(), "an enemy without animations draws itself")
	check(not empty.sprite and not empty.shows_animations(), "so does one whose animations are empty")
	plain.animations = _animations([&"idle"])
	check(plain.sprite != null and plain.shows_animations(), "it shows animations once it has some")
	plain.animations = null
	check(plain.sprite == null and not plain.has_node(^"Visual"), "and draws itself again without")
	var walker := MDSWalker.new()
	walker.animations = _animations([&"idle", &"walk"])
	stage.add_child(walker)
	await physics_frames(3)
	check(walker.sprite and walker.sprite.showing == &"walk", "any enemy takes them: a walker's patrol is its walk")
	var own := MDSMoveEnemy.new()
	var visual := Sprite2D.new()
	visual.name = "Visual"
	own.add_child(visual)
	own.animations = _animations([&"idle"])
	stage.add_child(own)
	check(own.sprite == null and own.get_node(^"Visual") == visual, "a Visual of its own stays")
	var p := MDSPlayer.build()
	p.position = Vector2(300, FLOOR_Y - 40.0)
	stage.add_child(p)
	check(p.visual is MDSPlayerVisual, "a player without animations keeps its look")

func _enemy_moves() -> void:
	await _stage()
	var strike := MDSMoveStrike.of(0.1, Vector2(10, 10), Vector2.ZERO)
	var special := MDSMoveStrike.of(0.1, Vector2(10, 10), Vector2.ZERO)
	special.animation = &"slash"
	var gone := MDSMoveStrike.of(0.1, Vector2(10, 10), Vector2.ZERO)
	gone.animation = &"not_there"
	for e: Array in [[strike, &"strike"], [special, &"slash"], [gone, &"strike"]]:
		var enemy := _enemy(MDSMoveSequence.of([e[0], MDSMoveWait.of(5.0)] as Array[MDSMove]), _animations([&"idle", &"strike", &"slash"]))
		await physics_frames(4)
		check(enemy.sprite.showing == e[1], "a move shows its own animation, else its kind's (%s, want %s)" % [enemy.sprite.showing, e[1]])
		await physics_frames(50)
		check(enemy.sprite.showing == &"idle", "and it stands idle after (%s)" % enemy.sprite.showing)
		enemy.queue_free()
	var left := _enemy(MDSMoveWait.of(5.0), _animations([&"idle"]))
	left.facing = -1
	left.moves.face_player = false
	await get_tree().process_frame
	await get_tree().process_frame
	check(left.sprite.flip_h, "art facing right is flipped to face left")
	left.animations.art_faces_right = false
	left.animations.offset = Vector2(5, 3)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not left.sprite.flip_h and left.sprite.position == Vector2(-5, 3), "art facing left isn't, and its offset turns with it (%s)" % left.sprite.position)
	var old := _enemy(special, null)
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	var anim := Animation.new()
	anim.length = 5.0
	lib.add_animation(&"slash", anim)
	player.add_animation_library(&"", lib)
	old.add_child(player)
	await physics_frames(4)
	check(player.current_animation == "slash", "an AnimationPlayer still plays a move's animation")

func _fit() -> void:
	await _stage()
	var strike := MDSMoveStrike.of(0.3, Vector2(10, 10), Vector2.ZERO, 1, 0.35)
	strike.active = 0.15
	var e := _enemy(MDSMoveSequence.of([strike, MDSMoveWait.of(9.0)] as Array[MDSMove]), _animations([&"idle", &"strike"], MDSAnimationClip.Timing.FIT))
	await physics_frames(4)
	check_near(0.4 / e.sprite.speed_scale, 0.8, 0.001, "a fitted animation lasts as long as its move")
	var hit := -1
	for i in 60:
		if e.has_node(^"MoveHitbox") and (e.get_node(^"MoveHitbox") as MDSHitbox).active:
			hit = i
			break
		await physics_frames(1)
	check(hit > 8 and hit < 22, "its hit comes when the move says (%d frames)" % hit)
	var ctx := (e.machine.current as MDSMoveState)._context()
	ctx.speed_scale = 1.5
	ctx.show_move(strike)
	check_near(0.4 / e.sprite.speed_scale, 0.8 / 1.5, 0.001, "and speeds up with the phase")
	ctx.hide_move(strike)
	e.queue_free()
	var own := _enemy(strike, _animations([&"idle", &"strike"]))
	await physics_frames(4)
	check_near(own.sprite.speed_scale, 1.0, 0.001, "otherwise it plays at its own fps")

func _patterns() -> void:
	await _stage()
	var e := _enemy(MDSMoveWait.of(60.0), _animations([&"idle", &"strike", &"dash"]))
	await physics_frames(3)
	var dash := MDSMoveDash.new()
	var strike := MDSMoveStrike.new()
	e.sprite.set_action(&"dash", dash)
	e.sprite.set_action(&"strike", strike)
	check(e.sprite.showing == &"strike", "of moves run together the last to start shows")
	e.sprite.release(strike)
	check(e.sprite.showing == &"dash", "then the other again (%s)" % e.sprite.showing)
	e.sprite.set_action(&"strike", strike)
	e.sprite.release(dash)
	check(e.sprite.showing == &"strike", "one that ends underneath changes nothing")
	e.sprite.release(strike)
	check(e.sprite.showing == &"idle" and not e.sprite.has_action(), "and idle when both have ended")
	e.sprite.set_action(&"dash", dash)
	check(not e.sprite.set_action(&"wait", MDSMoveWait.new()) and e.sprite.showing == &"dash", "a wait without an animation leaves what plays")
	# A reaction cuts in.
	var react := MDSMoveStrike.of(0.5, Vector2(10, 10), Vector2.ZERO)
	react.when = [MDSMoveCondition.make(MDSMoveCondition.Kind.ALWAYS)]
	var f := _enemy(MDSMoveWait.of(60.0), _animations([&"idle", &"strike"]))
	await physics_frames(3)
	(f.machine.current as MDSMoveState).reactions = [react]
	await physics_frames(3)
	check(f.sprite.showing == &"strike", "a reaction shows its animation")

func _hurt_and_dead() -> void:
	await _stage()
	var e := _enemy(MDSMoveStrike.of(5.0, Vector2(10, 10), Vector2.ZERO), _animations([&"idle", &"strike", &"hurt", &"dead"], MDSAnimationClip.Timing.FIT))
	await physics_frames(4)
	check(e.sprite.showing == &"strike" and e.health.get_visual() == e.sprite, "hits flash its sprite")
	e.machine.force(&"Hurt")
	check(e.sprite.showing == &"hurt", "being hurt shows over a move")
	e.health.take_damage(100)
	check(e.sprite.showing == &"dead", "dying shows")
	check_near(0.4 / e.sprite.speed_scale, e.dead_time, 0.001, "for as long as it takes to fade")

func _boss() -> void:
	await _stage()
	var b := MDSMoveBoss.new()
	b.wake_range = 0.0
	b.animations = _animations([&"idle", &"dormant", &"stagger", &"roar", &"strike"])
	var second := MDSMovePhase.of(0.5, MDSMoveWait.of(5.0))
	second.enter_animation = &"roar"
	b.phases = [MDSMovePhase.of(1.0, MDSMoveStrike.of(5.0, Vector2(10, 10), Vector2.ZERO)), second]
	stage.add_child(b)
	b.global_position = Vector2(0, FLOOR_Y - 48.0)
	await physics_frames(2)
	check(b.sprite.showing == &"dormant", "a boss waits dormant (%s)" % b.sprite.showing)
	b.start_fight()
	await physics_frames(3)
	check(b.sprite.showing == &"strike", "then fights (%s)" % b.sprite.showing)
	b._on_staggered()
	check(b.sprite.showing == &"stagger", "a stagger shows")
	b.health.take_damage(b.health.get_max() * 0.6)
	check(b.phase_index == 1 and b.sprite.showing == &"roar", "a phase's enter animation shows (%s)" % b.sprite.showing)
	for i in 180:
		if b.machine.is_in(&"Idle"):
			break
		await physics_frames(1)
	await physics_frames(2)
	check(b.sprite.showing == &"idle", "then it fights on (%s)" % b.sprite.showing)
	var partner := MDSMoveBoss.new()
	stage.add_child(partner)
	b.add_partner(partner)
	check(partner.sprite != null and partner.animations == b.animations, "a partner looks like it")

# --- The player -----------------------------------------------------------------------------------

func _add_player(a: MDSCharacterAnimations) -> MDSPlayer:
	var p := MDSPlayer.instantiate_default()
	p.animations = a
	p.position = Vector2(0, FLOOR_Y - 32.0)
	stage.add_child(p)
	return p

func _player() -> void:
	await _stage()
	var p := _add_player(_animations([&"idle", &"run", &"jump", &"dash", &"hurt"]))
	await physics_frames(10)
	var sprite := p.visual as MDSCharacterSprite
	check(sprite != null and p.get_node(^"Visual") == sprite and sprite.showing == &"idle", "the player shows its animations")
	p.facing = -1
	await physics_frames(2)
	check(sprite.flip_h, "and faces its way")
	p.machine.force(&"Jump")
	check(sprite.showing == &"jump", "a state shows its animation")
	p.machine.force(&"AirDash")
	check(sprite.showing == &"dash", "or the nearest")
	p.animations = null
	check(p.visual is MDSPlayerVisual and p.get_node(^"Visual") == p.visual, "without animations the built-in look is back")
	p.animations = _animations([&"idle"])
	check(p.visual is MDSCharacterSprite, "and away again")

	var path := WORK + "/project.tres"
	ResourceSaver.save(_animations([&"idle"]), path)
	var key := MDSGameplaySetup.PREFIX + "look/player_animations"
	ProjectSettings.set_setting(key, path)
	var q := _add_player(null)
	check(q.visual is MDSCharacterSprite, "the project's animations are every player's")
	ProjectSettings.set_setting(key, "")
	var r := MDSPlayer.new()
	var old := AnimatedSprite2D.new()
	old.name = "Visual"
	r.add_child(old)
	r.animations = null
	stage.add_child(r)
	check(r.visual == old, "an AnimatedSprite2D of your own stays")
	var built := MDSPlayer.build()
	check(built.visual is MDSPlayerVisual, "a player built to be saved keeps the plain parts")
	built.free()

func _player_attacks() -> void:
	await _stage()
	var p := _add_player(_animations([&"idle", &"run", &"hurt", &"attack", &"attack_slash_2", &"parry"], MDSAnimationClip.Timing.FIT))
	await physics_frames(10)
	var sprite := p.visual as MDSCharacterSprite
	var c := p.attacks as MDSAttackController
	c.start(c.ground_combo[0])
	check(sprite.showing == &"attack", "an attack shows over the state")
	check_near(0.4 / sprite.speed_scale, c.ground_combo[0].total_time(), 0.001, "for as long as it lasts")
	p.machine.force(&"Run")
	check(sprite.showing == &"attack", "running doesn't hide it")
	c.start(c.ground_combo[1])
	check(sprite.showing == &"attack_slash_2", "each attack can have its own")
	await physics_frames(40)
	check(not sprite.has_action() and sprite.showing in [&"idle", &"run"], "then back to the state (%s)" % sprite.showing)
	c.start(c.charge_attack)
	p.machine.force(&"Hurt")
	check(sprite.showing == &"hurt", "being hurt shows over an attack")
	p.machine.force(&"Idle")
	c.cancel()
	c.parried.emit(null)
	check(sprite.showing == &"parry", "a parry shows")
	await get_tree().create_timer(0.8).timeout
	check(sprite.showing == &"idle", "once (%s)" % sprite.showing)

# --- The editor -----------------------------------------------------------------------------------

func _document() -> void:
	var doc := MDSCharacterAnimationDocument.new()
	var e := MDSMoveEnemy.new()
	doc.open(e)
	var keys: Array = doc.rows().map(func(r: Dictionary) -> StringName: return r["key"])
	for k: StringName in [&"idle", &"hurt", &"dead", &"waiting", &"strike", &"dash"]:
		check(k in keys, "an enemy has a row for %s" % k)
	check(doc.status(&"idle") == "Built-in", "without animations the rows are built in (%s)" % doc.status(&"idle"))
	check(doc.ensure(), "animations are made on demand")
	var sheet := doc.add_sheet(_texture(), Vector2i(32, 32))
	check(sheet != null and doc.animations().sheets.size() == 1, "a sheet is added")
	check(doc.set_frames(&"idle", sheet, PackedInt32Array([0, 1])) and doc.animations().has_key(&"idle"), "a row gets its frames")
	check(doc.animations().get_clip(&"idle").loop, "idle repeats")
	check(doc.set_frames(&"strike", sheet, PackedInt32Array([2])) and not doc.animations().get_clip(&"strike").loop, "a strike doesn't")
	check(doc.status(&"idle") == "2 frames" and doc.status(&"hurt") == "→ idle", "the rows say what shows (%s, %s)" % [doc.status(&"idle"), doc.status(&"hurt")])
	doc.undo.undo()
	check(not doc.animations().has_key(&"strike"), "undo takes it out")
	doc.undo.redo()
	check(doc.animations().has_key(&"strike"), "redo brings it back")
	doc.set_clip_value(&"idle", &"fps", 24.0)
	check(is_equal_approx(doc.animations().get_clip(&"idle").fps, 24.0), "a clip's fps is set")
	doc.fill_rows(sheet, 0, [&"idle", &"hurt"] as Array[StringName])
	check(doc.animations().get_clip(&"hurt").frames == PackedInt32Array([4, 5, 6, 7]), "rows of a sheet fill keys in order")
	doc.clear_clip(&"hurt")
	check(not doc.animations().has_key(&"hurt"), "a clip is cleared")
	check(doc.remove_sheet(sheet) and not doc.animations().is_usable(), "a sheet goes with its clips")
	doc.undo.undo()
	check(doc.animations().is_usable(), "and both come back")
	doc.clear()
	check(e.animations == null, "clear goes back to the built-in look")
	doc.undo.undo()
	check(e.animations != null, "which can be undone")
	check(doc.save_as(WORK + "/doc.tres") and e.animations.resource_path == WORK + "/doc.tres", "it is saved as a file of its own")
	doc.set_clip_value(&"idle", &"fps", 8.0)
	check(is_equal_approx((load_fresh(WORK + "/doc.tres") as MDSCharacterAnimations).get_clip(&"idle").fps, 8.0), "which follows every change")
	doc.fit_to_body()
	check_near(doc.animations().scale.y, e.body_size.y / 32.0, 0.001, "fit to body scales the art")
	e.free()
	var p := MDSPlayer.build()
	doc.open(p)
	var player_keys: Array = doc.rows().map(func(r: Dictionary) -> StringName: return r["key"])
	for k: StringName in [&"run", &"air_dash", &"attack", &"attack_slash_3", &"attack_air_2", &"attack_charge", &"parry"]:
		check(k in player_keys, "the player has a row for %s" % k)
	p.free()
	check(MDSCharacterAnimationDocument.key_of_file("res://art/player_run.png", [&"idle", &"run"] as Array[StringName]) == &"run", "a file's name says its key")
	check(MDSCharacterAnimationDocument.key_of_file("res://art/HeroAirDash.png", [&"dash", &"air_dash"] as Array[StringName]) == &"air_dash", "the longest that fits")
	check(MDSCharacterAnimationDocument.key_of_file("res://art/prune.png", [&"run"] as Array[StringName]) == &"", "but only whole words")

func _document_moves() -> void:
	var b := MDSMoveBoss.new()
	var strike := MDSMoveStrike.new()
	strike.title = "Cut"
	b.phases = [MDSMovePhase.of(1.0, MDSMoveSequence.of([strike, MDSMoveWait.of(1.0)] as Array[MDSMove]))]
	var doc := MDSCharacterAnimationDocument.new()
	doc.open(b)
	var moves := doc.move_rows()
	check(moves.size() == 2 and moves[0]["move"] == strike, "a boss's moves are listed, not what holds them (%d)" % moves.size())
	check(doc.set_move_animation(strike, &"cut") and strike.animation == &"cut", "a move is given its animation")
	check(&"cut" in doc.rows().map(func(r: Dictionary) -> StringName: return r["key"]), "which then has a row")
	doc.undo.undo()
	check(strike.animation == &"", "with undo")
	strike.animation = &"nope"
	doc.ensure()
	var s := doc.add_sheet(_texture(), Vector2i(32, 32))
	doc.set_frames(&"idle", s, PackedInt32Array([0]))
	var warned := MDSFightCheck.check(b.phases, b.phases[0], b).any(func(i: Dictionary) -> bool: return String(i["text"]).contains("nope"))
	check(warned, "the fight checks tell of an animation that isn't there")
	b.phases = []
	b.recipe = "duelist"
	doc.open(b)
	check(not doc.moves_editable() and not doc.set_move_animation(MDSMoveStrike.new(), &"x"), "a recipe's moves can't be changed")
	b.free()

func _dialog() -> void:
	var d := MDSCharacterAnimationDialog.new()
	add_child(d)
	var e := MDSMoveEnemy.new()
	d.doc.open(e)
	d.refresh()
	check(d.rows_tree.get_root().get_child_count() > 5, "the dialog lists the states and moves")
	d.add_texture(_texture(), Vector2i(32, 32))
	check(d.sheet_picker.item_count == 1 and d.sheet_view.sheet != null, "a sheet shows")
	d.select_key(&"idle")
	d.sheet_view.picked.emit(PackedInt32Array([0, 1, 2]))
	check(e.animations and e.animations.get_clip(&"idle").frames.size() == 3, "picking cells sets the row's frames")
	d.select_key(&"hurt")
	check(d.loop_box.disabled, "a row without frames has no settings")
	d.select_key(&"idle")
	d.fps_box.value = 20.0
	check(is_equal_approx(e.animations.get_clip(&"idle").fps, 20.0), "fps is set")
	d.fit_box.button_pressed = true
	check(e.animations.get_clip(&"idle").timing == MDSAnimationClip.Timing.FIT, "fit is set")
	d.cell_x.value = 16.0
	check(e.animations.sheets[0].cell == Vector2i(16, 32), "the cell is set")
	await get_tree().process_frame
	check(d.preview.sprite_frames != null and d.preview.animation == &"idle", "it previews the row")
	d.doc.clear()
	check(not e.animations and d.sheet_picker.item_count == 0, "clear empties it")
	d.queue_free()
	e.free()
