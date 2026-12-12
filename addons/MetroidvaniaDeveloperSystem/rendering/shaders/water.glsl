#[compute]
#version 450
// Water: for each surface (a screen rect whose top edge rides ripples and a swell), what is above
// mirrored below the line (strongest at the surface), the picture under it bent and tinted, fading
// to the deep color with depth, caustic light, and a bright line along the surface.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(set = 0, binding = 2, std430) restrict readonly buffer Surfaces { float v[]; } w;
layout(push_constant, std430) uniform Params {
	vec2 size; float time; float count;
	vec4 s2w_a; // screen -> world: x axis, y axis
	vec4 s2w_b; // origin, 0, 0
} p;

const int STRIDE = 24;
const int MAX = 8;
const int COLS = 128;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ripple(int s, float t) {
	float f = clamp(t, 0.0, 1.0) * float(COLS - 1);
	int i = int(f);
	int base = MAX * STRIDE + s * COLS;
	return mix(w.v[base + i], w.v[base + min(i + 1, COLS - 1)], f - float(i));
}

vec3 pick(vec2 at) {
	return textureLod(src_tex, clamp(at, vec2(0.5), p.size - 0.5) / p.size, 0.0).rgb;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 sp = vec2(px) + 0.5;
	vec4 c = textureLod(src_tex, sp / p.size, 0.0);
	vec2 world = p.s2w_a.xy * sp.x + p.s2w_a.zw * sp.y + p.s2w_b.xy;
	for (int s = 0; s < int(p.count); s++) {
		int o = s * STRIDE;
		float x0 = w.v[o], x1 = w.v[o + 2], bottom = w.v[o + 3];
		if (sp.x < x0 || sp.x > x1) continue;
		float zoom = max(w.v[o + 17], 1e-3);
		float t = (sp.x - x0) / max(x1 - x0, 1.0);
		float swell = w.v[o + 16] * (sin(world.x * 0.045 + p.time * 1.7) * 0.6 + sin(world.x * 0.11 - p.time * 2.3) * 0.4);
		float ys = w.v[o + 1] + ripple(s, t) + swell;
		float line = w.v[o + 18];
		if (sp.y < ys - line * 2.0 || sp.y > bottom) continue;
		float d = sp.y - ys; // depth below the surface (screen px)
		if (d > 0.0) {
			vec4 tint = vec4(w.v[o + 4], w.v[o + 5], w.v[o + 6], w.v[o + 7]);
			vec3 deep = vec3(w.v[o + 8], w.v[o + 9], w.v[o + 10]);
			float clarity = max(w.v[o + 11], 1.0);
			float refl = w.v[o + 12];
			float bend = w.v[o + 13];
			// Bent: two octaves of noise in the world, drifting.
			vec2 q = world * 0.06 / zoom;
			vec2 n = vec2(vnoise(q + vec2(p.time * 0.7, 0.0)), vnoise(q * 1.9 + vec2(13.0, p.time * 0.9))) - 0.5;
			vec2 off = n * bend * 2.0 * min(d / (4.0 * zoom), 1.0);
			vec3 under = pick(vec2(sp.x + off.x, max(sp.y + off.y, ys + 1.0)));
			under = mix(under, under * tint.rgb, tint.a);
			float see = exp(-d / clarity);
			vec3 col = mix(deep, under, see);
			// Mirrored: the point as far above the surface, wobbling.
			float my = ys - d;
			if (refl > 0.0 && my >= 0.0) {
				vec3 m = pick(vec2(sp.x + n.x * bend * 3.0, my + n.y * bend));
				float f = refl * exp(-d / (clarity * 0.35));
				col = mix(col, m * mix(vec3(1.0), tint.rgb, 0.5), f);
			}
			// Caustics: crossing ripples of light, fading with depth.
			float k = w.v[o + 15];
			if (k > 0.0) {
				vec2 cq = world * 0.08 / zoom;
				float a = sin(cq.x + sin(cq.y * 1.3 + p.time * 1.1) * 1.5);
				float b = sin(cq.y * 1.7 + sin(cq.x * 0.9 - p.time * 1.3) * 1.5);
				float caustic = pow(clamp(1.0 - abs(a + b) * 0.5, 0.0, 1.0), 6.0);
				col += tint.rgb * caustic * k * exp(-d / clarity) * see;
			}
			c.rgb = col;
		}
		// The bright line along the surface.
		float glow = w.v[o + 14];
		if (glow > 0.0) {
			float l = 1.0 - clamp(abs(d) / max(line, 0.5), 0.0, 1.0);
			c.rgb += vec3(w.v[o + 20], w.v[o + 21], w.v[o + 22]) * glow * l * l;
		}
		break; // surfaces don't overlap: the first one that covers the pixel draws it
	}
	imageStore(dst_img, px, c);
}
