shader_type canvas_item;
// How a move's area looks: zones, beams, shockwaves, trails, columns and pools (MDSMoveLook.area).
// Drawn on a quad centred on the node, [box_size] wide and tall. Its "along" runs the long way of
// the area ([axis]): a beam's length, a column from the floor up, an icicle from the ceiling down;
// [rect_size] is that length and the width across.

uniform int style = 0; // 0 laser, 1 fire, 2 ice, 3 lava, 4 acid, 5 lightning, 6 void, 7 water, 8 earth spikes, 9 wind (MDSMoveLook.AREAS)
uniform int shape = 0; // 0 box, 1 circle
uniform float warn = 0.0; // 1: the warning before it hurts
uniform int warn_style = 0; // 0 stripes, 1 pulse, 2 dashed outline
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float intensity = 1.0;
uniform float flow = 1.0;
uniform float grain = 1.0;
uniform float edge = 0.5;
uniform float seed = 0.0;
uniform vec2 rect_size = vec2(400.0, 40.0); // its length along, and its width across
uniform vec2 box_size = vec2(400.0, 40.0); // the quad, as drawn
uniform int axis = 0; // 0 along x, 1 up from the floor, 2 down from the ceiling

varying vec2 area_uv;

void vertex() {
	vec2 p = VERTEX / max(box_size, vec2(1.0)) + vec2(0.5);
	if (axis == 1) {
		p = vec2(1.0 - p.y, p.x);
	} else if (axis == 2) {
		p = vec2(p.y, 1.0 - p.x);
	}
	area_uv = p;
}

float hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.13);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// A round dot in some cells of a grid: [cells] the grid coordinate, [chance] how few.
float dots(vec2 cells, float chance) {
	vec2 id = floor(cells);
	return step(chance, hash2(id)) * smoothstep(0.32, 0.05, length(fract(cells) - 0.5));
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}
vec2 voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash2(i + g), hash2(i + g + 17.0));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return vec2(d1, d2);
}

