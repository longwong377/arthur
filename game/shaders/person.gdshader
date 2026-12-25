shader_type spatial;
render_mode cull_back;
#include "cel.gdshaderinc"
uniform vec4 bones[48];
uniform int mask[8];
varying float cell;
vec3 app(int b, vec4 v) { return vec3(dot(bones[b * 3], v), dot(bones[b * 3 + 1], v), dot(bones[b * 3 + 2], v)); }
void vertex() {
	ivec4 c = ivec4(round(CUSTOM0 * 255.0));
	vp = VERTEX;
	float w = float(c.z) / 255.0;
	vec4 v = vec4(VERTEX, 1.0), n = vec4(NORMAL, 0.0);
	VERTEX = mix(app(c.x, v), app(c.y, v), w);
	NORMAL = normalize(mix(app(c.x, n), app(c.y, n), w));
	if (c.w < 255 && (mask[c.w >> 5] >> (c.w & 31) & 1) == 1) VERTEX = vec3(0.0);
	wn = NORMAL;
}
void fragment() {
	vec3 a, e; float r, s;
	surface(COLOR, UV, 0.006, vp, a, r, s, e);
	ALBEDO = a; ROUGHNESS = r; SPECULAR = 0.35; METALLIC = 0.0; EMISSION = e; AO = COLOR.a; AO_LIGHT_AFFECT = 0.25;
}
