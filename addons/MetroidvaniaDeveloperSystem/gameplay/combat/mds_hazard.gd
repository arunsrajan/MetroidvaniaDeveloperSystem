@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_hazard.svg")
class_name MDSHazard
extends Area2D
## Spikes, thorns or a pit, a saw, a laser, a fire jet, a crusher or an electric fence: an area of
## [member size] (centred on the node) with an [MDSHitbox] of the HAZARD team. DAMAGE hurts the
## player and knocks it back; RESPAWN hurts it, then puts it back on the last safe ground (or the
## [MDSCheckpoint] touched in the room), as Hollow Knight's spikes do. While the player touches it
## no ground counts as safe. The player's down attack in the air bounces off it (pogo). Nothing is
## saved: benches stay the only save points.
##
## With a [member status] it also puts that on the player as it hurts it: a swamp that poisons,
## embers that burn ([member damage_type] sets the hit's type, for resistances).
##
## [b]Controlled:[/b] [member control] turns it on and off: TIMED by a cycle ([member on_time],
## [member off_time], [member time_offset], with a warning [member warn_time] before it comes on:
## fire jets, lasers, spikes that shoot up), FLAG while a story flag is set (an [MDSSwitch] or
## [method MDSGameplay.set_flag]: a lever that turns the lasers off), MANUAL from game code
## ([method turn_on], [method turn_off], [method toggle]). Off, it doesn't hurt.
## [member travel] moves it back and forth while it is on (a saw on a rail; with CRUSH a crusher
## slamming down and rising slowly). It makes sounds as it warns, comes on, runs and goes off
## ([member sound]; built-in ones for each look, [MDSHazardSounds], or your own streams), and tells
## ([signal turned_on], [signal turned_off], [signal warned]), so its look (MDS 2.5D's 3D) follows.
## Pop-up spikes animated in a room's 3D scene ([code]MDS25DClipBodies[/code], [method set_out])
## follow the switch too: off, they stay in.
##
## With [member hurts_enemies] it hurts enemies as well: a bell, a falling column, a rolling stone the
## player can lure them under. One that swings out of the play plane ([MDSInDepth]) hurts only near it.

## It came on (it hurts from now).
signal turned_on
## It went off.
signal turned_off
## It will come on in [member warn_time] seconds.
signal warned
## A crusher's (travel style CRUSH) slam reached the end of its travel.
signal slammed

enum Mode { DAMAGE, RESPAWN }
enum Look { SPIKES, THORNS, PIT, NONE, SAW, LASER, FLAME, CRUSHER, ELECTRIC }
enum Switching { ALWAYS, TIMED, FLAG, MANUAL }
enum Travel { SMOOTH, CRUSH }

@export var mode: Mode = Mode.RESPAWN
@export var damage := 1
## The hit's damage type (resistances scale it).
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, MDSDamageInfo.TYPES) var damage_type := "physical"
## A status it puts on the player as it hurts it ([MDSStatusEffect]).
@export var status: MDSStatusEffect
@export var knockback := Vector2(240, -340)
@export var size := Vector2(128, 32):
	set(v):
		size = v.max(Vector2(8, 8))
		_fit()
		queue_redraw()
@export var look: Look = Look.SPIKES:
	set(v):
		look = v
		queue_redraw()
@export var color := Color(0.78, 0.78, 0.82)
## The player's down attack in the air bounces off it. Off for what must not be a step up.
@export var pogo := true
## It hurts enemies too, each at most once in [constant MDSHitbox.ENEMY_EVERY] seconds.
@export var hurts_enemies := false:
	set(v):
		hurts_enemies = v
		notify_property_list_changed()
## Its damage to enemies (0: as much as to the player).
@export_range(0, 100, 1, "or_greater") var enemy_damage := 0
## It also strikes what an attack would set off, as an attack does, each at most once in that time: a switch,
## a gong, a column that topples ([MDSToppling]), a boss caught in its loop ([MDSTimeLoop]).
@export var strikes_objects := false
## One that something moves out of the play plane ([MDSInDepth]) hurts only this near to it (px; 0: as near
## as what moves it says). Less than half of what is swung leaves time to slide under it.
@export_range(0.0, 400.0, 1.0, "or_greater", "suffix:px") var depth_reach := 0.0

@export_group("Control")
## ALWAYS: always on. TIMED: on for [member on_time], off for [member off_time]. FLAG: on while
## [member flag] is set. MANUAL: as game code says ([method turn_on], [method turn_off]).
@export var control: Switching = Switching.ALWAYS:
	set(v):
		control = v
		notify_property_list_changed()
