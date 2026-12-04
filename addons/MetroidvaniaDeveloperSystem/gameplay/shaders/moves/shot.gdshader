shader_type canvas_item;
// How a move's shot looks (MDSMoveLook.shot). Drawn on a quad twice as wide as [height] is tall,
// flying right: the shot on the node, a quarter of the way in from the quad's right end, its trail
// behind it.

uniform int style = 0; // 0 orb, 1 fireball, 2 acid bubble, 3 ice shard, 4 rock, 5 spark orb, 6 void orb, 7 blade (MDSMoveLook.SHOTS)
uniform vec4 core_color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform float intensity = 1.0;
uniform float trail = 1.0;
uniform float wobble = 0.0;
uniform float seed = 0.0;
// The quad's height (px).
uniform float height = 40.0;

varying vec2 shot_uv;

void vertex() {
	shot_uv = vec2(VERTEX.x / max(height * 2.0, 1.0) + 0.75, VERTEX.y / max(height, 1.0) + 0.5);
}

float hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.13);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// The ball's middle at (0.5, 0) in p; p.x -1..1 across the quad's width (x2), y -0.5..0.5.
	vec2 p = vec2(shot_uv.x * 2.0 - 1.5, shot_uv.y - 0.5) * 2.0; // ball radius ~0.5 at (0,0)
	float r = length(p);
	float behind = max(-p.x, 0.0); // how far back along the trail
	vec3 col = vec3(0.0);
	float alpha = 0.0;
	float t = TIME;
	if (style == 0) { // orb
		float ball = smoothstep(0.55, 0.4, r);
		float halo = exp(-r * 3.0) * 0.8;
		float tail = exp(-abs(p.y) * 9.0 / (1.0 + behind)) * exp(-behind * 1.6) * trail;
		col = mix(glow_color.rgb, core_color.rgb, smoothstep(0.45, 0.0, r));
		alpha = clamp(ball + halo + tail * 0.7, 0.0, 1.0);
	} else if (style == 1) { // fireball
		float n = fbm(vec2(p.x * 3.0 + t * 8.0, p.y * 3.0));
		float shape = r - behind * 0.0 + (n - 0.5) * 0.35;
		float plume = exp(-abs(p.y) * (4.0 + 2.0 * (1.0 - n)) / (0.6 + behind * 0.8)) * exp(-behind * 0.9) * trail * step(p.x, 0.2);
		float body = smoothstep(0.6, 0.35, shape);
		float hot = smoothstep(0.4, 0.0, r + (n - 0.5) * 0.2);
		float f = max(body, plume * (0.4 + n));
		col = mix(vec3(0.5, 0.04, 0.0), glow_color.rgb, smoothstep(0.0, 0.6, f));
		col = mix(col, core_color.rgb, hot);
		vec2 ec = vec2(p.x * 12.0 + t * 20.0, p.y * 12.0);
		float ember = step(0.97, hash2(floor(ec))) * smoothstep(0.35, 0.05, length(fract(ec) - 0.5)) * step(p.x, 0.0) * exp(-behind * 0.5);
		alpha = clamp(f + ember, 0.0, 1.0);
		col += ember;
	} else if (style == 2) { // acid bubble
		vec2 q = p;
		q.x *= 1.0 + sin(t * 9.0 + seed) * 0.08 * wobble;
		q.y *= 1.0 - sin(t * 9.0 + seed) * 0.08 * wobble;
		float rr = length(q);
		float skin = smoothstep(0.5, 0.46, rr);
		float rim = smoothstep(0.3, 0.48, rr) * skin;
		float shine = smoothstep(0.13, 0.0, length(q - vec2(-0.17, -0.2)));
		float drip = exp(-abs(p.y + 0.05) * 14.0 / (1.0 + behind)) * exp(-behind * 2.5) * trail * step(p.x, 0.0) * 0.6;
		col = mix(glow_color.rgb * 0.55, glow_color.rgb, rim) + shine * core_color.rgb;
		alpha = clamp(skin * (0.55 + rim * 0.45) + shine + drip, 0.0, 1.0);
	} else if (style == 3) { // ice shard
		vec2 q = p;
		float d = abs(q.x) / 0.62 + abs(q.y) / 0.26;
		float shard = smoothstep(1.05, 0.95, d);
		float facet = step(0.0, q.y) * 0.35 + step(0.0, q.x) * 0.2;
		float mist = exp(-abs(p.y) * 10.0 / (1.0 + behind)) * exp(-behind * 2.0) * trail * step(p.x, -0.3) * 0.5;
		float glint = pow(max(0.0, 1.0 - length(q - vec2(0.15, -0.05)) * 6.0), 3.0);
		col = mix(glow_color.rgb, core_color.rgb, 0.4 + facet) + glint;
		alpha = clamp(shard + mist + glint, 0.0, 1.0);
	} else if (style == 4) { // rock
		float a = atan(p.y, p.x);
		float lump = 0.45 + (noise(vec2(a * 2.0 + 3.0, seed)) - 0.5) * 0.18;
		float body = smoothstep(lump + 0.02, lump - 0.02, r);
		float n = fbm(p * 5.0 + seed);
		float lit = clamp(dot(normalize(p + vec2(0.001)), normalize(vec2(-0.6, -0.8))) * 0.5 + 0.5, 0.0, 1.0);
		float dust = exp(-abs(p.y) * 6.0 / (1.0 + behind)) * exp(-behind * 1.8) * trail * step(p.x, -0.2) * 0.35 * fbm(p * 4.0 + vec2(t * 3.0, 0.0));
		col = mix(glow_color.rgb * 0.5, glow_color.rgb * 1.1, n * 0.6 + lit * 0.5) * body + dust * core_color.rgb;
		alpha = clamp(body + dust, 0.0, 1.0);
	} else if (style == 5) { // spark orb
		float ball = smoothstep(0.42, 0.3, r);
		float arcs = 0.0;
		for (int k = 0; k < 4; k++) {
			float fk = float(k);
			float ang = hash2(vec2(fk, floor(t * 16.0))) * 6.2832;
			vec2 dir = vec2(cos(ang), sin(ang));
			float along = dot(p, dir);
			float side = dot(p, vec2(-dir.y, dir.x)) + (noise(vec2(along * 12.0, fk + floor(t * 16.0))) - 0.5) * 0.15;
			arcs += exp(-side * side * 1200.0) * step(0.0, along) * smoothstep(0.85, 0.3, along);
		}
		col = mix(glow_color.rgb, core_color.rgb, ball + arcs * 0.5);
		alpha = clamp(ball + arcs + exp(-r * 4.0) * 0.5, 0.0, 1.0);
	} else if (style == 6) { // void orb
		float a = atan(p.y, p.x);
		float swirl = fbm(vec2(a * 2.0 + r * 6.0 - t * 4.0, r * 3.0));
		float ball = smoothstep(0.52, 0.42, r + (swirl - 0.5) * 0.15);
		float rim = smoothstep(0.25, 0.48, r) * ball;
		col = mix(vec3(0.03, 0.0, 0.06), glow_color.rgb, rim) + rim * core_color.rgb * 0.4;
		alpha = clamp(ball + exp(-r * 3.5) * 0.4 * rim, 0.0, 1.0);
	} else { // blade
		float a = t * 18.0;
		vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
		float ring = abs(length(q) - 0.38);
		float arc = smoothstep(0.08, 0.02, ring) * step(0.0, q.x + 0.2 * q.y);
		col = mix(glow_color.rgb, core_color.rgb, arc);
		alpha = arc + exp(-r * 5.0) * 0.3;
	}
	COLOR = vec4(col * intensity, clamp(alpha, 0.0, 1.0) * COLOR.a);
}
