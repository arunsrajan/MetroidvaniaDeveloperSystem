#[compute]
#version 450
// The light buffer: every MDSLight in the list (soft discs, optionally shadowed by the occluder
// layer) plus the light layer's shapes, at the buffer's size (often half the screen's). Each pixel
// only goes through the lights its tile's list names (light_tiles.glsl). With p.soft > 0 (Ultra)
// shadows are soft: each step along the ray widens to the light's size near the light. With
// normals (the Normal layer, MDSNormalMap) each light brightens what faces it and darkens what
// faces away; flat surfaces get exactly what they got without. Bounce light: the glowing layer,
// blurred, added as light (no shadows).

#define TILE 16
#define PER_TILE 64
#define FULL 0xFFFFFFFFu

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D shapes_tex;   // light layer (premultiplied)
layout(set = 0, binding = 1) uniform sampler2D occluder_tex; // occluder layer (alpha)
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
struct Light { vec4 a; vec4 b; vec4 c; }; // a: pos.xy (screen px), radius, energy; b: rgb, falloff; c: x shadows
layout(set = 0, binding = 3, std430) restrict readonly buffer Lights { Light lights[]; } list;
layout(set = 0, binding = 4, std430) restrict readonly buffer Tiles { uint data[]; } tiles;
layout(set = 0, binding = 5) uniform sampler2D normal_tex; // normal layer: rgb facing * 0.5 + 0.5
layout(set = 0, binding = 6) uniform sampler2D bounce_tex; // the emissive layer, small and blurred
layout(push_constant, std430) uniform Params {
	vec2 size;        // 0-1 the buffer's size
	vec2 screen;      // 2-3 the screen's size
	float count;      // 4
	float has_shapes; // 5
	float has_occ;    // 6
	float steps;      // 7 shadow samples (0: no shadows)
	float soft;       // 8 the lights' size for soft shadows, screen px (0: hard shadows)
	float tiles_x;    // 9 tiles across (0: no tile lists, every light)
	float has_normals;     // 10
	float light_height;    // 11 how high lights are over the picture, screen px
	float normal_strength; // 12 0: normals ignored, 1: full
	float bounce;          // 13 bounce light's strength (0: none)
	vec2 pad;              // 14-15
} p;

vec3 g_normal = vec3(0.0, 0.0, 1.0);
float g_normal_a = 0.0;

float shadow(vec2 from_px, vec2 light_px) {
	float lit = 1.0;
	int n = int(p.steps);
	for (int i = 1; i < n; i++) {
		float t = float(i) / float(n);
		if (t < 0.06) continue; // a surface lights itself
		vec2 uv = mix(from_px, light_px, t) / p.screen;
		float o = textureLod(occluder_tex, uv, 0.0).a;
		lit *= 1.0 - o * 0.85;
		if (lit < 0.02) break;
	}
	return lit;
}

// Soft shadows: three samples across the ray, spread over the part of the light seen from there.
float soft_shadow(vec2 from_px, vec2 light_px) {
	vec2 dir = light_px - from_px;
	float len = length(dir);
	if (len < 0.001) return 1.0;
	vec2 side = vec2(-dir.y, dir.x) / len;
	float lit = 1.0;
	int n = int(p.steps);
	for (int i = 1; i < n; i++) {
		float t = float(i) / float(n);
		if (t < 0.06) continue;
		vec2 at = mix(from_px, light_px, t);
		vec2 w = side * (p.soft * t);
		float o = textureLod(occluder_tex, at / p.screen, 0.0).a * 0.5
			+ (textureLod(occluder_tex, (at + w) / p.screen, 0.0).a + textureLod(occluder_tex, (at - w) / p.screen, 0.0).a) * 0.25;
		lit *= 1.0 - o * 0.85;
		if (lit < 0.02) break;
	}
	return lit;
}

vec3 light_of(int i, vec2 at) {
	Light l = list.lights[i];
	float d = distance(at, l.a.xy);
	if (d >= l.a.z) return vec3(0.0);
	float k = pow(1.0 - d / l.a.z, l.b.w) * l.a.w;
	if (l.c.x > 0.5 && p.has_occ > 0.5 && p.steps > 0.5) k *= p.soft > 0.0 ? soft_shadow(at, l.a.xy) : shadow(at, l.a.xy);
	if (g_normal_a > 0.0) {
		vec3 dir = normalize(vec3(l.a.xy - at, p.light_height));
		float f = clamp(max(dot(g_normal, dir), 0.0) / max(dir.z, 0.1), 0.0, 2.0);
		k *= mix(1.0, f, g_normal_a);
	}
	return l.b.rgb * k;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 at = uv * p.screen; // screen pixels
	vec3 sum = vec3(0.0);
	if (p.has_normals > 0.5) {
		vec4 nt = textureLod(normal_tex, uv, 0.0);
		if (nt.a > 0.01) {
			g_normal = normalize(nt.rgb / nt.a * 2.0 - 1.0);
			g_normal_a = clamp(nt.a, 0.0, 1.0) * clamp(p.normal_strength, 0.0, 1.0);
		}
	}
	int count = int(p.count);
	uint n = FULL;
	uint base = 0u;
	if (p.tiles_x > 0.5) {
		base = uint((px.y / TILE) * int(p.tiles_x) + px.x / TILE) * uint(PER_TILE + 1);
		n = tiles.data[base];
	}
	if (n == FULL) {
		for (int i = 0; i < count; i++) sum += light_of(i, at);
	} else {
		for (uint j = 0u; j < n; j++) sum += light_of(int(tiles.data[base + 1u + j]), at);
	}
	if (p.has_shapes > 0.5) sum += textureLod(shapes_tex, uv, 0.0).rgb;
	if (p.bounce > 0.0) sum += textureLod(bounce_tex, uv, 0.0).rgb * p.bounce;
	imageStore(dst_img, px, vec4(sum, 1.0));
}
