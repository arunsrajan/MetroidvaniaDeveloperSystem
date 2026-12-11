#[compute]
#version 450
// Shows the picture in blocks of block x block screen pixels: a low-resolution, chunky look.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float block; float pad; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 cell = floor(vec2(px) / p.block) * p.block + p.block * 0.5;
	vec2 uv = min(cell, p.size - 0.5) / p.size;
	imageStore(dst_img, px, textureLod(src_tex, uv, 0.0));
}
