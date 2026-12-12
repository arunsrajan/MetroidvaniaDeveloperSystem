#[compute]
#version 450
// Lens flare: ghosts of the glow mirrored through the screen's centre, and a halo ring, each
// split into red / green / blue a little (a lens's color fringes), added over the picture.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D glow_tex; // a small bloom mip
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size; float intensity; float ghosts;
	float spacing; float halo_width; float halo; float chromatic;
	vec4 tint;
} p;

vec3 fringe(vec2 uv, vec2 dir) {
	vec2 o = dir * p.chromatic;
	return vec3(textureLod(glow_tex, uv + o, 0.0).r, textureLod(glow_tex, uv, 0.0).g,
		textureLod(glow_tex, uv - o, 0.0).b);
}

// Fades toward the screen's edges, so ghosts don't pop in at the border.
float edge(vec2 uv) {
	float d = length(vec2(0.5) - uv) / 0.70710678;
	return pow(clamp(1.0 - d, 0.0, 1.0), 3.0);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 tc = vec2(1.0) - uv;
	vec2 gv = (vec2(0.5) - tc) * p.spacing;
	float gl = length(gv);
	vec2 dir = gl > 1e-5 ? gv / gl : vec2(0.0);
	vec3 f = vec3(0.0);
	for (int i = 0; i < int(p.ghosts); i++) {
		vec2 s = fract(tc + gv * float(i));
		f += fringe(s, dir) * edge(s);
	}
	vec2 hs = tc + dir * p.halo_width;
	float ring = length(vec2(0.5) - fract(hs)) / 0.70710678;
	f += fringe(fract(hs), dir) * pow(clamp(1.0 - ring, 0.0, 1.0), 5.0) * p.halo;
	vec4 c = textureLod(src_tex, uv, 0.0);
	c.rgb += f * p.tint.rgb * p.intensity;
	imageStore(dst_img, px, c);
}
