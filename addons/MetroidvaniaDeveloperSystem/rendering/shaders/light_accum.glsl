#[compute]
#version 450
// The light buffer: every MDSLight in the list (soft discs, optionally shadowed by the occluder
// layer) plus the light layer's shapes, at the buffer's size (often half the screen's).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D shapes_tex;   // light layer (premultiplied)
layout(set = 0, binding = 1) uniform sampler2D occluder_tex; // occluder layer (alpha)
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
struct Light { vec4 a; vec4 b; vec4 c; }; // a: pos.xy (screen px), radius, energy; b: rgb, falloff; c: x shadows
layout(set = 0, binding = 3, std430) restrict readonly buffer Lights { Light lights[]; } list;
layout(push_constant, std430) uniform Params {
	vec2 size;        // 0-1 the buffer's size
	vec2 screen;      // 2-3 the screen's size
	float count;      // 4
	float has_shapes; // 5
	float has_occ;    // 6
	float steps;      // 7 shadow samples (0: no shadows)
} p;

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

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 at = uv * p.screen; // screen pixels
	vec3 sum = vec3(0.0);
	int count = int(p.count);
	for (int i = 0; i < count; i++) {
		Light l = list.lights[i];
		float d = distance(at, l.a.xy);
		if (d >= l.a.z) continue;
		float k = pow(1.0 - d / l.a.z, l.b.w) * l.a.w;
		if (l.c.x > 0.5 && p.has_occ > 0.5 && p.steps > 0.5) k *= shadow(at, l.a.xy);
		sum += l.b.rgb * k;
	}
	if (p.has_shapes > 0.5) sum += textureLod(shapes_tex, uv, 0.0).rgb;
	imageStore(dst_img, px, vec4(sum, 1.0));
}