## MANUAL: whether it starts on.
@export var start_on := true
## TIMED: seconds on in each cycle.
@export_range(0.05, 60.0, 0.05, "or_greater") var on_time := 1.5
## TIMED: seconds off in each cycle.
@export_range(0.0, 60.0, 0.05, "or_greater") var off_time := 1.5
## Seconds of warning before it comes on (TIMED; a [method turn_on] with warn).
@export_range(0.0, 10.0, 0.05) var warn_time := 0.4
## TIMED: seconds into the cycle it starts at, so a row of jets fires one after another.
@export var time_offset := 0.0
## FLAG: the story flag that turns it on ([method MDSGameplay.set_flag]; an [MDSSwitch]'s flag).
@export var flag := ""
## FLAG: on while the flag is NOT set instead (a lever that switches the lasers off).
@export var flag_inverted := false

@export_group("Travel")
## How far it moves from where it is placed (px), and back, while it is on. Zero: it stays.
@export var travel := Vector2.ZERO
## Seconds one way.
@export_range(0.05, 60.0, 0.05, "or_greater") var travel_time := 2.0
## Seconds it waits at each end.
@export_range(0.0, 60.0, 0.05, "or_greater") var travel_wait := 0.4
## SMOOTH: eased both ways. CRUSH: slams out in a fifth of [member travel_time], rises back slowly.
@export var travel_style: Travel = Travel.SMOOTH

@export_group("Sound")
## Makes sound: as it warns, comes on, runs and goes off.
@export var sound := true
## Your own sounds; empty ones use the look's built-in sound ([MDSHazardSounds]).
@export var sound_on: AudioStream
@export var sound_loop: AudioStream
@export var sound_warn: AudioStream
@export var sound_off: AudioStream
## A crusher's slam, landing.
@export var sound_hit: AudioStream
@export_range(-40.0, 12.0, 0.5) var sound_volume_db := -4.0
## How far away it can be heard (px).
@export_range(64.0, 8000.0, 1.0) var sound_range := 900.0
@export var sound_bus: StringName = &"SFX"

var hitbox: MDSHitbox
## Seconds since it started, on the game's clock (it stops while the game is paused).
var clock := 0.0
var _on := true
## For a pop-up hazard moved by a clip of MDS 2.5D's 3D scene ([method set_out]): whether its part is out.
var clip_out := true
var _pops := false
var _away := false ## out of the play plane
var _warning := false
var _manual_on := true
var _manual_warn_left := -1.0
var _home := Vector2.ZERO
var _travel_clock := 0.0
var _slam_done := false
var _sfx: AudioStreamPlayer2D
var _loop: AudioStreamPlayer2D
var _kit: MDSGameplay

func _validate_property(p: Dictionary) -> void:
	if p.name in ["on_time", "off_time", "time_offset"] and control != Switching.TIMED:
		p.usage = PROPERTY_USAGE_NO_EDITOR
	elif p.name in ["flag", "flag_inverted"] and control != Switching.FLAG:
		p.usage = PROPERTY_USAGE_NO_EDITOR
	elif p.name == "start_on" and control != Switching.MANUAL:
		p.usage = PROPERTY_USAGE_NO_EDITOR
	elif p.name == "enemy_damage" and not hurts_enemies:
		p.usage = PROPERTY_USAGE_NO_EDITOR

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = MDSGameplaySetup.player_detect_mask()
	var a := MDSAttackData.make("hazard", damage, [])
	a.knockback = knockback
	a.hitstop_ms = 50
	a.damage_type = damage_type
	a.status = status
	hitbox = MDSHitbox.make(MDSHitbox.Team.HAZARD, size, a)
	hitbox.name = "Hitbox"
	hitbox.one_hit_per_target = false
	hitbox.respawn = mode == Mode.RESPAWN
	hitbox.pogo = pogo
	hitbox.hits_enemies = hurts_enemies
	hitbox.enemy_damage = enemy_damage
	hitbox.strikes_objects = strikes_objects
	add_child(hitbox)
	# The player's down attack finds it (a pogo off the spikes, see MDSAttackController).
	hitbox.monitorable = true
	_fit()
	body_entered.connect(func(b: Node) -> void:
		if b is MDSPlayer:
			(b as MDSPlayer).hazards_touching += 1)
	body_exited.connect(func(b: Node) -> void:
		if b is MDSPlayer:
			(b as MDSPlayer).hazards_touching = maxi(0, (b as MDSPlayer).hazards_touching - 1))
	_home = position
	_manual_on = start_on
	if sound:
		_make_sound_players()
	if control == Switching.FLAG:
		_kit = MDSGameplay.find_from(self)
		if _kit:
			_kit.flag_changed.connect(_on_flag_changed)
	_on = _wanted_on()
	_set_hurting(_on)
	if _on:
		_play_loop()

