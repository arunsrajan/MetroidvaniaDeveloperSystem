shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A wall of wind ([MDS25DWindRun]): torn sheets of air rushing up a card, solid at its back (UV.x 0)
// and ragged at its front (UV.x 1).
#include "mds25d_painted.gdshaderinc"
uniform vec4 body : source_color = vec4(.93, .90, .84, .85);
uniform vec3 crest : source_color = vec3(1., .98, .92);
uniform float speed = 1.0;
uniform float shown : hint_range(0, 1) = 1.0;
void fragment() {
	float t = TIME * speed;
	vec2 p = vec2(UV.x * 3.2, UV.y * 5.);
	float a = fbm(vec3(p.x * 1.1 - t * 1.6, p.y * .5 + t * .7, t * .25));
	float b = fbm(vec3(p.x * 3.7 - t * 3.4 + a * 2., p.y * 1.3 + t * 1.6, 3.));
	float front = smoothstep(1.02, .45, UV.x + (a - .5) * .75 + (b - .5) * .25);
	float strands = smoothstep(.42, .75, b);
	ALBEDO = mix(body.rgb * (.72 + .5 * a), crest, strands * .75);
	ALPHA = clamp(front * (body.a * .65 + strands * .5), 0., 1.) * shown * smoothstep(0., .12, UV.x) * smoothstep(0., .04, UV.y) * smoothstep(1., .96, UV.y);
}
