shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_lambert, specular_schlick_ggx, shadows_disabled;
// Dull glass a creature is held in ([MDS25DHushed]): see-through in the middle, pale at its edges,
// with cracks of light that spread as mds25d_crack goes from 0 to 1.
#include "mds25d_painted.gdshaderinc"
uniform vec4 glass : source_color = vec4(.42, .46, .60, .34);
uniform vec3 edge : source_color = vec3(.78, .86, 1.);
uniform vec3 light : source_color = vec3(1., .84, .55);
instance uniform float mds25d_crack : hint_range(0, 1) = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
float cracks(vec3 p) {
	vec3 i = floor(p);
	float a = 9., b = 9.;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 c = i + vec3(float(x), float(y), float(z));
		float d = length(c + vec3(h31(c), h31(c + 17.), h31(c + 31.)) - p);
		if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
	}
	return b - a;
}
void fragment() {
	vec3 N = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float f = pow(1. - clamp(dot(N, VIEW), 0., 1.), 2.);
	float k = smoothstep(.07, .0, cracks(lp * 4.5)) * smoothstep(1. - mds25d_crack * 1.1, 1.15 - mds25d_crack, vnoise(lp * 2.3 + 4.) + mds25d_crack * .3);
	ALBEDO = mix(glass.rgb, edge, f * .8);
	ALPHA = clamp(glass.a + f * .55 + k, 0., 1.);
	ROUGHNESS = .25;
	METALLIC = .1;
	EMISSION = edge * f * .25 + light * k * 2.4;
}