## Whether it hurts now.
func is_on() -> bool:
	return _on

## Whether it is warning that it will come on.
func is_warning() -> bool:
	return _warning

## Where it was placed (it moves from there with [member travel]).
func home() -> Vector2:
	return _home

## Turns it on (and makes it MANUAL), after [member warn_time] of warning when [param warn].
func turn_on(warn := false) -> void:
	_manual_on = true
	control = Switching.MANUAL
	if warn and warn_time > 0.0 and not _on:
		_manual_warn_left = warn_time
		_set_warning(true)
	else:
		_manual_warn_left = -1.0
		_update(0.0)

## Turns it off (and makes it MANUAL).
func turn_off() -> void:
	_manual_on = false
	_manual_warn_left = -1.0
	control = Switching.MANUAL
	_update(0.0)

## On to off, off to on.
func toggle() -> void:
	if _on or _manual_warn_left >= 0.0:
		turn_off()
	else:
		turn_on()

## Where it is in its cycle: 0 just came on .. 1 (TIMED), else 0.
func cycle_phase() -> float:
	var period := on_time + off_time
	return fposmod(clock + time_offset, period) / period if control == Switching.TIMED and period > 0.0 else 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update(delta)

func _update(delta: float) -> void:
	clock += delta
	if _manual_warn_left >= 0.0:
		_manual_warn_left -= delta
		if _manual_warn_left <= 0.0:
			_manual_warn_left = -1.0
	var want := _wanted_on()
	if want != _on:
		var was_out := is_out()
		_on = want
		_set_warning(false)
		_set_hurting(_on)
		if _pops:
			# A pop-up part sounds as it comes out and goes in, not as it is switched.
			_sound_out(was_out)
		if _on:
			if not _pops:
				_play(sound_on, "on")
			_play_loop()
			turned_on.emit()
		else:
			_stop_loop()
			if not _pops:
				_play(sound_off, "off")
			turned_off.emit()
		queue_redraw()
	elif not _on:
		var w := _wanted_warning()
		if w != _warning:
			_set_warning(w)
	if _on and travel != Vector2.ZERO:
		_travel_clock += delta
		var k := travel_amount(_travel_clock)
		position = _home + travel * k
		if travel_style == Travel.CRUSH:
			if k >= 0.999 and not _slam_done:
				_slam_done = true
				_play(sound_hit, "hit")
				slammed.emit()
			elif k < 0.999:
				_slam_done = false

## How far along [member travel] it is after [param seconds] of moving: 0 home .. 1 the far end.
func travel_amount(seconds: float) -> float:
	var out_time := travel_time * (0.2 if travel_style == Travel.CRUSH else 1.0)
	var back_time := travel_time
	var cycle := out_time + travel_wait + back_time + travel_wait
	var t := fposmod(seconds, cycle)
	if t < out_time:
		var k := t / out_time
		return k * k if travel_style == Travel.CRUSH else ease_in_out(k)
	t -= out_time
	if t < travel_wait:
		return 1.0
	t -= travel_wait
	if t < back_time:
		return 1.0 - ease_in_out(t / back_time)
	return 0.0

static func ease_in_out(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)

func _wanted_on() -> bool:
	match control:
		Switching.TIMED:
			return fposmod(clock + time_offset, on_time + off_time) < on_time
		Switching.FLAG:
			var set_now := MDSGameplay.truthy(_kit.get_flag(flag)) if _kit and not flag.is_empty() else false
			return set_now != flag_inverted
		Switching.MANUAL:
			return _manual_on and _manual_warn_left < 0.0
	return true

func _wanted_warning() -> bool:
	if control == Switching.TIMED and warn_time > 0.0 and off_time > 0.0:
		var period := on_time + off_time
		var t := fposmod(clock + time_offset, period)
		return t >= period - minf(warn_time, off_time)
	return _manual_warn_left >= 0.0

func _on_flag_changed(f: String, _v: Variant) -> void:
	if f == MDSGameplay.normalize_id(flag):
		_update(0.0)

func _set_warning(w: bool) -> void:
	if w == _warning:
		return
	_warning = w
	if w:
		_play(sound_warn, "warn")
		warned.emit()
	queue_redraw()

