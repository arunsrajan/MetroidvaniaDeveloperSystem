@tool
class_name MDS25DSceneAnimations
extends Node
## Plays the animations made in a 3D scene: a room's own 3D scene ([code]scene_3d[/code]), a prop's
## scene, any model with clips baked in Blender or another 3D tool (a turning water wheel, swaying
## vines, a gate that opens). [MDS25DView] gives each room one as the room loads, and the 2.5D
## preview dock gives the room it shows one.
##
## A .glb from Blender keeps every action as a clip of one AnimationPlayer, which plays one clip at
## a time. Here every clip gets a player of its own, so all of them can play at once; a clip's held
## tracks (the rest pose Blender writes for the parts other clips move) are left out of it, so it
## doesn't hold those parts still.
##
## What plays is set by a dictionary (the room value [constant MDS25DView.ROOM_ANIM_KEY]):
## [codeblock]
## {"play": true,          # clips play as the scene loads (default true)
##  "speed": 1.0,          # every clip, and the turning machine props under it
##  "clips": {"WheelSpin": {"speed": 0.5},
##            "GateOpen": {"flag": "mill_lever"},       # opens when the flag is set, closes when cleared
##            "Lightning": {"play": false, "loop": false},   # waits for game code: play("Lightning")
##            "Hammer": {"sound": "res://sfx/creak.ogg", "hit_sound": "crusher", "hit_times": [0.4]}}}
## [/codeblock]
## A clip [b]plays[/b] as the scene loads unless [code]play[/code] says not (the scene's
## [code]play[/code], else true). It [b]loops[/b] unless [code]loop[/code] says not (a clip with a
## flag: unless it says so). A clip with a [b]flag[/b] follows that story flag
## ([method MDSGameplay.set_flag], an [MDSSwitch]): set, it plays forward (a looping clip plays);
## cleared, it plays back (a looping clip pauses). A flag already set when the scene loads shows the
## clip at its end. A flag that counts can be compared: [code]"flag": "water_level>=2"[/code],
## [code]"water_level=1"[/code]. [code]![/code] before one means not set, and commas ask for several at
## once: [code]"flag": "bell_rung, !arch_mended"[/code]. With [code]"once": true[/code] the clip plays each time
## its flag is set and never back: cleared, it stands at its start again (a gong that is struck, a
## [constant MDSSwitch.Mode.TIMED] switch's flag).
##
## A clip with [b]steps[/b] is a dial: it doesn't play, it [i]stands[/i] where its flag's number says,
## and goes there (at its speed, forward or back) when the number changes. [code]{"flag": "hour",
## "steps": 12, "loop": true}[/code] is a clock hand, a twelfth of its clip for each hour, going the
## short way round; without [code]loop[/code] 0 is the clip's start and [code]steps[/code] its end (a
## gauge, a lift with floors). [code]start[/code] is the number before the flag is first set (0).
##
## [b]Each object on its own:[/b] one clip often moves many things (Blender bakes every object into
## the clip it was animated in: three clockworks, two hourglasses). [code]"parts"[/code] gives an
## object, by its node name ([code]*[/code] for any ending), settings of its own, any of a clip's:
## it is taken out of its clip into a clip of its own, named as the object, which plays, loops,
## speeds, follows a flag and sounds as it says, else as its clip:
## [codeblock]
## {"parts": {"Clock2": {"speed": 0.5, "reverse": true},       # runs backwards at half speed
##            "Hourglass*": {"offset": 1.2, "sound": "res://sfx/sand.ogg"},
##            "Clock3": {"flag": "clock_fixed"}}}               # still until the flag is set
## [/codeblock]
## [code]reverse[/code] plays a clip (or an object) backwards; [code]offset[/code] starts it that
## many seconds in, so objects alike aren't in step. [method parts_of] lists what a clip moves.
##
## A clip can make [b]sound[/b] (positional, from the part it moves, in 3D): [code]sound[/code] is
## a sound file ([code]res://...[/code]) or a built-in one by name ([constant BUILT_IN_SOUNDS]:
## [code]saw[/code], [code]laser[/code], [code]flame[/code]...). It plays over and over while a
## looping clip plays and stops when the clip stops or is paused; a clip that doesn't loop plays it
## once each time it starts, forward or back (a gate opening and closing).
## [code]hit_sound[/code] plays at the clip's [code]hit_times[/code] (seconds into it) each time it
## gets there: a hammer landing, a wheel's paddle splashing. [code]sound_volume_db[/code] (-6),
## [code]sound_range[/code] (metres it is heard to, 30), [code]sound_at[/code] (the part it comes
## from; the first part the clip moves) and [code]sound_follows_speed[/code] (true: faster clips
## sound higher) tune it. Nothing plays while the scene is hidden (a room made ahead of time).
##
## From game code: [code]MDS25DView.find(get_tree()).animations().play("GateOpen")[/code], or
## [method pause], [method resume], [method stop], [member speed], [method set_clip_speed],
## [method seek], [signal clip_finished].

## A clip finished playing (one that doesn't loop), forward or back.
signal clip_finished(clip: StringName)

