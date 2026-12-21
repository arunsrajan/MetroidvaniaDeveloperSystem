@tool
class_name MDSHazardSounds
extends RefCounted
## Built-in sounds for [MDSHazard]s, made in code (no sound files): for each look a sound as it
## turns on, a sound while it is on (looped), a warning before it turns on, and one as it turns off.
## [codeblock]
## var hum := MDSHazardSounds.get_sound(MDSHazard.Look.LASER, "loop")
## [/codeblock]
## The same look and part always give the same stream (made once, then kept).

## The parts of a hazard's sound.
const PARTS: PackedStringArray = ["on", "loop", "warn", "off", "hit"]
const RATE := 22050

static var _cache: Dictionary = {}

## The built-in sound of [param look] (an [enum MDSHazard.Look]) for [param part] (one of
## [constant PARTS]), or null when that look makes no such sound.
static func get_sound(look: int, part: String) -> AudioStreamWAV:
	var key := "%d:%s" % [look, part]
	if _cache.has(key):
		return _cache[key]
	var s := _make(look, part)
	_cache[key] = s
	return s

static func _make(look: int, part: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [look, part])
	match look:
		MDSHazard.Look.SPIKES, MDSHazard.Look.THORNS:
			match part:
				"on": # a metal "shing" as the spikes shoot up
					return _wav(_mix([_ring(0.22, 2400.0, 3600.0, 18.0, 0.45), _noise(0.05, rng, 0.5, 40.0)]))
				"warn": # a dry rattle in the floor
					return _wav(_rattle(0.3, rng, 0.35))
				"off":
					return _wav(_mix([_ring(0.12, 900.0, 1300.0, 30.0, 0.3), _noise(0.04, rng, 0.3, 60.0)]))
		MDSHazard.Look.SAW:
			match part:
				"loop": # a buzzing whirr
					return _wav(_buzz(1.0, 92.0, rng, 0.32, 0.18), true)
				"on":
					return _wav(_sweep(0.35, 40.0, 92.0, 0.35))
				"off":
					return _wav(_sweep(0.4, 92.0, 30.0, 0.3))
		MDSHazard.Look.LASER:
			match part:
				"loop": # an electric hum
					return _wav(_hum(1.0, 110.0, 0.28), true)
				"on": # a zap
					return _wav(_mix([_sweep(0.18, 1800.0, 300.0, 0.4), _noise(0.06, rng, 0.25, 50.0)]))
				"warn": # charging beeps
					return _wav(_beeps(0.4, 1300.0, 3, 0.25))
				"off":
					return _wav(_sweep(0.15, 500.0, 120.0, 0.3))
		MDSHazard.Look.FLAME:
			match part:
				"loop": # a roar
					return _wav(_roar(1.0, rng, 0.38), true)
				"on": # a whoosh
					return _wav(_whoosh(0.4, rng, 0.5))
				"warn": # the igniter clicking and a hiss
					return _wav(_mix([_clicks(0.35, 4, rng, 0.4), _noise(0.35, rng, 0.08, 3.0)]))
				"off":
					return _wav(_whoosh(0.25, rng, 0.25, true))
		MDSHazard.Look.CRUSHER:
			match part:
				"hit": # a heavy thud as it lands
					return _wav(_mix([_ring(0.45, 55.0, 70.0, 7.0, 0.7), _noise(0.12, rng, 0.45, 25.0)]))
				"on": # the chain letting go
					return _wav(_rattle(0.25, rng, 0.3))
				"warn":
					return _wav(_rattle(0.35, rng, 0.25))
		MDSHazard.Look.ELECTRIC:
			match part:
				"loop": # crackling
					return _wav(_mix([_hum(1.0, 60.0, 0.18), _crackle(1.0, rng, 0.3)]), true)
				"on":
					return _wav(_mix([_crackle(0.2, rng, 0.6), _sweep(0.2, 2400.0, 400.0, 0.25)]))
				"warn":
					return _wav(_crackle(0.35, rng, 0.25))
				"off":
					return _wav(_sweep(0.12, 300.0, 80.0, 0.2))
	return null

# --- Making the samples (floats -1..1) ------------------------------------------------------------

static func _n(seconds: float) -> int:
	return maxi(1, int(seconds * RATE))

static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

