shader_type spatial;
render_mode cull_back;
#include "pbr.gdshaderinc"
uniform vec3 tint = vec3(1.0);
global uniform vec2 gust; uniform vec3 eye = vec3(0.0); uniform float from_ = 0.0; uniform float to_ = 0.0; // each tree is drawn by one fineness only, the one for its distance
void vertex() { vp = VERTEX; vec3 o = MODEL_MATRIX[3].xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float k = max(VERTEX.y - 1.5, 0.0) * 0.03; VERTEX.xz += (gust * 0.7 + 0.15) * k * sin(TIME * 1.3 + o.x * 0.3 + VERTEX.y * 0.4); if (to_ > 0.0) { float d = distance(o.xz, eye.xz); if (d < from_ || d >= to_) VERTEX = vec3(0.0); } }
void fragment() { Surf s = surface(COLOR, UV, 0.18, NORMAL, VERTEX, VIEW_MATRIX, TIME); s.alb *= tint; SHOW(s) }
