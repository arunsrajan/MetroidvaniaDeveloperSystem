shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Painted distance (hills, skyline): colours as made with a little brushwork. The atmosphere's haze
// ([MDS25DAtmosphere]) tints it, so one skyline suits every hour.
#include "mds25d_painted.gdshaderinc"
global uniform vec4 mds25d_haze; // the air's colour, and how much of it lies on the distance
uniform float bright = 1.0;
varying vec3 wp;
void vertex() { wp = VERTEX; } // its own, so the strokes stay on it when it goes along with the camera
void fragment() {
	float n = fbm(wp * vec3(.10, .22, .1));
	ALBEDO = mix(COLOR.rgb * bright, mds25d_haze.rgb, mds25d_haze.a) * mix(.88, 1.10, n);
}
