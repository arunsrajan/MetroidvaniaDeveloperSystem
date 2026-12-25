shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Painted grass, leaves, flowers and stalks: vertex colours, moved by the wind. UV.y is how much a
// point sways (0 at the root), UV.x each blade's own number. Copies (a MultiMesh, repeats) each move
// and shade a little differently.
#include "mds25d_painted.gdshaderinc"
uniform float sway = .55;
uniform float through : hint_range(0, 3) = 1.1; // light shining through from behind
uniform float glow = 0.0;
uniform bool parts = true; // makes way for the player
uniform vec3 tint_a : source_color = vec3(1.); // two tints, in patches over the ground
uniform vec3 tint_b : source_color = vec3(1.);
uniform float patches = .16;
varying vec3 wp;
varying vec3 patch_tint;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float id = fract(UV.x + h31(floor(at * 7.3)));
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	float w = UV.y * UV.y;
	p += wind_push(p, w * sway, id, TIME);
	if (parts) {
		vec3 d = p - mds25d_player;
		float k = smoothstep(.75, .05, length(d * vec3(1., .7, 1.))) * w;
		p += vec3(sign(d.x) * .30, -.16, sign(d.z) * .10) * k;
	}
	wp = p;
	patch_tint = mix(tint_a, tint_b, smoothstep(.3, .7, vnoise(vec3(p.x, 0., p.z) * patches) + (id - .5) * .25)) * (.88 + .24 * h31(floor(at * 3.1) + 5.));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.)).xyz;
	NORMAL = normalize(mix(NORMAL * sign(NORMAL.y + .001), vec3(0., 1., 0.), .75));
}
void fragment() {
	float n = fbm(wp * 1.6);
	ALBEDO = COLOR.rgb * patch_tint * mix(.78, 1.22, n);
	ROUGHNESS = 1.;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0., 1., 0., 0.)).xyz, .5));
	EMISSION = COLOR.rgb * patch_tint * glow;
}
void light() {
	float w = smoothstep(-.45, .95, dot(NORMAL, LIGHT));
	float t = pow(clamp(dot(VIEW, -LIGHT) * .5 + .5, 0., 1.), 3.) * through;
	DIFFUSE_LIGHT += (w * .85 + t * (.35 + .65 * UV.y)) * ATTENUATION * LIGHT_COLOR / PI;
}
