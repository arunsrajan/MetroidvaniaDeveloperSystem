shader_type spatial;
// MDS 2.5D falling water (MDS25DWater): streaks pour down at the fall's speed, white water breaks
// at the lip and where it lands, the edges thin out, and what is behind shows through, bent.
// UV is (metres across from the left edge, metres down from the lip); UV2.x is the sheet's width.
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec4 water_color : source_color = vec4(0.42, 0.70, 0.85, 0.72);
uniform vec4 foam_color : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float flow_speed = 8.0;
uniform float refraction = 0.6;
uniform float height = 6.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float width = max(UV2.x, 0.01);
	float across = UV.x;
	float down = UV.y;
	float t = TIME * flow_speed;
	// Long streaks pulled down, faster lower as the water speeds up.
	float pull = down - t * (0.6 + 0.4 * clamp(down / height, 0.0, 1.0));
	float s = noise(vec2(across * 7.0, pull * 0.45)) * 0.6 + noise(vec2(across * 19.0, pull * 1.1)) * 0.4;
	float streak = smoothstep(0.35, 0.85, s);
	float lip = 1.0 - smoothstep(0.0, 0.5, down);
	float land = smoothstep(height - 1.2, height, down);
	float churn = noise(vec2(across * 5.0, down * 3.0 - t * 0.8));
	float foam = clamp(lip * 0.7 + land * (0.6 + churn * 0.6) + streak * 0.35, 0.0, 1.0);
	float edge = smoothstep(0.0, min(0.25, width * 0.3), across) * smoothstep(0.0, min(0.25, width * 0.3), width - across);
	edge *= 0.75 + 0.25 * noise(vec2(across * 3.0, pull * 0.3));
	float a = clamp(water_color.a * (0.65 + streak * 0.5) + foam * 0.5, 0.0, 1.0) * edge;
	vec3 col = mix(water_color.rgb, foam_color.rgb, foam);
	vec2 bend = vec2(sin(down * 6.0 - t * 1.5) * 0.004, 0.0) * refraction;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + bend, 0.0).rgb;
	ALBEDO = col * a;
	EMISSION = behind * (1.0 - a) + glow_color.rgb * glow_color.a * (0.6 + streak * 0.6) * edge + foam_color.rgb * foam * edge * 0.25;
	ALPHA = edge;
	ROUGHNESS = 0.15;
	SPECULAR = 0.5;
}
