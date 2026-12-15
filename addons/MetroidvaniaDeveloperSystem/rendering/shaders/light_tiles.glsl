#[compute]
#version 450
// Tiled light culling: for each 16x16 tile of the light buffer, the lights that can reach one of
// its pixels, in the list's order (so the light buffer comes out exactly the same, only faster).
// A tile with more than PER_TILE lights is marked FULL and the accum step reads every light.

#define TILE 16
#define PER_TILE 64
#define FULL 0xFFFFFFFFu

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
struct Light { vec4 a; vec4 b; vec4 c; }; // a: pos.xy (screen px), radius, energy
layout(set = 0, binding = 0, std430) restrict readonly buffer Lights { Light lights[]; } list;
layout(set = 0, binding = 1, std430) restrict writeonly buffer Tiles { uint data[]; } tiles;
layout(push_constant, std430) uniform Params {
	vec2 tiles;  // 0-1 tiles across, down
	vec2 size;   // 2-3 the light buffer's size
	vec2 screen; // 4-5 the screen's size
	float count; // 6
	float pad;   // 7
} p;

void main() {
	ivec2 t = ivec2(gl_GlobalInvocationID.xy);
	if (t.x >= int(p.tiles.x) || t.y >= int(p.tiles.y)) return;
	vec2 scale = p.screen / p.size;
	// The tile's pixel centres, in screen pixels.
	vec2 first = vec2(t * TILE);
	vec2 last = min(first + float(TILE), p.size) - 1.0;
	vec2 lo = (first + 0.5) * scale;
	vec2 hi = (last + 0.5) * scale;
	uint base = uint(t.y * int(p.tiles.x) + t.x) * uint(PER_TILE + 1);
	uint n = 0u;
	int count = int(p.count);
	for (int i = 0; i < count; i++) {
		vec4 a = list.lights[i].a;
		if (distance(clamp(a.xy, lo, hi), a.xy) >= a.z + 0.5) continue;
		if (n == uint(PER_TILE)) {
			n = FULL;
			break;
		}
		tiles.data[base + 1u + n] = uint(i);
		n++;
	}
	tiles.data[base] = n;
}
