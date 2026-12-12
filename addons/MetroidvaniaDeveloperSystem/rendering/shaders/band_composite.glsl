#[compute]
#version 450
// Depth bands, back to front: the backdrop (or the clear color), the far band (blurred, fogged,
// greyed), the world, the near band (blurred, darkened toward a silhouette). Layers hold
// premultiplied color.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D world_tex;
layout(set = 0, binding = 1) uniform sampler2D far_tex;
layout(set = 0, binding = 2) uniform sampler2D near_tex;
layout(set = 0, binding = 3) uniform sampler2D bg_tex;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;        // 0-1
	float has_far;    // 2
	float has_near;   // 3
	vec4 fog;         // 4-7 rgb fog color, a = far fog amount
	vec4 silhouette;  // 8-11 rgb, a = amount
	vec4 clear;       // 12-15 rgb clear color, a = 1: draw bg_tex
	vec4 misc;        // 16-19 x far desaturation, y near desaturation, z bg is sRGB (to linear), w unused
} p;

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec4 over(vec4 top, vec3 under) {
	return vec4(top.rgb + under * (1.0 - top.a), 1.0);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec3 c = p.clear.rgb;
	if (p.clear.a > 0.5) {
		vec3 bg = textureLod(bg_tex, uv, 0.0).rgb;
		c = p.misc.z > 0.5 ? srgb_to_linear(bg) : bg;
	}
	if (p.has_far > 0.5) {
		vec4 f = textureLod(far_tex, uv, 0.0);
		float l = dot(f.rgb, vec3(0.2126, 0.7152, 0.0722));
		f.rgb = mix(f.rgb, vec3(l), p.misc.x);
		f.rgb = mix(f.rgb, p.fog.rgb * f.a, p.fog.a);
		c = over(f, c).rgb;
	}
	c = over(textureLod(world_tex, uv, 0.0), c).rgb;
	if (p.has_near > 0.5) {
		vec4 n = textureLod(near_tex, uv, 0.0);
		float l = dot(n.rgb, vec3(0.2126, 0.7152, 0.0722));
		n.rgb = mix(n.rgb, vec3(l), p.misc.y);
		n.rgb = mix(n.rgb, p.silhouette.rgb * n.a, p.silhouette.a);
		c = over(n, c).rgb;
	}
	imageStore(dst_img, px, vec4(c, 1.0));
}
