shader_type spatial;
// Stepped black outlines drawn from depth. Works in both renderers.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D surf_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
#endif
uniform float strength = 1.0;
uniform float cells = 300.0;
uniform float reach = 60.0;
uniform vec3 ink : source_color = vec3(0.035, 0.028, 0.03);
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
float iw(vec2 uv, mat4 ip) {
	float d = textureLod(depth_tex, uv, 0.0).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 n = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 n = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = ip * vec4(n, 1.0);
	return max(1e-5, v.w / -v.z);
}
void fragment() {
	float px = max(2.0, floor(VIEWPORT_SIZE.y / cells + 0.5));
	vec2 c = (floor(FRAGCOORD.xy / px) * px + floor(px * 0.5) + 0.5) / VIEWPORT_SIZE /* the middle of a pixel, never the seam between two: on a seam rounding picks either, and flat ground grew black lines */, o = px / VIEWPORT_SIZE;
	mat4 ip = INV_PROJECTION_MATRIX;
	float m = iw(c, ip);
	float a = iw(c + vec2(o.x, 0.0), ip), b = iw(c - vec2(o.x, 0.0), ip), d = iw(c + vec2(0.0, o.y), ip), e = iw(c - vec2(0.0, o.y), ip);
	float z = 1.0 / m;
	// one over depth is flat across any plane, so what is left is an edge
	float h = (2.0 * m - a - b) / m, v = (2.0 * m - d - e) / m;
	float t = 0.009 + 0.052 / max(z, 0.5); // about five centimetres of step, whatever the distance
	float sil = max(smoothstep(t, t * 1.6, h), smoothstep(t, t * 1.6, v));
	float fade = smoothstep(reach, reach * 0.12, z);
	float keep = 1.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	{ vec2 at = c; float nearest = m; if (a > nearest) { nearest = a; at = c + vec2(o.x, 0.0); } if (b > nearest) { nearest = b; at = c - vec2(o.x, 0.0); } if (d > nearest) { nearest = d; at = c + vec2(0.0, o.y); } if (e > nearest) { nearest = e; at = c - vec2(0.0, o.y); } keep = 1.0 - step(0.985, textureLod(surf_tex, at, 0.0).a); } // whatever stands in front owns the line: a wall in the grass keeps its edge, a blade of grass or the brow of a hill has none
#endif
	ALBEDO = ink;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	keep = mix(0.72, 0.34, smoothstep(2.5, 9.0, z)); // no way to spare small ground detail here, so distant ink is only a wash
#endif
	ALPHA = clamp(sil, 0.0, 1.0) * fade * strength * keep;
}
