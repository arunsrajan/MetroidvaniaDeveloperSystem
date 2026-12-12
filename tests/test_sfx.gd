extends "res://tests/test_case.gd"
## Sound effects (Phase 1 of the missing-features plan): MDSSoundEvent (a random stream, never the
## same twice in a row; a pitch range; silent with no streams), MDSSoundBank (every default event,
## silent, menu events everywhere on the UI bus), the Music, SFX and UI buses, and MDSSfx: the
## static play() that does nothing without one, cooldowns and voice limits, sounds where they
## happen, and hearing the kit by itself (the player's jumps, landings, steps, dashes and hurts,
## attacks with their own sounds, enemies with their data's sounds, pickups, breakables, switches,
## the menus) and sounds on animation frames. MDSSoundTools makes the project's bank, sets its
## events and notes the silent ones; MDSMusic plays on the Music bus.

const DIR := TMP + "/sfx"

var sfx: MDSSfx
var heard: Array = [] ## [event, played]
var level: Node2D
var player: MDSPlayer

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	MDSGameplaySetup.ensure_runtime_actions()
	_event()
	_bank()
	_buses()
	await _playing()
	await _player()
	await _kit_nodes()
	await _frames()
	await _menus()
	await _music()
	_tools()
	_release_all()
	if is_instance_valid(level):
		level.queue_free()
	if is_instance_valid(sfx):
		sfx.queue_free()
	await get_tree().process_frame

func _release_all() -> void:
	for a in MDSGameplaySetup.ACTIONS:
		Input.action_release(a)

## A short looping sound, so it keeps playing.
func _tone(loop := true) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = 8000
	var data := PackedByteArray()
	data.resize(4000)
	for i in data.size():
		data[i] = 128 + int(40.0 * sin(i * 0.3))
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = 4000
	return w

func _event() -> void:
	var e := MDSSoundEvent.new()
	check(e.is_silent() and e.pick() == -1, "an event with no streams is silent")
	e.streams = [_tone(), _tone()]
	check(not e.is_silent(), "with streams it is not")
	var last := -1
	var repeats := 0
	for i in 60:
		var at := e.pick(last)
		if at == last:
			repeats += 1
		last = at
	check(repeats == 0, "with two streams the same one never plays twice in a row (%d repeats)" % repeats)
	var one := MDSSoundEvent.make([_tone()])
	check(one.pick(0) == 0, "with one stream it plays that one each time")
	e.pitch_min = 0.8
	e.pitch_max = 1.2
	var ok := true
	for i in 30:
		var p := e.pick_pitch()
		ok = ok and p >= 0.8 and p <= 1.2
	check(ok, "the pitch is picked from its range")

func _bank() -> void:
	var b := MDSSoundBank.make_default()
	var missing := []
	for n in MDSSoundBank.DEFAULT_EVENTS:
		if not b.has_event(n):
			missing.append(n)
	check(missing.is_empty() and b.events.size() == MDSSoundBank.DEFAULT_EVENTS.size(), "a new bank has every default event (missing %s)" % [missing])
	check(b.silent_events().size() == MDSSoundBank.DEFAULT_EVENTS.size(), "all of them silent")
	var ui := b.get_event(&"ui_confirm")
	check(ui.bus == &"UI" and not ui.positional, "menu events play everywhere, on the UI bus")
	check(b.get_event(&"player_jump").bus == &"SFX" and b.get_event(&"player_jump").positional, "world events play where they happen, on the SFX bus")
	check(b.get_event(&"player_footstep").cooldown > 0.0, "steps have a short cooldown")
	check(b.add_missing_defaults() == 0, "adding the defaults again adds nothing")
	b.events.erase(&"door")
	check(b.add_missing_defaults() == 1 and b.has_event(&"door"), "a missing one is added back")

func _buses() -> void:
	MDSGameplaySetup.ensure_audio_buses(false)
	var all := true
	for n in MDSGameplaySetup.AUDIO_BUSES:
		var i := AudioServer.get_bus_index(n)
		all = all and i >= 0 and AudioServer.get_bus_send(i) == &"Master" and is_zero_approx(AudioServer.get_bus_volume_db(i))
	check(all, "the Music, SFX and UI buses are there, sending to Master at 0 dB")
	check(MDSGameplaySetup.ensure_audio_buses(false) == 0, "a second time adds none")
	check(MDSSfx.bus_or_master(&"SFX") == &"SFX" and MDSSfx.bus_or_master(&"NoSuchBus") == &"Master", "a bus the project lacks falls back to Master")

