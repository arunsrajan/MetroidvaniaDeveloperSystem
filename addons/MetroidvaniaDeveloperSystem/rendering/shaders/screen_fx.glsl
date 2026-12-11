#[compute]
#version 450
// The pipeline's last step, after the Look's passes: crossfades from the previous Look's picture
// and draws the gameplay screen effects (flash, vignette pulse, color split, desaturation).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D from_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;     // 0-1
	float fade;    // 2  share of the previous Look still shown (1: all of it)
	float time;    // 3
	vec4 flash;    // 4-7  rgb, a = amount
	vec4 vignette; // 8-11 rgb, a = amount
	vec4 misc;     // 12-15 x = color split, y = desaturation, zw unused
} p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	if (p.misc.x > 0.0) {
		// Color split away from the middle, strongest at the edges.
		vec2 dir = (uv - 0.5) * p.misc.x * 0.04;
		c.r = textureLod(src_tex, uv + dir, 0.0).r;
		c.b = textureLod(src_tex, uv - dir, 0.0).b;
	}
	if (p.fade > 0.0) {
		vec4 f = textureLod(from_tex, uv, 0.0);
		c = mix(c, f, p.fade);
	}
	if (p.misc.y > 0.0) {
		float l = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
		c.rgb = mix(c.rgb, vec3(l), p.misc.y);
	}
	if (p.vignette.a > 0.0) {
		float d = distance(uv, vec2(0.5)) * 1.4142;
		float v = smoothstep(0.35, 1.0, d) * p.vignette.a;
		c.rgb = mix(c.rgb, p.vignette.rgb, clamp(v, 0.0, 1.0));
	}
	if (p.flash.a > 0.0) {
		c.rgb = mix(c.rgb, p.flash.rgb, clamp(p.flash.a, 0.0, 1.0));
	}
	imageStore(dst_img, px, vec4(c.rgb, 1.0));
}
