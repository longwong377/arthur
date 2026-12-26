// What grows on the ground and what the ground is made of: one sum for the hills, for the made ground round a fort, and for the tint of every plant
// that stands on it, so that none of the three ever shows where it ends.
uniform vec3 c_grass[5]; uniform vec3 c_moss[5]; uniform vec3 c_mud[5]; uniform vec3 c_stone = vec3(0.45); uniform vec3 c_bloom = vec3(0.5, 0.4, 0.4); uniform float bloom = 0.0; uniform float seed = 0.0;
vec3 pick(vec3 c[5], float t) { t = clamp(t, 0.0, 0.999) * 4.0; int i = int(t); return mix(c[i], c[min(i + 1, 4)], fract(t)); }
float n2w(vec2 p) { return n21(p + 0.45 * vec2(n21(p * 1.7 + 3.1), n21(p * 1.7 + 8.7))); } // bent, so that no edge runs straight or round
// the slow part, the same for a blade of grass and for the earth under it: x how dry and pale, y how much heather, z how rank it grows
vec3 sward(vec2 w) { float a = n21(w * 0.021 + 5.0), b = n21(w * 0.09 + 11.0), c = n21(w * 0.43 + 2.0); float h = n21(w * 0.034 + 40.0) * 0.6 + n21(w * 0.16 + 9.0) * 0.4; return vec3(a * 0.42 + b * 0.34 + c * 0.24, smoothstep(0.66 - 0.30 * bloom, 0.80 - 0.30 * bloom, h + (c - 0.5) * 0.22) * step(0.01, bloom), b * 0.6 + a * 0.4); }
struct Soil { vec3 c; float stone; float up; };
// stones trodden into bare earth: x how much of one is here, y its shade, z lit side or dark side
vec3 pebbles(vec2 e, float s, float many) { vec2 q = e / s, k = floor(q); vec3 r = vec3(0.0); for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) { vec2 g = k + vec2(float(i), float(j)); float h = h21(g + 3.0); if (h > many) continue; vec2 o = g + 0.25 + 0.5 * vec2(h21(g + 11.0), h21(g + 23.0)), d = q - o; float t = h21(g + 31.0) * 6.28; d = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * d; float l = max(abs(d.x) * (1.0 + h21(g + 7.0) * 0.8), abs(d.y) * 1.25) + 0.25 * length(d); float z = 0.22 + 0.26 * h21(g + 17.0); if (l < z) r = vec3(smoothstep(z, z * 0.86, l) * 0.6 + 0.4, h21(g + 41.0), dot(q - o, vec2(-0.6, 0.8)) / z); } return r; }
Soil soil(vec2 w, float foot, float n) {
	Soil o; float near_ = smoothstep(0.035, 0.008, foot), mid = smoothstep(0.20, 0.05, foot); vec2 e = floor(w / 0.0125) * 0.0125, f = floor(w / 0.05) * 0.05;
	float a = n2w(w * 0.33 + 7.0), b = n2w(f * 1.7 + 1.0), c = n21(e * 7.0), d = h21(floor(w / 0.05) + 5.0), g = n21(e * 24.0);
	float t = 0.18 + a * 0.34 + (b - 0.5) * 0.42 * mid + (c - 0.5) * 0.22 * near_ + (d - 0.5) * 0.10 * mid + (g - 0.5) * 0.16 * near_; t = mix(t, (floor(t * 9.0) + 0.5) / 9.0, 0.7 * mid); o.c = pick(c_mud, t + (n - 0.5) * 0.2);
	o.c *= 1.0 - 0.40 * mid * smoothstep(0.045, 0.0, abs(n2w(e * 1.15 + 60.0) - 0.5)) * smoothstep(0.45, 0.7, a); // cracks and the lips of old footprints
	vec3 p = pebbles(e, 0.17, 0.30 * b + 0.05) * mid, q = pebbles(e + 5.3, 0.055, 0.26) * near_; if (q.x > p.x) p = q; o.stone = step(0.3, p.x);
	o.c = mix(o.c, c_stone * (0.62 + 0.55 * p.y) * (1.0 + 0.30 * clamp(p.z, -1.0, 1.0)), step(0.3, p.x)); o.c *= p.x > 0.05 && p.x < 0.55 ? 0.62 : 1.0; o.up = p.x;
	return o; }
// w: metres. bare: 0 grown over, 1 trodden to earth. damp: 0 to 1. foot: metres to a pixel. far_: 1 where no plants are drawn any more and the ground has to be them
vec4 cover(vec2 w, float bare, float damp, float foot, float far_) {
	float near_ = smoothstep(0.05, 0.012, foot), mid = smoothstep(0.35, 0.08, foot), wide = smoothstep(3.0, 0.6, foot); vec2 f = floor(w / 0.05) * 0.05, e = floor(w / 0.0125) * 0.0125; vec3 s = sward(w);
	float c = n21(f * 1.3 + 4.0), d = n21(f * 5.0 + 9.0), h = h21(floor(w / 0.05)), g = n21(e * 19.0);
	float t = 0.06 + s.x * 0.86 + (c - 0.5) * 0.34 * wide + (d - 0.5) * 0.30 * mid + (h - 0.5) * 0.10 * mid + (g - 0.5) * 0.18 * near_; t = mix(t, (floor(t * 11.0) + 0.5) / 11.0, 0.6 * mid);
	vec3 grass = pick(c_grass, t), moss = pick(c_moss, 0.15 + d * 0.5 * mid + 0.25 + (g - 0.5) * 0.3 * near_);
	grass = mix(grass, moss, smoothstep(0.50, 0.75, n21(f * 0.55 + 31.0) * 0.6 + n21(f * 2.3 + 14.0) * 0.4 + damp * 0.22 + (h - 0.5) * 0.10) * 0.75);
	vec3 heath = mix(c_moss[0] * 0.55 + c_mud[0] * 0.35, c_bloom, smoothstep(0.42, 0.72, d * 0.55 + c * 0.45 + (h - 0.5) * 0.25 * mid) * (0.25 + 0.5 * far_)); grass = mix(grass, heath, s.y * smoothstep(0.30, 0.55, s.y + (d - 0.5) * 0.5 + (h - 0.5) * 0.2));
	grass *= mix(1.0, 0.66 + 0.42 * smoothstep(0.25, 0.7, d + (g - 0.5) * 0.5), mid * (1.0 - 0.5 * far_)); // between the blades it is dark
	float edge = bare * 1.5 - 0.25 + (n2w(f * 0.9 + 20.0) - 0.5) * 0.75 * wide + (d - 0.5) * 0.55 * mid + (h - 0.5) * 0.22 * mid; float on = mix(smoothstep(0.30, 0.70, edge), step(0.5, edge), mid);
	if (on < 0.01) return vec4(grass, 0.0);
	Soil o = soil(w, foot, s.x); vec3 m = o.c * (1.0 - 0.35 * damp); m = mix(m, m * 0.72, smoothstep(0.62, 0.5, edge) * mid); return vec4(mix(grass, m, on), on); }
