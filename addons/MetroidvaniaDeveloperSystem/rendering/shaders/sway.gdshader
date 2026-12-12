// Sways in the Look's wind and bends away from the player (MDSWind): the top of the texture
// (UV.y = 0) moves, the bottom (UV.y = 1) stays put. For sprites, Polygon2Ds with UVs, trees.
shader_type canvas_item;

global uniform vec4 mds_wind;   // direction xy, strength, gust
global uniform vec4 mds_player; // world position xy, velocity xy

/// How far the top sways at full wind (px).
uniform float sway_amount = 6.0;
/// How fast it sways.
uniform float speed = 1.0;
/// How near the player must be to bend it (px).
uniform float push_radius = 40.0;
/// How far the player bends it (px).
uniform float push_amount = 10.0;

void vertex() {
	float w = 1.0 - clamp(UV.y, 0.0, 1.0);
	vec2 wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float t = TIME * speed;
	float gust = 1.0 + mds_wind.w * sin(t * 0.7 + wp.x * 0.004) * sin(t * 1.9 + wp.x * 0.011);
	float wave = 0.4 + 0.6 * (0.5 + 0.5 * sin(t * 2.1 + wp.x * 0.05 + wp.y * 0.02));
	vec2 off = mds_wind.xy * mds_wind.z * sway_amount * wave * max(gust, 0.0) * w;
	vec2 d = wp - mds_player.xy;
	float near = 1.0 - smoothstep(0.0, push_radius, length(d));
	float moving = clamp(length(mds_player.zw) / 200.0, 0.3, 1.0);
	off.x += sign(d.x) * near * moving * push_amount * w;
	VERTEX += off;
}