func _playing() -> void:
	check(not MDSSfx.play(&"player_jump"), "without an MDSSfx, play() does nothing")
	sfx = MDSSfx.new()
	sfx.bank = MDSSoundBank.make_default()
	sfx.requested.connect(func(e: StringName, _at: Vector2, played: bool) -> void: heard.append([e, played]))
	add_child(sfx)
	await get_tree().process_frame
	check(MDSSfx.instance == sfx, "an MDSSfx in the tree is the one play() uses")
	heard.clear()
	check(not MDSSfx.play(&"player_jump") and heard == [[&"player_jump", false]], "a silent event is asked for, and plays nothing")
	var jump := sfx.bank.get_event(&"player_jump")
	jump.streams = [_tone()]
	check(MDSSfx.play(&"player_jump", Vector2(300, 40)), "with a stream it plays")
	var world := sfx.get_children().filter(func(c: Node) -> bool: return c is AudioStreamPlayer2D and c.playing)
	check(world.size() == 1 and (world[0] as AudioStreamPlayer2D).global_position == Vector2(300, 40) and (world[0] as AudioStreamPlayer2D).bus == &"SFX", "where it happens, on the SFX bus")
	var ui := sfx.bank.get_event(&"ui_move")
	ui.streams = [_tone()]
	check(MDSSfx.play(&"ui_move", Vector2(10, 10)), "a menu sound plays")
	var flat := sfx.get_children().filter(func(c: Node) -> bool: return c is AudioStreamPlayer and c.playing)
	check(flat.size() == 1 and (flat[0] as AudioStreamPlayer).bus == &"UI", "everywhere, on the UI bus")
	# Cooldown.
	var step := sfx.bank.get_event(&"player_footstep")
	step.streams = [_tone()]
	step.cooldown = 0.5
	check(MDSSfx.play(&"player_footstep", Vector2.ZERO), "a step plays")
	check(not MDSSfx.play(&"player_footstep", Vector2.ZERO), "another one at once is skipped by its cooldown")
	# Voice limit.
	var hit := sfx.bank.get_event(&"attack_hit")
	hit.streams = [_tone(), _tone()]
	hit.max_voices = 2
	for i in 5:
		MDSSfx.play(&"attack_hit", Vector2(i * 10, 0))
	var hits := sfx.get_children().filter(func(c: Node) -> bool: return c.get(&"playing") and c.get_meta(MDSSfx.EVENT, &"") == &"attack_hit")
	check(hits.size() == 2, "no more than its voices sound at once (%d)" % hits.size())
	# An event resource of its own.
	var own := MDSSoundEvent.make([_tone()], &"SFX", false)
	check(MDSSfx.play(own), "an MDSSoundEvent plays by itself, with no name")
	for c in sfx.get_children():
		c.call(&"stop")
	jump.streams = []
	ui.streams = []
	step.streams = []
	hit.streams = []

func _block(r: Rect2) -> void:
	var b := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = r.get_center()
	b.add_child(cs)
	level.add_child(b)

func _names() -> Array:
	return heard.map(func(h: Array) -> StringName: return h[0])

