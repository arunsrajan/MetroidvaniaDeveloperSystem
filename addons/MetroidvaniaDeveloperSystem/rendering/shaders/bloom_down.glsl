#[compute]
#version 450
// Wide bloom, down the mip chain: 13 taps (a box of boxes) halve the size without flicker.
// stretch.x > 1 widens it sideways (anamorphic streaks). karis > 0 (Ultra, first step only): the
// five boxes are each weighed by 1 / (1 + brightness), so lone bright pixels can't flicker.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; vec2 src_texel; vec2 stretch; float karis; float pad; } p;

vec3 s(vec2 uv, vec2 o) {
	return textureLod(src_tex, uv + o * p.src_texel * p.stretch, 0.0).rgb;
}

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec3 karis(vec2 uv) {
	vec3 m = s(uv, vec2(0.0));
	vec3 tl = s(uv, vec2(-2.0, 2.0)), tr = s(uv, vec2(2.0, 2.0)), bl = s(uv, vec2(-2.0, -2.0)), br = s(uv, vec2(2.0, -2.0));
	vec3 t = s(uv, vec2(0.0, 2.0)), l = s(uv, vec2(-2.0, 0.0)), r = s(uv, vec2(2.0, 0.0)), b = s(uv, vec2(0.0, -2.0));
	vec3 itl = s(uv, vec2(-1.0, 1.0)), itr = s(uv, vec2(1.0, 1.0)), ibl = s(uv, vec2(-1.0, -1.0)), ibr = s(uv, vec2(1.0, -1.0));
	vec3 g[5] = vec3[5]((itl + itr + ibl + ibr) * 0.25, (tl + t + l + m) * 0.25, (t + tr + m + r) * 0.25,
		(l + m + bl + b) * 0.25, (m + r + b + br) * 0.25);
	float wt[5] = float[5](0.5, 0.125, 0.125, 0.125, 0.125);
	vec3 sum = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < 5; i++) {
		float w = wt[i] / (1.0 + luma(g[i]));
		sum += g[i] * w;
		total += w;
	}
	return sum / total;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	if (p.karis > 0.5) {
		imageStore(dst_img, px, vec4(karis(uv), 1.0));
		return;
	}
	vec3 c = s(uv, vec2(0.0)) * 0.125;
	c += (s(uv, vec2(-2.0, 2.0)) + s(uv, vec2(2.0, 2.0)) + s(uv, vec2(-2.0, -2.0)) + s(uv, vec2(2.0, -2.0))) * 0.03125;
	c += (s(uv, vec2(0.0, 2.0)) + s(uv, vec2(-2.0, 0.0)) + s(uv, vec2(2.0, 0.0)) + s(uv, vec2(0.0, -2.0))) * 0.0625;
	c += (s(uv, vec2(-1.0, 1.0)) + s(uv, vec2(1.0, 1.0)) + s(uv, vec2(-1.0, -1.0)) + s(uv, vec2(1.0, -1.0))) * 0.125;
	imageStore(dst_img, px, vec4(c, 1.0));
}
