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
##            "Lightning": {"play": false, "loop": false}}}  # waits for game code: play("Lightning")
## [/codeblock]
## A clip [b]plays[/b] as the scene loads unless [code]play[/code] says not (the scene's
## [code]play[/code], else true). It [b]loops[/b] unless [code]loop[/code] says not (a clip with a
## flag: unless it says so). A clip with a [b]flag[/b] follows that story flag
## ([method MDSGameplay.set_flag], an [MDSSwitch]): set, it plays forward (a looping clip plays);
## cleared, it plays back (a looping clip pauses). A flag already set when the scene loads shows the
## clip at its end.
##
## From game code: [code]MDS25DView.find(get_tree()).animations().play("GateOpen")[/code], or
## [method pause], [method resume], [method stop], [member speed], [method set_clip_speed],
## [method seek], [signal clip_finished].

## A clip finished playing (one that doesn't loop), forward or back.
signal clip_finished(clip: StringName)

const NODE_NAME := &"SceneAnimations"
const GROUP := &"mds25d_scene_animations"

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
var _spin_parts: Array = []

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
	for e: Dictionary in _sources(scene):
		var st := reader.clip_settings(e.name)
		var anim: Animation = e.animation
		out.append({"name": e.name, "length": snappedf(anim.length, 0.01), "play": st.play, "loop": st.loop, "speed": st.speed, "flag": st.flag})
	reader.free()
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
		_add_clip(e, moving)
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
		if not str(s.flag).is_empty():
			if _flag_on(str(s.flag)):
				_show_end(c)
		elif s.play:
			play(c)

func _enter_tree() -> void:
	add_to_group(GROUP)

func _exit_tree() -> void:
	if _kit and is_instance_valid(_kit) and _kit.is_connected(&"flag_changed", _on_flag_changed):
		_kit.disconnect(&"flag_changed", _on_flag_changed)

func _process(delta: float) -> void:
	if paused:
		return
	var step := delta * speed * view_speed
	if step <= 0.0:
		return
	for c in _order:
		var p: AnimationPlayer = _clips[c].player
		if is_instance_valid(p) and p.is_playing():
			p.advance(step)

## The clips, in the order the scene lists them.
func clips() -> PackedStringArray:
	return _order.duplicate()

func has_clip(clip: StringName) -> bool:
	return not _name_of(clip).is_empty()

## What [param clip] does, from [member config]: {play, loop, speed, flag}.
func clip_settings(clip: StringName) -> Dictionary:
	var c := _name_of(clip)
	var mine := _config_for(c if not c.is_empty() else String(clip))
	var flag := str(mine.get("flag", "")).strip_edges()
	return {"play": bool(mine.get("play", config.get("play", true))) and flag.is_empty(),
		"loop": bool(mine.get("loop", flag.is_empty())),
		"speed": float(mine.get("speed", 1.0)),
		"flag": flag}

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
		p.seek(0.0, true)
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
		if (_clips[c].player as AnimationPlayer).is_playing():
			return not paused
	return false

## How fast [param clip] plays (1 as made), times [member speed].
func set_clip_speed(clip: StringName, value: float) -> void:
	for c in _pick(clip):
		(_clips[c].player as AnimationPlayer).speed_scale = value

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
			"playing": p.is_playing() and not paused, "speed": p.speed_scale, "flag": s.flag, "play": s.play})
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
	p.speed_scale = float(s.speed)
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
	_clips[e.name] = {"player": p, "anim": &"clip", "loop": loop}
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

func _flag_on(flag: String) -> bool:
	if not _kit or not is_instance_valid(_kit) or not _kit.has_method(&"get_flag"):
		return false
	return MDSGameplay.truthy(_kit.call(&"get_flag", flag))

func _on_flag_changed(f: String, v: Variant) -> void:
	for c in _order:
		var flag := str(clip_settings(c).flag)
		if flag.is_empty() or MDSGameplay.normalize_id(flag) != f:
			continue
		var on := MDSGameplay.truthy(v)
		if _clips[c].loop:
			if on:
				play(c)
			else:
				pause(c)
		elif on:
			play(c)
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