func _set_hurting(on: bool) -> void:
	if hitbox:
		hitbox.active = on and (clip_out or not _pops) and not _away

## Out of the play plane it hurts nobody ([MDSInDepth] says so every physics frame).
func set_away(value: bool) -> void:
	if value != _away:
		_away = value
		_set_hurting(_on)

## Whether it is out of the play plane.
func is_away() -> bool:
	return _away

## Called every physics frame by an [code]MDS25DClipBodies[/code] for a pop-up hazard (pop-up
## spikes animated in the room's 3D scene): whether its part is out now. It hurts only while it is
## out and on; switched off, its part is held in. It makes its "on" sound as it comes out and its
## "off" sound as it goes back in.
func set_out(value: bool) -> void:
	var was_out := is_out()
	_pops = true
	clip_out = value
	_set_hurting(_on)
	_sound_out(was_out)

## Whether it is out: on, and, for a pop-up hazard ([method set_out]), its part is out.
func is_out() -> bool:
	return _on and (clip_out or not _pops)

## Whether a clip of MDS 2.5D's 3D scene pops it up and down ([method set_out]).
func pops_up() -> bool:
	return _pops

func _sound_out(was_out: bool) -> void:
	var now := is_out()
	if now != was_out:
		_play(sound_on if now else sound_off, "on" if now else "off")

# --- Sound ------------------------------------------------------------------------------------------

func _make_sound_players() -> void:
	var bus := MDSSfx.bus_or_master(sound_bus)
	_sfx = AudioStreamPlayer2D.new()
	_sfx.name = "HazardSound"
	_loop = AudioStreamPlayer2D.new()
	_loop.name = "HazardLoop"
	for p: AudioStreamPlayer2D in [_sfx, _loop]:
		p.bus = bus
		p.volume_db = sound_volume_db
		p.max_distance = sound_range
		p.attenuation = 1.6
		add_child(p, false, Node.INTERNAL_MODE_FRONT)

## The stream played for [param part] ([constant MDSHazardSounds.PARTS]): its own, else the
## look's built-in one (null: none).
func sound_for(part: String) -> AudioStream:
	var own: AudioStream
	match part:
		"on": own = sound_on
		"loop": own = sound_loop
		"warn": own = sound_warn
		"off": own = sound_off
		"hit": own = sound_hit
	return own if own else MDSHazardSounds.get_sound(look, part)

## The sound playing now for a one-off part, or null (for tests and tools).
func playing_sound() -> AudioStream:
	return _sfx.stream if _sfx and _sfx.playing else null

## The loop playing now, or null.
func playing_loop() -> AudioStream:
	return _loop.stream if _loop and _loop.playing else null

func _play(_own: AudioStream, part: String) -> void:
	if not _sfx or not sound:
		return
	var s := sound_for(part)
	if s:
		_sfx.stream = s
		_sfx.play()

func _play_loop() -> void:
	if not _loop or not sound:
		return
	var s := sound_for("loop")
	if s and (_loop.stream != s or not _loop.playing):
		_loop.stream = s
		_loop.play()

func _stop_loop() -> void:
	if _loop:
		_loop.stop()

# --- Shape and drawing -------------------------------------------------------------------------------

func _fit() -> void:
	if not is_inside_tree():
		return
	var cs := get_node_or_null(^"Shape") as CollisionShape2D
	if not cs:
		if Engine.is_editor_hint():
			return
		cs = CollisionShape2D.new()
		cs.name = "Shape"
		add_child(cs)
	if not cs.shape is RectangleShape2D:
		cs.shape = RectangleShape2D.new()
	(cs.shape as RectangleShape2D).size = size
	if hitbox:
		hitbox.get_rect_shape().size = size

