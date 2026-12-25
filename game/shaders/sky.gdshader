shader_type sky;
uniform vec3 top : source_color; uniform vec3 horizon : source_color; uniform vec3 below : source_color;
uniform vec3 cloud_lit : source_color; uniform vec3 cloud_dark : source_color;
uniform float cover = 0.4; uniform float soft = 0.0; uniform float stars = 0.0; uniform float drift = 0.006; uniform vec3 glow : source_color; uniform float glow_size = 0.3;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n(p) * 0.52 + n(p * 2.1 + 5.0) * 0.27 + n(p * 4.3 + 9.0) * 0.14 + n(p * 9.0) * 0.07; }
void sky() {
	vec3 d = EYEDIR; float up = max(d.y, 0.0);
	vec3 c = mix(horizon, top, pow(up, 0.55));
	if (d.y < 0.0) c = mix(horizon, below, smoothstep(0.0, -0.25, d.y));
	float sd = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	c += glow * (pow(sd, 6.0 / max(glow_size, 0.01)) * 0.7);
	if (stars > 0.0) { vec2 g = vec2(atan(d.x, d.z) * 90.0, d.y * 150.0); float s = step(0.9965, h(floor(g))) * smoothstep(0.05, 0.4, d.y); c += vec3(0.85, 0.9, 1.0) * s * stars * (0.4 + 0.6 * h(floor(g) + 3.0)); }
	if (d.y > 0.01) {
		vec2 p = d.xz / (d.y + 0.24); float cell = mix(26.0, 9.0, soft); vec2 q = floor(p * cell * vec2(1.0, 1.5)) / (cell * vec2(1.0, 1.5));
		vec2 mv = vec2(TIME * drift, TIME * drift * 0.4); q = mix(q, p, soft);
		float base = n(q * 0.9 + mv * 0.6 + 3.0); float f = fbm(q * 2.1 + mv) * 0.55 + base * 0.5, f2 = fbm((q - normalize(d.xz + 0.001) * 0.10) * 2.1 + mv) * 0.55 + n((q - normalize(d.xz + 0.001) * 0.10) * 0.9 + mv * 0.6 + 3.0) * 0.5;
		float a = smoothstep(1.0 - cover, 1.0 - cover + mix(0.02, 0.35, soft), f + 0.18);
		float lit = clamp(0.72 + (f2 - f) * 3.2, 0.0, 1.0); lit = mix(floor(lit * 4.0 + 0.5) / 4.0, lit, soft);
		c = mix(c, mix(cloud_dark, cloud_lit, clamp(lit, 0.0, 1.0)), a * smoothstep(0.015, 0.14, d.y) * 0.95);
	}
	COLOR = c;
}
