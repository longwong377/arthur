shader_type spatial;
#include "cel.gdshaderinc"
uniform vec3 tint = vec3(1.0);
void vertex() { vp = VERTEX; wn = NORMAL; }
void fragment() {
	vec3 a, e; float r, s; float k = h31(floor(vec3(vp.x, 0.0, vp.z) / 0.5)), k2 = h31(floor(vec3(vp.x, 1.0, vp.z) / 2.0));
	surface(vec4(COLOR.rgb * (0.86 + 0.2 * k + 0.12 * k2), 1.0), vec2(26.03, 0.0), 0.12, vp, a, r, s, e); ALBEDO = a * tint; ROUGHNESS = 0.95;
}
