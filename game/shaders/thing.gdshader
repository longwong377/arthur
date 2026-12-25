shader_type spatial;
render_mode cull_back;
#include "pbr.gdshaderinc"
uniform float cell = 0.01;
void vertex() { vp = VERTEX; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { Surf s = surface(COLOR, UV, cell, NORMAL, VERTEX, VIEW_MATRIX, TIME); SHOW(s) }
