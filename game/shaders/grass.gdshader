shader_type spatial;
render_mode cull_disabled, depth_draw_always;
#include "cel.gdshaderinc"
global uniform vec2 gust;
void vertex() {
	vp = VERTEX; wn = vec3(0.0, 1.0, 0.0); vec3 o = MODEL_MATRIX[3].xyz; float t = TIME * 1.6 + o.x * 0.7 + o.z * 0.5;
	float k = VERTEX.y * VERTEX.y * 1.6; vec2 g = gust * (0.6 + 0.4 * sin(t)) + vec2(sin(t * 1.7), cos(t * 1.3)) * 0.08;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; w.xz += floor(g * k * 60.0) / 60.0; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() { vec3 a, e; float r, s; surface(vec4(COLOR.rgb, 1.0), vec2(0.05, 0.0), 0.03, vp, a, r, s, e); ALBEDO = a; ROUGHNESS = 0.95; ALPHA = 1.0; }
