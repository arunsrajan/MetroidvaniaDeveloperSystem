#[compute]
#version 450
// Light shafts: the emissive layer (or the picture's bright parts) blurred radially away from a
// light position (screen uv).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D light_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size; vec2 light_uv;
	float density; float decay; float weight; float intensity;
	vec4 tint;  // rgb tint, a = samples
	vec4 extra; // x threshold, y 1: light from the picture's bright parts (else light_tex)
} p;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 light_at(vec2 tc) {
	if (p.extra.y > 0.5) {
		vec3 c = textureLod(src_tex, tc, 0.0).rgb;
		float l = max(c.r, max(c.g, c.b));
		return c * max(l - p.extra.x, 0.0) / max(l, 1e-4);
	}
	return textureLod(light_tex, tc, 0.0).rgb;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	int samples = int(p.tint.a);
	vec2 step_uv = (uv - p.light_uv) * p.density / float(max(samples, 1));
	vec2 tc = uv + step_uv * hash(vec2(px)); // dithered start: no banding
	float illum = 1.0;
	vec3 acc = vec3(0.0);
	for (int i = 0; i < samples; i++) {
		tc -= step_uv;
		acc += light_at(tc) * illum * p.weight;
		illum *= p.decay;
	}
	vec4 c = textureLod(src_tex, uv, 0.0);
	imageStore(dst_img, px, vec4(c.rgb + acc * p.tint.rgb * p.intensity, c.a));
}
