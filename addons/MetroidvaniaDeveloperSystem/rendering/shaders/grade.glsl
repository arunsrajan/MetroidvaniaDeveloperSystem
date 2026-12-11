#[compute]
#version 450
// Lens color split, exposure and tonemap in linear light, then linear -> sRGB, then contrast,
// saturation, tint, vignette, the color lookup table and film grain in display space.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(set = 0, binding = 2) uniform sampler2D lut_tex; // a strip of N tiles of N x N
layout(set = 0, binding = 3) uniform sampler2D lut_b_tex; // a second LUT blended in (Look volumes)
layout(set = 0, binding = 4) uniform sampler2D exposure_tex; // 1 x 1: the adapted exposure (MDSExposurePass)
layout(push_constant, std430) uniform Params {
	vec2 size;           // 0-1
	float exposure;      // 2
	float contrast;      // 3
	vec4 tint;           // 4-7 rgb = tint, a = saturation
	float vignette;      // 8
	float vignette_soft; // 9
	float to_srgb;       // 10
	float tonemap;       // 11  0 none, 1 soft highlights, 2 ACES
	vec4 film;           // 12-15 x = LUT strength, y = LUT tile size N (0: none), z = grain, w = color split
	vec4 extra;          // 16-19 x = time, y = second LUT's tile size (0: none), z = its share, w = 1: auto exposure
} p;

// Looks color c (display space, 0-1) up in a LUT strip of tiles of n, blending the two blue tiles.
vec3 lut_lookup(sampler2D lut, float n, vec3 c) {
	vec2 tex = vec2(n * n, n);
	float b = c.b * (n - 1.0);
	float b0 = floor(b);
	float b1 = min(b0 + 1.0, n - 1.0);
	vec2 rg = c.rg * (n - 1.0) + 0.5; // texel middles
	vec3 lo = textureLod(lut, (vec2(b0 * n, 0.0) + rg) / tex, 0.0).rgb;
	vec3 hi = textureLod(lut, (vec2(b1 * n, 0.0) + rg) / tex, 0.0).rgb;
	return mix(lo, hi, b - b0);
}

float hash(vec2 v) {
	return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 aces(vec3 x) {
	return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

// Leaves everything under the knee as it is and rolls the highlights off towards 1.
vec3 soft_highlights(vec3 x) {
	const float knee = 0.6;
	vec3 over = max(x - knee, vec3(0.0));
	vec3 rolled = knee + (1.0 - knee) * (1.0 - exp(-over / (1.0 - knee)));
	return mix(x, rolled, step(vec3(knee), x));
}

vec3 linear_to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec3 col = textureLod(src_tex, uv, 0.0).rgb;
	if (p.film.w > 0.0) {
		vec2 dir = (uv - 0.5) * p.film.w * 0.01;
		col.r = textureLod(src_tex, uv + dir, 0.0).r;
		col.b = textureLod(src_tex, uv - dir, 0.0).b;
	}
	col *= p.exposure;
	if (p.extra.w > 0.5) col *= texelFetch(exposure_tex, ivec2(0), 0).r;
	if (p.tonemap > 1.5) col = aces(col);
	else if (p.tonemap > 0.5) col = soft_highlights(col);
	col = clamp(col, 0.0, 1.0);
	// Grade in display space, where 0.5 is a mid grey.
	if (p.to_srgb > 0.5) col = linear_to_srgb(col);
	col = (col - 0.5) * p.contrast + 0.5;
	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(l), col, p.tint.a) * p.tint.rgb;
	float d = distance(uv, vec2(0.5));
	col *= 1.0 - p.vignette * smoothstep(0.5 - p.vignette_soft, 0.75, d);
	col = clamp(col, 0.0, 1.0);
	vec3 graded = col;
	if (p.film.y > 1.5 && p.film.x > 0.0) graded = mix(col, lut_lookup(lut_tex, p.film.y, col), p.film.x);
	if (p.extra.y > 1.5 && p.extra.z > 0.0) {
		vec3 graded_b = mix(col, lut_lookup(lut_b_tex, p.extra.y, col), p.film.x);
		graded = mix(graded, graded_b, p.extra.z);
	}
	col = graded;
	if (p.film.z > 0.0) {
		// Grain that moves every frame, strongest in the mid-tones.
		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		float g = hash(vec2(px) + fract(p.extra.x * 7.13) * 571.0) - 0.5;
		col += g * p.film.z * (1.0 - abs(l * 2.0 - 1.0) * 0.6);
	}
	col = clamp(col, 0.0, 1.0);
	imageStore(dst_img, px, vec4(col, 1.0));
}
