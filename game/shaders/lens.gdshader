shader_type canvas_item;
// The last glass: a touch of sharpening after temporal smoothing, falling light at the corners, fine grain.
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float sharp = 0.35; uniform float dark = 0.30; uniform float grain = 0.022; uniform float fringe = 0.0;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 u = SCREEN_UV, o = SCREEN_PIXEL_SIZE, d = u - 0.5; vec3 c = texture(scr, u).rgb;
	if (fringe > 0.0) { c.r = texture(scr, u - d * dot(d, d) * fringe).r; c.b = texture(scr, u + d * dot(d, d) * fringe).b; }
	if (sharp > 0.0) { vec3 a = texture(scr, u + vec2(0.0, o.y)).rgb, b = texture(scr, u - vec2(0.0, o.y)).rgb, e = texture(scr, u + vec2(o.x, 0.0)).rgb, f = texture(scr, u - vec2(o.x, 0.0)).rgb; vec3 lo = min(c, min(min(a, b), min(e, f))), hi = max(c, max(max(a, b), max(e, f))); vec3 k = sqrt(clamp(min(lo, 1.0 - hi) / max(hi, 1e-3), 0.0, 1.0)) * (-0.2 * sharp); c = clamp((c + (a + b + e + f) * k) / (1.0 + 4.0 * k), 0.0, 1.0); }
	c *= 1.0 - dark * smoothstep(0.12, 0.62, dot(d, d) * 1.5); float g = h(floor(FRAGCOORD.xy) + fract(TIME * 7.13) * 911.0) + h(floor(FRAGCOORD.xy) + fract(TIME * 3.71) * 577.0) - 1.0; c += g * grain * (1.0 - 0.6 * dot(c, vec3(0.333)));
	COLOR = vec4(c, 1.0);
}
