shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Lines of moving air: thin strokes that run along a card (UV.x) and curl a little. They show as
// much as the wind blows (by_wind), or as much as shown says (a current of air).
#include "mds25d_painted.gdshaderinc"
uniform vec3 tint : source_color = vec3(1., .95, .84);
uniform float lines = 7.;
uniform float speed = .55;
uniform float power = .8;
uniform float seed = 0.;
uniform float by_wind : hint_range(0, 1) = 1.0;
uniform float shown : hint_range(0, 1) = 1.0;
void fragment() {
	float a = 0.;
	for (float i = 0.; i < lines; i++) {
		float r = h31(vec3(i, seed, 3.)), r2 = h31(vec3(i, seed, 7.));
		float cyc = TIME * speed * (.55 + .5 * r) + r2 * 3.;
		float head = fract(cyc) * 1.6 - .1;
		float n = floor(cyc);
		float y = fract(r2 * 7.3 + n * .37 + i / lines) * .8 + .1 + .055 * sin(UV.x * (5. + 7. * r) + n * 2.1) + .020 * sin(UV.x * 23. + n);
		float len = .16 + .16 * r;
		float s = (head - UV.x) / len;
		float on = smoothstep(0., .12, s) * smoothstep(1., .35, s);
		float w = (.0035 + .004 * r) * (1.1 - s * .8);
		a += smoothstep(w * 1.8, w * .3, abs(UV.y - y)) * on * (.5 + .5 * r);
	}
	ALBEDO = tint * a * power * smoothstep(0., .12, UV.x) * smoothstep(1., .88, UV.x) * mix(1., mds25d_wind, by_wind) * shown;
}
