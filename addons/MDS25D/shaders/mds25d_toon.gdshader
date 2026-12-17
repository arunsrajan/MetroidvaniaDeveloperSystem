// MDS 2.5D's toon look (MDS25DArtStyle): light in a few flat bands, a soft rim, the colors of the
// material it replaces (color, texture, vertex colors, emission).
shader_type spatial;
render_mode cull_disabled;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D texture_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
// Projected from the side, front and top in world space (the built rooms' textures).
uniform bool use_triplanar = false;
uniform float triplanar_scale = 0.25;
uniform bool use_vertex_color = false;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
// How many bands of light, and how dark the darkest is (0: black, 1: no shading).
uniform float bands : hint_range(1.0, 8.0, 1.0) = 3.0;
uniform float shade : hint_range(0.0, 1.0, 0.01) = 0.35;
// A light edge where the surface turns away from the camera.
uniform float rim : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float roughness_value : hint_range(0.0, 1.0, 0.01) = 0.9;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 triplanar(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec4 x = texture(texture_albedo, p.zy * triplanar_scale);
	vec4 y = texture(texture_albedo, p.xz * triplanar_scale);
	vec4 z = texture(texture_albedo, p.xy * triplanar_scale);
	return x * w.x + y * w.y + z * w.z;
}

void fragment() {
	vec4 c = albedo;
	if (use_texture) {
		c *= use_triplanar ? triplanar(world_pos, world_normal) : texture(texture_albedo, UV);
	}
	if (use_vertex_color) {
		c *= COLOR;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.0;
	EMISSION = emission.rgb * emission_energy;
	float r = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION += c.rgb * smoothstep(0.55, 0.9, r) * rim * 0.6;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float b = floor(ndl * bands + 0.35) / bands;
	// The shade floor fades out with the light's reach, so a lamp's edge isn't a hard disc.
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(shade * 0.5, 1.0, b) * smoothstep(0.0, 0.3, ATTENUATION);
}
