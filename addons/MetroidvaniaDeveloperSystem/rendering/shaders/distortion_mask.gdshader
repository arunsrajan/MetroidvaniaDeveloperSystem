shader_type canvas_item;
// Draws a direction map for MDSDistortionPass: red and green are the x and y offset (0.5: none),
// alpha the strength. Drawn on the distortion layer only (MDSDistortionMask).

uniform int mode = 0; // 0 heat haze, 1 water ripple, 2 shockwave
uniform vec2 rect_size = vec2(256.0, 256.0);
uniform float frequency = 1.0;
uniform float speed = 1.0;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float edge_fade : hint_range(0.0, 0.5) = 0.2;
uniform float ring : hint_range(0.0, 1.0) = 0.0; // shockwave progress

varying vec2 local;

void vertex() {
	local = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = local / rect_size;
	float fade = smoothstep(0.0, edge_fade, uv.x) * smoothstep(0.0, edge_fade, 1.0 - uv.x)
		* smoothstep(0.0, edge_fade, uv.y) * smoothstep(0.0, edge_fade, 1.0 - uv.y);
	vec2 dir = vec2(0.0);
	if (mode == 0) {
		// Heat rising: noise scrolling up, a little sideways.
		vec2 p = local * 0.03 * frequency + vec2(0.0, TIME * speed * 1.5);
		dir = vec2(noise(p) - 0.5, noise(p + vec2(17.3, 9.1)) - 0.5) * 2.0;
		fade *= smoothstep(0.0, 0.4, uv.y); // strongest near the bottom, where the heat is
	} else if (mode == 1) {
		// Water: rows sway sideways, crests travel.
		float w = sin(local.y * 0.15 * frequency + TIME * speed * 3.0)
			+ 0.5 * sin(local.x * 0.05 * frequency - TIME * speed * 2.0);
		dir = vec2(w * 0.6, 0.15 * cos(local.x * 0.08 * frequency + TIME * speed * 2.5));
	} else {
		// Shockwave: a ring moving out from the middle.
		vec2 c = uv - 0.5;
		float d = length(c) * 2.0;
		float band = exp(-pow((d - ring) / 0.08, 2.0));
		dir = (length(c) > 0.0001 ? normalize(c) : vec2(0.0)) * band;
		fade = (1.0 - ring) * step(d, 1.0);
	}
	COLOR = vec4(clamp(dir, -1.0, 1.0) * 0.5 + 0.5, 0.0, amount * fade);
}
