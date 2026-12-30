shader_type canvas_item;
// What a menu theme's screen and panel are made of (MDSMenuTheme.Surface): paper, masonry with
// colored light, a glowing wood, a scanner's screen, pixels, a palace's tiles, cut paper, brass,
// crystal, a city at night. Drawn over a shape of any size: "area" is the rectangle it covers (px).

uniform int surface = 0;
uniform vec4 base : source_color = vec4(0.1, 0.1, 0.12, 1.0);
uniform vec4 tone : source_color = vec4(0.2, 0.2, 0.25, 1.0);
uniform vec4 glow : source_color = vec4(0.9, 0.8, 0.5, 1.0);
uniform vec2 area = vec2(1280.0, 720.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float motion : hint_range(0.0, 1.0) = 1.0;
uniform float cover : hint_range(0.0, 1.0) = 1.0;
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
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + 17.1;
		a *= 0.5;
	}
	return v;
}

mat2 turn(float a) {
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

vec3 parchment(vec2 p, vec2 uv) {
	float stain = fbm(p * 0.006);
	vec3 c = mix(base.rgb, tone.rgb, smoothstep(0.35, 0.8, stain) * 0.55);
	c *= 0.95 + 0.10 * noise(vec2(p.x * 0.9, p.y * 0.12)) * noise(p * 0.5);
	vec2 e = min(uv, 1.0 - uv) * area;
	float edge = min(e.x, e.y) + (fbm(p * 0.03) - 0.5) * 46.0;
	c = mix(tone.rgb * 0.66, c, smoothstep(-14.0, 78.0, edge) * 0.55 + 0.45);
	// Two old folds.
	float fold = min(abs(uv.x - 0.5) * area.x, abs(uv.y - 0.52) * area.y);
	c *= 1.0 - 0.07 * smoothstep(5.0, 0.0, fold);
	return c;
}

vec3 masonry(vec2 p, vec2 uv, float t) {
	vec2 s = vec2(118.0, 58.0);
	float row = floor(p.y / s.y);
	vec2 q = vec2(p.x + mod(row, 2.0) * s.x * 0.5, p.y);
	vec2 id = floor(q / s);
	vec2 f = fract(q / s) * s;
	float joint = min(min(f.x, s.x - f.x), min(f.y, s.y - f.y));
	vec3 c = mix(base.rgb, tone.rgb, 0.25 + 0.5 * hash(id) * fbm(p * 0.03));
	c *= smoothstep(0.0, 3.0, joint) * 0.45 + 0.55;
	c += tone.rgb * 0.16 * smoothstep(5.0, 2.0, abs(joint - 4.0)) * step(f.y, 7.0);
	// Light through colored windows, slanting down.
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float x = (uv.x + uv.y * 0.42 - 0.16 - fi * 0.30) * 5.2;
		float beam = smoothstep(0.62, 0.0, abs(x)) * smoothstep(1.15, 0.05, uv.y);
		vec3 hue = 0.55 + 0.45 * cos(vec3(0.0, 2.1, 4.2) + fi * 1.9 + 5.3);
		c += mix(hue, glow.rgb, 0.45) * beam * (0.30 + 0.05 * sin(t * 0.6 + fi)) * (0.7 + 0.6 * fbm(p * 0.008 + t * 0.03));
	}
	return c;
}

vec3 wood(vec2 p, vec2 uv, float t) {
	vec3 c = mix(tone.rgb, base.rgb, smoothstep(0.0, 1.0, uv.y * 0.8 + 0.2 * fbm(p * 0.004)));
	// Rays from above.
	float ray = fbm(vec2((uv.x - uv.y * 0.35) * 9.0, t * 0.05)) * smoothstep(1.0, 0.0, uv.y);
	c += glow.rgb * 0.22 * smoothstep(0.45, 0.8, ray);
	// Boughs dark against it, from both sides and below.
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float h = 0.10 + 0.10 * fi + 0.16 * fbm(vec2(uv.x * (5.0 + fi * 3.0) + fi * 9.0, fi)) + 0.18 * pow(abs(uv.x - 0.5) * 2.0, 3.0);
		c = mix(c, base.rgb * (0.95 - 0.22 * fi), smoothstep(0.006, -0.006, (1.0 - uv.y) - h + 0.08 * fi) * 0.75);
	}
	// Drifting lights.
	for (int i = 0; i < 18; i++) {
		float fi = float(i);
		vec2 o = vec2(hash(vec2(fi, 1.7)), hash(vec2(fi, 8.3)));
		o += 0.025 * vec2(sin(t * 0.35 + fi * 2.0), cos(t * 0.27 + fi * 3.1));
		float d = length((uv - o) * area);
		float r = 3.0 + 13.0 * hash(vec2(fi, 4.4));
		c += glow.rgb * (0.32 * smoothstep(r, r * 0.3, d) + 0.16 * exp(-d / (r * 2.2))) * (0.6 + 0.4 * sin(t * 0.8 + fi * 1.3));
	}
	return c;
}

