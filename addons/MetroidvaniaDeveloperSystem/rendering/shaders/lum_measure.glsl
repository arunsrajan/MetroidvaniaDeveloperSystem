#[compute]
#version 450
// Eye adaptation, step 1: the picture's log luminance on a 64 x 64 grid (16 samples a cell),
// weighted toward the screen's centre. Stores (log luminance x weight, weight).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rg16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float center_weight; float pad; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	float sum = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec2 uv = (vec2(px) + (vec2(x, y) + 0.5) / 4.0) / p.size;
			vec3 c = textureLod(src_tex, uv, 0.0).rgb;
			sum += log(max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4));
		}
	}
	vec2 d = (vec2(px) + 0.5) / p.size - 0.5;
	float w = mix(1.0, exp(-dot(d, d) * 8.0), p.center_weight);
	imageStore(dst_img, px, vec4(sum / 16.0 * w, w, 0.0, 0.0));
}
