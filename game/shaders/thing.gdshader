shader_type spatial;
render_mode cull_back;
#include "pbr.gdshaderinc"
#include "cover.gdshaderinc"
uniform float cell = 0.01; uniform float made = 0.0; uniform float wetness = 0.3; // made: the ground of a place is the ground of its country
void vertex() { vp = VERTEX; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 col = COLOR; vec2 uv = UV; float mat = floor(UV.x + 0.02);
	if (made > 0.5 && abs(mat - 25.5) < 1.0 && UV.x - mat < 0.5 && abs(vp.y) < 0.24 && UV.y < 0.12) { float foot = max(length(dFdx(wp.xz)), length(dFdy(wp.xz))) * 0.8; vec4 g = cover(wp.xz, mat < 25.5 ? 1.0 : 0.0, wetness * 0.6, foot, smoothstep(14.0, 46.0, -VERTEX.z)); col.rgb = g.rgb * (wn.y > 0.5 ? 1.0 : 0.72); uv.x = (g.a > 0.5 ? 25.0 : 26.0) + 0.02; }
	Surf s = surface(col, uv, cell, NORMAL, VERTEX, VIEW_MATRIX, TIME); SHOW(s) }
