#[compute]
#version 450
// Bloom, step 1 (half resolution): what glows. With an emissive mask, the mask itself (its
// color is premultiplied by its alpha); without one, what is brighter than the threshold.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D mask_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float threshold; float use_mask; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec3 c;
	if (p.use_mask > 0.5) {
		c = textureLod(mask_tex, uv, 0.0).rgb;
	} else {
		c = textureLod(src_tex, uv, 0.0).rgb;
		float l = max(c.r, max(c.g, c.b));
		c *= max(l - p.threshold, 0.0) / max(l, 1e-4);
	}
	imageStore(dst_img, px, vec4(max(c, vec3(0.0)), 1.0));
}
