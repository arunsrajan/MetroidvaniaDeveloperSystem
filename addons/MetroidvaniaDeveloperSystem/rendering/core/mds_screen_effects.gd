class_name MDSScreenEffects
extends RefCounted
## Gameplay screen effects drawn by the running [MDSPipeline] over the whole picture: a hit
## flash, a hurt vignette, the color split of a big impact, desaturation for slow motion or
## death, a low-health heartbeat. From any script:
## [codeblock]
## MDSScreenEffects.of(self).hurt()                  # the player was hit
## MDSScreenEffects.of(self).impact(1.5)             # a boss slam
## MDSScreenEffects.of(self).flash(Color.WHITE)      # a lightning strike, a parry
## MDSScreenEffects.of(self).set_desaturate(0.8)     # slow motion; 0 to end it
## MDSScreenEffects.of(self).set_low_health(0.7)     # heartbeat; 0 to stop
## [/codeblock]
## [method of] always returns something: with no pipeline running the calls do nothing. Effects
## run in real time, so slow motion and hit-stop don't stretch them. [MDSScreenEffectsHooks]
## plays them from the Gameplay Kit's events without code.

## Turned off: nothing is drawn (an accessibility option for flashes).
var enabled := true
## Scales every flash (0.0 to 1.0): a "reduce flashing" option.
var flash_scale := 1.0

var _flashes: Array[Dictionary] = [] ## {color, strength, time, left}
var _pulses: Array[Dictionary] = [] ## {color, strength, time, left}
var _splits: Array[Dictionary] = [] ## {strength, time, left}
var _desat := 0.0
var _desat_target := 0.0
var _desat_speed := 0.0
var _low_health := 0.0
var _beat := 0.0

var _inert := false ## the stand-in of no pipeline: calls do nothing
static var _none: MDSScreenEffects

## The effects of the pipeline running in [param node]'s tree. None running: an object whose
## calls do nothing, so game code never has to check.
static func of(node: Node) -> MDSScreenEffects:
	var p := MDSPipeline.get_active(node.get_tree()) if node and node.is_inside_tree() else null
	if p:
		return p.effects
	if not _none:
		_none = MDSScreenEffects.new()
		_none._inert = true
	return _none

## A full-screen flash of [param color] fading out over [param duration] seconds.
func flash(color := Color.WHITE, duration := 0.18, strength := 0.75) -> void:
	if _inert:
		return
	_flashes.append({"color": color, "strength": strength, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})

## A vignette of [param color] that pulses in from the edges and fades: the player was hurt.
func hurt(strength := 1.0, duration := 0.5, color := Color(0.75, 0.02, 0.02)) -> void:
	if _inert:
		return
	_pulses.append({"color": color, "strength": 0.85 * strength, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})

## A burst of color split and a faint flash: an explosion, a boss slam, a heavy hit landed.
func impact(strength := 1.0, duration := 0.3) -> void:
	if _inert:
		return
	_splits.append({"strength": strength, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})
	flash(Color(1, 1, 1), duration * 0.5, 0.18 * strength)

## Drains color to [param amount] (0 none, 1 grey) over [param fade_time] seconds, and stays
## there: slow motion, a memory, death. 0 brings color back.
func set_desaturate(amount: float, fade_time := 0.3) -> void:
	if _inert:
		return
	_desat_target = clampf(amount, 0.0, 1.0)
	_desat_speed = 1.0 / maxf(fade_time, 0.001)

## A red heartbeat at the screen's edges, faster and stronger as [param amount] goes from 0 to
## 1 (0: off). Set it from the player's health.
func set_low_health(amount: float) -> void:
	if _inert:
		return
	_low_health = clampf(amount, 0.0, 1.0)

## Ends every effect at once.
func clear() -> void:
	_flashes.clear()
	_pulses.clear()
	_splits.clear()
	_desat = 0.0
	_desat_target = 0.0
	_low_health = 0.0

## True while something is drawn.
func is_active() -> bool:
	return enabled and (not _flashes.is_empty() or not _pulses.is_empty() or not _splits.is_empty() or _desat > 0.0 or _desat_target > 0.0 or _low_health > 0.0)

## Advances the effects by [param delta] real seconds; returns the screen pass's parameters
## (flash rgba, vignette rgba, color split, desaturation, 0, 0).
func step(delta: float) -> PackedFloat32Array:
	var flash_c := Color(0, 0, 0, 0)
	for f in _flashes:
		var k: float = f.left / f.time * f.strength * flash_scale
		if k > flash_c.a:
			flash_c = Color(f.color.r, f.color.g, f.color.b, k)
		f.left -= delta
	_flashes = _flashes.filter(func(f: Dictionary) -> bool: return f.left > 0.0)
	var vig := Color(0, 0, 0, 0)
	for v in _pulses:
		var t: float = 1.0 - v.left / v.time # 0 -> 1
		var k: float = v.strength * (smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.15, 1.0, t)))
		if k > vig.a:
			vig = Color(v.color.r, v.color.g, v.color.b, k)
		v.left -= delta
	_pulses = _pulses.filter(func(v: Dictionary) -> bool: return v.left > 0.0)
	if _low_health > 0.0:
		# Lub-dub, faster as health drops: 60 to 130 beats a minute.
		_beat = fmod(_beat + delta * lerpf(1.0, 2.2, _low_health), 1.0)
		var beat := maxf(_pulse_at(_beat, 0.0), 0.6 * _pulse_at(_beat, 0.22))
		var k := (0.25 + 0.45 * beat) * _low_health
		if k > vig.a:
			vig = Color(0.6, 0.0, 0.02, k)
	var split := 0.0
	for s in _splits:
		split = maxf(split, s.strength * s.left / s.time)
		s.left -= delta
	_splits = _splits.filter(func(s: Dictionary) -> bool: return s.left > 0.0)
	_desat = move_toward(_desat, _desat_target, _desat_speed * delta)
	if not enabled:
		return PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	return PackedFloat32Array([flash_c.r, flash_c.g, flash_c.b, flash_c.a, vig.r, vig.g, vig.b, vig.a,
		split, _desat, 0.0, 0.0])

static func _pulse_at(t: float, at: float) -> float:
	var d := t - at
	return exp(-d * d / 0.003) if d >= -0.1 else 0.0
