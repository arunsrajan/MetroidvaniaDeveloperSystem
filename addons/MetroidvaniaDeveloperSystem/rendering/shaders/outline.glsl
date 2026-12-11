#[compute]
#version 450
// A line around everything on the outline layer (the player, enemies, pickups): pixels just
// outside a shape's edge take the outline color.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D mask_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;     // 0-1
	float width;   // 2  in screen pixels
	float soft;    // 3  0 hard, 1 soft edge
	vec4 color;    // 4-7
} p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	float inside = textureLod(mask_tex, uv, 0.0).a;
	float near = 0.0;
	// 16 directions at the full width and half of it.
	for (int i = 0; i < 16; i++) {
		float a = float(i) * 0.39269908;
		vec2 dir = vec2(cos(a), sin(a)) / p.size;
		near = max(near, textureLod(mask_tex, uv + dir * p.width, 0.0).a);
		near = max(near, textureLod(mask_tex, uv + dir * p.width * 0.5, 0.0).a);
	}
	float edge = clamp(near - inside, 0.0, 1.0);
	edge = mix(step(0.35, edge), smoothstep(0.0, 0.8, edge), p.soft);
	c.rgb = mix(c.rgb, p.color.rgb, edge * p.color.a);
	imageStore(dst_img, px, vec4(c.rgb, 1.0));
}
