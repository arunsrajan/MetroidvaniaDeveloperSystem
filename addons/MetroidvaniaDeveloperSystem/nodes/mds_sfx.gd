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
## nothing when the game has no MDSSfx. Sounds from the world play where they happen (an
## [AudioStreamPlayer2D] from a small pool); menu sounds play everywhere. Each event keeps to its
## own [member MDSSoundEvent.cooldown] and [member MDSSoundEvent.max_voices], and never picks the
## same stream twice in a row.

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

var _world_players: Array[AudioStreamPlayer2D] = []
var _flat_players: Array[AudioStreamPlayer] = []
var _voices: Dictionary = {} ## event -> players in the order they started
var _last_pick: Dictionary = {} ## event -> stream index played last
var _last_time: Dictionary = {} ## event -> msec it played last
var _players: Array = [] ## {"node": weakref, "stride": float, "air_jumps": int, "since": msec}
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
	var e: MDSSoundEvent
	var key: StringName
	if event is MDSSoundEvent:
		e = event
		key = StringName(e.resource_path) if not e.resource_path.is_empty() else StringName("event_%d" % e.get_instance_id())
	else:
		key = StringName(str(event))
		e = bank.get_event(key) if bank else null
	var pos := _position(at)
	if not e or e.is_silent():
		requested.emit(key, pos, false)
		return false
	var now := Time.get_ticks_msec()
	if e.cooldown > 0.0 and _last_time.has(key) and now - int(_last_time[key]) < int(e.cooldown * 1000.0):
		requested.emit(key, pos, false)
		return false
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
	p.set_meta(STARTED, now)
	p.call(&"play")
	playing.append(p)
	_voices[key] = playing
	requested.emit(key, pos, true)
	return true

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
		or n is MDSArenaDoor or n is MDSBench or n is MDSDialogueBox \
		or (menu_sounds and (n is MDSGameplayScreen or (n is BaseButton and _screen_of(n) != null)))

func _hook(n: Node) -> void:
	if not is_instance_valid(n) or n.get_meta(HOOKED, 0) == get_instance_id():
		return
	n.set_meta(HOOKED, get_instance_id())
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
		(n as MDSDialogueBox).characters_shown.connect(func(_count: int) -> void: play_event(&"dialogue_blip"))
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
			play_event(&"player_land", p))
	p.state_changed.connect(func(_from: StringName, to: StringName) -> void:
		if to == &"Dash" or to == &"AirDash":
			play_event(&"player_dash", p))
	if p.health:
		p.health.damaged.connect(func(info: MDSDamageInfo) -> void:
			if not info.status_tick:
				play_event(&"player_hurt", p))
		p.health.status_applied.connect(func(effect: MDSStatusEffect) -> void: play_event(effect.get_sound_event(), p))
	p.died.connect(func() -> void: play_event(&"player_death", p))

func _physics_process(delta: float) -> void:
	if _players.is_empty() or get_tree().paused:
		return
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
			play_event(&"player_footstep", p)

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