void fragment() {
	vec2 uv = area_uv;
	float a; // 0 in the middle, 1 at the edge
	float s; // along it, in widths
	float w; // across, -1..1
	if (shape == 1) {
		vec2 c = uv * 2.0 - 1.0;
		a = length(c);
		s = (atan(c.y, c.x) / 6.2832 + 0.5) * 8.0;
		w = a * 2.0 - 1.0;
	} else {
		w = uv.y * 2.0 - 1.0;
		a = abs(w);
		s = uv.x * rect_size.x / max(rect_size.y, 1.0);
	}
	float t = TIME * flow;
	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (warn > 0.5) {
		float inside = 1.0 - step(1.0, a);
		float rim = smoothstep(0.82, 0.97, a) * inside;
		float body = 0.0;
		if (warn_style == 0) {
			vec2 px = uv * rect_size;
			body = step(0.5, fract((px.x + px.y) / 22.0 - TIME * 1.5)) * 0.22;
		} else if (warn_style == 1) {
			body = (0.12 + 0.18 * (0.5 + 0.5 * sin(TIME * 9.0))) * (1.0 - a * 0.5);
		} else {
			float dash = step(0.5, fract((shape == 1 ? s * 3.0 : uv.x * rect_size.x / 18.0) - TIME));
			rim *= dash;
			body = 0.05;
		}
		col = glow_color.rgb;
		alpha = (body + rim * 0.9) * inside;
		COLOR = vec4(col, alpha * COLOR.a);
	} else {
		if (style == 0) { // laser
			float core = exp(-a * a * 60.0);
			float halo = exp(-a * 3.5) * 0.85;
			float flick = 0.88 + 0.12 * sin(TIME * 70.0 + s * 3.0);
			float spark = dots(vec2(s * 6.0 - t * 20.0, w * 6.0), 0.985) * (1.0 - a);
			col = mix(glow_color.rgb, core_color.rgb, core) * flick + spark;
			alpha = clamp(core + halo + spark, 0.0, 1.0) * flick;
		} else if (style == 1) { // fire
			float n = fbm(vec2(s * 1.6 * grain - t * 3.0, w * 2.0 * grain + t * 0.7));
			float e = a + (n - 0.5) * (0.6 + edge);
			float body = 1.0 - smoothstep(0.55, 1.0, e);
			float heat = 1.0 - smoothstep(0.0, 0.75, e + (1.0 - n) * 0.2);
			col = mix(vec3(0.55, 0.05, 0.02), glow_color.rgb, smoothstep(0.0, 0.5, body));
			col = mix(col, core_color.rgb, heat);
			float ember = dots(vec2(s * 10.0 - t * 14.0, w * 10.0 + t * 6.0), 0.985);
			col += ember;
			alpha = clamp(body + ember, 0.0, 1.0);
		} else if (style == 2) { // ice
			vec2 v = voronoi(vec2(s * 2.2, w * 1.6) * grain);
			float facet = smoothstep(0.0, 0.06, v.y - v.x);
			float jag = a + abs(sin(s * 7.0 + hash2(vec2(floor(s * 3.5), 1.0)) * 6.0)) * 0.22 * (0.5 + edge);
			float body = 1.0 - smoothstep(0.82, 0.92, jag);
			float shade = 0.55 + 0.45 * hash2(floor(vec2(s * 2.2, w * 1.6) * grain + v.x));
			float twinkle = pow(max(0.0, sin(TIME * 4.0 + hash2(floor(vec2(s * 8.0, w * 8.0))) * 40.0)), 8.0) * dots(vec2(s * 8.0, w * 8.0), 0.9);
			col = mix(glow_color.rgb * 0.7, core_color.rgb, shade * 0.6 + (1.0 - facet) * 0.5) + twinkle;
			alpha = body * (0.75 + 0.25 * (1.0 - facet)) + twinkle;
		} else if (style == 3) { // lava
			float n = fbm(vec2(s * 1.1 * grain - t * 0.5, w * 1.3 * grain + t * 0.15));
			float m = fbm(vec2(s * 2.5 * grain + t * 0.3, w * 2.5 * grain));
			float crust = smoothstep(0.42, 0.58, n + (m - 0.5) * 0.3);
			float crack = 1.0 - smoothstep(0.0, 0.05, abs(m - 0.5));
			float e = a + (fbm(vec2(s * 3.0, t * 0.5)) - 0.5) * (0.3 + edge * 0.4);
			float body = 1.0 - smoothstep(0.85, 0.98, e);
			vec3 molten = mix(glow_color.rgb, core_color.rgb, smoothstep(0.3, 0.0, n) + crack * 0.6);
			col = mix(molten, vec3(0.12, 0.04, 0.03), crust * (1.0 - crack));
			float bubble = smoothstep(0.12, 0.06, length(fract(vec2(s * 1.5, w + t * 0.4)) - 0.5)) * step(0.8, hash2(floor(vec2(s * 1.5, w + t * 0.4))));
			col += bubble * core_color.rgb * 0.6;
			alpha = body;
		} else if (style == 4) { // acid
			float n = fbm(vec2(s * 1.4 * grain - t * 0.8, w * 1.6 * grain));
			float e = a + (n - 0.5) * (0.35 + edge * 0.5);
			float body = 1.0 - smoothstep(0.78, 0.9, e);
			vec2 cell = vec2(s * 3.0, w * 2.0 - t * 1.6);
			vec2 id = floor(cell);
			vec2 f = fract(cell) - 0.5;
			float r = 0.12 + 0.25 * hash2(id);
			float has = step(0.55, hash2(id + 5.0));
			float ring = (smoothstep(r, r - 0.05, length(f)) - smoothstep(r - 0.06, r - 0.12, length(f))) * has;
			float shine = smoothstep(0.08, 0.0, length(f - vec2(-r * 0.4, -r * 0.4))) * has;
			col = mix(glow_color.rgb * 0.45, glow_color.rgb, n) + ring * core_color.rgb * 0.8 + shine;
			alpha = body * 0.9 + ring * 0.5;
		} else if (style == 5) { // lightning
			float bolt = 0.0;
			for (int k = 0; k < 3; k++) {
				float fk = float(k);
				float jitter = floor(TIME * 18.0 + fk * 3.0);
				float off = (fbm(vec2(s * 1.5, jitter + fk * 7.0)) - 0.5) * 1.6;
				off += (noise(vec2(s * 9.0, jitter)) - 0.5) * 0.25;
				float d = abs(w - off);
				bolt += exp(-d * d * 900.0) * (k == 0 ? 1.0 : 0.6) + exp(-d * 9.0) * 0.18;
			}
			float flick = 0.6 + 0.4 * step(0.25, hash2(vec2(floor(TIME * 24.0), 3.0)));
			col = mix(glow_color.rgb, core_color.rgb, clamp(bolt - 0.3, 0.0, 1.0));
			alpha = clamp(bolt, 0.0, 1.0) * flick * (1.0 - smoothstep(0.9, 1.0, a));
		} else if (style == 6) { // void
			vec2 q = vec2(s * 0.9 + t * 0.6, w * 1.2);
			float n = fbm(q + fbm(q * 1.7 - t * 0.4) * 1.5);
			float e = a + (n - 0.5) * (0.4 + edge * 0.4);
			float body = 1.0 - smoothstep(0.8, 0.95, e);
			float rim = smoothstep(0.55, 0.85, e) * body;
			float star = dots(vec2(s * 14.0 - t * 6.0, w * 14.0), 0.988);
			col = mix(vec3(0.04, 0.0, 0.08), glow_color.rgb * 0.6, n * 0.7) + rim * core_color.rgb + star;
			alpha = body;
		} else if (style == 7) { // water
			float wave = sin(s * 5.0 - t * 8.0 + w * 2.0) * 0.5 + 0.5;
			float n = fbm(vec2(s * 2.0 - t * 4.0, w * 3.0));
			float e = a + (n - 0.5) * (0.25 + edge * 0.4);
			float body = 1.0 - smoothstep(0.8, 0.92, e);
			float foam = smoothstep(0.55, 0.85, e) * body + step(0.97, n + wave * 0.1) * 0.6;
			col = mix(glow_color.rgb * 0.7, core_color.rgb, wave * 0.35 + foam);
			alpha = body * 0.85 + foam * 0.3;
		} else if (style == 8) { // earth spikes
			float x = s * 2.2;
			float k = floor(x);
			float h = 0.45 + 0.55 * hash2(vec2(k, 9.0));
			float tri = 1.0 - abs(fract(x) - 0.5) * 2.0;
			float y = uv.y; // 0 top, 1 floor
			float spike = step(1.0 - h * tri, y);
			float n = fbm(vec2(x * 2.0, y * 6.0));
			float lit = smoothstep(0.5, 0.0, fract(x) - 0.25 + (y - 1.0) * 0.1);
			col = mix(glow_color.rgb * 0.45, glow_color.rgb, n) + lit * core_color.rgb * 0.25;
			alpha = spike;
		} else { // wind
			float streak = 0.0;
			for (int k = 0; k < 5; k++) {
				float fk = float(k);
				float y0 = (hash2(vec2(fk, 2.0)) - 0.5) * 1.6;
				float curl = sin(s * 1.3 + t * 3.0 + fk * 2.0) * 0.25;
				float d = abs(w - y0 - curl);
				float dash = smoothstep(0.2, 0.6, fract(s * 0.35 - t * (1.5 + fk * 0.3) + hash2(vec2(fk, 7.0))));
				streak += exp(-d * d * 400.0) * dash;
			}
			col = mix(glow_color.rgb, core_color.rgb, streak);
			alpha = clamp(streak * 0.9 + (1.0 - a) * 0.08, 0.0, 1.0);
		}
		COLOR = vec4(col * intensity, clamp(alpha, 0.0, 1.0) * COLOR.a);
	}
}
