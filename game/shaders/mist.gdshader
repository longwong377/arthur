shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color; uniform float amount = 0.4; uniform vec2 slide = vec2(0.05, 0.0); uniform float scale = 0.05;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 wp;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 nd = vec3(SCREEN_UV, d) * 2.0 - 1.0;
#else
	vec3 nd = vec3(SCREEN_UV * 2.0 - 1.0, d);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(nd, 1.0); float gap = -v.z / v.w + VERTEX.z;
	vec2 p = wp.xz * scale + slide * TIME; float f = n(p) * 0.6 + n(p * 2.7 + 4.0) * 0.4;
	ALBEDO = tint; ALPHA = amount * smoothstep(0.34, 0.8, f) * smoothstep(0.0, 1.6, gap) * smoothstep(1.0, 6.0, -VERTEX.z) * smoothstep(150.0, 40.0, -VERTEX.z);
}
