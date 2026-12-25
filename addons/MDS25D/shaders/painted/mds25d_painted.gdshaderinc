// MDS 2.5D's painted look, shared by its shaders: painted noise and the wind ([MDS25DWind]).
global uniform float mds25d_wind;   // 0 the air is still ... 1 the wind blows
global uniform vec3 mds25d_player;  // where the player is (metres), for grass that parts round them
float h31(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vnoise(vec3 p) {
	vec3 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return vnoise(p) * .55 + vnoise(p * 2.03 + 7.1) * .28 + vnoise(p * 4.1 + 3.7) * .17; }
// How far the wind moves something at p with sway weight w (gusts travel from left to right).
vec3 wind_push(vec3 p, float w, float id, float t) {
	float gust = .45 + .85 * smoothstep(.25, .85, vnoise(vec3(p.x * .11 - t * .95, p.z * .10, t * .10)));
	float s = sin(t * (2.1 + id * 1.3) + p.x * .8 + id * 6.28) * .22 + sin(t * 5.3 + id * 17. + p.x * 2.1) * .06;
	float still = sin(t * .7 + id * 6.28) * .05;
	float a = mix(still, gust * (.55 + s), mds25d_wind);
	return vec3(a, -abs(a) * .35, a * .22) * w;
}