const NODE_NAME := &"SceneAnimations"
const GROUP := &"mds25d_scene_animations"
## The built-in sounds a clip's [code]sound[/code] or [code]hit_sound[/code] can name ([MDSHazardSounds]).
const BUILT_IN_SOUNDS := {"spikes": MDSHazard.Look.SPIKES, "thorns": MDSHazard.Look.THORNS, "saw": MDSHazard.Look.SAW,
	"laser": MDSHazard.Look.LASER, "flame": MDSHazard.Look.FLAME, "crusher": MDSHazard.Look.CRUSHER,
	"electric": MDSHazard.Look.ELECTRIC}
## The settings a clip, or an object of one ([code]parts[/code]), can have besides its sound.
const CLIP_KEYS := ["play", "loop", "speed", "reverse", "offset", "flag", "once", "steps", "start"]
## The settings of a clip's sound, with their defaults.
const SOUND_KEYS := {"sound": "", "hit_sound": "", "hit_times": [], "sound_volume_db": -6.0, "sound_range": 30.0,
	"sound_at": "", "sound_follows_speed": true}

## The scene whose animations these are.
var root: Node3D
## The settings it was made with (see the class description).
var config: Dictionary = {}
## How fast every clip plays (1 as made; 0.5 half speed), times [member view_speed].
var speed := 1.0:
	set(v):
		speed = maxf(v, 0.0)
		_apply_spin()
## Set by the view (its [member MDS25DView.animation_speed]): every scene's speed is times this.
var view_speed := 1.0:
	set(v):
		view_speed = maxf(v, 0.0)
		for c in _nested():
			c.view_speed = view_speed
## Stops every clip and turning prop where it is ([method resume] or false plays them on).
var paused := false:
	set(v):
		paused = v
		for c in _nested():
			c.paused = paused
		_apply_spin()
## Whether its parts that turn by themselves ([member MDS25DProp.spin]) follow [member speed] and
## [member paused] (the room's does; a prop's own doesn't).
var owns_spin := true

## clip name -> {player: AnimationPlayer (its own), anim: StringName, flag: String, loop: bool}
var _clips: Dictionary = {}
var _order: PackedStringArray = []
var _kit: Object
var _was_on: Dictionary = {} ## clip whose flag is compared (level>=2) -> whether it was met
var _dials := {} ## clip with steps -> where in it it belongs (s)
var _spin_parts: Array = []
## clip made of an object ([code]parts[/code]) -> {part, clip: the clip it was taken out of}
var _part_of: Dictionary = {}
## The scene's clips as made, before any object was taken out: clip name -> its Animation.
var _made: Dictionary = {}
var _made_order: PackedStringArray = []
## clip name -> {loop: AudioStreamPlayer3D or null, hit: AudioStreamPlayer3D or null, times: Array, was: bool, follows: bool}
var _sounds: Dictionary = {}

## Gives [param scene] a [MDS25DSceneAnimations] (a child named [constant NODE_NAME]) set by
## [param p_config] and plays what it says. Flags are read from [param kit] (an [MDSGameplay], or
## null). Null when the scene has nothing that moves (no clips, no turning parts).
static func attach(scene: Node3D, p_config: Dictionary = {}, kit: Object = null, p_owns_spin := true) -> MDS25DSceneAnimations:
	if not scene:
		return null
	var a := MDS25DSceneAnimations.new()
	a.name = NODE_NAME
	a.owns_spin = p_owns_spin
	a.setup(scene, p_config, kit)
	if a._clips.is_empty() and a._spin_parts.is_empty() and a._nested().is_empty():
		a.free()
		return null
	scene.add_child(a)
	return a

## The [MDS25DSceneAnimations] of [param scene], or null.
static func of(scene: Node) -> MDS25DSceneAnimations:
	return scene.get_node_or_null(NodePath(NODE_NAME)) as MDS25DSceneAnimations if scene else null

