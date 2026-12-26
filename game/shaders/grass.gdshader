shader_type spatial;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode cull_disabled, depth_draw_always;
#else
render_mode cull_disabled;
#endif
#include "pbr.gdshaderinc"
#include "cover.gdshaderinc"
// Every small plant (scripts/flora.gd). COLOR.a 1: a blade of grass, coloured by the ground it grows from, COLOR.rgb only makes it lighter or darker. UV: which way it is wide.
global uniform vec2 gust; uniform vec3 eye = vec3(0.0); uniform float reach = 60.0; uniform float still = 0.0;
varying flat vec3 tone; varying float tall;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float away = distance(o.xz, eye.xz), t = TIME * 1.6 + o.x * 0.7 + o.z * 0.5; tall = VERTEX.y; vp = VERTEX; wn = vec3(0.0, 1.0, 0.0);
	VERTEX.xz += UV * clamp((away - 9.0) * 0.075, 0.0, 3.0); // far blades are drawn wider and fewer: the same green, and no shimmer
	float k = VERTEX.y * VERTEX.y * 1.6 * (1.0 - still), roll = 0.5 + 0.5 * sin(dot(o.xz, normalize(gust + 0.001)) * 0.22 - TIME * (1.0 + length(gust) * 1.6)); vec2 g = gust * (0.35 + 0.75 * roll * roll + 0.25 * sin(t)) + vec2(sin(t * 1.7), cos(t * 1.3)) * 0.08; // the wind goes over it in waves
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; w.y = mix(o.y - 0.03, w.y, smoothstep(reach, reach * 0.72, away)); w.xz += g * k; w.y -= dot(g, g) * k * 0.3; wp = w; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
	vec3 s = sward(o.xz); float own = h21(o.xz * 13.0); tone = mix(pick(c_grass, 0.10 + s.x * 0.86 + (own - 0.5) * 0.30), c_moss[2], step(0.86, own) * 0.6);
}
void fragment() {
	vec3 c = mix(COLOR.rgb, tone * COLOR.rgb * 2.0, COLOR.a); c *= 0.42 + 0.62 * smoothstep(0.0, 0.20, tall);
	Surf s = surface(vec4(c, 1.0), vec2(26.05, 0.0), 0.03, NORMAL, VERTEX, VIEW_MATRIX, TIME); SHOW(s) lay.y = 0.30 * smoothstep(0.02, 0.2, tall); lay.z = 0.12; SPECULAR *= 0.25;
	// full roughness is the ink pass's sign to leave a surface alone
	ROUGHNESS = 1.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALPHA = 1.0;
#endif
}
