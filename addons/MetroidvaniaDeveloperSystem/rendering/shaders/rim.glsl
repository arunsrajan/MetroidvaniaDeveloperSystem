#[compute]
#version 450
// Rim light: a bright line along the edges of actors (the actor layer's alpha) on the side the
// light comes from (the light buffer's slope, plus a key direction), and all around them when they
// stand darker than what is behind them (back light). Added in HDR, so bloom softens it.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src_tex;
layout(set = 0, binding = 1) uniform sampler2D actor_tex;
layout(set = 0, binding = 2) uniform sampler2D light_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Params {
	vec2 size;       // 0-1
	float width;     // 2 px
	float intensity; // 3
	vec4 color;      // 4-7 rgb tint, a = 1: color from the lights
	vec4 key;        // 8-11 xy key direction (toward the light, screen), z strength, w use the light buffer
	vec4 misc;       // 12-15 x back light boost, y light slope reach (px), zw unused
} p;

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

float actor(vec2 uv) { return textureLod(actor_tex, uv, 0.0).a; }

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 texel = 1.0 / p.size;
	vec2 uv = (vec2(px) + 0.5) * texel;
	vec4 c = textureLod(src_tex, uv, 0.0);
	float a = actor(uv);
	if (a < 0.01) {
		imageStore(dst_img, px, c);
		return;
	}
	// Where the light comes from: up the light buffer's slope, and the key direction.
	vec2 dir = p.key.xy * p.key.z;
	vec3 lc = vec3(0.0);
	if (p.key.w > 0.5) {
		vec2 g = texel * p.misc.y;
		float lx = lum(textureLod(light_tex, uv + vec2(g.x, 0.0), 0.0).rgb) - lum(textureLod(light_tex, uv - vec2(g.x, 0.0), 0.0).rgb);
		float ly = lum(textureLod(light_tex, uv + vec2(0.0, g.y), 0.0).rgb) - lum(textureLod(light_tex, uv - vec2(0.0, g.y), 0.0).rgb);
		dir += vec2(lx, ly) * 4.0;
		lc = textureLod(light_tex, uv, 0.0).rgb;
	}
	vec3 rim = vec3(0.0);
	float strength = length(dir);
	if (strength > 0.001) {
		vec2 d = dir / strength;
		float outside = 1.0 - actor(uv + d * p.width * texel);
		vec3 col = p.color.a > 0.5 ? (lc + vec3(p.key.z)) : vec3(1.0);
		rim += a * outside * min(strength, 1.5) * col;
	}
	// Back light: all round, when the actor is darker than what is around it.
	if (p.misc.x > 0.0) {
		float inside = 1.0;
		vec3 around = vec3(0.0);
		float weight = 0.0;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785398;
			vec2 o = vec2(cos(ang), sin(ang)) * p.width * texel;
			inside = min(inside, actor(uv + o));
			// What is behind: only samples outside the actor count.
			float w = 1.0 - actor(uv + o * 2.0);
			around += textureLod(src_tex, uv + o * 2.0, 0.0).rgb * w;
			weight += w;
		}
		around /= max(weight, 1e-4);
		float la = lum(around);
		float behind = clamp((la - lum(c.rgb)) / max(la, 1e-4), 0.0, 1.0); // 1: far darker than behind
		rim += a * (1.0 - inside) * behind * p.misc.x * around;
	}
	c.rgb += rim * p.color.rgb * p.intensity;
	imageStore(dst_img, px, c);
}
