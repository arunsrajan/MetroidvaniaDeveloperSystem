// Per-object glow ([MDSGlow]): drawn by a copy of the object on the emissive layer (or, without a
// pipeline, added over the picture). The core is what glows (a mask painted like the sprite
// sheet, or the brightest pixels); the aura is a soft halo outside the outline only, so the object
// itself is never tinted. frame_uv is the frame's rectangle in the sheet: the copy is drawn
// larger than the frame to make room for the halo, and nothing outside the frame is the object.
uniform sampler2D glow_mask : filter_linear;
uniform bool has_mask = false;
uniform vec4 glow_color : source_color = vec4(1.0);
uniform float strength = 3.0;
uniform float art_color = 1.0;
uniform float bright_threshold = 0.75;
uniform float aura = 0.0;
uniform float aura_px = 6.0;
uniform float intensity = 1.0;
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool additive = false;
// The object's modulate (its own colour change, like a tinted boss).
uniform vec4 tint : source_color = vec4(1.0);

float in_frame(vec2 uv) {
	vec2 lo = step(frame_uv.xy, uv);
	vec2 hi = step(uv, frame_uv.zw);
	return lo.x * lo.y * hi.x * hi.y;
}

void fragment() {
	vec2 uv = UV;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float inside = in_frame(uv);
	vec4 art = texture(TEXTURE, uv) * inside;
	float amount;
	vec3 painted;
	if (has_mask) {
		vec4 m = texture(glow_mask, uv) * inside;
		amount = m.a * max(m.r, max(m.g, m.b));
		painted = m.rgb / max(max(m.r, max(m.g, m.b)), 1e-4);
	} else {
		float v = max(art.r, max(art.g, art.b));
		amount = art.a * (bright_threshold <= 0.0 ? 1.0 : smoothstep(bright_threshold, min(bright_threshold + 0.15, 1.0), v));
		painted = art.rgb;
	}
	vec3 core_c = mix(glow_color.rgb, painted * tint.rgb, art_color) * amount * strength;
	float halo = 0.0;
	if (aura > 0.0) {
		// How near the object's outline is: three rings of eight samples, nearer counting more,
		// so the halo fades smoothly outward.
		vec2 d = px * aura_px;
		float n1 = 0.0;
		float n2 = 0.0;
		float n3 = 0.0;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785398 + 0.39;
			vec2 dir = vec2(cos(ang), sin(ang));
			vec2 a1 = uv + dir * d * 0.3;
			vec2 a2 = uv + dir * d * 0.65;
			vec2 a3 = uv + dir * d;
			n1 = max(n1, texture(TEXTURE, a1).a * in_frame(a1));
			n2 = max(n2, texture(TEXTURE, a2).a * in_frame(a2));
			n3 = max(n3, texture(TEXTURE, a3).a * in_frame(a3));
		}
		halo = (n1 * 0.45 + n2 * 0.33 + n3 * 0.22) * (1.0 - art.a);
	}
	vec3 c = (core_c + glow_color.rgb * aura * halo) * intensity;
	float a = clamp(max(amount, halo * step(0.001, aura)), 0.0, 1.0);
	// On the emissive layer bloom reads the colour times its alpha; added over the picture
	// (blend_add) it is the same amount.
	COLOR = additive ? vec4(c * a, 1.0) : vec4(c, a);
}
