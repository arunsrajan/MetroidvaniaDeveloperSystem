// MDS 2.5D's soft look for the places that warn, then hurt (MDSCombatZone, MDS25DEffects.zone_from_2d):
// a glow with no hard edge that gathers while it warns, streaks rising through it, and a burst of
// light when it goes off.
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.75, 0.35, 1.0);
// The zone's size (px); the quad is `spread` times as large, for the glow around it.
uniform vec2 size = vec2(120.0);
uniform float spread = 1.4;
uniform bool round = false;
// 0..1 while it warns.
uniform float warn = 0.0;
// 0 until it goes off, then 0..1 as it dies down.
uniform float burst = -1.0;
// Which way the streaks run: 1 up, -1 down.
uniform float rise = 1.0;
uniform float seed = 0.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 h = size * 0.5;
	// How far outside (px, negative inside).
	float r = round ? h.x : min(min(h.x, h.y) * 0.7, 40.0);
	vec2 q = round ? vec2(length(at), 0.0) : abs(at) - h + r;
	float d = round ? q.x - r : length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float soft = max(min(h.x, h.y) * 0.5, 14.0);
	float inside = 1.0 - smoothstep(-soft, soft * 0.45, d);
	float rim = exp(-pow(d / (soft * 0.32), 2.0));
	float wave = noise(at / 38.0 + vec2(0.0, TIME * 1.6 * rise));
	float streaks = smoothstep(0.56, 0.9, noise(vec2(at.x / 11.0, at.y / 58.0 + TIME * 3.2 * rise)));
	float grain = noise(vec2(at.x / 7.0, at.y / 7.0 + TIME * 5.0 * rise));
	float motes = smoothstep(0.86, 0.95, grain);
	float beat = 0.85 + 0.15 * sin(TIME * (8.0 + 14.0 * warn));
	float a;
	float white;
	if (burst < 0.0) {
		a = inside * (0.16 + 0.32 * warn + (0.25 * streaks + 0.5 * motes) * (0.4 + warn)) + rim * wave * (0.45 + 0.75 * warn);
		a *= beat;
		white = clamp(motes * 0.8 + rim * wave * warn * 0.7, 0.0, 1.0);
	} else {
		float left = 1.0 - burst;
		a = (inside * (0.75 + 0.35 * streaks) + rim * 0.5) * left;
		white = clamp(inside * left * 1.2 + streaks * 0.4, 0.0, 1.0);
	}
	// Nothing at the quad's own edge.
	vec2 e = abs(at) / (h * spread);
	a *= 1.0 - smoothstep(0.82, 1.0, max(e.x, e.y));
	COLOR = vec4(mix(glow_color.rgb, core_color.rgb, white), clamp(a, 0.0, 0.95));
}
