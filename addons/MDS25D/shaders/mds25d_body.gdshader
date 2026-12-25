// MDS 2.5D's frozen and shocked bodies (MDS25DEffects.body_from_2d): laid over a model's own look for
// as long as MDS's flat "freeze_overlay" or "electrocute" plays: frost creeping in from the
// model's rims and thawing again, or arcs of light jumping over it.
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.56, 0.85, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
// 0: frozen, 1: shocked.
uniform float shocked = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * 0.008;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	if (shocked < 0.5) {
		float hold = smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.75, 1.0, progress));
		float n = noise(at * 9.0) * 0.6 + noise(at * 23.0) * 0.4;
		float frost = smoothstep(0.5, 0.95, rim * 0.8 + n * 0.55);
		ALBEDO = mix(glow_color.rgb, core_color.rgb, frost);
		ALPHA = hold * mix(0.26, 0.85, frost);
	} else {
		float tick = floor(progress * 20.0);
		float n = noise(at * 7.0 + tick * 5.3);
		float arc = 1.0 - smoothstep(0.02, 0.06, abs(n - 0.5));
		float flicker = hash(vec3(tick, 1.0, 2.0));
		ALBEDO = mix(glow_color.rgb, core_color.rgb, arc);
		ALPHA = (1.0 - smoothstep(0.85, 1.0, progress)) * max(arc, flicker * (0.15 + rim * 0.5));
	}
}
