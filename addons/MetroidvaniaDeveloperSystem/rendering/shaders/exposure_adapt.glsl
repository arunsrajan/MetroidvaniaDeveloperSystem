#[compute]
#version 450
// Eye adaptation, step 3: the exposure the average luminance asks for, in stops, clamped, reached
// over time (more slowly into the dark than into the light). The state is kept between frames:
// r = exposure (a multiplier the grade pass applies), g = current stops, b = target stops,
// a = 1 once set.

layout(local_size_x = 1, local_size_y = 1, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D avg_tex; // 1 x 1: (sum, weight)
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D state_img;
layout(push_constant, std430) uniform Params {
	float key; float compensation; float min_ev; float max_ev;
	float speed_up; float speed_down; float dt; float reset;
} p;

void main() {
	vec2 s = texelFetch(avg_tex, ivec2(0), 0).rg;
	float lum = exp(s.x / max(s.y, 1e-5));
	float target = clamp(log2(p.key / max(lum, 1e-4)) + p.compensation, p.min_ev, p.max_ev);
	vec4 st = imageLoad(state_img, ivec2(0));
	float cur = st.g;
	if (p.reset > 0.5 || st.a < 0.5) {
		cur = target;
	} else {
		float speed = target > cur ? p.speed_up : p.speed_down;
		cur += (target - cur) * (1.0 - exp(-p.dt * speed));
	}
	imageStore(state_img, ivec2(0), vec4(exp2(cur), cur, target, 1.0));
}
