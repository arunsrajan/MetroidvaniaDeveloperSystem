#[compute]
#version 450
// Eye adaptation, step 2: halves the grid (each texel the average of four), down to 1 x 1.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rg16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; vec2 pad; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	ivec2 s = px * 2;
	vec2 v = texelFetch(src_tex, s, 0).rg + texelFetch(src_tex, s + ivec2(1, 0), 0).rg
		+ texelFetch(src_tex, s + ivec2(0, 1), 0).rg + texelFetch(src_tex, s + ivec2(1, 1), 0).rg;
	imageStore(dst_img, px, vec4(v * 0.25, 0.0, 0.0));
}
