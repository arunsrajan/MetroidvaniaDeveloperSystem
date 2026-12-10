#[compute]
#version 450
// Copies the world layer into a pipeline texture, over an optional background (an
// MDSBackdropView's distance, which draws in a world of its own). The world layer's color is
// premultiplied by its alpha when it is transparent.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D bg_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;
	float use_bg;       // 1: put the world over bg_tex
	float bg_to_linear; // 1: bg_tex is sRGB and the world linear
} p;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	if (p.use_bg > 0.5) {
		vec3 bg = textureLod(bg_tex, uv, 0.0).rgb;
		if (p.bg_to_linear > 0.5) bg = srgb_to_linear(bg);
		c = vec4(c.rgb + bg * (1.0 - c.a), 1.0);
	}
	imageStore(dst_img, px, vec4(c.rgb, 1.0));
}
