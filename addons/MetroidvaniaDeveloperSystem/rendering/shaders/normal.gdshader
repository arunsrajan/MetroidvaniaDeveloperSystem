// MDSNormalMap: which way the object's surface faces, for the light pass's normal mapping.
// rgb = the facing in screen space (x right, y down, z toward the viewer) * 0.5 + 0.5.
// From a painted normal map (OpenGL style, green up, painted like the sheet), else made from the
// art: its outline rounded off (bevel) and its brightness as small bumps (detail).
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D normal_map;
uniform bool has_map = false;
uniform bool generate = true;
uniform float strength = 2.0;
uniform float detail = 0.3;
uniform int bevel = 4; // how far in from the outline it rounds off, in sheet pixels
uniform vec4 basis = vec4(1.0, 0.0, 0.0, 1.0); // screen direction of the sheet's x (xy) and y (zw)
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);

// The art's height at uv, from its colour c there (TEXTURE is read in fragment(): the headless
// shader compiler can't take it as an argument).
float height_of(vec4 c, vec2 uv) {
	if (uv.x < frame_uv.x || uv.y < frame_uv.y || uv.x > frame_uv.z || uv.y > frame_uv.w) return 0.0;
	return c.a * mix(1.0, dot(c.rgb, vec3(0.299, 0.587, 0.114)), detail);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) discard;
	vec3 n = vec3(0.0, 0.0, 1.0);
	if (has_map) {
		vec3 m = texture(normal_map, UV).rgb * 2.0 - 1.0;
		n = normalize(vec3(m.x, -m.y, max(m.z, 0.0)));
	} else if (generate) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float gx = 0.0;
		float gy = 0.0;
		// The slope of the art's height blurred over the bevel: rounded near the outline, flat
		// deeper in. Diagonals too, so corners round off evenly.
		float total = 0.0;
		for (int r = 1; r <= bevel; r++) {
			float w = float(bevel + 1 - r);
			vec2 ox = vec2(px.x * float(r), 0.0);
			vec2 oy = vec2(0.0, px.y * float(r));
			vec2 od = px * float(r) * 0.7071;
			float dd1 = height_of(texture(TEXTURE, UV + od), UV + od) - height_of(texture(TEXTURE, UV - od), UV - od);
			float dd2 = height_of(texture(TEXTURE, UV + vec2(od.x, -od.y)), UV + vec2(od.x, -od.y)) - height_of(texture(TEXTURE, UV - vec2(od.x, -od.y)), UV - vec2(od.x, -od.y));
			gx += (height_of(texture(TEXTURE, UV + ox), UV + ox) - height_of(texture(TEXTURE, UV - ox), UV - ox) + (dd1 + dd2) * 0.7071) * w;
			gy += (height_of(texture(TEXTURE, UV + oy), UV + oy) - height_of(texture(TEXTURE, UV - oy), UV - oy) + (dd1 - dd2) * 0.7071) * w;
			total += w * float(r) * 2.0;
		}
		n = normalize(vec3(-gx / total * strength * float(bevel), -gy / total * strength * float(bevel), 1.0));
	}
	vec2 s = basis.xy * n.x + basis.zw * n.y;
	n = normalize(vec3(s, n.z));
	COLOR = vec4(n * 0.5 + 0.5, 1.0);
}
