#[compute]
#version 450
// Exposure and tonemap in linear light, then linear -> sRGB, then contrast, saturation, tint
// and vignette in display space.
// Keep it the last pass.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;           // 0-1
	float exposure;      // 2
	float contrast;      // 3
	vec4 tint;           // 4-7 rgb = tint, a = saturation
	float vignette;      // 8
	float vignette_soft; // 9
	float to_srgb;       // 10
	float tonemap;       // 11  0 none, 1 soft highlights, 2 ACES
} p;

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
	vec3 col = textureLod(src_tex, uv, 0.0).rgb * p.exposure;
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
	imageStore(dst_img, px, vec4(col, 1.0));
}