vec3 scanner(vec2 p, vec2 uv, float t) {
	vec3 c = mix(base.rgb, tone.rgb, 0.35 * smoothstep(0.9, 0.0, length(uv - 0.5)));
	vec2 g = abs(fract(p / 40.0 + 0.5) - 0.5) * 40.0;
	c += glow.rgb * 0.07 * smoothstep(1.0, 0.0, min(g.x, g.y));
	vec2 g2 = abs(fract(p / 200.0 + 0.5) - 0.5) * 200.0;
	c += glow.rgb * 0.10 * smoothstep(1.0, 0.0, min(g2.x, g2.y));
	c *= 0.90 + 0.10 * step(1.5, mod(p.y, 3.0));
	float sweep = fract(uv.y - t * 0.05);
	c += glow.rgb * 0.05 * smoothstep(0.80, 1.0, sweep);
	c += (hash(p + fract(t)) - 0.5) * 0.02;
	return c;
}

vec3 pixels(vec2 p, vec2 uv, float t) {
	vec2 q = floor(p / 4.0);
	float bayer = fract((mod(q.x, 2.0) * 0.5 + mod(q.y, 2.0) * 0.75) * 1.0 + mod(q.x + q.y, 2.0) * 0.25);
	float v = (q.y * 4.0 / area.y) * 4.0 + bayer * 0.9;
	vec3 c = mix(base.rgb, tone.rgb, floor(v) / 4.0);
	// Stars in blocks.
	vec2 cell = floor(q / 14.0);
	vec2 star = floor(vec2(hash(cell), hash(cell + 7.7)) * 14.0);
	if (hash(cell + 3.3) > 0.72 && all(equal(mod(q, 14.0), star))) {
		c = mix(c, glow.rgb, 0.35 + 0.35 * step(0.5, fract(t * 0.4 + hash(cell))));
	}
	return c;
}

float eight(vec2 q, float r) {
	// The distance to an eight-pointed star: two squares, one turned.
	vec2 a = abs(q);
	vec2 b = abs(turn(0.785398) * q);
	return min(max(a.x, a.y), max(b.x, b.y)) - r;
}

vec3 tiles(vec2 p, vec2 uv, float t) {
	float s = 92.0;
	vec2 q = (fract(p / s) - 0.5) * s;
	float d = eight(q, s * 0.30);
	vec2 q2 = (fract(p / s + 0.5) - 0.5) * s;
	float cross_d = max(abs(q2.x), abs(q2.y)) - s * 0.13;
	float ln = min(abs(d), min(abs(cross_d), abs(eight(q, s * 0.17))));
	vec2 e = vec2(1.2, 1.2);
	float d2 = eight(q + e, s * 0.30);
	float lit = clamp((d2 - d) * 1.1, -1.0, 1.0);
	float grain = fbm(p * 0.05) * 0.5 + 0.5 * fbm(p * 0.4);
	vec3 c = mix(base.rgb, tone.rgb, 0.30 + 0.45 * grain);
	c *= 0.93 + 0.14 * step(d, 0.0);
	c += lit * 0.07 * smoothstep(5.0, 0.0, abs(d));
	c *= 1.0 - 0.38 * smoothstep(1.7, 0.4, ln);
	// Warm light falling in from the upper left, motes of dust in it.
	float beam = smoothstep(0.55, 0.0, abs(uv.x * 0.9 + uv.y * 0.55 - 0.45));
	c += glow.rgb * 0.16 * beam * (0.8 + 0.4 * fbm(p * 0.01 + t * 0.05));
	c *= 0.72 + 0.36 * smoothstep(0.95, 0.2, length(uv - vec2(0.45, 0.4)));
	return c;
}

