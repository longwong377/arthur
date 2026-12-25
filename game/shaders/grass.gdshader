shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode cull_disabled, depth_draw_always;
#else
render_mode cull_disabled;
#endif
#include "pbr.gdshaderinc"
global uniform vec2 gust;
void vertex() {
	vp = VERTEX; wn = vec3(0.0, 1.0, 0.0); vec3 o = MODEL_MATRIX[3].xyz; float t = TIME * 1.6 + o.x * 0.7 + o.z * 0.5;
	float k = VERTEX.y * VERTEX.y * 1.6; vec2 g = gust * (0.6 + 0.4 * sin(t)) + vec2(sin(t * 1.7), cos(t * 1.3)) * 0.08;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; w.xz += g * k; wp = w; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.8));
}
void fragment() {
	Surf s = surface(vec4(COLOR.rgb, smoothstep(-0.02, 0.16, vp.y)), vec2(26.05, 0.0), 0.03, NORMAL, VERTEX, VIEW_MATRIX, TIME); SHOW(s) lay.y = 0.7;
	// full roughness is the ink pass's sign to leave a surface alone
	ROUGHNESS = 1.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0;
#endif
}
