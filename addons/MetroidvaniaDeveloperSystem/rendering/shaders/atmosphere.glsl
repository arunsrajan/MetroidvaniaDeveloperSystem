#[compute]
#version 450
// Atmosphere: height fog in world space (thick below fog_height, thinning above it), drifting
// with two octaves of noise, thicker on the far band and cleared on the near one, lit by the
// glow and the light buffer around it (in-scattering); a vertical sky gradient multiplied and
// added over the picture; and dust motes shown where light falls on them.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst_img;
layout(set = 0, binding = 2) uniform sampler2D far_tex;    // far band (alpha)
layout(set = 0, binding = 3) uniform sampler2D near_tex;   // near band (alpha)
layout(set = 0, binding = 4) uniform sampler2D glow_tex;   // a wide bloom mip
layout(set = 0, binding = 5) uniform sampler2D light_tex;  // the light buffer
layout(set = 0, binding = 6) uniform sampler2D shafts_tex; // the light shafts alone
layout(set = 0, binding = 7) uniform sampler2D dust_tex;   // the dust layer (premultiplied)
layout(set = 0, binding = 8, std430) restrict readonly buffer Params { float v[]; } p;
layout(push_constant, std430) uniform Size { vec2 size; vec2 pad; } pc;

float hash(vec2 q) {
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec4 col(int i) {
	return vec4(p.v[i], p.v[i + 1], p.v[i + 2], p.v[i + 3]);
}

float lum(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

void main() {
	vec2 size = pc.size;
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(size.x) || px.y >= int(size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / size;
	vec4 c = textureLod(src_tex, uv, 0.0);
	float time = p.v[2];
	float density = p.v[3];
	float height = p.v[4];
	float falloff = max(p.v[5], 1.0);
	// The pixel's place in the world.
	vec2 sp = vec2(px) + 0.5;
	vec2 world = vec2(p.v[16], p.v[17]) * sp.x + vec2(p.v[18], p.v[19]) * sp.y + vec2(p.v[20], p.v[21]);
	if (density > 0.0) {
		float h = world.y - height; // > 0: below the fog's top
		float amount = density * (h >= 0.0 ? 1.0 : exp(h / falloff));
		float noise_amt = p.v[6];
		if (noise_amt > 0.0) {
			vec2 q = (world - vec2(p.v[8], p.v[9]) * time) * p.v[7];
			float n = vnoise(q) * 0.65 + vnoise(q * 2.3 + 17.0) * 0.35;
			amount *= mix(1.0, 0.3 + 1.4 * n, noise_amt);
		}
		if (p.v[13] > 0.5) amount *= 1.0 + p.v[11] * textureLod(far_tex, uv, 0.0).a;
		if (p.v[14] > 0.5) amount *= 1.0 - p.v[12] * textureLod(near_tex, uv, 0.0).a;
		amount = clamp(amount, 0.0, 1.0);
		float t = clamp(-h / (falloff * 2.0), 0.0, 1.0);
		vec3 fog = mix(col(24).rgb, col(28).rgb, t);
		float scatter = p.v[10];
		if (scatter > 0.0) {
			vec3 lit = vec3(0.0);
			if (p.v[15] > 0.5) lit += textureLod(glow_tex, uv, 0.0).rgb;
			if (p.v[22] > 0.5) lit += textureLod(light_tex, uv, 0.0).rgb * p.v[49];
			fog += lit * scatter;
		}
		c.rgb = mix(c.rgb, fog, amount);
	}
	float sky_mul = p.v[44];
	float sky_add = p.v[45];
	if (sky_mul > 0.0 || sky_add > 0.0) {
		vec3 g = uv.y < 0.5 ? mix(col(32).rgb, col(36).rgb, uv.y * 2.0) : mix(col(36).rgb, col(40).rgb, uv.y * 2.0 - 1.0);
		c.rgb *= mix(vec3(1.0), g, sky_mul);
		c.rgb += g * sky_add;
	}
	if (p.v[48] > 0.5) {
		vec4 d = textureLod(dust_tex, uv, 0.0);
		float light = p.v[47];
		if (p.v[23] > 0.5) light += lum(textureLod(shafts_tex, uv, 0.0).rgb) * 4.0;
		if (p.v[22] > 0.5) light += lum(textureLod(light_tex, uv, 0.0).rgb);
		c.rgb += d.rgb * light * p.v[46];
	}
	imageStore(dst_img, px, c);
}
