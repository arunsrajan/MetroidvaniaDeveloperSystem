shader_type canvas_item;
// A themed map goes out softly at its edges instead of being cut (MDSMenuMap).

uniform vec2 area = vec2(1000.0, 500.0);
uniform float edge = 26.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 e = min(at, area - at);
	COLOR.a *= smoothstep(0.0, max(edge, 0.001), min(e.x, e.y));
}
