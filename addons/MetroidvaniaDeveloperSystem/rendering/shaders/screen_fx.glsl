#[compute]
#version 450
// The pipeline's last step, after the Look's passes: crossfades from the previous Look's picture
// and draws the gameplay screen effects (zoom punch, radial and streak blur, flash, vignette
// pulse, color split, desaturation, slowed time, corruption tendrils, exposure pulse).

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
	vec4 misc;     // 12-15 x = color split, y = desaturation, z = zoom, w = exposure (stops)
	vec4 radial;   // 16-19 xy = centre (uv), z = strength, w = slowed time
	vec4 motion;   // 20-23 xy = streak direction, z = streak strength, w = corruption
	vec4 corrupt;  // 24-27 rgb = corruption color, w = motion scale
} p;

const int BLUR_TAPS = 12;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec4 split_at(vec2 uv) {
	vec4 c = textureLod(src_tex, uv, 0.0);
	if (p.misc.x > 0.0) {
		// Color split away from the middle, strongest at the edges.
		vec2 dir = (uv - 0.5) * p.misc.x * 0.04;
		c.r = textureLod(src_tex, uv + dir, 0.0).r;
		c.b = textureLod(src_tex, uv - dir, 0.0).b;
	}
	return c;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 suv = uv;
	if (p.misc.z > 0.0) suv = 0.5 + (uv - 0.5) * (1.0 - p.misc.z); // punch in
	// Blurs: out from a point (and, in slowed time, softly toward the edges), and along a streak.
	float bt = p.radial.w;
	vec2 ray = (suv - p.radial.xy) * p.radial.z * 0.12 + (suv - 0.5) * bt * 0.03 * p.corrupt.w;
	vec2 aspect = vec2(p.size.y / p.size.x, 1.0);
	vec2 streak = p.motion.xy * aspect * p.motion.z * 0.035;
	vec4 c;
	if (dot(ray, ray) + dot(streak, streak) > 1e-10) {
		c = vec4(0.0);
		float j = hash(vec2(px) + p.time); // dithered: no banding
		for (int i = 0; i < BLUR_TAPS; i++) {
			float t = (float(i) + j) / float(BLUR_TAPS);
			c += split_at(suv - ray * t - streak * (t - 0.5));
		}
		c /= float(BLUR_TAPS);
	} else {
		c = split_at(suv);
	}
	if (p.fade > 0.0) {
		vec4 f = textureLod(from_tex, uv, 0.0);
		c = mix(c, f, p.fade);
	}
	float desat = max(p.misc.y, bt * 0.7);
	if (desat > 0.0) {
		float l = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));
		c.rgb = mix(c.rgb, vec3(l), desat);
	}
	float d = distance(uv, vec2(0.5)) * 1.4142;
	if (bt > 0.0) c.rgb *= 1.0 - smoothstep(0.3, 1.1, d) * bt * 0.7;
	if (p.vignette.a > 0.0) {
		float v = smoothstep(0.35, 1.0, d) * p.vignette.a;
		c.rgb = mix(c.rgb, p.vignette.rgb, clamp(v, 0.0, 1.0));
	}
	if (p.motion.w > 0.0) {
		// Tendrils from the edges: noise pushes the front in and out, ridges make the veins.
		float edge = min(min(uv.x, 1.0 - uv.x) * p.size.x / p.size.y, min(uv.y, 1.0 - uv.y));
		vec2 q = uv * vec2(p.size.x / p.size.y, 1.0) * 5.0;
		float n = vnoise(q + vec2(p.time * 0.15, -p.time * 0.1)) * 0.6 + vnoise(q * 2.7 - p.time * 0.2) * 0.4;
		float ridge = 1.0 - abs(vnoise(q * 3.3 + p.time * 0.05) * 2.0 - 1.0);
		float reach = p.motion.w * 0.5;
		float front = 1.0 - smoothstep(reach * 0.3, reach, edge + (n - 0.5) * 0.25 * p.motion.w);
		vec3 tendril = p.corrupt.rgb * (0.6 + 0.8 * pow(ridge, 6.0));
		c.rgb = mix(c.rgb, tendril, clamp(front, 0.0, 1.0) * 0.9);
	}
	if (p.misc.w != 0.0) c.rgb *= exp2(p.misc.w);
	if (p.flash.a > 0.0) {
		c.rgb = mix(c.rgb, p.flash.rgb, clamp(p.flash.a, 0.0, 1.0));
	}
	imageStore(dst_img, px, vec4(c.rgb, 1.0));
}
