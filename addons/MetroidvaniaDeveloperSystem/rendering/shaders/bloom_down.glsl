#[compute]
#version 450
// Wide bloom, down the mip chain: 13 taps (a box of boxes) halve the size without flicker.
// stretch.x > 1 widens it sideways (anamorphic streaks).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; vec2 src_texel; vec2 stretch; vec2 pad; } p;

vec3 s(vec2 uv, vec2 o) {
	return textureLod(src_tex, uv + o * p.src_texel * p.stretch, 0.0).rgb;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec3 c = s(uv, vec2(0.0)) * 0.125;
	c += (s(uv, vec2(-2.0, 2.0)) + s(uv, vec2(2.0, 2.0)) + s(uv, vec2(-2.0, -2.0)) + s(uv, vec2(2.0, -2.0))) * 0.03125;
	c += (s(uv, vec2(0.0, 2.0)) + s(uv, vec2(-2.0, 0.0)) + s(uv, vec2(2.0, 0.0)) + s(uv, vec2(0.0, -2.0))) * 0.0625;
	c += (s(uv, vec2(-1.0, 1.0)) + s(uv, vec2(1.0, 1.0)) + s(uv, vec2(-1.0, -1.0)) + s(uv, vec2(1.0, -1.0))) * 0.125;
	imageStore(dst_img, px, vec4(c, 1.0));
}