func _player() -> void:
	level = Node2D.new()
	add_child(level)
	_block(Rect2(-4000, 500, 12000, 100))
	player = load(MDSPlayer.SCENE).instantiate()
	player.abilities_without_game = ["double_jump", "dash"]
	level.add_child(player)
	player.global_position = Vector2(0, 450)
	await physics_frames(40)
	check(player.get_meta(MDSSfx.HOOKED, 0) == sfx.get_instance_id(), "the MDSSfx hears a player added after it")
	check(not _names().has(&"player_land"), "the first touch of the ground as the game starts stays quiet")
	heard.clear()
	Input.action_press("jump")
	await physics_frames(3)
	Input.action_release("jump")
	await physics_frames(8)
	check(_names().has(&"player_jump"), "a jump from the ground: player_jump")
	Input.action_press("jump")
	await physics_frames(3)
	Input.action_release("jump")
	check(_names().has(&"player_double_jump"), "another in the air: player_double_jump (%s)" % [_names()])
	var landed := false
	for i in 120:
		await get_tree().physics_frame
		if _names().has(&"player_land"):
			landed = true
			break
	check(landed and player.is_on_floor(), "back on the ground: player_land")
	heard.clear()
	Input.action_press("move_right")
	await physics_frames(70)
	Input.action_release("move_right")
	var steps := _names().count(&"player_footstep")
	check(steps >= 3, "running steps every stride (%d steps)" % steps)
	await physics_frames(20)
	heard.clear()
	Input.action_press("dash")
	await physics_frames(3)
	Input.action_release("dash")
	await physics_frames(20)
	check(_names().has(&"player_dash"), "a dash: player_dash (%s)" % [_names()])
	heard.clear()
	player.health.apply_damage(MDSDamageInfo.make(1))
	check(_names().has(&"player_hurt"), "a hurt: player_hurt")
	await physics_frames(60)
	# Attacks: the bank's swing, or the attack's own.
	var attacks := player.attacks as MDSAttackController
	heard.clear()
	Input.action_press("attack")
	await physics_frames(3)
	Input.action_release("attack")
	await physics_frames(30)
	check(_names().has(&"attack_swing"), "an attack: attack_swing (%s)" % [_names()])
	var own := MDSSoundEvent.make([_tone()])
	own.take_over_path(DIR + "/own_swing.tres")
	for a in attacks.ground_combo:
		a.swing_sound = own
	heard.clear()
	Input.action_press("attack")
	await physics_frames(3)
	Input.action_release("attack")
	await physics_frames(30)
	check(_names().has(StringName(DIR + "/own_swing.tres")) and not _names().has(&"attack_swing"), "an attack with a swing sound of its own plays that instead")
	for a in attacks.ground_combo:
		a.swing_sound = null
	for c in sfx.get_children():
		c.call(&"stop")

func _kit_nodes() -> void:
	var enemy := MDSEnemy.new()
	enemy.data = MDSEnemyData.new()
	level.add_child(enemy)
	enemy.global_position = Vector2(3000, 300)
	var pickup := MDSPickup.new()
	level.add_child(pickup)
	var coin := MDSCurrencyPickup.new()
	level.add_child(coin)
	var wall := MDSBreakable.new()
	level.add_child(wall)
	var lever := MDSSwitch.new()
	level.add_child(lever)
	await physics_frames(3)
	heard.clear()
	enemy.hurt.emit(MDSDamageInfo.make(1))
	enemy.died.emit()
	pickup.collected.emit("key", 1)
	coin.collected.emit("currency", 5)
	wall.broken.emit()
	lever.switched.emit(true)
	var want := [&"enemy_hurt", &"enemy_death", &"pickup_item", &"pickup_currency", &"break_wall", &"switch"]
	check(_names() == want, "enemies, pickups, currency, breakables and switches each ask for theirs (%s)" % [_names()])
	var hurt := MDSSoundEvent.make([_tone()])
	hurt.take_over_path(DIR + "/enemy_hurt.tres")
	enemy.data.hurt_sound = hurt
	heard.clear()
	enemy.hurt.emit(MDSDamageInfo.make(1))
	check(_names() == [StringName(DIR + "/enemy_hurt.tres")], "an enemy whose data has a hurt sound plays it")
	for c in sfx.get_children():
		c.call(&"stop")

func _frames() -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	var clip := MDSAnimationClip.new()
	clip.key = &"run"
	clip.fps = 30.0
	var frames: Array[MDSAnimationFrame] = []
	for i in 4:
		frames.append(MDSAnimationFrame.of_texture(tex))
	clip.custom_frames = frames
	clip.frame_sounds = {1: &"test_step", 3: &"test_step"}
	var anims := MDSCharacterAnimations.new()
	anims.clips = [clip]
	var sprite := MDSCharacterSprite.make(anims)
	level.add_child(sprite)
	heard.clear()
	sprite.set_base(&"run")
	await physics_frames(16)
	var n := _names().count(&"test_step")
	check(n >= 2, "an animation plays the sounds on its frames (%d)" % n)
	check(MDSSfx.has_frame_steps(sprite, &"run"), "a run with step sounds on its frames is known")
	sprite.queue_free()

