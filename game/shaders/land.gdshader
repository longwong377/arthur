shader_type spatial;
// The country beyond the made ground. The same grass, moss, mud and standing water as underfoot (build.cpp, "ground"), worked out here
// so that it can run to the horizon, and small ploughed plots where people farm. COLOR: two slow noises and the height.
#include "pbr.gdshaderinc"
uniform vec3 c_grass[5]; uniform vec3 c_moss[5]; uniform vec3 c_mud[5];
uniform float wetness = 0.3; uniform float fields = 0.0; uniform float seed = 0.0; uniform vec4 inner; uniform sampler2D ways : filter_linear, repeat_disable; uniform vec4 whole; uniform vec3 stones = vec3(0.45);
void vertex() { vp = VERTEX; wn = NORMAL; wp = VERTEX; }
vec3 pick(vec3 c[5], float t) { return c[int(clamp(t, 0.0, 0.999) * 5.0)]; }
void fragment() {
	vec2 w = vp.xz + seed * 3.1, e = floor(w / 0.05) * 0.05; float foot = length(fwidth(vp.xz)), near_ = smoothstep(0.16, 0.03, foot), mid = smoothstep(1.6, 0.4, foot);
	float n = mix(0.5, n21(e * 0.55) * 0.65 + n21(e * 1.9 + 9.0) * 0.35, mid), fine = mix(0.5, n21(e * 6.0 + 4.0), near_), high = COLOR.b; float d = max(abs(vp.x) - inner.x, max(vp.z - inner.z, inner.y - vp.z)), away = smoothstep(0.0, 14.0, d), slow = mix(0.5, COLOR.r, away), slow2 = mix(0.5, COLOR.g, away); // at the edge of the made ground it is the same ground (build.cpp)
	float g = n * 1.15 + (fine - 0.5) * 0.35 + (slow2 - 0.5) * 0.5 + 0.16; vec3 c; float gl = 0.03, water = 0.0; vec3 tilt = vec3(0.0);
	vec3 grass = pick(c_grass, 0.12 + n * 0.5 + (slow2 - 0.5) * 0.7 + (fine - 0.5) * 0.12), moss = pick(c_moss, 0.1 + mix(0.4, fine, near_) * 0.8), mud = pick(c_mud, 0.22 + (n - 0.3) * 0.5);
	c = mix(mud, grass, smoothstep(0.40, 0.42 + (1.0 - mid) * 0.3, g)); float low = mix(0.45, n21(e * 0.38 + 21.0), mid) + (slow - 0.5) * 0.7;
	c = mix(c, moss, smoothstep(0.05, -0.05, low - 0.25 - wetness * 0.17 + (fine - 0.5) * 0.10 * near_ + (n - 0.5) * 0.35) * 0.8); c = mix(c, moss * 0.8, high * 0.6);
	float damp = max(wetness, COLOR.a * 0.85); if (damp > 0.25) water = step(low, 0.12 + damp * 0.22) * step(0.985, wn.y);
	if (fields > 0.0 && d > 7.0) { // cord rig: narrow ridges by the spade, in small plots with a bank round each
		float a = 0.31 + seed; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * w / vec2(44.0, 31.0); q.x += floor(q.y) * 0.37; vec2 k = floor(q), f = fract(q); float t = h21(k + seed), edge = min(min(f.x, 1.0 - f.x) * 44.0, min(f.y, 1.0 - f.y) * 31.0) + (n - 0.5) * 1.6;
		if (t < 0.62 && slow > 0.36) { float turn = h21(k + 5.0) < 0.5 ? f.x * 44.0 : f.y * 31.0, r = turn / 1.35 + (n21(e * 0.6) - 0.5) * 0.5, wave = cos(r * 6.2832), show = smoothstep(0.7, 0.2, foot);
			vec3 soil = pick(c_mud, 0.35 + n * 0.5), crop = t < 0.22 ? vec3(0.62, 0.52, 0.28) * (0.8 + 0.4 * fine) : t < 0.38 ? pick(c_moss, fine * 0.7) : t < 0.5 ? soil : mix(vec3(0.36, 0.43, 0.17), vec3(0.50, 0.52, 0.24), fine);
			c = mix(mix(crop, soil * 0.75, 0.45), mix(soil * 0.62, crop, smoothstep(-0.35, 0.25, wave + (fine - 0.5) * 0.7)), show); water = 0.0;
			vec3 ax = h21(k + 5.0) < 0.5 ? vec3(cos(a), 0.0, -sin(a)) : vec3(sin(a), 0.0, cos(a)); tilt = ax * sin(r * 6.2832) * 0.30 * show;
			c = mix(c, pick(c_grass, 0.3 + fine * 0.5) * vec3(0.72, 0.80, 0.55), smoothstep(1.5, 0.9, edge)); tilt *= smoothstep(0.9, 1.5, edge); } }
	{ vec3 way = texture(ways, (vp.xz - whole.xy) / whole.z).rgb; float worn = way.g, paved = step(0.5, way.b), side = abs(way.r) + (n - 0.5) * 0.7, on = smoothstep(1.35, 1.05, side) * paved, rut = smoothstep(mix(1.5, 1.9, paved), mix(0.7, 1.2, paved), side); // roads and tracks (region.cpp, paint)
		vec2 k = vp.xz / vec2(0.42, 0.30); k.x += h21(vec2(floor(k.y), 1.0)); vec2 f = fract(k); float t = h21(floor(k) + 7.0), gap = (1.0 - step(0.10, f.x) * step(0.13, f.y)) * smoothstep(0.16, 0.05, foot);
		rut = max(rut, smoothstep(0.35, 0.75, worn + (n - 0.5) * 0.9)); c = mix(c, mud, rut * 0.8); c = mix(c, mix(stones * (0.86 + 0.34 * t), mud * 0.7, gap), on * step(0.12 + 0.3 * n * smoothstep(0.7, 1.2, side), t)); water *= 1.0 - step(0.3, rut); }
	c = mix(c, c * vec3(0.42, 0.50, 0.44), UV.y * smoothstep(300.0, 1100.0, length(VERTEX))); // far off, a wood is only a darker patch
	float lip = mix(0.0, step(0.70, n21(e * 6.0 + 4.0)) * (1.0 - step(0.70, n21((e + vec2(0.0, 0.05)) * 6.0 + 4.0))), near_) * (1.0 - water); // the shaded side of each tuft
	Surf s = surface(vec4((c * mix(1.0, 0.45, lip) * mix(0.96, 1.08, near_) + vec3(0.008, 0.010, 0.022)), 1.0), vec2(water > 0.5 ? 25.9 : 26.0 + gl, 0.0), 0.05, NORMAL, VERTEX, VIEW_MATRIX, TIME);
	if (water > 0.5) s.alb = lin(vec3(0.10, 0.085, 0.07)) * 0.6; else { s.spec *= 0.12; s.lay = vec3(0.0, 0.0, s.spec); s.rough = max(s.rough, 0.92); } s.nrm = normalize(s.nrm + mat3(VIEW_MATRIX) * tilt); SHOW(s)
}
