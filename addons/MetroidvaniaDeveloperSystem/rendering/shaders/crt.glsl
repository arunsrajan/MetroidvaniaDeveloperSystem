#[compute]
#version 450
// An old TV: a curved screen, scanlines, a phosphor mask, darker corners and a slight flicker.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;        // 0-1
	float curvature;  // 2
	float scanlines;  // 3  0-1 strength
	float line_px;    // 4  scanline height in screen pixels
	float mask;       // 5  0-1 phosphor mask strength
	float vignette;   // 6
	float flicker;    // 7
	float time;       // 8
	float brightness; // 9  makes up for the dark lines
	float pad0;       // 10
	float pad1;       // 11
} p;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 c = uv * 2.0 - 1.0;
	c *= 1.0 + p.curvature * (c.yx * c.yx);
	vec2 suv = c * 0.5 + 0.5;
	if (any(lessThan(suv, vec2(0.0))) || any(greaterThan(suv, vec2(1.0)))) {
		imageStore(dst_img, px, vec4(0.0, 0.0, 0.0, 1.0));
		return;
	}
	vec3 col = textureLod(src_tex, suv, 0.0).rgb;
	float line = suv.y * p.size.y / max(p.line_px, 1.0);
	float s = 0.5 + 0.5 * cos(line * 6.2831853);
	col *= mix(1.0, 0.35 + 0.65 * s, p.scanlines);
	int m = px.x % 3;
	vec3 tri = m == 0 ? vec3(1.0, 0.7, 0.7) : m == 1 ? vec3(0.7, 1.0, 0.7) : vec3(0.7, 0.7, 1.0);
	col *= mix(vec3(1.0), tri, p.mask);
	vec2 e = suv * (1.0 - suv.yx);
	col *= mix(1.0, clamp(pow(e.x * e.y * 16.0, 0.25), 0.0, 1.0), p.vignette);
	col *= 1.0 - p.flicker * 0.04 * (0.5 + 0.5 * sin(p.time * 113.0));
	col *= p.brightness;
	imageStore(dst_img, px, vec4(clamp(col, 0.0, 1.0), 1.0));
}