## A small menu screen with two buttons.
class Menu extends MDSGameplayScreen:
	var a: Button
	var b: Button
	func _on_open() -> void:
		var box := VBoxContainer.new()
		add_child(box)
		a = MDSGameplayUi.button(box, "A")
		b = MDSGameplayUi.button(box, "B", close)

func _menus() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var menu := Menu.new()
	menu.pause_game = false
	layer.add_child(menu)
	heard.clear()
	menu.open_screen()
	await get_tree().process_frame
	await get_tree().process_frame
	check(not _names().has(&"ui_move"), "opening a menu gives its first button the focus quietly")
	menu.b.grab_focus()
	await get_tree().process_frame
	check(_names().has(&"ui_move"), "moving the focus: ui_move")
	heard.clear()
	menu.a.pressed.emit()
	check(_names() == [&"ui_confirm"], "pressing a button: ui_confirm")
	await get_tree().process_frame
	await get_tree().process_frame
	heard.clear()
	menu.b.pressed.emit()
	await get_tree().process_frame
	check(_names() == [&"ui_confirm"], "a button that closes its menu clicks once, with no ui_back too (%s)" % [_names()])
	menu.open_screen()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	heard.clear()
	menu.close()
	await get_tree().process_frame
	check(_names() == [&"ui_back"], "closing a menu: ui_back")
	layer.queue_free()

func _music() -> void:
	var music := MDSMusic.new()
	add_child(music)
	await get_tree().process_frame
	check(music.bus == &"Music" and music.active_player().bus == &"Music", "MDSMusic plays on the Music bus")
	music.queue_free()

func _tools() -> void:
	var before := MDSSoundTools.bank_path()
	var path := DIR + "/bank.tres"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var r := MDSSoundTools.ensure_bank(path)
	check(r.ok and r.created and int(r.added) == MDSSoundBank.DEFAULT_EVENTS.size() and MDSSoundTools.bank_path() == path, "the tools make the project's bank and set it in Project Settings")
	check(MDSSfx.load_bank().resource_path == path, "MDSSfx loads the bank set there")
	var notes := MDSSoundTools.issues()
	check(notes.size() == 1 and int(notes[0].severity) == MDSValidator.Severity.INFO and str(notes[0].message).contains("%d of %d" % [MDSSoundBank.DEFAULT_EVENTS.size(), MDSSoundBank.DEFAULT_EVENTS.size()]), "the Issues tab notes the events with no sound yet")
	var tone := _tone(false)
	check(ResourceSaver.save(tone, DIR + "/tone.tres") == OK, "an audio file to give")
	var set := MDSSoundTools.set_event("player_jump", [DIR + "/tone.tres"], {"volume_db": -6.0, "bus": "SFX"})
	check(set.ok and not set.event.silent and is_equal_approx(float(set.event.volume_db), -6.0), "an event gets its sound and settings")
	check(not MDSSoundTools.set_event("player_jump", [DIR + "/nothing.ogg"]).ok, "a file that is not there is refused")
	check(not MDSSoundTools.set_event("player_jump", null, {"loudness": 3}).ok, "so is a setting events don't have")
	var desc := MDSSoundTools.describe()
	check(desc.has("player_jump") and desc.player_jump.streams.size() == 1 and desc.player_jump["default"], "the bank is described event by event")
	check(str(MDSSoundTools.issues()[0].message).contains("%d of" % (MDSSoundBank.DEFAULT_EVENTS.size() - 1)), "one fewer silent event")
	var again := MDSSoundTools.ensure_bank()
	check(again.ok and not again.created and int(again.added) == 0, "making it again keeps it as it is")
	ProjectSettings.set_setting(MDSSoundTools.SETTING, DIR + "/gone.tres")
	check(int(MDSSoundTools.issues()[0].severity) == MDSValidator.Severity.WARNING, "a bank that is set but missing is a warning")
	ProjectSettings.set_setting(MDSSoundTools.SETTING, before)
	check(MDSSoundTools.issues().is_empty() or not before.is_empty(), "with no bank set there is no note")
