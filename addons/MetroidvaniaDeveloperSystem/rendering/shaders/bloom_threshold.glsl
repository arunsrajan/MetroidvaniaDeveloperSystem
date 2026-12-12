#[compute]
#version 450
// Bloom, step 1 (half resolution): what glows. With an emissive mask, the mask itself (its
// color is premultiplied by its alpha); without one, what is brighter than the threshold (with a
// soft knee when knee > 0). clamp_max > 0: no pixel brighter than it (fireflies).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D mask_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float threshold; float use_mask; float knee; float clamp_max; vec2 pad; } p;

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
		if (p.knee > 0.0) {
			float rq = clamp(l - p.threshold + p.knee, 0.0, 2.0 * p.knee);
			rq = rq * rq / (4.0 * p.knee + 1e-5);
			c *= max(rq, l - p.threshold) / max(l, 1e-4);
		} else {
			c *= max(l - p.threshold, 0.0) / max(l, 1e-4);
		}
	}
	if (p.clamp_max > 0.0) {
		float m = max(c.r, max(c.g, c.b));
		c *= min(1.0, p.clamp_max / max(m, 1e-4));
	}
	imageStore(dst_img, px, vec4(max(c, vec3(0.0)), 1.0));
}
