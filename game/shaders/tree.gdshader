shader_type spatial;
render_mode cull_back;
#include "cel.gdshaderinc"
uniform vec3 tint = vec3(1.0);
global uniform vec2 gust;
void vertex() { vp = VERTEX; wn = NORMAL; vec3 o = MODEL_MATRIX[3].xyz; float k = max(VERTEX.y - 1.5, 0.0) * 0.03; VERTEX.xz += (gust * 0.7 + 0.15) * k * sin(TIME * 1.3 + o.x * 0.3 + VERTEX.y * 0.4); }
void fragment() { vec3 a, e; float r, s; surface(COLOR, UV, 0.18, vp, a, r, s, e); ALBEDO = a * tint; ROUGHNESS = 0.95; }
