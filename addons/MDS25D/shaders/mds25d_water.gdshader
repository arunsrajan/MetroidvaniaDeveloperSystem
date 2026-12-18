shader_type spatial;
// MDS 2.5D still water (MDS25DWater): the surface waves and shines, the body darkens with depth,
// the floor shows through it bent by the waves, and a pale line of foam rings the surface where it
// meets stone. COLOR.r is 1 on the surface and 0 on the body; UV is (x, metres below the surface)
// on the body and (x, z) on the surface, in metres.
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.25, 0.62, 0.72, 0.45);
uniform vec4 deep_color : source_color = vec4(0.04, 0.16, 0.30, 0.85);
uniform vec4 surface_color : source_color = vec4(0.85, 0.97, 1.0, 0.9);
uniform vec4 caustic_color : source_color = vec4(0.75, 0.95, 1.0, 1.0);
uniform float wave_height = 0.06;
uniform float wave_speed = 1.0;
uniform float refraction = 0.5;
uniform float caustics = 0.6;
uniform float deep_metres = 2.5;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying float surface;
varying vec3 world;

float waves(vec2 p, float t) {
	return sin(p.x * 1.7 + t * 1.3) * 0.5 + sin(p.y * 2.3 - t * 1.1 + p.x * 0.6) * 0.3
		+ sin((p.x + p.y) * 4.1 + t * 2.2) * 0.2;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// Bright threads where ripples focus the light.
float caustic(vec2 p, float t) {
	float a = noise(p * 1.6 + vec2(t * 0.35, -t * 0.2));
	float b = noise(p * 2.3 - vec2(t * 0.25, t * 0.3) + 7.0);
	return pow(max(1.0 - abs(a - b) * 2.2, 0.0), 6.0);
}

void vertex() {
	surface = COLOR.r;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	if (surface > 0.5) {
		VERTEX.y += waves(w.xz, t) * wave_height;
		float e = 0.05;
		float dx = (waves(w.xz + vec2(e, 0.0), t) - waves(w.xz - vec2(e, 0.0), t)) / (2.0 * e);
		float dz = (waves(w.xz + vec2(0.0, e), t) - waves(w.xz - vec2(0.0, e), t)) / (2.0 * e);
		NORMAL = normalize(vec3(-dx * wave_height, 1.0, -dz * wave_height));
	}
	world = w;
}

void fragment() {
	float t = TIME * wave_speed;
	vec4 col;
	if (surface > 0.5) {
		// The surface: deep where the stone below is far, with a foam line where it meets stone.
		float scene_depth = texture(depth_tex, SCREEN_UV).r;
		vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene_depth, 1.0);
		vec4 v = INV_PROJECTION_MATRIX * ndc;
		v.xyz /= v.w;
		float thick = clamp(VERTEX.z - v.z, 0.0, 50.0);
		float d = clamp(thick / deep_metres, 0.0, 1.0);
		col = mix(shallow_color, deep_color, d);
		float foam = (1.0 - smoothstep(0.0, 0.25, thick)) * 0.8;
		foam += smoothstep(0.62, 0.95, noise(world.xz * 3.0 + vec2(t * 0.4, 0.0))) * 0.25;
		col.rgb = mix(col.rgb, surface_color.rgb, clamp(foam, 0.0, 1.0) * surface_color.a);
		col.a = max(col.a, foam);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		col.rgb += surface_color.rgb * fres * 0.35;
		col.a = mix(col.a, 1.0, fres * 0.5);
		ROUGHNESS = 0.04;
	} else {
		// The body, seen through its front: darker deeper, light threads near the top.
		float below = max(UV.y, 0.0);
		col = mix(shallow_color, deep_color, clamp(below / deep_metres, 0.0, 1.0));
		float c = caustic(vec2(world.x, below * 1.4 + world.z), t) * caustics * (1.0 - clamp(below / (deep_metres * 1.5), 0.0, 1.0));
		col.rgb += caustic_color.rgb * c * 0.5;
		float edge = 1.0 - smoothstep(0.0, 0.06, below);
		col.rgb = mix(col.rgb, surface_color.rgb, edge * 0.7 * surface_color.a);
		ROUGHNESS = 0.2;
	}
	// What is behind, bent by the waves.
	vec2 bend = (NORMAL.xz) * refraction * 0.03 + vec2(sin(world.x * 3.0 + t * 2.0), cos(world.y * 3.0 + t * 1.7)) * refraction * 0.004;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + bend, 0.0).rgb;
	ALBEDO = col.rgb * col.a;
	EMISSION = behind * (1.0 - col.a) * 0.9;
	ALPHA = 1.0;
	SPECULAR = 0.6;
	METALLIC = 0.0;
}
