shader_type canvas_item;
// Atmospheric perspective for one parallax layer (MDSDepthLayer): far layers lighter, bluer and
// less contrasty. Put on a Parallax2D; its children use it with Use Parent Material.

uniform vec4 fog_color : source_color = vec4(0.55, 0.70, 0.85, 1.0);
uniform float fog_amount : hint_range(0.0, 1.0) = 0.4;
uniform float desaturate : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 col = mix(c.rgb, vec3(l), desaturate);
	COLOR = vec4(mix(col, fog_color.rgb, fog_amount), c.a);
}