## The clips in [param scene] (a 3D scene file's root, instanced), as this names them.
static func clip_names(scene: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for e: Dictionary in _sources(scene):
		out.append(e.name)
	return out

## The clips in [param scene] and what [param p_config] makes of each, without playing them:
## [{name, length, play, loop, speed, flag}].
static func describe(scene: Node, p_config: Dictionary = {}) -> Array:
	var reader := MDS25DSceneAnimations.new()
	reader.config = p_config if p_config else {}
	var out: Array = []
	var found := _sources(scene)
	var extra := _split_parts(found, reader._parts_config())
	for e: Dictionary in extra:
		reader._part_of[e.name] = {"part": e.part, "clip": e.of_clip}
	for e: Dictionary in found + extra:
		var st := reader.clip_settings(e.name)
		var anim: Animation = e.animation
		var one := {"name": e.name, "length": snappedf(anim.length, 0.01), "play": st.play, "loop": st.loop, "speed": st.speed, "flag": st.flag}
		if st.reverse:
			one.reverse = true
		if st.offset != 0.0:
			one.offset = st.offset
		if st.steps > 0:
			one.steps = st.steps
			one.start = st.start
		if e.has("part"):
			one.part_of = e.of_clip
		else:
			var left := PackedStringArray()
			for part in parts_in(anim):
				if not _taken_with(anim, part, e.get("exclude", PackedStringArray())):
					left.append(part)
			one.parts = left
		var mine := reader._config_for(e.name)
		for key: String in ["sound", "hit_sound", "hit_times"]:
			if mine.has(key):
				one[key] = mine[key]
		out.append(one)
	reader.free()
	return out

## The objects [param anim] moves, by node name (with the parents of each in its path).
static func parts_in(anim: Animation) -> PackedStringArray:
	var out := PackedStringArray()
	for t in anim.get_track_count():
		if not _moves(anim, t):
			continue
		var path := NodePath(String(anim.track_get_path(t)).get_slice(":", 0))
		for i in path.get_name_count():
			var nm := String(path.get_name(i))
			if not nm in out and nm != ".":
				out.append(nm)
	return out

## The objects clip [param clip] moves (the parts [code]parts[/code] can name).
func parts_of(clip: StringName) -> PackedStringArray:
	var c := _name_of(clip)
	if c.is_empty():
		return PackedStringArray()
	var p: AnimationPlayer = _clips[c].player
	return parts_in(p.get_animation(_clips[c].anim))

## The scene's clips as made, before [code]parts[/code] took any object out of them.
func made_clips() -> PackedStringArray:
	return _made_order.duplicate()

## Every object clip [param clip] moves as made (whether or not [code]parts[/code] took it out),
## each with the object above it that the clip moves too ([code]under[/code], "" for none: the
## object goes with that one once that one has settings of its own): [{name, under}].
func made_parts(clip: String) -> Array:
	var anim: Animation = _made.get(clip)
	var out: Array = []
	if not anim:
		return out
	var names := parts_in(anim)
	for part in names:
		var under := ""
		for t in anim.get_track_count():
			var path := _track_names(anim, t)
			var i := path.find(part)
			for j in range(i - 1, -1, -1):
				if names.has(path[j]):
					under = path[j]
					break
			if not under.is_empty():
				break
		out.append({"name": part, "under": under})
	return out

## The settings object [param part] of clip [param clip] has: its own ([code]parts[/code]), else
## its clip's ([method clip_settings]), as {play, loop, speed, reverse, offset, flag, once, steps, start, own}.
func part_settings(part: String, clip: String) -> Dictionary:
	var made := _clip_config(clip).duplicate()
	var own: Variant = _named(_parts_config(), part)
	if own is Dictionary:
		made.merge(own, true)
	var flag := str(made.get("flag", "")).strip_edges()
	return {"play": bool(made.get("play", config.get("play", true))) and flag.is_empty(),
		"loop": bool(made.get("loop", flag.is_empty())),
		"speed": absf(float(made.get("speed", 1.0))),
		"reverse": bool(made.get("reverse", false)),
		"offset": float(made.get("offset", 0.0)),
		"flag": flag,
		"once": bool(made.get("once", false)),
		"steps": maxi(0, int(made.get("steps", 0))),
		"start": int(made.get("start", 0)),
		"own": own is Dictionary}

## Takes the objects [param pcfg] names out of the clips in [param found] (they get
## [code]exclude[/code]): a clip of its own for each, [{name, animation, source, anim, part, of_clip}].
static func _split_parts(found: Array, pcfg: Dictionary) -> Array:
	var extra: Array = []
	if pcfg.is_empty():
		return extra
	var clip_names := {}
	for e: Dictionary in found:
		clip_names[String(e.name)] = true
	var owners := {} # part -> how many clips move it
	var per_clip := {} # clip index -> parts to take
	for i in found.size():
		var anim: Animation = found[i].animation
		var taken := PackedStringArray()
		for part in parts_in(anim):
			if _named(pcfg, part) != null:
				taken.append(part)
		# A part under another taken part goes with it.
		var kept := PackedStringArray()
		for part in taken:
			var under := false
			for other in taken:
				if other != part and _is_under(anim, part, other):
					under = true
			if not under:
				kept.append(part)
				owners[part] = int(owners.get(part, 0)) + 1
		per_clip[i] = kept
	for i in found.size():
		var e: Dictionary = found[i]
		var anim: Animation = e.animation
		var kept: PackedStringArray = per_clip[i]
		if kept.is_empty():
			continue
		e.exclude = kept
		for part in kept:
			var sub := Animation.new()
			sub.length = anim.length
			sub.loop_mode = anim.loop_mode
			for t in anim.get_track_count():
				if _track_names(anim, t).has(part):
					anim.copy_track(t, sub)
			var nm := part if int(owners.get(part, 0)) == 1 and not clip_names.has(part) else "%s:%s" % [e.name, part]
			extra.append({"name": nm, "animation": sub, "source": e.source, "anim": e.anim, "part": part, "of_clip": e.name})
	return extra

## Whether every moving track of [param part] in [param anim] goes with one of [param taken].
static func _taken_with(anim: Animation, part: String, taken: PackedStringArray) -> bool:
	if taken.is_empty():
		return false
	for t in anim.get_track_count():
		var names := _track_names(anim, t)
		if not names.has(part) or not _moves(anim, t):
			continue
		var gone := false
		for other in taken:
			if names.has(other):
				gone = true
		if not gone:
			return false
	return true

## The node names in track [param t]'s path.
static func _track_names(anim: Animation, t: int) -> PackedStringArray:
	var out := PackedStringArray()
	var path := NodePath(String(anim.track_get_path(t)).get_slice(":", 0))
	for i in path.get_name_count():
		out.append(String(path.get_name(i)))
	return out

## Whether [param part] sits under [param other] in a track's path of [param anim].
static func _is_under(anim: Animation, part: String, other: String) -> bool:
	for t in anim.get_track_count():
		var names := _track_names(anim, t)
		var a := names.find(other)
		var b := names.find(part)
		if a >= 0 and b > a:
			return true
	return false

static func _named(d: Dictionary, part_name: String) -> Variant:
	if d.has(part_name):
		return d[part_name]
	for k: Variant in d:
		if part_name.match(str(k)):
			return d[k]
	return null

func _parts_config() -> Dictionary:
	var v: Variant = config.get("parts", {})
	var out := {}
	if v is Dictionary:
		for k: Variant in v:
			if v[k] is Dictionary:
				out[str(k)] = v[k]
	return out

## Reads [param scene]'s clips and sets them up ([method attach] does this).
func setup(scene: Node3D, p_config: Dictionary, kit: Object = null) -> void:
	root = scene
	config = p_config if p_config else {}
	_kit = kit
	speed = float(config.get("speed", 1.0))
	var found := _sources(scene)
	# A track that moves in one clip and is only held in another is that first clip's.
	var moving := {}
	for e: Dictionary in found:
		var anim: Animation = e.animation
		for t in anim.get_track_count():
			if _moves(anim, t):
				moving[_track_key(anim, t)] = true
	for e: Dictionary in found:
		_made[e.name] = e.animation
		_made_order.append(e.name)
	var extra := _split_parts(found, _parts_config())
	for e: Dictionary in extra:
		_part_of[e.name] = {"part": e.part, "clip": e.of_clip}
	for e: Dictionary in found + extra:
		_add_clip(e, moving)
	for c in _order:
		_add_sound(c)
	if owns_spin:
		for n in scene.find_children("*", "Node3D", true, false):
			if n.is_in_group(MDS25DShapes.SPIN_GROUP):
				_spin_parts.append(n)
		if scene.is_in_group(MDS25DShapes.SPIN_GROUP):
			_spin_parts.append(scene)
	_apply_spin()
	if _kit and _kit.has_signal(&"flag_changed") and _has_flags():
		_kit.connect(&"flag_changed", _on_flag_changed)
	for c in _order:
		var s := clip_settings(c)
		if is_dial(c):
			_dials[c] = _dial_place(c)
			seek(c, _dials[c])
		elif not str(s.flag).is_empty():
			_was_on[c] = _flag_on(str(s.flag))
			if _was_on[c]:
				_show_end(c)
		elif s.play:
			play(c)

func _enter_tree() -> void:
	add_to_group(GROUP)

func _exit_tree() -> void:
	if _kit and is_instance_valid(_kit) and _kit.is_connected(&"flag_changed", _on_flag_changed):
		_kit.disconnect(&"flag_changed", _on_flag_changed)

func _process(delta: float) -> void:
	var step := 0.0 if paused else delta * speed * view_speed
	for c in _order:
		var p: AnimationPlayer = _clips[c].player
		if not is_instance_valid(p):
			continue
		var before := p.current_animation_position if p.is_playing() or _dials.has(c) else 0.0
		var moving := step > 0.0 and p.is_playing()
		if _dials.has(c):
			moving = step > 0.0 and _turn_dial(c, step * absf(p.speed_scale))
		elif moving:
			p.advance(step)
		if _sounds.has(c):
			_sound(c, p, moving and (p.is_playing() or _dials.has(c)), before)

## The sound player of [param clip] that plays while it plays (or once as it starts), or null.
func clip_sound(clip: StringName) -> AudioStreamPlayer3D:
	var c := _name_of(clip)
	return _sounds[c].loop if _sounds.has(c) else null

## The sound player of [param clip]'s [code]hit_sound[/code], or null.
func clip_hit_sound(clip: StringName) -> AudioStreamPlayer3D:
	var c := _name_of(clip)
	return _sounds[c].hit if _sounds.has(c) else null

## The stream [param value] names: a built-in sound's name ([constant BUILT_IN_SOUNDS]; its
## [param part], else another it has) or a sound file's path; null for none.
static func sound_stream(value: Variant, part := "loop") -> AudioStream:
	if value is AudioStream:
		return value
	var v := str(value).strip_edges()
	if v.is_empty():
		return null
	if BUILT_IN_SOUNDS.has(v.to_lower()):
		var look: int = BUILT_IN_SOUNDS[v.to_lower()]
		for pt in [part, "loop", "on", "hit"]:
			var st := MDSHazardSounds.get_sound(look, pt)
			if st:
				return st
		return null
	return load(v) as AudioStream if ResourceLoader.exists(v) else null

func _add_sound(c: String) -> void:
	var cfg := _config_for(c)
	var loop_clip: bool = _clips[c].loop
	var main := sound_stream(cfg.get("sound", ""), "loop" if loop_clip else "on")
	var hit := sound_stream(cfg.get("hit_sound", ""), "hit")
	if not main and not hit:
		for key in ["sound", "hit_sound"]:
			if not str(cfg.get(key, "")).is_empty():
				push_warning("MDS25DSceneAnimations: clip %s's %s \"%s\" is no sound file or built-in sound (%s)." % [c, key, cfg[key], ", ".join(BUILT_IN_SOUNDS.keys())])
		return
	var at := _sound_part(c, str(cfg.get("sound_at", "")))
	var e := {"loop": null, "hit": null, "times": [], "was": false, "follows": bool(cfg.get("sound_follows_speed", true))}
	for pair: Array in [["loop", main, "Sound_"], ["hit", hit, "HitSound_"]]:
		if not pair[1]:
			continue
		var sp := AudioStreamPlayer3D.new()
		sp.name = (pair[2] + c).validate_node_name()
		sp.stream = pair[1]
		sp.volume_db = float(cfg.get("sound_volume_db", -6.0))
		sp.max_distance = maxf(float(cfg.get("sound_range", 30.0)), 1.0)
		sp.unit_size = sp.max_distance * 0.4
		sp.bus = MDSSfx.bus_or_master(&"SFX")
		at.add_child(sp, false, Node.INTERNAL_MODE_BACK)
		e[pair[0]] = sp
	var times: Variant = cfg.get("hit_times", [])
	if times is Array or times is PackedFloat32Array or times is PackedFloat64Array:
		for t: Variant in times:
			e.times.append(float(t))
	# A sound file that doesn't loop by itself starts again while its clip still plays.
	if e.loop and loop_clip:
		(e.loop as AudioStreamPlayer3D).finished.connect(func() -> void:
			if _sounds[c].was and is_instance_valid(e.loop):
				(e.loop as AudioStreamPlayer3D).play())
	_sounds[c] = e

## The node clip [param c]'s sound comes from: [param named], else the first part the clip moves, else the scene.
func _sound_part(c: String, named: String) -> Node3D:
	if not named.is_empty() and root:
		var n := root.find_child(named, true, false) as Node3D
		if n:
			return n
		push_warning("MDS25DSceneAnimations: clip %s's sound_at names no part %s; it comes from the scene." % [c, named])
	var p: AnimationPlayer = _clips[c].player
	var base := p.get_node_or_null(p.root_node)
	var anim := p.get_animation(_clips[c].anim)
	if base:
		for t in anim.get_track_count():
			if _moves(anim, t):
				var n := base.get_node_or_null(NodePath(String(anim.track_get_path(t)).get_slice(":", 0))) as Node3D
				if n:
					return n
	return root

func _sound(c: String, p: AnimationPlayer, moving: bool, before: float) -> void:
	var e: Dictionary = _sounds[c]
	var want := moving and root and is_instance_valid(root) and root.is_visible_in_tree()
	var main: AudioStreamPlayer3D = e.loop
	if main:
		if e.follows:
			main.pitch_scale = clampf(absf(p.speed_scale) * speed * view_speed, 0.5, 2.0)
		if _clips[c].loop:
			if want and not main.playing:
				main.play()
			elif not want and main.playing:
				main.stop()
		elif want and not e.was:
			main.play()
	e.was = want
	var hit: AudioStreamPlayer3D = e.hit
	if hit and want and not (e.times as Array).is_empty():
		var now := p.current_animation_position
		var length := p.get_animation(_clips[c].anim).length
		var back := p.get_playing_speed() < 0.0
		for t: float in e.times:
			if _passed(before, now, t, length, back):
				if e.follows:
					hit.pitch_scale = clampf(absf(p.speed_scale) * speed * view_speed, 0.5, 2.0)
				hit.play()
				break

## Whether going from [param a] to [param b] (seconds, looping at [param length]) passed time [param t].
static func _passed(a: float, b: float, t: float, length: float, back := false) -> bool:
	if back:
		var tmp := a
		a = b
		b = tmp
		if b == a:
			return false
		return (a <= t and t < b) if a < b else (t >= a or t < b)
	if b == a:
		return false
	return (a < t and t <= b) if b > a else (t > a or t <= b)

## The clips, in the order the scene lists them.
func clips() -> PackedStringArray:
	return _order.duplicate()

func has_clip(clip: StringName) -> bool:
	return not _name_of(clip).is_empty()

## What [param clip] does, from [member config]: {play, loop, speed, reverse, offset, flag, once, steps, start}. A clip
## made of an object ([code]parts[/code]) has its clip's settings, but for what its own say.
func clip_settings(clip: StringName) -> Dictionary:
	var c := _name_of(clip)
	var mine := _config_for(c if not c.is_empty() else String(clip))
	var flag := str(mine.get("flag", "")).strip_edges()
	return {"play": bool(mine.get("play", config.get("play", true))) and flag.is_empty(),
		"loop": bool(mine.get("loop", flag.is_empty())),
		"speed": absf(float(mine.get("speed", 1.0))),
		"reverse": bool(mine.get("reverse", false)),
		"offset": float(mine.get("offset", 0.0)),
		"flag": flag,
		"once": bool(mine.get("once", false)),
		"steps": maxi(0, int(mine.get("steps", 0))),
		"start": int(mine.get("start", 0))}

## Plays [param clip] (from where it is; [param from_start]: from its start). Empty: every clip
## set to play ([method clip_settings]). False when there is no such clip.
func play(clip: StringName = &"", from_start := false) -> bool:
	if String(clip).is_empty():
		for c in _order:
			if clip_settings(c).play:
				play(c, from_start)
		return not _order.is_empty()
	var c := _name_of(clip)
	if c.is_empty():
		return false
	var e: Dictionary = _clips[c]
	var p: AnimationPlayer = e.player
	if from_start or p.assigned_animation != e.anim or _at_end(p, e):
		p.play(e.anim)
		var length := p.get_animation(e.anim).length
		var start := fposmod(float(e.get("offset", 0.0)), length) if length > 0.0 else 0.0
		if bool(e.get("reverse", false)):
			start = length - start if start > 0.0 or not e.loop else 0.0
		p.seek(start, true)
	else:
		p.play(e.anim)
	return true

## Plays [param clip] backwards from where it is (from its end when it's at its start): a gate closes.
func play_backwards(clip: StringName) -> bool:
	var c := _name_of(clip)
	if c.is_empty():
		return false
	var e: Dictionary = _clips[c]
	var p: AnimationPlayer = e.player
	var at := p.current_animation_position if p.assigned_animation == e.anim else 0.0
	if at <= 0.0:
		at = p.get_animation(e.anim).length
	p.play_backwards(e.anim)
	p.seek(at, true)
	return true

## Stops [param clip] (empty: every clip); [param reset]: back to its start.
func stop(clip: StringName = &"", reset := true) -> void:
	for c in _pick(clip):
		var e: Dictionary = _clips[c]
		var p: AnimationPlayer = e.player
		if reset and p.assigned_animation == e.anim:
			p.seek(0.0, true)
		p.stop(not reset)

## Holds [param clip] (empty: all, and the turning props: [member paused]) where it is.
func pause(clip: StringName = &"") -> void:
	if String(clip).is_empty():
		paused = true
		return
	for c in _pick(clip):
		(_clips[c].player as AnimationPlayer).pause()

## Plays on what [method pause] held.
func resume(clip: StringName = &"") -> void:
	if String(clip).is_empty():
		paused = false
		return
	for c in _pick(clip):
		var p: AnimationPlayer = _clips[c].player
		if not p.is_playing() and p.assigned_animation == _clips[c].anim:
			p.play()

func is_playing(clip: StringName = &"") -> bool:
	for c in _pick(clip):
		if _dials.has(c) and not is_equal_approx(position(c), _dials[c]):
			return not paused
		if (_clips[c].player as AnimationPlayer).is_playing():
			return not paused
	return false

## How fast [param clip] plays (1 as made), times [member speed].
func set_clip_speed(clip: StringName, value: float) -> void:
	for c in _pick(clip):
		(_clips[c].player as AnimationPlayer).speed_scale = absf(value) * (-1.0 if bool(_clips[c].get("reverse", false)) else 1.0)

## Plays [param clip] backwards ([param on]) or forwards from now on, at the speed it has.
func set_reverse(clip: StringName, on: bool) -> void:
	for c in _pick(clip):
		var p: AnimationPlayer = _clips[c].player
		_clips[c].reverse = on
		p.speed_scale = absf(p.speed_scale) * (-1.0 if on else 1.0)

func set_loop(clip: StringName, on: bool) -> void:
	for c in _pick(clip):
		var e: Dictionary = _clips[c]
		var p: AnimationPlayer = e.player
		p.get_animation(e.anim).loop_mode = Animation.LOOP_LINEAR if on else Animation.LOOP_NONE
		e.loop = on

## Shows [param clip] at [param seconds].
func seek(clip: StringName, seconds: float) -> void:
	for c in _pick(clip):
		var e: Dictionary = _clips[c]
		var p: AnimationPlayer = e.player
		if p.assigned_animation != e.anim:
			p.play(e.anim)
			p.pause()
		p.seek(seconds, true)

func length(clip: StringName) -> float:
	var c := _name_of(clip)
	return (_clips[c].player as AnimationPlayer).get_animation(_clips[c].anim).length if not c.is_empty() else 0.0

func position(clip: StringName) -> float:
	var c := _name_of(clip)
	return (_clips[c].player as AnimationPlayer).current_animation_position if not c.is_empty() and (_clips[c].player as AnimationPlayer).assigned_animation == _clips[c].anim else 0.0

## Every clip: [{name, length, loop, playing, speed, flag, play}].
func info() -> Array:
	var out: Array = []
	for c in _order:
		var e: Dictionary = _clips[c]
		var p: AnimationPlayer = e.player
		var s := clip_settings(c)
		out.append({"name": c, "length": snappedf(p.get_animation(e.anim).length, 0.01), "loop": e.loop,
			"playing": p.is_playing() and not paused, "speed": absf(p.speed_scale), "reverse": p.speed_scale < 0.0, "flag": s.flag, "play": s.play})
	return out

# --- Inside ----------------------------------------------------------------------------------------

## The clips under [param scene]: [{name, animation, source (AnimationPlayer), anim (its name)}],
## leaving out RESET and players an AnimationTree runs.
static func _sources(scene: Node) -> Array:
	var out: Array = []
	if not scene:
		return out
	var players: Array = scene.find_children("*", "AnimationPlayer", true, false)
	if scene is AnimationPlayer:
		players.push_front(scene)
	var treed := {}
	for t: AnimationTree in scene.find_children("*", "AnimationTree", true, false):
		var ap := t.get_node_or_null(t.anim_player)
		if ap:
			treed[ap] = true
	var taken := {}
	for ap: AnimationPlayer in players:
		if treed.has(ap) or ap.has_meta(&"mds25d_clip") or ap.has_meta(&"mds25d_taken"):
			continue
		for a in ap.get_animation_list():
			if a == &"RESET":
				continue
			var nm := String(a)
			if taken.has(nm):
				nm = "%s/%s" % [ap.name, a]
			taken[nm] = true
			out.append({"name": nm, "animation": ap.get_animation(a), "source": ap, "anim": a})
	return out

func _add_clip(e: Dictionary, moving: Dictionary) -> void:
	var src: AnimationPlayer = e.source
	var anim := (e.animation as Animation).duplicate(true) as Animation
	# Objects that have a clip of their own ("parts") are taken out of it.
	var excluded: PackedStringArray = e.get("exclude", PackedStringArray())
	if not excluded.is_empty():
		for t in range(anim.get_track_count() - 1, -1, -1):
			for part in excluded:
				if _track_names(anim, t).has(part):
					anim.remove_track(t)
					break
		if anim.get_track_count() == 0:
			return
	# The parts this clip moves; what it only holds still elsewhere is left out of it.
	var moved := {}
	for t in anim.get_track_count():
		if _moves(anim, t):
			moved[_node_of(anim, t)] = true
	for t in range(anim.get_track_count() - 1, -1, -1):
		if _moves(anim, t):
			continue
		if moving.has(_track_key(anim, t)) or (not moved.is_empty() and not moved.has(_node_of(anim, t))):
			anim.remove_track(t)
	var s := clip_settings(e.name)
	var loop: bool = s.loop
	if loop and anim.loop_mode == Animation.LOOP_NONE:
		anim.loop_mode = Animation.LOOP_LINEAR
	elif not loop:
		anim.loop_mode = Animation.LOOP_NONE
	var lib := AnimationLibrary.new()
	lib.add_animation(&"clip", anim)
	var p := AnimationPlayer.new()
	p.name = ("Clip_" + String(e.name)).validate_node_name()
	p.set_meta(&"mds25d_clip", e.name)
	p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	p.add_animation_library(&"", lib)
	p.speed_scale = float(s.speed) * (-1.0 if s.reverse else 1.0)
	# Beside the scene's own player, so the tracks' paths read the same.
	var parent := src.get_parent() if src.get_parent() else root
	parent.add_child(p)
	p.root_node = p.get_path_to(src.get_node_or_null(src.root_node)) if src.get_node_or_null(src.root_node) else src.root_node
	p.animation_finished.connect(func(_a: StringName) -> void: clip_finished.emit(StringName(e.name)))
	# The scene's own player stops, so it doesn't fight these.
	if not src.autoplay.is_empty() and not src.is_inside_tree():
		src.autoplay = ""
	src.set_meta(&"mds25d_taken", true)
	if src.is_playing():
		src.stop()
	src.active = false
	_clips[e.name] = {"player": p, "anim": &"clip", "loop": loop, "reverse": bool(s.reverse), "offset": float(s.offset)}
	_order.append(e.name)

static func _node_of(anim: Animation, t: int) -> String:
	var path := anim.track_get_path(t)
	return str(NodePath(String(path).get_slice(":", 0)))

static func _track_key(anim: Animation, t: int) -> String:
	return "%s:%d" % [anim.track_get_path(t), anim.track_get_type(t)]

## Whether track [param t] of [param anim] changes over time.
static func _moves(anim: Animation, t: int) -> bool:
	var n := anim.track_get_key_count(t)
	if n < 2:
		return false
	var first: Variant = anim.track_get_key_value(t, 0)
	for k in range(1, n):
		var v: Variant = anim.track_get_key_value(t, k)
		if typeof(v) != typeof(first):
			return true
		match typeof(v):
			TYPE_FLOAT:
				if not is_equal_approx(v, first):
					return true
			TYPE_VECTOR3, TYPE_QUATERNION, TYPE_VECTOR2, TYPE_COLOR:
				if not v.is_equal_approx(first):
					return true
			_:
				if v != first:
					return true
	return false

func _name_of(clip: StringName) -> String:
	var want := String(clip)
	if _clips.has(want):
		return want
	var short := MDS25DModelCheck.short_name(want).to_lower()
	for c in _order:
		if c.to_lower() == want.to_lower() or MDS25DModelCheck.short_name(c).to_lower() == short:
			return c
	return ""

func _config_for(c: String) -> Dictionary:
	if _part_of.has(c):
		var made: Dictionary = _clip_config(String(_part_of[c].clip)).duplicate()
		# Its clip's sound stays with the clip.
		for key: String in SOUND_KEYS:
			made.erase(key)
		var own: Variant = _named(_parts_config(), String(_part_of[c].part))
		if own is Dictionary:
			made.merge(own, true)
		return made
	return _clip_config(c)

func _clip_config(c: String) -> Dictionary:
	var all: Variant = config.get("clips", {})
	if not all is Dictionary:
		return {}
	if (all as Dictionary).has(c) and all[c] is Dictionary:
		return all[c]
	var short := MDS25DModelCheck.short_name(c).to_lower()
	for k: Variant in all:
		if all[k] is Dictionary and (str(k).to_lower() == c.to_lower() or MDS25DModelCheck.short_name(str(k)).to_lower() == short):
			return all[k]
	return {}

func _pick(clip: StringName) -> PackedStringArray:
	if String(clip).is_empty():
		return _order
	var c := _name_of(clip)
	return PackedStringArray([c]) if not c.is_empty() else PackedStringArray()

func _at_end(p: AnimationPlayer, e: Dictionary) -> bool:
	if e.loop or p.assigned_animation != e.anim:
		return false
	if bool(e.get("reverse", false)):
		return p.current_animation_position <= 0.0001
	return p.current_animation_position >= p.get_animation(e.anim).length - 0.0001

func _show_end(c: String) -> void:
	var e: Dictionary = _clips[c]
	var p: AnimationPlayer = e.player
	if e.loop:
		play(c)
		return
	p.play(e.anim)
	p.seek(p.get_animation(e.anim).length, true)
	p.pause()

func _has_flags() -> bool:
	for c in _order:
		if not str(clip_settings(c).flag).is_empty():
			return true
	return false

## Whether [param clip] stands where its flag's number says ([code]steps[/code]).
func is_dial(clip: StringName) -> bool:
	var s := clip_settings(clip)
	return s.steps > 0 and not str(s.flag).is_empty()

## Where in its clip dial [param c] belongs now (s).
func _dial_place(c: String) -> float:
	var s := clip_settings(c)
	var n: Variant = s.start
	if _kit and is_instance_valid(_kit) and _kit.has_method(&"get_flag"):
		n = _kit.call(&"get_flag", str(s.flag), s.start)
	var share := (float(n) if n is float or n is int or n is bool else 0.0) / float(s.steps)
	share = fposmod(share, 1.0) if s.loop else clampf(share, 0.0, 1.0)
	if s.reverse:
		share = fposmod(1.0 - share, 1.0) if s.loop else 1.0 - share
	return share * length(c)

## Moves dial [param c] up to [param by] seconds of its clip nearer its place. False: it is there.
func _turn_dial(c: String, by: float) -> bool:
	var at := position(c)
	var all := length(c)
	var way: float = _dials[c] - at
	if _clips[c].loop and all > 0.0:
		way = fposmod(way + all * 0.5, all) - all * 0.5
		# Half way round either way: on, as a clock goes.
		if is_equal_approx(absf(way), all * 0.5):
			way = absf(way)
	if absf(way) < 0.0001:
		return false
	at += clampf(way, -by, by)
	seek(c, fposmod(at, all) if _clips[c].loop and all > 0.0 else at)
	return true

## The conditions in [param flag]: "a, !b, c>=2" is three.
static func _terms(flag: String) -> PackedStringArray:
	var out := PackedStringArray()
	for t in flag.split(",", false):
		if not t.strip_edges().is_empty():
			out.append(t.strip_edges())
	return out

## The flag a condition is about: "!Water Level>=2" is about water_level.
static func _flag_of(term: String) -> String:
	return MDSGameplay.normalize_id(term.trim_prefix("!").get_slice("=", 0).trim_suffix(">").strip_edges())

func _flag_on(flag: String) -> bool:
	if not _kit or not is_instance_valid(_kit) or not _kit.has_method(&"get_flag"):
		return false
	if flag.contains(",") or flag.contains("!"):
		for t in _terms(flag):
			if _flag_on(t.trim_prefix("!").strip_edges()) == t.begins_with("!"):
				return false
		return true
	if flag.contains("="):
		return _kit.has_method(&"is_condition_met") and _kit.call(&"is_condition_met", "flag", flag)
	return MDSGameplay.truthy(_kit.call(&"get_flag", flag))

func _on_flag_changed(f: String, v: Variant) -> void:
	for c in _order:
		var flag := str(clip_settings(c).flag)
		var compared := flag.contains("=") or flag.contains(",") or flag.contains("!")
		var about := false
		for t in _terms(flag):
			about = about or _flag_of(t) == f
		if not about:
			continue
		if _dials.has(c):
			_dials[c] = _dial_place(c)
			continue
		var on := _flag_on(flag) if compared else MDSGameplay.truthy(v)
		if compared:
			if bool(_was_on.get(c, false)) == on:
				continue
			_was_on[c] = on
		if _clips[c].loop:
			if on:
				play(c)
			else:
				pause(c)
		elif on:
			play(c, bool(clip_settings(c).once))
		elif bool(clip_settings(c).once):
			stop(c)
		else:
			play_backwards(c)

func _nested() -> Array:
	var out: Array = []
	if not root or not is_instance_valid(root):
		return out
	for n in root.find_children("*", "", true, false):
		if n is MDS25DSceneAnimations and n != self:
			out.append(n)
	return out

func _apply_spin() -> void:
	if not owns_spin:
		return
	# The view scales every turning part by its own speed; this is the scene's share.
	var f := 0.0 if paused else speed
	for n in _spin_parts:
		if is_instance_valid(n):
			n.set_meta(MDS25DShapes.SPIN_SCALE_META, f)
