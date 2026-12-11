#[compute]
#version 450
// Light shafts: the emissive layer (or the picture's bright parts) blurred radially away from up
// to 4 sources (screen uv), or along a direction for a sun off the screen. A foreground layer
// (the near band) blocks the light it covers. The shafts alone also go to shafts_img for later
// passes (dust that sparkles only in a shaft).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D light_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(set = 0, binding = 3) uniform sampler2D occluder_tex; // alpha: blocks light
layout(set = 0, binding = 4, std430) restrict readonly buffer Sources { float s[]; } src;
layout(rgba16f, set = 0, binding = 5) uniform restrict writeonly image2D shafts_img;
layout(push_constant, std430) uniform Params {
	vec2 size; float density; float decay;
	float weight; float intensity; float samples; float threshold;
	vec4 tint;  // rgb tint, a = 1: light from the picture's bright parts (else light_tex)
	float count; float occlusion; float has_occluder; float pad;
} p;

const int STRIDE = 8;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 light_at(vec2 tc) {
	vec3 c;
	if (p.tint.a > 0.5) {
		c = textureLod(src_tex, tc, 0.0).rgb;
		float l = max(c.r, max(c.g, c.b));
		c *= max(l - p.threshold, 0.0) / max(l, 1e-4);
	} else {
		c = textureLod(light_tex, tc, 0.0).rgb;
	}
	if (p.has_occluder > 0.5) c *= 1.0 - textureLod(occluder_tex, tc, 0.0).a * p.occlusion;
	return c;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	int samples = int(p.samples);
	float jitter = hash(vec2(px)); // dithered start: no banding
	vec2 aspect = vec2(p.size.x / p.size.y, 1.0);
	vec3 total = vec3(0.0);
	for (int k = 0; k < int(p.count); k++) {
		int o = k * STRIDE;
		vec2 at = vec2(src.s[o], src.s[o + 1]);
		vec3 color = vec3(src.s[o + 2], src.s[o + 3], src.s[o + 4]) * src.s[o + 5];
		float radius = src.s[o + 6];
		bool directional = src.s[o + 7] > 0.5;
		vec2 step_uv = directional ? at * p.density * 0.6 / float(max(samples, 1))
			: (uv - at) * p.density / float(max(samples, 1));
		vec2 tc = uv + step_uv * jitter;
		float illum = 1.0;
		vec3 acc = vec3(0.0);
		for (int i = 0; i < samples; i++) {
			tc -= step_uv;
			float w = 1.0;
			if (radius > 0.0 && !directional) w = 1.0 - smoothstep(radius * 0.6, radius, length((tc - at) * aspect));
			acc += light_at(tc) * illum * p.weight * w;
			illum *= p.decay;
		}
		total += acc * color;
	}
	total *= p.tint.rgb * p.intensity;
	vec4 c = textureLod(src_tex, uv, 0.0);
	imageStore(dst_img, px, vec4(c.rgb + total, c.a));
	imageStore(shafts_img, px, vec4(total, 1.0));
}