static func _mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p: PackedFloat32Array in parts:
		n = maxi(n, p.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p: PackedFloat32Array in parts:
		for i in p.size():
			out[i] += p[i]
	return out

## A struck metal ring: two partials fading at [param decay].
static func _ring(seconds: float, f1: float, f2: float, decay: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	for i in out.size():
		var t := float(i) / RATE
		out[i] = (sin(TAU * f1 * t) * 0.6 + sin(TAU * f2 * t) * 0.4) * exp(-t * decay) * amp
	return out

## A burst of noise fading at [param decay] (0: steady).
static func _noise(seconds: float, rng: RandomNumberGenerator, amp: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	for i in out.size():
		var t := float(i) / RATE
		out[i] = rng.randf_range(-1.0, 1.0) * amp * (exp(-t * decay) if decay > 0.0 else 1.0)
	return out

## A tone sliding from [param f0] to [param f1].
static func _sweep(seconds: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	var phase := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		phase += TAU * lerpf(f0, f1, k) / RATE
		var env := minf(k * 20.0, 1.0) * (1.0 - k)
		out[i] = (sin(phase) * 0.7 + signf(sin(phase)) * 0.15) * env * amp
	return out

## A rough saw-tooth buzz with a little noise; loops cleanly (whole periods).
static func _buzz(seconds: float, f: float, rng: RandomNumberGenerator, amp: float, grit: float) -> PackedFloat32Array:
	var periods := maxi(1, int(round(seconds * f)))
	var n := int(round(periods * RATE / f))
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var saw := fposmod(t * f, 1.0) * 2.0 - 1.0
		var wob := 1.0 + 0.15 * sin(TAU * 4.0 * float(i) / n)
		out[i] = (saw * 0.7 + sin(TAU * f * 2.0 * t) * 0.2) * amp * wob + rng.randf_range(-1.0, 1.0) * grit * amp
	return out

## An electric hum: a tone and its overtones; loops cleanly.
static func _hum(seconds: float, f: float, amp: float) -> PackedFloat32Array:
	var periods := maxi(1, int(round(seconds * f)))
	var n := int(round(periods * RATE / f))
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = (sin(TAU * f * t) * 0.5 + sin(TAU * f * 2.0 * t) * 0.3 + sin(TAU * f * 3.0 * t) * 0.15) * amp
	return out

## A low roar: noise smoothed (low-passed), swelling; loops (the ends fade into each other).
static func _roar(seconds: float, rng: RandomNumberGenerator, amp: float) -> PackedFloat32Array:
	var n := _n(seconds)
	var raw := PackedFloat32Array()
	raw.resize(n)
	var y := 0.0
	for i in n:
		y = lerpf(y, rng.randf_range(-1.0, 1.0), 0.08)
		raw[i] = y
	var out := PackedFloat32Array()
	out.resize(n)
	var fade := int(n * 0.15)
	for i in n:
		var v := raw[i]
		if i < fade:
			# Crossfade the start with the end, so the loop has no click.
			var k := float(i) / fade
			v = raw[i] * k + raw[n - fade + i] * (1.0 - k)
		out[i] = v * amp * 3.0 * (0.85 + 0.15 * sin(TAU * 3.0 * float(i) / n))
	return out.slice(0, n - fade)

## Noise rising and falling, low-passed: air rushing.
static func _whoosh(seconds: float, rng: RandomNumberGenerator, amp: float, falling := false) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	var y := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		var env := sin(PI * (k if not falling else k * 0.5 + 0.5))
		y = lerpf(y, rng.randf_range(-1.0, 1.0), lerpf(0.05, 0.3, k if not falling else 1.0 - k))
		out[i] = y * env * amp * 2.5
	return out

## Quick clicks, like a chain or gravel moving.
static func _rattle(seconds: float, rng: RandomNumberGenerator, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	var t := 0.0
	while t < seconds:
		var at := int(t * RATE)
		for j in 220:
			if at + j < out.size():
				out[at + j] += rng.randf_range(-1.0, 1.0) * amp * exp(-j / 40.0)
		t += rng.randf_range(0.015, 0.05)
	return out

static func _clicks(seconds: float, count: int, rng: RandomNumberGenerator, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	for k in count:
		var at := int(float(k) / count * out.size())
		for j in 300:
			if at + j < out.size():
				out[at + j] += (sin(TAU * 3000.0 * j / RATE) * 0.5 + rng.randf_range(-0.5, 0.5)) * amp * exp(-j / 35.0)
	return out

static func _beeps(seconds: float, f: float, count: int, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	var each := out.size() / count
	for i in out.size():
		var k := i % each
		var on := k < each * 0.5
		var t := float(i) / RATE
		out[i] = sin(TAU * f * (1.0 + float(i / each) * 0.2) * t) * amp * (1.0 if on else 0.0)
	return out

static func _crackle(seconds: float, rng: RandomNumberGenerator, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n(seconds))
	var i := 0
	while i < out.size():
		var len := rng.randi_range(40, 400)
		var a := amp * rng.randf_range(0.3, 1.0)
		for j in len:
			if i + j < out.size():
				out[i + j] += rng.randf_range(-1.0, 1.0) * a * exp(-j / (len * 0.3))
		i += len + rng.randi_range(100, 1800)
	return out