func _draw() -> void:
	var r := Rect2(-size * 0.5, size)
	var off := not Engine.is_editor_hint() and not _on
	var blink := _warning and int(clock * 12.0) % 2 == 0
	match look:
		Look.SPIKES, Look.THORNS:
			var n := maxi(1, int(size.x / 16.0))
			var w := size.x / n
			var c := color if look == Look.SPIKES else Color(0.35, 0.5, 0.25)
			# Off, the spikes are sunk into the floor (a stub); warning, half out.
			var top := r.position.y
			if off:
				top = r.end.y - size.y * (0.45 if _warning else 0.2)
			for i in n:
				var x := r.position.x + i * w
				draw_colored_polygon(PackedVector2Array([Vector2(x, r.end.y), Vector2(x + w * 0.5, top), Vector2(x + w, r.end.y)]), c)
				draw_line(Vector2(x + w * 0.5, top), Vector2(x + w * 0.5, r.end.y), c.darkened(0.35), 1.0)
		Look.PIT:
			draw_rect(r, Color(0.02, 0.02, 0.03, 0.85))
		Look.SAW:
			var rad := minf(size.x, size.y) * 0.5
			var c := color.darkened(0.4) if off else color
			var turn := clock * 12.0 if not off else 0.0
			var pts := PackedVector2Array()
			for i in 32:
				var a := TAU * i / 32.0 + turn
				pts.append(Vector2(cos(a), sin(a)) * (rad if i % 2 == 0 else rad * 0.78))
			draw_colored_polygon(pts, c)
			draw_circle(Vector2.ZERO, rad * 0.25, c.darkened(0.5))
		Look.LASER:
			var horiz := size.x >= size.y
			var e1 := Vector2(r.position.x, 0) if horiz else Vector2(0, r.position.y)
			var e2 := Vector2(r.end.x, 0) if horiz else Vector2(0, r.end.y)
			var beam := laser_color()
			if not off:
				draw_line(e1, e2, beam, minf(size.x, size.y) * 0.6)
				draw_line(e1, e2, Color(1, 0.9, 0.9), minf(size.x, size.y) * 0.2)
			elif blink:
				draw_line(e1, e2, Color(beam, 0.5), 2.0)
			for e: Vector2 in [e1, e2]:
				draw_rect(Rect2(e - Vector2(6, 6), Vector2(12, 12)), Color(0.3, 0.3, 0.35))
		Look.FLAME:
			draw_rect(Rect2(Vector2(-8, r.end.y - 10), Vector2(16, 10)), Color(0.3, 0.28, 0.27))
			if not off:
				for i in 4:
					var k := 1.0 - i * 0.22
					var flick := 0.85 + 0.15 * sin(clock * 30.0 + i)
					var ht := size.y * k * flick
					var wd := size.x * 0.5 * k
					draw_colored_polygon(PackedVector2Array([Vector2(-wd, r.end.y - 10), Vector2(0, r.end.y - 10 - ht), Vector2(wd, r.end.y - 10)]), Color(1.0, 0.35 + i * 0.18, 0.1, 0.9))
			elif blink:
				draw_circle(Vector2(0, r.end.y - 14), 4.0, Color(1.0, 0.6, 0.2))
		Look.CRUSHER:
			draw_rect(r, color.darkened(0.2))
			var n := maxi(1, int(size.x / 16.0))
			var w := size.x / n
			for i in n:
				var x := r.position.x + i * w
				draw_colored_polygon(PackedVector2Array([Vector2(x, r.end.y), Vector2(x + w * 0.5, r.end.y + 10), Vector2(x + w, r.end.y)]), color)
		Look.ELECTRIC:
			var c := Color(0.5, 0.8, 1.0)
			draw_rect(Rect2(r.position, Vector2(6, size.y)), Color(0.3, 0.3, 0.35))
			draw_rect(Rect2(Vector2(r.end.x - 6, r.position.y), Vector2(6, size.y)), Color(0.3, 0.3, 0.35))
			if not off or blink:
				var rng := RandomNumberGenerator.new()
				rng.seed = int(clock * 20.0)
				for line in 3:
					var y := lerpf(r.position.y + 6, r.end.y - 6, (line + 0.5) / 3.0)
					var prev := Vector2(r.position.x + 6, y)
					for s in 8:
						var p := Vector2(lerpf(r.position.x + 6, r.end.x - 6, (s + 1) / 8.0), y + rng.randf_range(-6, 6))
						draw_line(prev, p, c if not off else Color(c, 0.4), 2.0)
						prev = p
		_:
			if Engine.is_editor_hint():
				draw_rect(r, Color(1, 0.3, 0.2, 0.25))
				draw_rect(r, Color(1, 0.3, 0.2), false, 1.0)

## A laser's beam color: [member color], or red while it is left at the default grey.
func laser_color() -> Color:
	return Color(1.0, 0.2, 0.25) if color.is_equal_approx(Color(0.78, 0.78, 0.82)) else color

func _process(_delta: float) -> void:
	# Moving looks redraw every frame (saws turning, flames, arcs, blinking warnings).
	if not Engine.is_editor_hint() and (look in [Look.SAW, Look.FLAME, Look.ELECTRIC] or _warning):
		queue_redraw()