vec3 cut_paper(vec2 p, vec2 uv, float t) {
	vec3 c = mix(tone.rgb, base.rgb, uv.y * 0.75);
	float sun = length((uv - vec2(0.79, 0.24)) * area);
	c = mix(c * 0.86, c, smoothstep(0.0, 14.0, sun - 92.0));
	c = mix(c, glow.rgb, smoothstep(1.2, 0.0, sun - 88.0) * 0.85);
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float x = uv.x * area.x;
		float y = 0.50 + fi * 0.115 + 0.055 * sin(x * (0.0052 + 0.0011 * fi) + fi * 2.3 + sin(t * 0.12 + fi) * 0.12) + 0.022 * sin(x * 0.014 + fi * 1.1);
		float d = (uv.y - y) * area.y;
		vec3 sheet = mix(mix(tone.rgb, base.rgb, 0.5), base.rgb * 0.62, fi / 4.0);
		c *= 1.0 - 0.26 * smoothstep(-15.0, 0.0, d) * step(d, 0.0);
		c = mix(c, sheet * (0.985 + 0.03 * noise(p * 0.8)), smoothstep(-0.6, 0.6, d));
		c = mix(c, sheet + 0.14, smoothstep(2.2, 0.6, abs(d - 1.2)) * 0.7);
	}
	return c * (0.975 + 0.05 * noise(p * 0.9));
}

float gear(vec2 q, float r, float teeth, float a) {
	float ang = atan(q.y, q.x) + a;
	float tooth = smoothstep(-0.35, 0.35, sin(ang * teeth)) * r * 0.13;
	return length(q) - (r + tooth);
}

vec3 brass(vec2 p, vec2 uv, float t) {
	float brush = noise(vec2(p.x * 0.02, p.y * 1.4)) * 0.6 + noise(vec2(p.x * 0.09, p.y * 2.7)) * 0.4;
	vec3 c = mix(base.rgb, tone.rgb, 0.18 + 0.30 * brush);
	c += tone.rgb * 0.22 * smoothstep(0.5, 0.0, abs(uv.x - uv.y * 0.6 - 0.18));
	vec3 g[5] = vec3[](vec3(0.06, 0.16, 96.0), vec3(0.185, 0.055, 52.0), vec3(0.95, 0.86, 138.0), vec3(0.79, 0.99, 72.0), vec3(0.04, 0.97, 84.0));
	for (int i = 0; i < 5; i++) {
		vec2 q = p - g[i].xy * area;
		float r = g[i].z;
		float a = t * 0.10 * (mod(float(i), 2.0) * 2.0 - 1.0) * 90.0 / r;
		float d = gear(q, r, floor(r / 6.5), a);
		float sh = gear(q - vec2(5.0, 8.0), r, floor(r / 6.5), a);
		c *= 1.0 - 0.45 * smoothstep(10.0, -4.0, sh) * step(0.0, d);
		vec3 m = mix(base.rgb * 1.15, tone.rgb, 0.45 + 0.30 * sin(atan(q.y, q.x) * 2.0 + 0.8) + 0.12 * brush);
		float hub = length(q);
		float spokes = abs(sin((atan(q.y, q.x) + a) * 2.5));
		float hole = step(r * 0.34, hub) * step(hub, r * 0.74) * step(0.34, spokes);
		m *= 1.0 - 0.72 * hole;
		m *= 1.0 - 0.7 * step(hub, r * 0.09);
		m += 0.10 * smoothstep(1.8, 0.2, abs(d + 2.0));
		c = mix(c, m * 0.86, smoothstep(0.8, -0.8, d));
	}
	return c * (0.80 + 0.28 * smoothstep(0.9, 0.1, length(uv - 0.5)));
}

