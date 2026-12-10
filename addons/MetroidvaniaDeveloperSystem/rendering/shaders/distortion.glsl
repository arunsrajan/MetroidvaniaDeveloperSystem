#[compute]
#version 450
// Bends the picture by the distortion layer: a direction map whose red and green are the x and
// y offset (0.5: none) and whose alpha is the strength. The layer's color is premultiplied by
// its alpha, so the offset is rg * 2 - a.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D dist_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float strength; float aberration; } p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 d = textureLod(dist_tex, uv, 0.0);
	vec2 off = (d.rg * 2.0 - d.a) * p.strength;
	vec4 c = textureLod(src_tex, uv + off, 0.0);
	if (p.aberration > 0.0) {
		c.r = textureLod(src_tex, uv + off * (1.0 + p.aberration), 0.0).r;
		c.b = textureLod(src_tex, uv + off * (1.0 - p.aberration), 0.0).b;
	}
	imageStore(dst_img, px, c);
}
