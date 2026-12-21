// MDS 2.5D: a background layer behind a room (MDS25DBackground): a silhouette ribbon (hills,
// trees, kelp, crystals) that sways, glows and fades into the haze, or a light shaft. Unshaded:
// a background is lit by its own colours. anim_time is set by script, so the view's speed and
// pause hold it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;

uniform vec4 color : source_color = vec4(0.2, 0.3, 0.25, 1.0);
uniform vec4 glow_color : source_color = vec4(0.0);
uniform float anim_time = 0.0;
// Sway: metres at the top of the layer, how fast, how wide the waves are.
uniform float sway = 0.0;
uniform float sway_speed = 1.0;
uniform float sway_scale = 0.4;
// 0: a solid silhouette; 1: a light shaft (bright at the top, fading out, flickering).
uniform float shaft = 0.0;
uniform float pulse = 0.0;
uniform float height = 1.0;

varying float v_up;
varying float v_x;

void vertex() {
	v_up = clamp(VERTEX.y / max(height, 0.001), 0.0, 1.0);
	v_x = VERTEX.x;
	float w = sin(anim_time * sway_speed + VERTEX.x * sway_scale) * 0.7 + sin(anim_time * sway_speed * 1.7 + VERTEX.x * sway_scale * 2.3) * 0.3;
	VERTEX.x += w * sway * v_up * v_up;
}

void fragment() {
	if (shaft > 0.5) {
		float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
		float f = smoothstep(0.0, 0.6, edge) * pow(1.0 - UV.y, 1.5) * (0.65 + 0.35 * sin(anim_time * 0.7 + v_x * 0.3));
		ALBEDO = color.rgb;
		ALPHA = color.a * f;
	} else {
		float p = 1.0 + pulse * (0.5 + 0.5 * sin(anim_time * 2.0 + v_x * 1.3));
		ALBEDO = color.rgb + glow_color.rgb * glow_color.a * v_up * p;
		ALPHA = color.a;
	}
}
