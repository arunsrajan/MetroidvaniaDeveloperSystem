shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Painted earth, rock, bark and walls: vertex colours broken up by brush strokes, light that wraps
// round shapes, a thin lit edge, and a second colour lying on what faces up (snow, moss, dust).
#include "mds25d_painted.gdshaderinc"
uniform float stroke = 1.0;
uniform float contrast = 1.0;
uniform float rim = .35;
uniform vec3 rim_color : source_color = vec3(1., .74, .48);
uniform vec3 tint : source_color = vec3(1.);
uniform vec3 top_color : source_color = vec3(1.);
uniform float top_amount : hint_range(0, 1) = 0.0;
uniform float glow = 0.0; // how much of its own colour it shines with (crystal, embers)
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.)).xyz); }
void fragment() {
	vec3 q = wp * vec3(1.3, 2.4, 1.3) * stroke;
	float a = fbm(q), b = fbm(q * 3.1 + a * 1.7);
	float s = smoothstep(.30, .70, mix(a, b, .5));
	vec3 c = COLOR.rgb * tint * mix(1., mix(.58, 1.36, s), contrast);
	c = mix(c, c.bgr * vec3(.9, .8, 1.1), .10 * smoothstep(.5, .8, b));
	c = mix(c, top_color * mix(.86, 1.08, s), top_amount * smoothstep(.45, .72, wn.y + (a - .5) * .5));
	NORMAL = normalize(NORMAL + (vec3(vnoise(wp * 5.), vnoise(wp * 5. + 9.), vnoise(wp * 5. + 17.)) - .5) * .55);
	ALBEDO = c;
	ROUGHNESS = 1.;
	EMISSION = COLOR.rgb * tint * glow;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float w = smoothstep(-.35, .95, nl);
	float e = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.) * rim * smoothstep(-.6, .5, nl);
	DIFFUSE_LIGHT += (w * LIGHT_COLOR + e * rim_color * LIGHT_COLOR * 2.) * ATTENUATION / PI;
}
