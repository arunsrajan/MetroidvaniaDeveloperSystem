@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_sfx.svg")
class_name MDSSfx
extends Node
## Plays the game's sound effects from an [MDSSoundBank]. Add one to the game scene (beside
## [MDSMusic]; the game scene MDS makes has one) and it hears the kit by itself: the player's jumps,
## landings, steps, dashes, hurts and death, attacks and hits, parries, enemies hurt and killed,
## pickups, abilities, breakables, switches, gates and arena doors, benches, dialogue letters and
## the menus. Each asks for an event by name ([constant MDSSoundBank.DEFAULT_EVENTS]); an event
## with no stream is silent, so a game can start with no sound files and add them one by one.
##
## Code plays any event with [code]MDSSfx.play(&"event", node_or_position)[/code], which does
## nothing when the game has no MDSSfx. [method play_loop] plays one that goes on and follows a
## node. For sounds of an object's own, or of a place, put an [MDSSoundEmitter] in the room. Sounds
## from the world play where they happen (an [AudioStreamPlayer2D] from a small pool); menu sounds
## play everywhere. Each event keeps to its own [member MDSSoundEvent.cooldown] and
## [member MDSSoundEvent.max_voices], and never picks the same stream twice in a row.

## Every ask for an event, also a silent one or one skipped by its cooldown ([param played]
## false). [param at] is where (Vector2.INF: everywhere).
signal requested(event: StringName, at: Vector2, played: bool)

## The MDSSfx in the game (the last one added), for [method play].
static var instance: MDSSfx

## The game's sounds. Empty: the bank in Project Settings
## ([code]metroidvania_developer_system/gameplay/audio/sound_bank[/code]), or a bank of silent
## default events.
@export var bank: MDSSoundBank
## Hears the kit's nodes by itself (off: only [method play] makes sound).
@export var auto_connect := true
## Plays ui_move, ui_confirm and ui_back in the kit's menus.
@export var menu_sounds := true
## How many sounds can play at once, of each kind (from the world, and everywhere).
@export_range(1, 64, 1) var pool_size := 24
## Without step sounds on the run animation's frames, a step plays every this many pixels run.
@export_range(8.0, 400.0, 1.0, "suffix:px") var footstep_stride := 56.0

const HOOKED := &"mds_sfx_hooked"
const EVENT := &"mds_sfx_event"
const STARTED := &"mds_sfx_started"
const LOOP := &"mds_sfx_loop"
## The player's states that have an event of another name, or none.
const PLAYER_STATES := {&"Dash": &"player_dash", &"AirDash": &"player_dash", &"Idle": &"", &"Run": &"", &"Jump": &"",
	&"Fall": &"", &"Hurt": &"", &"Dead": &"", &"Attack": &"", &"Locked": &"", &"Rest": &""}

## A sound that goes on until [method end] ([method play_loop]): it follows its node, is held while
## the game is paused, and ends when the node is gone.
class Loop extends RefCounted:
	var event: StringName
	var node: WeakRef
	var player: Node
	var serial := 0
	var ending := false
	func is_on() -> bool:
		return not ending and is_instance_valid(player) and int(player.get_meta(LOOP, 0)) == serial \
			and (player.get(&"playing") or player.get(&"stream_paused"))
	## Fades it out.
	func end(seconds := 0.15) -> void:
		if not is_on():
			return
		ending = true
		var p := player
		if not p.is_inside_tree() or seconds <= 0.0:
			p.call(&"stop")
			return
		var tw := p.create_tween()
		tw.tween_property(p, "volume_db", -60.0, seconds)
		tw.tween_callback(Callable(p, &"stop"))

var _world_players: Array[AudioStreamPlayer2D] = []
var _flat_players: Array[AudioStreamPlayer] = []
var _voices: Dictionary = {} ## event -> players in the order they started
var _last_pick: Dictionary = {} ## event -> stream index played last
var _last_time: Dictionary = {} ## event -> msec it played last
var _players: Array = [] ## {"node": weakref, "stride": float, "air_jumps": int, "since": msec}
var _loops: Array[Loop] = []
var _loop_serial := 0
var _enemies: Array = [] ## {"node": weakref, "stride": float, "call": seconds, "loop": Loop}
var _last_focus: WeakRef
var _confirm_frame := -10

