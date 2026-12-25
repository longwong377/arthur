shader_type spatial;
// Chalk strokes: broken like chalk on rough wood, soft in the air, never outlined.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 at;
varying vec4 tint;
float h(vec3 p) { p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; tint = COLOR; }
void fragment() {
	float g = h(floor(at * 110.0)), s = h(floor(at * 34.0) + 7.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * smoothstep(.10, .55, g * .6 + s * .55);
}
