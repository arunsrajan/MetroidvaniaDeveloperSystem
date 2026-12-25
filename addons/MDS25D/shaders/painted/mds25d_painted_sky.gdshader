shader_type sky;
// A painted sky: three bands of colour, a sun or moon with its glow, stars, and clouds that drift with the wind.
#include "mds25d_painted.gdshaderinc"
uniform vec3 high : source_color = vec3(.36, .42, .70);
uniform vec3 mid : source_color = vec3(.93, .62, .58);
uniform vec3 low : source_color = vec3(1., .80, .55);
uniform vec3 sun_dir = vec3(.42, .10, -.90);
uniform vec3 sun_tint : source_color = vec3(1., .86, .60);
uniform float sun_glow = 1.0;
uniform vec3 cloud_dark : source_color = vec3(.80, .52, .62);
uniform vec3 cloud_light : source_color = vec3(1., .88, .70);
uniform float clouds : hint_range(0, 1) = .75;
uniform float stars : hint_range(0, 1) = 0.0;
void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	vec3 c = mix(low, mid, smoothstep(-.02, .16, y));
	c = mix(c, high, smoothstep(.10, .52, y));
	if (stars > 0.) {
		vec3 g = d * 90.;
		float h = h31(floor(g));
		c += stars * smoothstep(.985, 1., h) * smoothstep(.5, .1, length(fract(g) - .5)) * (.6 + .4 * sin(TIME * 2. + h * 900.));
	}
	float s = max(dot(d, normalize(sun_dir)), 0.);
	c += sun_tint * (pow(s, 9.) * .30 + pow(s, 60.) * .28 + smoothstep(.9982, .9988, s) * .8) * sun_glow;
	vec3 q = vec3(d.x / max(abs(d.z), .2) * 5.5 - TIME * .012 * mds25d_wind, y * 15., 1.);
	float cl = fbm(q + fbm(q * 1.7) * 1.2);
	float m = smoothstep(.50, .72, cl) * smoothstep(-.02, .10, y) * smoothstep(.62, .25, y);
	COLOR = mix(c, mix(cloud_dark, cloud_light, smoothstep(.55, .85, cl) * .6 + .4 * pow(s, 4.)), m * clouds);
}
