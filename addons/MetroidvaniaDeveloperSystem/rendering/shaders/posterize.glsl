#[compute]
#version 450
// Fewer colors: each channel cut to a number of levels, or every pixel turned into the nearest
// color of a palette (a row of colors), with ordered (Bayer) dithering between them.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(set = 0, binding = 2) uniform sampler2D palette_tex; // W x 1 (or more rows: the first is used)
layout(push_constant, std430) uniform Params {
	vec2 size;        // 0-1
	float levels;     // 2  per channel (no palette)
	float colors;     // 3  palette size (0: no palette)
	float dither;     // 4  0-1
	float cell;       // 5  dither cell size in pixels
	float strength;   // 6  0-1 mix with the picture
	float pad;        // 7
} p;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec3 src = textureLod(src_tex, uv, 0.0).rgb;
	ivec2 d = ivec2(floor(vec2(px) / max(p.cell, 1.0))) & 3;
	float bayer = (BAYER[d.y * 4 + d.x] + 0.5) / 16.0 - 0.5; // -0.5 .. 0.5
	vec3 col;
	if (p.colors > 0.5) {
		vec3 c = src + bayer * p.dither * 0.25;
		float best = 1e9;
		col = c;
		for (int i = 0; i < int(p.colors); i++) {
			vec3 k = texelFetch(palette_tex, ivec2(i, 0), 0).rgb;
			vec3 e = (c - k) * vec3(0.30, 0.59, 0.11); // closer as the eye sees it
			float dist = dot(e, e) + dot(c - k, c - k) * 0.05;
			if (dist < best) { best = dist; col = k; }
		}
	} else {
		float n = max(p.levels - 1.0, 1.0);
		col = floor(src * n + 0.5 + bayer * p.dither) / n;
	}
	imageStore(dst_img, px, vec4(mix(src, clamp(col, 0.0, 1.0), p.strength), 1.0));
}
