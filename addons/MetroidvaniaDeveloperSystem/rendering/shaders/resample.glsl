#[compute]
#version 450
// Copies a texture into one of another size (bilinear: at half size, a 2 x 2 average), keeping
// its alpha. The first step of blurring a layer at lower resolution.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; vec2 pad; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	imageStore(dst_img, px, textureLod(src_tex, uv, 0.0));
}