func _enter_tree() -> void:
	instance = self

func _exit_tree() -> void:
	if instance == self:
		instance = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not bank:
		bank = load_bank()
	MDSGameplaySetup.ensure_audio_buses(false)
	if auto_connect:
		get_tree().node_added.connect(_on_node_added)
		_hook_tree.call_deferred()
	if menu_sounds:
		get_viewport().gui_focus_changed.connect(_on_focus_changed)

## The bank set in Project Settings, or a bank of silent default events.
static func load_bank() -> MDSSoundBank:
	var path := str(MDSGameplaySetup.setting("audio/sound_bank", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var b := load(path) as MDSSoundBank
		if b:
			return b
	return MDSSoundBank.make_default()

## Plays [param event] (an event name, or an [MDSSoundEvent]) at [param at] (a [Node2D], a
## position, or null: everywhere) through the game's MDSSfx. Returns whether a sound started;
## without an MDSSfx it does nothing.
static func play(event: Variant, at: Variant = null) -> bool:
	if instance and is_instance_valid(instance) and instance.is_inside_tree():
		return instance.play_event(event, at)
	return false

## Plays [param event] at [param at] (see [method play]).
func play_event(event: Variant, at: Variant = null) -> bool:
	return _start(event, at) != null

## Plays [param event] (its stream should loop) following [param node] until [method Loop.end] is
## called on what it returns, or the node is gone. Null: it is silent.
func play_loop(event: Variant, node: Node2D) -> Loop:
	var p := _start(event, node)
	if not p:
		return null
	var l := Loop.new()
	l.event = p.get_meta(EVENT)
	l.node = weakref(node)
	l.player = p
	_loop_serial += 1
	l.serial = _loop_serial
	p.set_meta(LOOP, l.serial)
	p.set_meta(STARTED, Time.get_ticks_msec() + 3600000) # the last to make room for others
	_loops.append(l)
	return l

## Whether the bank has [param event] with something to play.
func has_sound(event: StringName) -> bool:
	var e := bank.get_event(event) if bank else null
	return e != null and not e.is_silent()

## Whether [param event]'s first stream goes on by itself.
static func loops(event: MDSSoundEvent) -> bool:
	for s in event.streams if event else []:
		if s is AudioStreamWAV:
			return (s as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
		if s and &"loop" in s:
			return bool(s.get(&"loop"))
	return false

## Plays [param event] once, or for as long as the returned loop is on when its stream loops.
func play_or_loop(event: Variant, node: Node2D) -> Loop:
	var e: MDSSoundEvent = event if event is MDSSoundEvent else (bank.get_event(StringName(str(event))) if bank else null)
	if loops(e):
		return play_loop(event, node)
	play_event(event, node)
	return null

func _start(event: Variant, at: Variant = null) -> Node:
	var e: MDSSoundEvent
	var key: StringName
	if event is MDSSoundEvent:
		e = event
		key = StringName(e.resource_path) if not e.resource_path.is_empty() else StringName("event_%d" % e.get_instance_id())
	else:
		key = StringName(str(event))
		e = bank.get_event(key) if bank else null
	var pos := _position(at)
	if e and not e.along.is_empty() and e.along != key:
		_start(e.along, at)
	if not e or e.is_silent():
		requested.emit(key, pos, false)
		return null
	var now := Time.get_ticks_msec()
	if e.cooldown > 0.0 and _last_time.has(key) and now - int(_last_time[key]) < int(e.cooldown * 1000.0):
		requested.emit(key, pos, false)
		return null
	if e.chance < 1.0 and randf() >= e.chance:
		requested.emit(key, pos, false)
		return null
	var index := e.pick(int(_last_pick.get(key, -1)))
	_last_pick[key] = index
	_last_time[key] = now
	var playing: Array = (_voices.get(key, []) as Array).filter(func(p: Node) -> bool:
		return is_instance_valid(p) and (p.get(&"playing") as bool) and p.get_meta(EVENT, &"") == key)
	while playing.size() >= maxi(1, e.max_voices):
		(playing.pop_front() as Node).call(&"stop")
	var world := e.positional and pos != Vector2.INF
	var p: Node = _take_world() if world else _take_flat()
	p.set(&"stream", e.streams[index])
	p.set(&"volume_db", e.volume_db)
	p.set(&"pitch_scale", e.pick_pitch())
	p.set(&"bus", bus_or_master(e.bus))
	if world:
		var p2 := p as AudioStreamPlayer2D
		p2.global_position = pos
		p2.max_distance = e.max_distance
	p.set_meta(EVENT, key)
	p.set_meta(LOOP, 0)
	p.set(&"stream_paused", false)
	p.set_meta(STARTED, now)
	p.call(&"play")
	playing.append(p)
	_voices[key] = playing
	requested.emit(key, pos, true)
	return p

## [param bus], or Master when the project has no bus of that name.
static func bus_or_master(bus: StringName) -> StringName:
	return bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"

func _position(at: Variant) -> Vector2:
	if at is Node2D and is_instance_valid(at) and (at as Node2D).is_inside_tree():
		return (at as Node2D).global_position
	if at is Vector2:
		return at
	return Vector2.INF

func _take_world() -> AudioStreamPlayer2D:
	for p in _world_players:
		if not p.playing:
			return p
	if _world_players.size() < pool_size:
		var n := AudioStreamPlayer2D.new()
		n.name = "World%d" % _world_players.size()
		n.top_level = true
		add_child(n)
		_world_players.append(n)
		return n
	return _oldest(_world_players)

func _take_flat() -> AudioStreamPlayer:
	for p in _flat_players:
		if not p.playing:
			return p
	if _flat_players.size() < pool_size:
		var n := AudioStreamPlayer.new()
		n.name = "Flat%d" % _flat_players.size()
		add_child(n)
		_flat_players.append(n)
		return n
	return _oldest(_flat_players)

func _oldest(list: Array) -> Node:
	var best: Node = list[0]
	for p: Node in list:
		if int(p.get_meta(STARTED, 0)) < int(best.get_meta(STARTED, 0)):
			best = p
	(best as Object).call(&"stop")
	return best

# --- Hearing the kit ---------------------------------------------------------------------------

func _hook_tree() -> void:
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		_on_node_added(n)
		stack.append_array(n.get_children())

func _on_node_added(n: Node) -> void:
	var mark: int = n.get_meta(HOOKED, 0)
	if mark == get_instance_id() or mark == -get_instance_id() or not _hookable(n):
		return
	if n.is_node_ready():
		_hook(n)
	else:
		n.set_meta(HOOKED, -get_instance_id())
		n.ready.connect(_hook.bind(n), CONNECT_ONE_SHOT)

func _hookable(n: Node) -> bool:
	return n is MDSPlayer or n is MDSAttackController or n is MDSEnemy or n is MDSPickup \
		or n is MDSAbilityPickup or n is MDSBreakable or n is MDSSecretCover or n is MDSSwitch or n is MDSGateBarrier \
		or n is MDSArenaDoor or n is MDSBench or n is MDSDialogueBox or n is MDSRisingGround or not _simple(n).is_empty() \
		or (menu_sounds and (n is MDSGameplayScreen or (n is BaseButton and _screen_of(n) != null)))

## What each kind of object asks for: signal -> event.
static func _simple(n: Node) -> Dictionary:
	if n is MDSTimeLoop:
		return {&"rewinding": &"time_caught", &"struck": &"attack_hit", &"rewound": &"rewind_done"}
	if n is MDSRewindable:
		return {&"rewinding": &"rewind", &"rewound": &"rewind_done", &"fell": &"object_falls", &"fell_back": &"object_falls"}
	if n is MDSPuzzle:
		return {&"solved": &"puzzle_solved"}
	if n is MDSSequence:
		return {&"mistaken": &"puzzle_wrong"}
	if n is MDSPour:
		return {&"refused": &"locked", &"poured": &"pour"}
	if n is MDSGong:
		return {&"refused": &"locked", &"rang": &"gong"}
	if n is MDSSwitch:
		return {&"refused": &"locked"}
	if n is MDSPlayerPowers:
		return {&"shifted": &"plane_shift", &"shift_refused": &"plane_refused", &"anchor_refused": &"anchor_refused"}
	if n is MDSAnchorable:
		return {&"held": &"anchor", &"released": &"anchor_ends"}
	if n is MDSPendulum:
		return {&"passed": &"pendulum"}
	if n is MDSToppling:
		return {&"struck": &"cracks", &"toppled": &"topples"}
	if n is MDSSeesaw:
		return {&"tipped": &"seesaw"}
	if n is MDSWheel:
		return {&"stepped": &"wheel"}
	if n is MDSTippingBasin:
		return {&"tipped": &"basin_tips"}
	if n is MDSWave:
		return {&"sent": &"wave"}
	if n is MDSSwingGate:
		return {&"struck": &"gate_swings", &"shut": &"gate_shuts"}
	if n is MDSTurntable:
		return {&"set_off": &"turntable", &"arrived": &"turntable_stops"}
	if n is MDSGeyser:
		return {&"entered": &"current_enter", &"struck": &"geyser_struck", &"erupted": &"geyser"}
	if n is MDSSpringboard:
		return {&"bent": &"board_bends", &"threw": &"board_throws"}
	if n is MDSBellJar:
		return {&"cut": &"jar_cut", &"landed": &"jar_lands", &"burst": &"jar_bursts"}
	if n is MDSRoller:
		return {&"struck": &"roller", &"ran_over": &"roller_hits", &"stopped": &"roller_stops"}
	if n is MDSWaveArena:
		return {&"wave_started": &"arena_wave", &"fight_won": &"arena_won"}
	if n is MDSCurrent:
		return {&"entered": &"current_enter"}
	if n is MDSLoreTablet:
		return {&"read_tablet": &"read"}
	if n is MDSMapStation:
		return {&"used": &"read"}
	if n is MDSShop:
		return {&"bought": &"shop_buy"}
	if n is MDSNPC:
		return {&"talked": &"talk"}
	if n is MDSSpring:
		return {&"launched": &"spring"}
	if n is MDSFallingPlatform:
		return {&"fell": &"object_falls"}
	if n is MDSCrumblingPlatform:
		return {&"crumbled": &"object_falls"}
	if n is MDSElevator:
		return {&"departed": &"platform_leaves", &"arrived": &"platform_arrives"}
	if n is MDSCheckpoint:
		return {&"reached": &"checkpoint"}
	if n is MDSShortcutDoor:
		return {&"opened": &"door"}
	if n is MDSCorpse:
		return {&"recovered": &"pickup_currency"}
	if n is MDSBoss:
		return {&"fight_started": &"boss_wakes", &"phase_changed": &"boss_phase", &"staggered": &"boss_staggered", &"closed": &"boss_guards"}
	return {}

## Whether an [MDSSoundEmitter] on [param n] sounds for its [param signal_name] itself.
static func _own_sound(n: Node, signal_name: StringName) -> bool:
	for c in n.get_children():
		if c is MDSSoundEmitter and (c as MDSSoundEmitter).on_signals.has(signal_name):
			return true
	return false

## [param n]'s signal without its arguments.
static func connect_bare(n: Node, signal_name: StringName, to: Callable) -> void:
	for s in n.get_signal_list():
		if s.name == signal_name:
			var count: int = (s.args as Array).size()
			n.connect(signal_name, to.unbind(count) if count > 0 else to)
			return

func _hook(n: Node) -> void:
	if not is_instance_valid(n) or n.get_meta(HOOKED, 0) == get_instance_id():
		return
	n.set_meta(HOOKED, get_instance_id())
	var simple := _simple(n)
	for s: StringName in simple:
		if not _own_sound(n, s):
			var event: StringName = simple[s]
			connect_bare(n, s, func() -> void: play_event(event, _place(n)))
	if n is MDSRisingGround and not _own_sound(n, &"started"):
		_hook_ground(n)
	if n is MDSCurrent and not _own_sound(n, &"started"):
		_hook_current(n)
	if n is MDSPlayer:
		_hook_player(n)
	elif n is MDSAttackController:
		var c := n as MDSAttackController
		c.attack_started.connect(func(a: MDSAttackData) -> void:
			play_event(a.swing_sound if a and a.swing_sound else &"attack_swing", c))
		c.hit.connect(func(target: Node, _info: MDSDamageInfo) -> void:
			var a := c.current
			play_event(a.hit_sound if a and a.hit_sound else &"attack_hit", target if target is Node2D else c))
		c.parried.connect(func(_info: MDSDamageInfo) -> void: play_event(&"parry", c))
	elif n is MDSEnemy:
		var en := n as MDSEnemy
		en.hurt.connect(func(_info: MDSDamageInfo) -> void:
			play_event(en.data.hurt_sound if en.data and en.data.hurt_sound else &"enemy_hurt", en))
		en.died.connect(func() -> void:
			play_event(en.data.death_sound if en.data and en.data.death_sound else &"enemy_death", en))
		en.went_to_plane.connect(func(_plane: int) -> void: play_event(&"plane_shift", en))
		_hook_enemy(en)
	elif n is MDSPickup:
		var pk := n as MDSPickup
		pk.collected.connect(func(_id: String, _amount: int) -> void:
			play_event(&"pickup_currency" if pk is MDSCurrencyPickup else &"pickup_item", pk))
	elif n is MDSAbilityPickup:
		var ap := n as MDSAbilityPickup
		ap.collected.connect(func(_ability: String) -> void: play_event(&"ability_gained", ap))
	elif n is MDSBreakable:
		var b := n as MDSBreakable
		b.broken.connect(func() -> void: play_event(&"break_wall", b))
	elif n is MDSSecretCover:
		var sc := n as MDSSecretCover
		sc.revealed.connect(func() -> void: play_event(&"secret_found", sc))
	elif n is MDSSwitch:
		var s := n as MDSSwitch
		if not _own_sound(s, &"switched"):
			s.switched.connect(func(_on: bool) -> void: play_event(&"switch", s))
	elif n is MDSGateBarrier:
		var g := n as MDSGateBarrier
		g.opened.connect(func() -> void: play_event(&"door", g))
	elif n is MDSArenaDoor:
		var d := n as MDSArenaDoor
		d.shut.connect(func() -> void: play_event(&"door", d))
		d.opened.connect(func() -> void: play_event(&"door", d))
	elif n is MDSBench:
		var bench := n as MDSBench
		bench.rested.connect(func(_body: Node2D) -> void: play_event(&"bench_save", bench))
	elif n is MDSDialogueBox:
		var box := n as MDSDialogueBox
		box.characters_shown.connect(func(_count: int) -> void:
			if not box.is_voiced():
				play_event(dialogue_event(box.current_speaker())))
	if n is MDSGameplayScreen:
		var screen := n as MDSGameplayScreen
		screen.opened.connect(func() -> void: _last_focus = null)
		screen.closed.connect(func() -> void:
			_last_focus = null
			_back.call_deferred())
	elif n is BaseButton:
		(n as BaseButton).pressed.connect(func() -> void:
			_confirm_frame = Engine.get_process_frames()
			play_event(&"ui_confirm"))

## Where [param n] sounds from: itself, or the object it belongs to.
static func _place(n: Node) -> Node2D:
	var at := n
	while at and not at is Node2D:
		at = at.get_parent()
	return at as Node2D

## The event of [param speaker]'s voice: [code]dialogue_blip_<speaker>[/code] when the bank has it.
func dialogue_event(speaker: String) -> StringName:
	var own := StringName("dialogue_blip_" + speaker.strip_edges().replace("'", "").to_snake_case())
	return own if has_sound(own) else &"dialogue_blip"

## The [code]surface[/code] of the ground [param body] stands on ("": nothing special).
static func surface_under(body: CharacterBody2D) -> StringName:
	for i in range(body.get_slide_collision_count() - 1, -1, -1):
		var c := body.get_slide_collision(i)
		if c.get_normal().y < -0.5 and is_instance_valid(c.get_collider()):
			var o := c.get_collider()
			if &"surface" in o:
				return StringName(str(o.get(&"surface")))
			return StringName(str(o.get_meta(&"surface", "")))
	return &""

## [param event] for the ground under [param p]: its surface's own when the bank has one. Ground that
## doesn't say is what the room, or else its area, is made of ([code]surface[/code] in the world).
func _on_surface(event: StringName, p: MDSPlayer) -> StringName:
	var surface := surface_under(p)
	if surface.is_empty() and p.game and p.game.world:
		var area: Dictionary = p.game.world.get_areas().get(p.game.current_area, {})
		surface = StringName(str(p.game.world.get_room_value(p.game.current_room, "surface", area.get("surface", ""))))
	var own := StringName("%s_%s" % [event, surface])
	return own if not surface.is_empty() and has_sound(own) else event

func _hook_ground(g: MDSRisingGround) -> void:
	g.dropped.connect(func() -> void: play_event(&"object_falls", g))
	var on: Array[Loop] = [null]
	g.started.connect(func(_level: int) -> void:
		if on[0]:
			on[0].end()
		var own := StringName("ground_moves_%s" % g.surface)
		on[0] = play_or_loop(own if not g.surface.is_empty() and has_sound(own) else &"ground_moves", g))
	g.settled.connect(func(_level: int) -> void:
		if on[0]:
			on[0].end(0.4)
		on[0] = null)

## The sound of a current ([MDSCurrent]), for as long as it runs.
func _hook_current(c: MDSCurrent) -> void:
	var on: Array[Loop] = [null]
	var begin := func() -> void:
		if not on[0]:
			on[0] = play_or_loop(&"current", c)
	c.started.connect(begin)
	c.stopped.connect(func() -> void:
		if on[0]:
			on[0].end(0.6)
		on[0] = null)
	if c.running:
		begin.call()

func _hook_enemy(en: MDSEnemy) -> void:
	var entry := {"node": weakref(en), "stride": 0.0, "call": _call_wait(en), "loop": null}
	_enemies.append(entry)
	if not en.machine:
		return
	en.machine.state_changed.connect(func(_from: StringName, to: StringName) -> void:
		if entry["loop"]:
			(entry["loop"] as Loop).end()
		entry["loop"] = null
		var own: MDSSoundEvent = en.data.state_sounds.get(to) if en.data else null
		if own:
			entry["loop"] = play_or_loop(own, en))
	# A fight move sounds by its animation's name, and a looping one lasts as long as it.
	var moving: Dictionary = {}
	en.move_started.connect(func(move: MDSMove, animation: StringName, _seconds: float, _hit: float) -> void:
		var own: MDSSoundEvent = en.data.state_sounds.get(animation) if en.data and not animation.is_empty() else null
		if own:
			moving[move] = play_or_loop(own, en))
	en.move_ended.connect(func(move: MDSMove) -> void:
		if moving.get(move):
			(moving[move] as Loop).end()
		moving.erase(move))

static func _call_wait(en: MDSEnemy) -> float:
	return randf_range(en.data.call_every.x, en.data.call_every.y) if en.data else 5.0

## The enemies' steps and calls.
func _enemy_sounds(delta: float) -> void:
	for i in range(_enemies.size() - 1, -1, -1):
		var entry: Dictionary = _enemies[i]
		var en := (entry["node"] as WeakRef).get_ref() as MDSEnemy
		if not en:
			_enemies.remove_at(i)
			continue
		if not en.is_inside_tree() or not en.data or en.dying or not en.can_process() or not en.is_visible_in_tree():
			continue
		if en.data.step_sound and en.is_on_floor():
			entry["stride"] = float(entry["stride"]) + absf(en.velocity.x) * delta
			if float(entry["stride"]) >= en.data.step_stride:
				entry["stride"] = 0.0
				play_event(en.data.step_sound, en)
		if en.data.call_sound:
			entry["call"] = float(entry["call"]) - delta
			if float(entry["call"]) <= 0.0:
				entry["call"] = _call_wait(en)
				play_event(en.data.call_sound, en)

## Loops go with their nodes, and stop with them.
func _follow_loops() -> void:
	var held := get_tree().paused
	for i in range(_loops.size() - 1, -1, -1):
		var l := _loops[i]
		var n := l.node.get_ref() as Node2D
		if not l.is_on():
			_loops.remove_at(i)
			continue
		if not n or not n.is_inside_tree():
			l.end()
			continue
		if l.player is Node2D:
			(l.player as Node2D).global_position = n.global_position
		l.player.set(&"stream_paused", held or not n.can_process())

func _hook_player(p: MDSPlayer) -> void:
	_players.append({"node": weakref(p), "stride": footstep_stride * 0.6, "air_jumps": p.air_jumps_left, "since": Time.get_ticks_msec()})
	var entry: Dictionary = _players[-1]
	p.jumped.connect(func() -> void:
		var air := p.air_jumps_left < int(entry["air_jumps"])
		entry["air_jumps"] = p.air_jumps_left
		play_event(&"player_double_jump" if air else &"player_jump", p))
	p.landed.connect(func() -> void:
		entry["air_jumps"] = p.air_jumps_left
		# Grabbing a ledge, a rope or a grapple counts as landing; only the ground sounds. So does
		# the first touch of the ground as the game starts, which stays quiet.
		if p.is_on_floor() and Time.get_ticks_msec() - int(entry["since"]) > 300:
			play_event(_on_surface(&"player_land", p), p))
	p.state_changed.connect(func(_from: StringName, to: StringName) -> void:
		if entry.get("loop"):
			(entry["loop"] as Loop).end()
		entry["loop"] = null
		var event: StringName = PLAYER_STATES.get(to, StringName("player_" + String(to).to_snake_case()))
		if not event.is_empty():
			entry["loop"] = play_or_loop(event, p))
	if p.health:
		p.health.damaged.connect(func(info: MDSDamageInfo) -> void:
			if not info.status_tick:
				play_event(&"player_hurt", p))
		p.health.healed.connect(func(amount: int) -> void:
			if amount > 0 and Time.get_ticks_msec() - int(entry["since"]) > 300 and p.can_take_input():
				play_event(&"player_heal", p))
		p.health.status_applied.connect(func(effect: MDSStatusEffect) -> void: play_event(effect.get_sound_event(), p))
	p.died.connect(func() -> void: play_event(&"player_death", p))

func _physics_process(delta: float) -> void:
	_follow_loops()
	if get_tree().paused:
		return
	_enemy_sounds(delta)
	for i in range(_players.size() - 1, -1, -1):
		var entry: Dictionary = _players[i]
		var p := (entry["node"] as WeakRef).get_ref() as MDSPlayer
		if not p or not p.is_inside_tree():
			if not p:
				_players.remove_at(i)
			continue
		entry["air_jumps"] = p.air_jumps_left
		var running := p.machine and p.machine.get_state() == &"Run" and p.is_on_floor()
		if not running or has_frame_steps(p.visual, &"run"):
			entry["stride"] = footstep_stride * 0.6
			continue
		entry["stride"] = float(entry["stride"]) + absf(p.velocity.x) * delta
		if float(entry["stride"]) >= footstep_stride:
			entry["stride"] = fmod(float(entry["stride"]), footstep_stride)
			play_event(_on_surface(&"player_footstep", p), p)

## Whether [param visual]'s animation [param key] plays sounds on its frames
## ([member MDSAnimationClip.frame_sounds]).
static func has_frame_steps(visual: Node, key: StringName) -> bool:
	if not visual is MDSCharacterSprite:
		return false
	var anims := (visual as MDSCharacterSprite).animations
	var clip := anims.get_clip(anims.resolve(key)) if anims else null
	return clip != null and not clip.frame_sounds.is_empty()

# --- Menus ---------------------------------------------------------------------------------------

func _screen_of(n: Node) -> MDSGameplayScreen:
	var at := n.get_parent()
	while at:
		if at is MDSGameplayScreen:
			return at
		at = at.get_parent()
	return null

## ui_back for a menu that closed, unless a button closed it (it already clicked, before or
## after the menu closed).
func _back() -> void:
	if Engine.get_process_frames() - _confirm_frame > 1:
		play_event(&"ui_back")

func _on_focus_changed(c: Control) -> void:
	var last := _last_focus.get_ref() as Control if _last_focus else null
	_last_focus = weakref(c)
	if not last or last == c or not last.is_inside_tree():
		return
	var screen := _screen_of(c)
	if screen and screen == _screen_of(last):
		play_event(&"ui_move")
