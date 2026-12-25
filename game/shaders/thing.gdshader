shader_type spatial;
render_mode cull_back;
#include "cel.gdshaderinc"
uniform float cell = 0.01;
void vertex() { vp = VERTEX; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 a, e; float r, s;
	surface(COLOR, UV, cell, vp, a, r, s, e);
	ALBEDO = a; ROUGHNESS = r; SPECULAR = 0.35; METALLIC = 0.0; EMISSION = e; AO = COLOR.a; AO_LIGHT_AFFECT = 0.25;
}
