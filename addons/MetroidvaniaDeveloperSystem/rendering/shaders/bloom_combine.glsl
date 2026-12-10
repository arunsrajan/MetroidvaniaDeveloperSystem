#[compute]
#version 450
// Bloom, last step: the blurred glow added over the picture, tinted.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D bloom_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float intensity; float pad; vec4 tint; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	c.rgb += textureLod(bloom_tex, uv, 0.0).rgb * p.tint.rgb * p.intensity;
	imageStore(dst_img, px, c);
}
