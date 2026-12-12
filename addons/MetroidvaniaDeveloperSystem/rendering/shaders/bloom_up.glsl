#[compute]
#version 450
// Wide bloom, up the mip chain: the smaller mip, spread with a 3x3 tent, mixed into this one by
// scatter (0: this mip only, tight; 1: the smaller ones only, wide).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D high_tex; // this mip, from the way down
layout(set = 0, binding = 1) uniform sampler2D low_tex;  // the smaller mip, from the way up
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; vec2 low_texel; vec2 stretch; float scatter; float pad; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 d = p.low_texel * p.stretch;
	vec3 t = textureLod(low_tex, uv, 0.0).rgb * 4.0;
	t += (textureLod(low_tex, uv + vec2(d.x, 0.0), 0.0).rgb + textureLod(low_tex, uv - vec2(d.x, 0.0), 0.0).rgb
		+ textureLod(low_tex, uv + vec2(0.0, d.y), 0.0).rgb + textureLod(low_tex, uv - vec2(0.0, d.y), 0.0).rgb) * 2.0;
	t += textureLod(low_tex, uv + d, 0.0).rgb + textureLod(low_tex, uv - d, 0.0).rgb
		+ textureLod(low_tex, uv + vec2(d.x, -d.y), 0.0).rgb + textureLod(low_tex, uv + vec2(-d.x, d.y), 0.0).rgb;
	vec3 high = textureLod(high_tex, uv, 0.0).rgb;
	imageStore(dst_img, px, vec4(mix(high, t / 16.0, p.scatter), 1.0));
}
