shader_type canvas_item;
// What fills a bar of health or mana (MDSHealthBar), made of what its theme is made of
// (MDSMenuTheme.Surface): paint, ink, colored glass, sap, a scanner's trace, pixels, sand, cut paper,
// a liquid in a tube, crystal, a neon tube. Drawn over a shape of "area" px; shares are 0 to 1 of it.

uniform int surface = 0;
uniform vec2 area = vec2(240.0, 16.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0; // what there is
uniform float trail : hint_range(0.0, 1.0) = 1.0; // what a hit took, still draining
uniform float coming : hint_range(0.0, 1.0) = 0.0; // up to where healing will fill it
uniform float low : hint_range(0.0, 1.0) = 0.0; // little is left
uniform float flash : hint_range(0.0, 1.0) = 0.0; // a hit, just now
uniform float gain : hint_range(0.0, 1.0) = 0.0; // healing, just now
uniform float step_px = 0.0; // a small mark every so many px (0: none)
uniform float motion : hint_range(0.0, 1.0) = 1.0;
uniform vec4 empty : source_color = vec4(0.08, 0.07, 0.1, 0.9);
uniform vec4 deep : source_color = vec4(0.6, 0.12, 0.17, 1.0);
uniform vec4 bright : source_color = vec4(0.92, 0.32, 0.29, 1.0);
uniform vec4 lost : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform vec4 low_color : source_color = vec4(1.0, 0.24, 0.16, 1.0);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.03 + 17.1) * 0.3 + noise(p * 4.1 + 5.3) * 0.15;
}

// How far (px) the end of what fills it stands out at height v (0 top, 1 bottom).
float front(vec2 p, float v, float t) {
	if (surface == 1) {
		return (noise(vec2(v * 6.0, 3.0)) - 0.5) * 5.0;
	} else if (surface == 2 || surface == 9) {
		return (0.5 - v) * area.y * 0.55;
	} else if (surface == 3) {
		return sin(v * 5.0 + t * 2.6) * 1.6 + sin(v * 9.0 - t * 1.7) * 0.8;
	} else if (surface == 5) {
		return 0.0;
	} else if (surface == 6) {
		return (v - 0.55) * area.y * 0.9 + (hash(floor(p * 0.9) + floor(t * 12.0)) - 0.5) * 2.4;
	} else if (surface == 7) {
		return sin(v * 6.3) * 1.8;
	} else if (surface == 8) {
		return -pow(abs(v - 0.5) * 2.0, 2.0) * 2.6;
	} else if (surface == 10) {
		return (0.5 - v) * area.y * 0.6;
	}
	return 0.0;
}

