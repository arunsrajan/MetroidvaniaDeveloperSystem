shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A shaft of light on a card.
#include "mds25d_painted.gdshaderinc"
uniform vec3 tint : source_color = vec3(1., .80, .52);
uniform float power = .22;
varying float id;
void vertex() { id = fract(MODEL_MATRIX[3].x * .37); }
void fragment() {
	float x = UV.x * 2. - 1.;
	float beam = exp(-x * x * 5.) * (.55 + .45 * vnoise(vec3(UV.x * 7. + id * 40., TIME * .12, id * 9.)));
	ALBEDO = tint * beam * smoothstep(0., .25, UV.y) * smoothstep(1., .45, UV.y) * power;
}
