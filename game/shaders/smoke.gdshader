shader_type spatial;
// Soft smoke: turning puffs that face you, thicken, spread and thin. Lit by the sky and the fire below.
render_mode shadows_disabled, cull_disabled, depth_draw_never, specular_disabled;
uniform float height = 2.6; uniform float width = 0.16; uniform float steam = 0.0; /* 1: white, off hot water */ instance uniform float seed = 0.0; instance uniform float thin = 1.0; global uniform vec2 gust;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying float al; varying float id; varying float glow; varying float fade;
float h(float x) { return fract(sin(x * 57.31) * 43758.5453); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	fade = thin;
	float i = float(INSTANCE_ID) + seed * 131.0, life = mix(2.2, 3.6, h(i)), t = fract(TIME / life + h(i + 9.0)); id = i + floor(TIME / life + h(i + 9.0)) * 3.7;
	vec3 o = vec3((h(id) - 0.5) * width, 0.35 + t * height, (h(id + 4.0) - 0.5) * width); o.xz += gust * t * t * 1.5 + vec2(sin(TIME * 0.9 + id), cos(TIME * 0.7 + id)) * 0.10 * t;
	float s = 0.22 + t * 0.95, a = (h(id + 2.0) - 0.5) * 3.0 + t * (h(id + 5.0) - 0.5) * 2.0; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	vec3 w = (MODEL_MATRIX * vec4(o, 1.0)).xyz + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; NORMAL = vec3(0.0, 1.0, 0.0);
	al = smoothstep(0.0, 0.15, t) * (1.0 - t) * (1.0 - t); glow = (1.0 - t) * (1.0 - t);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float d = dot(p, p), f = n(UV * 3.0 + id) * 0.6 + n(UV * 7.0 - id) * 0.4; float dp = textureLod(depth_tex, SCREEN_UV, 0.0).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 nd = vec3(SCREEN_UV, dp) * 2.0 - 1.0;
#else
	vec3 nd = vec3(SCREEN_UV * 2.0 - 1.0, dp);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(nd, 1.0); float gap = dp <= 0.0 ? 9.0 : -v.z / max(abs(v.w), 1e-5) * sign(v.w) + VERTEX.z;
	ALBEDO = mix(vec3(0.16, 0.15, 0.15), vec3(0.78, 0.80, 0.82), steam); EMISSION = vec3(0.30, 0.10, 0.03) * glow * glow * 0.5 * (1.0 - steam); ALPHA = al * fade * smoothstep(1.0, 0.1, d) * smoothstep(0.25, 0.75, f) * 0.62 * smoothstep(0.0, 0.35, gap); ROUGHNESS = 1.0;
}