vec3 fill(vec2 p, vec2 uv, vec3 a, vec3 b, float t) {
	float v = uv.y;
	vec3 c = mix(a, b, smoothstep(0.0, 1.0, uv.x));
	if (surface == 0) {
		c *= 0.86 + 0.34 * smoothstep(1.0, 0.0, v);
		c += 0.16 * smoothstep(0.12, 0.0, abs(v - 0.24));
		c += b * 0.18 * smoothstep(0.75, 1.0, sin(p.x * 0.012 - t * 1.4));
	} else if (surface == 1) {
		float wash = fbm(p * vec2(0.035, 0.12));
		c = mix(c * 0.74, c * 1.12 + 0.05, wash);
		c *= 0.93 + 0.12 * noise(p * 1.6);
		c *= 1.0 - 0.34 * smoothstep(0.22, 0.0, min(v, 1.0 - v));
	} else if (surface == 2) {
		// Panes in lead, light behind them.
		float w = 21.0;
		float lean = p.x + (v - 0.5) * area.y * 0.55;
		float id = floor(lean / w);
		float edge = min(fract(lean / w), 1.0 - fract(lean / w)) * w;
		float split = abs(v - (0.34 + 0.32 * hash(vec2(id, 4.0)))) * area.y;
		float up = step(0.34 + 0.32 * hash(vec2(id, 4.0)), v);
		c = mix(c, b, 0.35 * hash(vec2(id, up)));
		c *= 0.72 + 0.55 * hash(vec2(id + 3.0, up + 1.0));
		c += b * 0.26 * (0.6 + 0.4 * sin(t * 0.9 + id * 1.7)) * smoothstep(0.9, 0.1, abs(v - 0.45) * 2.0);
		c *= mix(0.16, 1.0, smoothstep(0.5, 1.5, min(edge, split)));
	} else if (surface == 3) {
		c *= 0.82 + 0.38 * smoothstep(1.0, 0.0, v);
		c += b * 0.20 * fbm(vec2(p.x * 0.03 - t * 0.5, v * 2.0 + t * 0.12));
		for (int i = 0; i < 7; i++) {
			float fi = float(i);
			float life = fract(t * (0.16 + 0.05 * hash(vec2(fi, 2.0))) + hash(vec2(fi, 9.0)));
			vec2 o = vec2(hash(vec2(fi, floor(t * 0.16 + hash(vec2(fi, 9.0))) + 3.0)) * area.x, (1.05 - life) * area.y);
			c += 0.34 * smoothstep(2.0, 0.6, length(p - o)) * smoothstep(1.0, 0.7, life);
		}
		c += 0.22 * smoothstep(0.10, 0.0, abs(v - 0.2));
	} else if (surface == 4) {
		float bar = mod(p.x, 6.0);
		c *= mix(0.34, 1.0, step(1.6, bar));
		c *= 0.84 + 0.16 * step(1.0, mod(p.y, 2.0));
		c += b * 0.5 * smoothstep(26.0, 0.0, abs(p.x - fract(t * 0.22) * (area.x + 60.0) + 30.0));
	} else if (surface == 5) {
		vec2 q = floor(p / 3.0) * 3.0;
		float vq = q.y / area.y;
		c = mix(b, a, step(0.62, vq));
		c = mix(c, vec3(1.0), 0.55 * step(2.0, q.y) * step(q.y, 4.0) * step(vq, 0.45));
		c *= mix(0.78, 1.0, step(3.0, mod(q.x, 24.0)));
	} else if (surface == 6) {
		// Sand: grains, and drifts moving slowly along.
		float drift = fbm(vec2(p.x * 0.022 - t * 0.22, v * 1.7));
		c = mix(c * 0.72, c * 1.10, smoothstep(0.25, 0.75, drift));
		c *= 0.80 + 0.36 * hash(floor(p * 1.15));
		c += vec3(0.30, 0.24, 0.12) * step(0.975, hash(floor(p * 0.8) + floor(t * 3.0)));
		c *= 1.08 - 0.30 * smoothstep(0.45, 1.0, v);
	} else if (surface == 7) {
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float y = 0.28 + fi * 0.24 + 0.09 * sin(p.x * (0.045 + 0.013 * fi) + fi * 2.1 + t * 0.5);
			float d = (v - y) * area.y;
			c *= 1.0 - 0.18 * smoothstep(-3.0, 0.0, d) * step(d, 0.0);
			c = mix(c, mix(b, a, (fi + 1.0) / 3.0), smoothstep(-0.5, 0.5, d));
		}
		c *= 0.97 + 0.06 * noise(p * 1.3);
	} else if (surface == 8) {
		// A liquid in a round tube of glass.
		float round_ = sqrt(max(0.0, 1.0 - pow((v - 0.5) * 2.0, 2.0)));
		c *= 0.42 + 0.72 * round_;
		c += b * 0.16 * fbm(vec2(p.x * 0.05 - t * 0.8, v * 3.0));
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			vec2 o = vec2(fract(hash(vec2(fi, 1.0)) + t * (0.02 + 0.015 * fi)) * area.x, area.y * (0.35 + 0.4 * hash(vec2(fi, 6.0))));
			float d = length(p - o);
			c += 0.22 * smoothstep(1.0, 0.0, abs(d - 1.8));
		}
	} else if (surface == 9) {
		// Facets, each its own light.
		float w = 26.0;
		float lean = p.x + (v - 0.5) * area.y * 0.55;
		float id = floor(lean / w);
		float f = fract(lean / w);
		float fold = step(0.5 + (f - 0.5) * 0.9, v);
		float face = hash(vec2(id, fold));
		c *= 0.72 + 0.52 * face;
		c += b * 0.42 * pow(max(0.0, sin(face * 40.0 + t * 1.1 + id)), 8.0);
		float edge = min(f, 1.0 - f) * w;
		c += 0.34 * smoothstep(1.3, 0.0, min(edge, abs(v - (0.5 + (f - 0.5) * 0.9)) * area.y));
		c += 0.20 * smoothstep(0.22, 0.0, v);
	} else if (surface == 10) {
		float d = abs(v - 0.5) * 2.0;
		c = c * (0.40 + 0.35 * (1.0 - d)) + b * 1.0 * exp(-d * d * 9.0) + vec3(0.75) * exp(-d * d * 60.0);
		c *= 0.93 + 0.07 * sin(t * 31.0) * step(0.93, fract(t * 0.21));
		c *= 0.9 + 0.1 * step(1.0, mod(p.y, 2.0));
	}
	return c;
}