vec3 crystal(vec2 p, vec2 uv, float t) {
	vec2 q = p / 108.0;
	vec2 n = floor(q);
	vec2 f = fract(q);
	float m1 = 9.0;
	float m2 = 9.0;
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			vec2 o = vec2(hash(n + c), hash(n + c + 9.1));
			vec2 r = c + o - f;
			float d = abs(r.x) * 0.72 + abs(r.y) + length(r) * 0.4;
			if (d < m1) {
				m2 = m1;
				m1 = d;
				best = n + c;
			} else if (d < m2) {
				m2 = d;
			}
		}
	}
	float edge = m2 - m1;
	float face = hash(best + 2.0);
	vec3 c = mix(base.rgb, tone.rgb, 0.10 + 0.55 * face * (0.35 + 0.65 * uv.y));
	c += glow.rgb * 0.22 * smoothstep(0.05, 0.0, edge) * (0.35 + 0.65 * uv.y);
	c += glow.rgb * 0.10 * pow(max(0.0, sin(face * 40.0 + t * 0.5)), 6.0);
	c += mix(tone.rgb, glow.rgb, 0.4) * 0.30 * smoothstep(0.55, 1.15, uv.y + 0.12 * fbm(p * 0.006 + t * 0.04));
	for (int i = 0; i < 14; i++) {
		float fi = float(i);
		vec2 o = vec2(hash(vec2(fi, 3.1)), fract(hash(vec2(fi, 6.2)) - t * 0.012 * (0.5 + hash(vec2(fi, 2.0)))));
		float d = length((uv - o) * area);
		c += glow.rgb * (0.55 * smoothstep(2.6, 0.8, d) + 0.10 * exp(-d / 12.0));
	}
	return c;
}

vec3 city(vec2 p, vec2 uv, float t) {
	float horizon = 0.60;
	vec3 c = mix(base.rgb, tone.rgb, 0.75 * smoothstep(0.0, horizon, uv.y) * smoothstep(1.25, 0.25, uv.y));
	if (uv.y < horizon + 0.004) {
		for (int l = 0; l < 3; l++) {
			float fl = float(l);
			float w = 86.0 - fl * 14.0;
			float col = floor(p.x / w + fl * 3.7);
			float h = horizon - (0.13 + 0.33 * hash(vec2(col, fl + 1.0))) * (1.0 - fl * 0.24);
			if (uv.y > h) {
				c = mix(base.rgb * (0.95 - 0.22 * fl), tone.rgb, 0.24 - 0.09 * fl);
				vec2 wc = floor(vec2(p.x + fl * 3.7 * w, p.y) / vec2(9.0, 12.0));
				vec2 wf = fract(vec2(p.x + fl * 3.7 * w, p.y) / vec2(9.0, 12.0));
				float lit = step(0.83, hash(wc + fl * 13.0)) * step(0.25, wf.x) * step(wf.x, 0.75) * step(0.3, wf.y) * step(wf.y, 0.72);
				c += mix(glow.rgb, tone.rgb * 1.6, hash(wc + 5.0)) * lit * 0.42;
			}
		}
	} else {
		float z = 1.0 / (uv.y - horizon + 0.02);
		float gx = abs(fract((uv.x - 0.5) * z * 1.6) - 0.5);
		float gy = abs(fract(z * 1.1 + t * 0.12) - 0.5);
		float w = 0.012 * z;
		float ln = max(smoothstep(0.02 + w * 0.10, 0.0, abs(gx - 0.5) * 1.0), smoothstep(0.03 + w * 0.12, 0.0, abs(gy - 0.5)));
		c = mix(base.rgb * 0.8, glow.rgb, ln * 0.42 * smoothstep(horizon, 1.0, uv.y));
	}
	c += glow.rgb * 0.30 * exp(-abs(uv.y - horizon) * 46.0);
	// Rain.
	vec2 rp = vec2(p.x + p.y * 0.18, p.y - t * 620.0);
	vec2 rc = floor(rp / vec2(13.0, 150.0));
	float drop = step(0.90, hash(rc)) * smoothstep(1.0, 0.0, abs(fract(rp.x / 13.0) - 0.5) * 13.0) * smoothstep(0.0, 0.5, fract(rp.y / 150.0));
	c += tone.rgb * 0.40 * drop;
	return c;
}

void fragment() {
	vec2 uv = at / max(area, vec2(1.0));
	float t = TIME * motion;
	vec3 c = base.rgb;
	if (surface == 1) {
		c = parchment(at, uv);
	} else if (surface == 2) {
		c = masonry(at, uv, t);
	} else if (surface == 3) {
		c = wood(at, uv, t);
	} else if (surface == 4) {
		c = scanner(at, uv, t);
	} else if (surface == 5) {
		c = pixels(at, uv, t);
	} else if (surface == 6) {
		c = tiles(at, uv, t);
	} else if (surface == 7) {
		c = cut_paper(at, uv, t);
	} else if (surface == 8) {
		c = brass(at, uv, t);
	} else if (surface == 9) {
		c = crystal(at, uv, t);
	} else if (surface == 10) {
		c = city(at, uv, t);
	}
	c = mix(base.rgb, c, strength);
	COLOR = vec4(c, COLOR.a * cover);
}
