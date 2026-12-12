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
## MDSScreenEffects.of(self).radial_blur(global_position) # a burst, an ability picked up
## MDSScreenEffects.of(self).zoom_pulse(0.05)        # a punch-in
## MDSScreenEffects.of(self).streak(Vector2.RIGHT)   # a dash
## MDSScreenEffects.of(self).bullet_time(1.0)        # slowed-time aiming; 0 to end it
## MDSScreenEffects.of(self).corruption(0.6)         # a corrupted place creeping in; 0 to end it
## MDSScreenEffects.of(self).exposure_pulse(0.8)     # a burst of light (negative: a dip)
## [/codeblock]
## [method of] always returns something: with no pipeline running the calls do nothing. Effects
## run in real time, so slow motion and hit-stop don't stretch them. [MDSScreenEffectsHooks]
## plays them from the Gameplay Kit's events without code.

## Turned off: nothing is drawn (an accessibility option for flashes).
var enabled := true
## Scales every flash (0.0 to 1.0): a "reduce flashing" option.
var flash_scale := 1.0
## Scales motion on the screen: blurs, zooms and streaks (0 none, for players who get motion
## sick; flashes and colors still play).
var motion_scale := 1.0
## How fast the effects play (0 holds them where they are: screenshots, tests).
var time_scale := 1.0
## Color of [method corruption]'s tendrils.
var corruption_color := Color(0.22, 0.04, 0.30)

## Floats [method step] returns (the screen pass's effect parameters).
const FLOATS := 24

var _flashes: Array[Dictionary] = [] ## {color, strength, time, left}
var _pulses: Array[Dictionary] = [] ## {color, strength, time, left}
var _splits: Array[Dictionary] = [] ## {strength, time, left}
var _desat := 0.0
var _desat_target := 0.0
var _desat_speed := 0.0
var _low_health := 0.0
var _beat := 0.0
var _radials: Array[Dictionary] = [] ## {at (world; INF: the screen's middle), strength, time, left}
var _zooms: Array[Dictionary] = [] ## {amount, time, left}
var _streaks: Array[Dictionary] = [] ## {dir, strength, time, left}
var _exposures: Array[Dictionary] = [] ## {stops, time, left}
var _bullet := 0.0
var _bullet_target := 0.0
var _bullet_speed := 4.0
var _corrupt := 0.0
var _corrupt_target := 0.0
var _corrupt_speed := 2.0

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

## A blur rushing out from world point [param at] (default: the screen's middle) for
## [param duration] seconds: a burst, a launch, an ability picked up.
func radial_blur(at := Vector2.INF, strength := 1.0, duration := 0.35) -> void:
	if _inert:
		return
	_radials.append({"at": at, "strength": strength, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})

## A quick punch-in of [param amount] (0.05: 5% closer) easing back over [param duration].
func zoom_pulse(amount := 0.05, duration := 0.25) -> void:
	if _inert:
		return
	_zooms.append({"amount": amount, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})

## Motion blur along [param direction] (screen space) for [param duration]: a dash.
func streak(direction: Vector2, strength := 1.0, duration := 0.22) -> void:
	if _inert or direction == Vector2.ZERO:
		return
	_streaks.append({"dir": direction.normalized(), "strength": strength, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})

## Slowed-time look at [param amount] (0 off, 1 full): color drained, the edges dark and a soft
## blur toward them, eased in over [param fade_time]; stays until set back to 0.
func bullet_time(amount: float, fade_time := 0.25) -> void:
	if _inert:
		return
	_bullet_target = clampf(amount, 0.0, 1.0)
	_bullet_speed = 1.0 / maxf(fade_time, 0.001)

## Dark tendrils creeping in from the screen's edges, at [param amount] (0 off, 1 halfway to
## the middle), eased over [param fade_time]; stays until set back to 0.
func corruption(amount: float, fade_time := 0.5) -> void:
	if _inert:
		return
	_corrupt_target = clampf(amount, 0.0, 1.0)
	_corrupt_speed = 1.0 / maxf(fade_time, 0.001)

