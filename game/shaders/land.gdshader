shader_type spatial;
#include "pbr.gdshaderinc"
uniform vec3 tint = vec3(1.0);
void vertex() { vp = VERTEX; wn = NORMAL; wp = VERTEX; }
void fragment() { float k = h31(floor(vec3(vp.x, 0.0, vp.z) / 0.5)), k2 = n21(vp.xz * 0.35); Surf s = surface(vec4(COLOR.rgb * (0.82 + 0.12 * k + 0.26 * k2), 1.0), vec2(26.03, 0.0), 0.12, NORMAL, VERTEX, VIEW_MATRIX, TIME); s.alb *= tint; SHOW(s) }
