#[compute]
#version 450
// Debug views: a texture over a dark checkerboard (mode 0), or the brightness of the picture as a
// heat map (mode 1: blue dark, green mid-grey, red 1.0, white 4.0 and up).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params { vec2 size; float mode; float linear_out; } p;

vec3 heat(float l) {
	vec3 c = mix(vec3(0.0, 0.0, 0.3), vec3(0.0, 0.8, 0.2), smoothstep(0.0, 0.25, l));
	c = mix(c, vec3(1.0, 0.9, 0.0), smoothstep(0.25, 0.6, l));
	c = mix(c, vec3(1.0, 0.1, 0.0), smoothstep(0.6, 1.0, l));
	return mix(c, vec3(1.0), smoothstep(1.0, 4.0, l));
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	vec3 o;
	if (p.mode > 0.5) {
		o = heat(dot(c.rgb, vec3(0.2126, 0.7152, 0.0722)));
		if (p.linear_out > 0.5) o = pow(o, vec3(2.2));
	} else {
		ivec2 cell = px / 16;
		float chk = ((cell.x + cell.y) & 1) == 0 ? 0.08 : 0.14;
		o = c.rgb + vec3(chk) * (1.0 - clamp(c.a, 0.0, 1.0));
	}
	imageStore(dst_img, px, vec4(o, 1.0));
}