## The picture brightened by [param stops] (negative: darkened) fading back over
## [param duration]: a burst of light, stepping into the dark.
func exposure_pulse(stops: float, duration := 0.6) -> void:
	if _inert:
		return
	_exposures.append({"stops": stops, "time": maxf(duration, 0.01), "left": maxf(duration, 0.01)})

## Ends every effect at once.
func clear() -> void:
	_flashes.clear()
	_pulses.clear()
	_splits.clear()
	_radials.clear()
	_zooms.clear()
	_streaks.clear()
	_exposures.clear()
	_desat = 0.0
	_desat_target = 0.0
	_low_health = 0.0
	_bullet = 0.0
	_bullet_target = 0.0
	_corrupt = 0.0
	_corrupt_target = 0.0

## True while something is drawn.
func is_active() -> bool:
	return enabled and (not _flashes.is_empty() or not _pulses.is_empty() or not _splits.is_empty()
		or not _radials.is_empty() or not _zooms.is_empty() or not _streaks.is_empty() or not _exposures.is_empty()
		or _desat > 0.0 or _desat_target > 0.0 or _low_health > 0.0 or _bullet > 0.0 or _bullet_target > 0.0
		or _corrupt > 0.0 or _corrupt_target > 0.0)

## Advances the effects by [param delta] real seconds; returns the screen pass's parameters
## ([constant FLOATS]): flash rgba, vignette rgba, color split, desaturation, zoom, exposure
## (stops), radial blur centre (uv) and strength, bullet time, streak direction and strength,
## corruption, corruption rgb, 0. [param canvas] and [param screen] place a radial blur's world
## point on the screen.
func step(delta: float, canvas := Transform2D.IDENTITY, screen := Vector2.ONE) -> PackedFloat32Array:
	delta *= time_scale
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
	var zoom := 0.0
	for z in _zooms:
		var t: float = 1.0 - z.left / z.time
		zoom = maxf(zoom, z.amount * smoothstep(0.0, 0.12, t) * pow(1.0 - t, 2.0))
		z.left -= delta
	_zooms = _zooms.filter(func(z: Dictionary) -> bool: return z.left > 0.0)
	var radial := 0.0
	var center := Vector2(0.5, 0.5)
	for r in _radials:
		var k: float = r.strength * r.left / r.time
		if k > radial:
			radial = k
			var at: Vector2 = r.at
			center = Vector2(0.5, 0.5) if at == Vector2.INF else (canvas * at) / screen
		r.left -= delta
	_radials = _radials.filter(func(r: Dictionary) -> bool: return r.left > 0.0)
	var streak_k := 0.0
	var streak_dir := Vector2.ZERO
	for st in _streaks:
		var k: float = st.strength * st.left / st.time
		if k > streak_k:
			streak_k = k
			streak_dir = st.dir
		st.left -= delta
	_streaks = _streaks.filter(func(st: Dictionary) -> bool: return st.left > 0.0)
	var stops := 0.0
	for e in _exposures:
		stops += e.stops * e.left / e.time
		e.left -= delta
	_exposures = _exposures.filter(func(e: Dictionary) -> bool: return e.left > 0.0)
	_bullet = move_toward(_bullet, _bullet_target, _bullet_speed * delta)
	_corrupt = move_toward(_corrupt, _corrupt_target, _corrupt_speed * delta)
	var out := PackedFloat32Array()
	out.resize(FLOATS)
	if not enabled:
		return out
	var m := clampf(motion_scale, 0.0, 1.0)
	var vals := [flash_c.r, flash_c.g, flash_c.b, flash_c.a, vig.r, vig.g, vig.b, vig.a,
		split, _desat, zoom * m, stops, center.x, center.y, radial * m, _bullet,
		streak_dir.x, streak_dir.y, streak_k * m, _corrupt,
		corruption_color.r, corruption_color.g, corruption_color.b, m]
	for i in FLOATS:
		out[i] = vals[i]
	return out

static func _pulse_at(t: float, at: float) -> float:
	var d := t - at
	return exp(-d * d / 0.003) if d >= -0.1 else 0.0
