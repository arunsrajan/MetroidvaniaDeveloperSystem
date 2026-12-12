#[compute]
#version 450
// Lights the picture: color x (ambient + light x share of its band). Far layers get a share of
// the light, near ones (dark foreground silhouettes) none by default; glowing things keep their
// own brightness in the dark.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D light_tex;    // the light buffer
layout(set = 0, binding = 2) uniform sampler2D world_tex;    // world layer (alpha: covered by the world band)
layout(set = 0, binding = 3) uniform sampler2D near_tex;     // near band layer (alpha)
layout(set = 0, binding = 4) uniform sampler2D emissive_tex; // emissive layer (premultiplied)
layout(rgba16f, set = 0, binding = 5) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;          // 0-1
	float strength;     // 2 lights' strength
	float has_bands;    // 3 world alpha and near layer mean something
	vec4 ambient;       // 4-7 rgb (already x level)
	float far_share;    // 8
	float near_share;   // 9
	float has_near;     // 10
	float has_emissive; // 11
} p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	vec3 light = textureLod(light_tex, uv, 0.0).rgb * p.strength;
	float share = 1.0;
	if (p.has_bands > 0.5) {
		float wa = clamp(textureLod(world_tex, uv, 0.0).a, 0.0, 1.0);
		share = mix(p.far_share, 1.0, wa);
		if (p.has_near > 0.5) {
			float na = clamp(textureLod(near_tex, uv, 0.0).a, 0.0, 1.0);
			share = mix(share, p.near_share, na);
		}
	}
	vec3 f = p.ambient.rgb + light * share;
	vec3 o = c.rgb * f;
	if (p.has_emissive > 0.5) {
		vec3 e = textureLod(emissive_tex, uv, 0.0).rgb;
		o += e * max(vec3(1.0) - f, vec3(0.0));
	}
	imageStore(dst_img, px, vec4(o, c.a));
}
