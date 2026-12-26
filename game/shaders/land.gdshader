shader_type spatial;
// The country beyond the made ground, to the horizon: sward, moss, heather, earth, standing water, roads, and small ploughed plots where people farm
// (cover.gdshaderinc has the ground itself). COLOR: two slow noises, the height, how wet; UV.y: how thick the wood stands far off.
#include "pbr.gdshaderinc"
#include "cover.gdshaderinc"
uniform float wetness = 0.3; uniform float fields = 0.0; uniform vec4 inner; uniform sampler2D ways : filter_linear, repeat_disable; uniform vec4 whole; uniform vec3 eye = vec3(0.0); uniform vec3 c_wood = vec3(0.16, 0.24, 0.10);
void vertex() { vp = VERTEX; wn = NORMAL; wp = VERTEX; }
void fragment() {
	vec2 w = vp.xz, f = floor(w / 0.05) * 0.05; float foot = max(length(dFdx(vp.xz)), length(dFdy(vp.xz))) * 0.8, mid = smoothstep(0.35, 0.08, foot), away = distance(vp, eye), far_ = smoothstep(14.0, 46.0, away);
	float d = max(abs(vp.x) - inner.x, max(vp.z - inner.z, inner.y - vp.z)); vec3 tilt = vec3(0.0); float steep = smoothstep(0.90, 0.78, wn.y + (n21(w * 0.6) - 0.5) * 0.10), high = COLOR.b, damp = max(wetness * 0.6, COLOR.a);
	float thin = smoothstep(0.64, 0.80, n2w(w * 0.11 + seed) * 0.7 + n21(w * 0.7) * 0.3) * 0.55 + steep * 0.7 + high * 0.25, water = 0.0; // where the ground shows through
	vec3 way = texture(ways, (vp.xz - whole.xy) / whole.z).rgb; float n = n2w(w * 0.55), worn = way.g, paved = step(0.5, way.b), side = abs(way.r) + (n - 0.5) * 0.7; float rut = smoothstep(mix(1.6, 2.1, paved), mix(0.6, 1.1, paved), side); rut *= paved > 0.5 ? 1.0 : 1.0 - 0.75 * smoothstep(0.34, 0.12, abs(way.r)); // grass keeps the crown of a cart track
	float bare = max(max(thin, rut), worn * (0.62 + 0.6 * n)); vec4 g = cover(w, bare, damp, foot, far_); vec3 c = g.rgb; float gl = 0.02, mat = g.a > 0.5 ? 25.0 : 26.0;
	c = mix(c, c_stone * (0.55 + 0.6 * n21(f * vec2(1.3, 3.0)) + 0.15 * n21(f * 9.0)), steep * step(0.55, n2w(f * vec2(0.5, 0.9) + 77.0) + steep * 0.18)); // rock where it is too steep to hold earth
	if (fields > 0.0 && d > 7.0) { // cord rig: narrow ridges by the spade, in small plots with a bank round each
		float a = 0.31 + seed; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * w / vec2(44.0, 31.0); q.x += floor(q.y) * 0.37; vec2 k = floor(q), r2 = fract(q); float t = h21(k + seed), edge = min(min(r2.x, 1.0 - r2.x) * 44.0, min(r2.y, 1.0 - r2.y) * 31.0) + (n - 0.5) * 1.6, fine = n21(f * 6.0);
		if (t < 0.62 && COLOR.r > 0.36 && rut < 0.1 && worn < 0.1) { bool turned = h21(k + 5.0) < 0.5; float turn = turned ? r2.x * 44.0 : r2.y * 31.0, r = turn / 1.35 + (n21(f * 0.6) - 0.5) * 0.5, wave = cos(r * 6.2832), show = smoothstep(0.7, 0.2, foot);
			Soil so = soil(w, foot, n); vec3 crop = t < 0.22 ? vec3(0.66, 0.54, 0.27) * (0.72 + 0.5 * fine) : t < 0.38 ? c_moss[int(fine * 4.9)] : t < 0.5 ? so.c : mix(vec3(0.30, 0.40, 0.14), vec3(0.48, 0.54, 0.22), fine);
			c = mix(mix(crop, so.c * 0.75, 0.45), mix(so.c * 0.62, crop, smoothstep(-0.35, 0.25, wave + (fine - 0.5) * 0.9 + (h21(floor(w / 0.05)) - 0.5) * 0.4)), show); mat = 25.0;
			vec3 ax = turned ? vec3(cos(a), 0.0, -sin(a)) : vec3(sin(a), 0.0, cos(a)); tilt = ax * sin(r * 6.2832) * 0.30 * show * smoothstep(0.9, 1.5, edge); c = mix(c, g.rgb * vec3(0.80, 0.86, 0.66), smoothstep(1.5, 0.9, edge)); } }
	if (paved > 0.5) { vec2 k = w / vec2(0.44, 0.31); k.x += h21(vec2(floor(k.y), 1.0)); vec2 o = fract(k), id = floor(k); float t = h21(id + 7.0), near_ = smoothstep(0.16, 0.04, foot); vec2 rim = min(o, 1.0 - o) * vec2(0.44, 0.31) - 0.012 - 0.022 * vec2(h21(id + 1.0), h21(id + 2.0)) - 0.015 * n21(f * 9.0);
		float gap = step(min(rim.x, rim.y), 0.0) * near_, on = smoothstep(1.35, 1.05, side) * step(0.10 + 0.4 * n * smoothstep(0.6, 1.25, side), t); vec2 u = floor(w / 0.0125) * 0.0125; vec3 st = c_stone * (0.74 + 0.42 * t + (n21(u * 11.0) - 0.5) * 0.22 * near_) * mix(vec3(1.0), vec3(1.06, 1.0, 0.90), h21(id + 9.0)); st *= 1.0 + 0.16 * near_ * (step(o.y, 0.22) - step(0.80, o.y));
		c = mix(c, mix(st, c_mud[0] * 0.7, gap), on); if (on > 0.5) mat = 24.0; }
	if (damp > 0.3 && rut < 0.3 && worn < 0.3) { float low = n2w(w * 0.23 + 21.0) * 0.72 + n21(f * 1.6 + 2.0) * 0.28; float lip = 0.10 + damp * 0.32; water = step(low, lip) * step(0.985, wn.y); c = mix(c, c_mud[0] * 0.8, smoothstep(lip + 0.07, lip, low) * 0.8 * step(0.985, wn.y)); }
	c = mix(c, c_wood * (0.7 + 0.6 * n21(w * 0.12)), UV.y * smoothstep(300.0, 1100.0, away) * 0.85); // far off, a wood is only a darker patch
	float lump = n21(w * 0.8 + 3.0) - n21((w + vec2(0.25, 0.0)) * 0.8 + 3.0), lamp_ = n21(w * 0.8 + 3.0) - n21((w + vec2(0.0, 0.25)) * 0.8 + 3.0); tilt += vec3(lump, 0.0, lamp_) * 0.9 * mid * (1.0 - g.a * 0.5);
	Surf s = surface(vec4(c + vec3(0.004, 0.006, 0.012), 1.0), vec2(water > 0.5 ? 25.9 : mat + gl, 0.0), 0.05, NORMAL, VERTEX, VIEW_MATRIX, TIME);
	if (water > 0.5) { s.alb = lin(vec3(0.10, 0.085, 0.07)) * 0.6; } else { s.spec *= 0.12; s.lay = vec3(0.0, 0.0, s.spec); s.rough = max(s.rough, 0.92); s.nrm = normalize(s.nrm + mat3(VIEW_MATRIX) * tilt); } SHOW(s) if (water < 0.5) ROUGHNESS = 1.0; // no ink on open ground
}