void fragment() {
	vec2 p = at;
	vec2 uv = p / max(area, vec2(1.0));
	float t = TIME * motion;
	float out_px = front(p, uv.y, t);
	float x = p.x;
	float to = amount * area.x;
	float was = trail * area.x;
	float will = coming * area.x;
	if (surface == 5) {
		x = floor(x / 3.0) * 3.0 + 1.5;
	}
	float beat = low * (0.5 + 0.5 * sin(TIME * 5.2));
	vec3 a = mix(deep.rgb, low_color.rgb * 0.55, low);
	vec3 b = mix(bright.rgb, low_color.rgb, low);
	vec4 c = empty;
	// Shade under its upper edge: the bar lies in its place.
	c.rgb *= 0.72 + 0.28 * smoothstep(0.0, 0.42, uv.y);
	c.rgb = mix(c.rgb, low_color.rgb, 0.22 * beat);
	float has = step(0.0005, amount);
	float inside = clamp(to + out_px - x + 0.5, 0.0, 1.0) * has;
	inside = max(inside, step(area.x - 0.01, to)); // full: right to the end
	float draining = clamp(was + out_px - x + 0.5, 0.0, 1.0) * step(0.0005, trail - amount);
	float healing = clamp(will + out_px - x + 0.5, 0.0, 1.0) * step(0.0005, coming - amount);
	c = mix(c, vec4(mix(empty.rgb, b, 0.42 + 0.14 * sin(TIME * 9.0)), 1.0), healing);
	c = mix(c, vec4(lost.rgb * (0.9 + 0.1 * uv.y), 1.0), draining);
	vec3 full = fill(p, uv, a, b, t);
	full *= 1.0 + 0.30 * beat;
	// Light where it ends.
	float tip = smoothstep(7.0, 0.0, to + out_px - x) * step(amount, 0.9995);
	full += mix(b, vec3(1.0), 0.45) * tip * (surface == 1 || surface == 7 ? 0.10 : 0.42);
	// Healing runs along it.
	full += mix(b, vec3(1.0), 0.6) * gain * 0.55 * smoothstep(34.0, 0.0, abs(p.x - (1.0 - gain) * (to + 40.0)));
	c = mix(c, vec4(full, 1.0), inside);
	if (step_px > 4.0) {
		// Marks along the lower edge, as on a rule.
		float k = mod(p.x + 0.5, step_px);
		float mark = step(k, 1.6) * step(step_px * 0.5, p.x) * step(p.x, area.x - 3.0) * step(0.62, uv.y);
		c.rgb = mix(c.rgb, mix(empty.rgb * 0.35, c.rgb * 0.35, inside), mark * 0.8);
	}
	c.rgb = mix(c.rgb, vec3(1.0), flash * 0.75);
	COLOR = vec4(c.rgb, c.a * COLOR.a);
}
