#[compute]
#version 450
// Separable 9-tap Gaussian blur that keeps alpha (layers are premultiplied: blur them whole).
// dir is in texels.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; vec2 dir; } p;

const float W[5] = float[](0.227027, 0.1945946, 0.1216216, 0.054054, 0.016216);

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 texel = 1.0 / p.size;
	vec2 uv = (vec2(px) + 0.5) * texel;
	vec4 sum = textureLod(src_tex, uv, 0.0) * W[0];
	for (int i = 1; i < 5; i++) {
		vec2 o = p.dir * texel * float(i);
		sum += textureLod(src_tex, uv + o, 0.0) * W[i];
		sum += textureLod(src_tex, uv - o, 0.0) * W[i];
	}
	imageStore(dst_img, px, sum);
}
