shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// Painted fur and cloth: vertex colours, soft light, and a bright soft edge so a character always
// reads against the world. MDS 2.5D sets the two instance values: mds25d_flash as it is hurt, and
// mds25d_hush while it is held in glass ([MDS25DHushed]).
uniform float rim = 1.0;
uniform vec3 rim_color : source_color = vec3(1., .82, .60);
uniform float fill = .16;
uniform float fuzz = .35;
uniform float glow = 0.0;
uniform float rich = .72;
instance uniform float mds25d_flash : hint_range(0, 1) = 0.0;
instance uniform float mds25d_hush : hint_range(0, 1) = 0.0;
varying vec3 lp;
float h31(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vn(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { lp = VERTEX; }
void fragment() {
	float n = vn(lp * vec3(70., 26., 70.)) * .6 + vn(lp * vec3(150., 60., 150.)) * .4;
	vec3 b = COLOR.rgb;
	float g = dot(b, vec3(.3, .5, .2));
	b = max(mix(vec3(g), b, 1. + .35 * rich), 0.) * mix(1., .72, rich);
	vec3 grey = mix(vec3(.10, .11, .17), vec3(.42, .45, .58), smoothstep(.02, .45, g)); // dusk-glass
	b = mix(b, grey, mds25d_hush * .86);
	vec3 c = b * mix(1. - fuzz * .45, 1. + fuzz * .45, n);
	ALBEDO = c;
	ROUGHNESS = 1.;
	vec3 N = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = N;
	float f = pow(1. - clamp(dot(N, VIEW), 0., 1.), 2.6);
	vec3 edge = mix(rim_color, vec3(.62, .74, 1.), mds25d_hush);
	EMISSION = c * fill + f * rim * edge * (.10 + .55 * c) * (.55 + .45 * (VIEW_MATRIX * vec4(0., 1., 0., 0.)).y * N.y) + c * glow * (1. - mds25d_hush);
	EMISSION = mix(EMISSION, vec3(1.6, 1.5, 1.35), mds25d_flash);
}
void light() { DIFFUSE_LIGHT += smoothstep(-.30, .85, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI; }
