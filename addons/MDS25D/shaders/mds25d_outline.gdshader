// MDS 2.5D's outline (MDS25DArtStyle): the mesh again, grown along its normals and seen from
// inside, so a line of one color shows around its edge.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.05, 0.04, 0.06, 1.0);
// How thick the line is (m).
uniform float width = 0.02;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
