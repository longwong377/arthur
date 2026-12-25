shader_type spatial;
render_mode cull_disabled;
#include "pbr.gdshaderinc"
global uniform vec2 gust;
// A lamp in a wreath: the fort's own badge, drawn on a coarse grid like everything else.
float box(vec2 p, vec2 c, vec2 h) { vec2 d = abs(p - c) - h; return step(max(d.x, d.y), 0.0); }
void vertex() { vp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float k = (1.0 - VERTEX.y) * 0.5; float t = TIME * 2.2 + MODEL_MATRIX[3].x; VERTEX.z += (sin(t + VERTEX.y * 3.0) * 0.07 + 0.05 + sin(t * 1.7 + VERTEX.x * 4.0) * 0.03) * k * (0.4 + length(gust) * 1.6); wn = NORMAL; }
void fragment() {
	vec2 g = floor(vec2(UV.x * 40.0, UV.y * 80.0)); vec2 p = (g + 0.5) / vec2(40.0, 80.0); vec2 q = vec2((p.x - 0.5) * 1.0, (p.y - 0.45) * 2.0);
	float edge = floor((p.x + h31(vec3(g.x, 1.0, 2.0)) * 0.06) * 9.0); float hem = 0.93 - 0.05 * h31(vec3(edge, 3.0, 1.0)); if (p.y > hem || (p.y > hem - 0.10 && abs(p.x - 0.5) < 0.05 * h31(vec3(g.x, 4.0, 1.0)))) discard;
	vec3 c = vec3(0.50, 0.075, 0.065) * (0.86 + 0.25 * h31(vec3(floor(g / 2.0), 1.0))); c *= 0.80 + 0.25 * sin(p.x * 18.0 + p.y * 3.0);
	vec3 gold = vec3(0.80, 0.60, 0.24); float r = length(q); float wre = step(abs(r - 0.33), 0.035) * step(0.35, fract(atan(q.x, q.y) * 3.0)) * step(-0.29, q.y);
	float lamp = max(box(q, vec2(0.0, 0.10), vec2(0.13, 0.05)), max(box(q, vec2(0.15, 0.07), vec2(0.04, 0.03)), box(q, vec2(0.0, 0.17), vec2(0.06, 0.03)))); float fl = max(box(q, vec2(0.17, -0.02), vec2(0.025, 0.045)), box(q, vec2(0.17, -0.08), vec2(0.012, 0.03)));
	float bord = max(step(p.x, 0.05), step(0.95, p.x)); float m = max(max(wre, lamp), max(fl, bord)); c = mix(c, gold, m);
	Surf s = surface(vec4(c, 1.0), vec2(10.05, 0.0), 0.02, FRONT_FACING ? NORMAL : -NORMAL, VERTEX, VIEW_MATRIX, TIME); if (m > 0.5) { s.metal = 0.75; s.rough = 0.42; s.alb = lin(vec3(0.86, 0.66, 0.30)); } SHOW(s)
}
