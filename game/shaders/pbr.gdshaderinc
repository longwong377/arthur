// One physically based material system for every voxel in the game: people, blades, walls, grass, hills.
// The voxel says what it is made of; data/surfaces.json and the generated maps say how that looks. See Docs/STYLE.md.
const float EMBER = 23.0; const float SNOW = 29.0; const float SPAN = 32.0;
global uniform sampler2DArray surf_map : filter_linear_mipmap_anisotropic, repeat_enable; // xy normal, z roughness, w tone
global uniform sampler2D surf_table : filter_nearest, repeat_disable;
global uniform float wet; global uniform float frost; global uniform float rain; global uniform float bands;
uniform float take_frost = 1.0;
uniform float fleck = 0.0; // buildings: colour that varies voxel by voxel, drawn here so whole stones can be one face
varying vec3 vp;    // place on the object, so patterns stick to the thing and not to the world
varying vec3 wn;    // normal in the world
varying vec3 wp;    // place in the world
varying vec3 lay;   // skin, light through, specular: from fragment to light
struct Surf { vec3 alb; vec3 emi; vec3 nrm; float rough; float metal; float spec; float ao; vec3 lay; };
float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n21(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
vec3 lin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }
bool ok(vec3 v) { return dot(v, v) < 1e6; } // false for NaN too: one bad pixel in a reflection probe would blacken the world
vec2 rings(vec2 p, float t) { vec2 s = vec2(0.0); for (int k = 0; k < 2; k++) { vec2 q = p * (k == 0 ? 5.0 : 8.3) + float(k) * 3.7, c = floor(q); float r = h21(c + float(k) * 11.0), u = fract(t * 1.25 + r), o = floor(t * 1.25 + r); vec2 d = fract(q) - 0.5 - (vec2(h21(c + o), h21(c + o + 5.0)) - 0.5) * 0.5; float l = length(d) + 1e-4, w = l - u * 0.42; s += d / l * sin(w * 62.0) * smoothstep(0.075, 0.0, abs(w)) * (1.0 - u) * (1.0 - u); } return s; }
// years of weather on whatever people have built, worked out here so that no two walls are ever the same sheet. q: metres along the face, side up; c is linear
vec3 aged(vec3 c, float mat, vec3 at, vec3 n, float cell_, float foot, inout float ro) {
	vec2 q = abs(n.y) > 0.6 ? at.xz : abs(n.x) > abs(n.z) ? at.zy : at.xy; float mid = smoothstep(0.30, 0.06, foot), near_ = smoothstep(0.05, 0.012, foot), wall = 1.0 - smoothstep(0.35, 0.7, abs(n.y)), top = smoothstep(0.6, 0.9, n.y); vec2 e = floor(q / 0.0125 + 0.01) * 0.0125, f = floor(q / 0.05 + 0.01) * 0.05; float salt = dot(at, vec3(0.19, 0.0, 0.23)); // each wall its own weather, and nowhere a line where one patch of it stops
	float big = n21(q * 0.37 + salt), med = n21(f * 1.6 + 5.0 + salt), sm = n21(f * 5.3 + 9.0), gr = n21(e * 26.0), low = at.y;
	if (mat == 24.0 || mat == 27.0) { // stone and tile
		c *= mix(vec3(1.13, 1.0, 0.80), vec3(0.88, 0.98, 1.10), smoothstep(0.25, 0.75, big * 0.6 + med * 0.4)) * (0.86 + 0.28 * med);
		c *= 1.0 + near_ * (floor(gr * 5.0) / 5.0 - 0.4) * 0.34 + mid * (sm - 0.5) * 0.22; // grain, in steps
		float run = n21(vec2(f.x * 4.3, q.y * 0.42) + 13.0 + salt); c *= 1.0 - 0.42 * wall * smoothstep(0.56, 0.78, run) * (0.4 + 0.6 * big); // where the rain has run down for a hundred years
		vec2 k = floor(q / 0.23), o = fract(q / 0.23) - 0.25 - 0.5 * vec2(h21(k + 2.0), h21(k + 6.0)); float r = (0.10 + 0.20 * h21(k + 8.0)) * step(h21(k), 0.24 * smoothstep(0.35, 0.65, med)); vec2 os = floor(o * 0.23 / 0.0125) * 0.0125 / 0.23; float sp = step(length(os) + (h21(e * 80.0) - 0.5) * 0.10, r) * mid; c = mix(c, h21(k + 12.0) < 0.35 ? vec3(0.40, 0.27, 0.05) : vec3(0.36, 0.38, 0.30), sp * 0.62); // lichen, in rounds
		float green = smoothstep(0.52, 0.68, sm * 0.5 + med * 0.5 + top * 0.12 + 0.16 * exp(-max(low, 0.0) / 0.5) * wall + (h21(f * 20.0) - 0.5) * 0.10); c = mix(c, vec3(0.055, 0.080, 0.018) * (0.7 + 0.9 * gr), green * 0.78 * mix(0.35, 1.0, max(top, exp(-max(low, 0.0) / 0.7)))); ro = mix(ro, 0.95, green);
	} else if (mat == 19.0 || mat == 28.0) { // wood and thatch
		float bd = n21(vec2(q.x * 3.1, q.y * 2.7) + salt), gn = n21(e * 21.0); c *= mix(vec3(1.12, 0.98, 0.80), vec3(0.90, 0.99, 1.08), smoothstep(0.3, 0.7, big * 0.5 + bd * 0.5)) * (0.78 + 0.44 * bd); c *= 1.0 + near_ * (floor(gn * 4.0) / 4.0 - 0.4) * 0.26;
		c *= 1.0 - 0.30 * exp(-max(low, 0.0) / 0.35) * wall; float green = smoothstep(0.60, 0.74, sm * 0.5 + med * 0.5 + top * 0.10); c = mix(c, vec3(0.060, 0.082, 0.022) * (0.7 + 0.8 * gn), green * 0.6 * (mat == 28.0 ? 1.0 : 0.6));
	} else if (mat == 20.0) { // plaster: grey tears under every ledge, brown splash along the foot, and the coats that show where one has flaked
		float run = n21(vec2(f.x * 5.0, q.y * 0.5) + 3.0 + salt), coat = step(0.60, med * 0.6 + sm * 0.4); c *= mix(vec3(1.0), vec3(0.80, 0.74, 0.64), coat * mid) * (0.80 + 0.30 * big); c *= 1.0 - 0.34 * wall * smoothstep(0.55, 0.80, run); float foot_ = exp(-max(low, 0.0) / 0.38) * (0.6 + 0.7 * sm); c = mix(c, vec3(0.13, 0.085, 0.045), clamp(foot_, 0.0, 1.0) * wall * 0.75);
		c *= 1.0 - 0.30 * near_ * smoothstep(0.03, 0.0, abs(n21(e * 3.1 + 40.0) - 0.5)) * step(0.5, med); }
	return c; }
// N and P in view space; V = VIEW_MATRIX
Surf surface(vec4 col, vec2 uv, float cell, vec3 N, vec3 P, mat4 V, float t) {
	Surf o; float mat = floor(uv.x + 0.02), gloss = clamp((uv.x - mat) / 0.9, 0.0, 1.0), axis = floor(uv.y * 0.5 + 0.004), st = clamp(uv.y - axis * 2.0, 0.0, 1.0);
	vec4 A = texelFetch(surf_table, ivec2(int(mat), 0), 0), B = texelFetch(surf_table, ivec2(int(mat), 1), 0), C = texelFetch(surf_table, ivec2(int(mat), 2), 0);
	vec3 dx = dFdx(vp), dy = dFdy(vp), g = abs(cross(dx, dy)); vec2 q, qx, qy; // project along the face this voxel shows
	if (g.x > g.y && g.x > g.z) { q = vp.zy; qx = dx.zy; qy = dy.zy; if (axis > 1.5) { q = q.yx; qx = qx.yx; qy = qy.yx; } }
	else if (g.y > g.z) { q = vp.xz; qx = dx.xz; qy = dy.xz; if (axis > 0.5 && axis < 1.5) { q = q.yx; qx = qx.yx; qy = qy.yx; } }
	else { q = vp.xy; qx = dx.xy; qy = dy.xy; if (axis > 0.5 && axis < 1.5) { q = q.yx; qx = qx.yx; qy = qy.yx; } }
	float k = 1.0 / A.x; vec4 m = textureGrad(surf_map, vec3(q * k, mat), qx * k, qy * k); float far = textureGrad(surf_map, vec3(q * k * 0.217 + 0.37, mat), qx * k * 0.217, qy * k * 0.217).a;
	float n = h31(floor(vp / (cell * 2.0) + 0.001) + 7.0), age_ro = 0.0;
	vec3 c = lin(col.rgb) * (0.94 + 0.12 * n) * (m.a * 2.0) * (0.62 + 0.76 * far);
	if (fleck > 0.0 && C.x > 0.5) { vec2 e = floor(q / (cell * 0.2) + 0.001) * cell * 0.2; float w = n21(e * 1.9 + 3.0) * 0.5 + n21(e * vec2(6.0, 9.0) + 17.0) * 0.32 + n21(e * 31.0) * 0.18; c *= 0.68 + 0.60 * (floor(w * 9.0) + smoothstep(0.3, 0.7, fract(w * 9.0))) / 9.0; } // put on by hand: stains, not squares
	else if (fleck > 0.0) { vec3 u = floor(vp / cell + 0.001 - wn * 0.5); float f1 = h31(floor(u / vec3(3.0, 2.0, 3.0)) + 3.0), f2 = h31(floor(u / vec3(6.0, 4.0, 5.0)) + 19.0); float near_ = smoothstep(1.4, 0.35, length(fwidth(vp)) / cell); c *= 1.0 + fleck * near_ * (0.26 * smoothstep(0.76, 0.82, f1) - 0.26 * smoothstep(0.22, 0.16, f1) + (f2 - 0.5) * 0.22 + (n - 0.5) * 0.10); }
	if (fleck > 0.0) c = aged(c, mat, vp, wn, cell, max(length(qx), length(qy)), age_ro);
	if (A.z > 0.0) { float l = max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.004); c = mix(c, c / l * A.w * (0.55 + 0.9 * m.a), 0.62 * A.z); } // bare metal is as bright as metal
	float ro = clamp(m.b + (far - 0.5) * 0.12 - gloss * 0.22, 0.05, 1.0), metal = A.z, spec = B.x, bump = A.y; vec2 nm = m.xy * 2.0 - 1.0;
	vec3 blood = lin(vec3(0.36, 0.022, 0.018)) * (0.7 + 0.5 * n); float s = smoothstep(0.12, 0.5, st); // blood is wet, dark and thick
	c = mix(c, blood, s * 0.95); ro = mix(ro, 0.16 + 0.2 * n, s); metal *= 1.0 - s; spec = mix(spec, 0.55, s); bump *= 1.0 - s * 0.6;
	ro = max(ro, age_ro);
	float up = clamp(wn.y, 0.0, 1.0), w = wet * (0.45 + 0.55 * up);
	c *= 1.0 - B.w * w * (1.0 - s); ro = mix(ro, ro * 0.42 + 0.04, w * (0.55 + 0.45 * B.w)); bump *= 1.0 - 0.35 * w;
	float pool = gloss > 0.9 ? 1.0 : smoothstep(0.52, 0.60, n21(wp.xz * 0.9) * 0.65 + n21(wp.xz * 2.7) * 0.35 + wet * 0.045 - max(wp.y, 0.0) * 2.4) * smoothstep(0.45, 0.8, wet) * step(0.8, up) * step(wp.y, 0.09); // standing water
	vec2 rip = vec2(0.0); if (pool > 0.01) { if (rain > 0.0) rip = rings(wp.xz, t) * rain * 0.34; rip += (vec2(n21(wp.xz * 7.0 + t * 0.8), n21(wp.xz * 7.0 + 9.0 - t * 0.7)) - 0.5) * 0.035; }
	float fr = frost * take_frost * smoothstep(0.35, 0.9, up + (n - 0.5) * 0.35 + (m.a - 0.5) * 0.5) * (1.0 - s); // frost and snow lie on top
	if (fr > 0.01) { vec4 sn = textureGrad(surf_map, vec3(vp.xz / 0.9, SNOW), dx.xz / 0.9, dy.xz / 0.9); c = mix(c, vec3(0.80, 0.85, 0.92) * (0.75 + 0.5 * sn.a), fr * 0.92); ro = mix(ro, sn.b, fr); nm = mix(nm, sn.xy * 2.0 - 1.0, fr); metal *= 1.0 - fr; bump = mix(bump, 0.8, fr); pool *= 1.0 - fr * 0.7; }
	vec3 r1 = cross(dFdy(P), N), r2 = cross(N, dFdx(P)); float det = dot(dFdx(P), r1); vec3 T = r1 * qx.x + r2 * qy.x, Bt = r1 * qx.y + r2 * qy.y; float im = inversesqrt(max(max(dot(T, T), dot(Bt, Bt)), 1e-20)) * sign(det);
	vec3 nn = normalize(N + (T * nm.x + Bt * nm.y) * im * bump);
	if (!ok(nn)) nn = N; if (!ok(nn)) nn = vec3(0.0, 0.0, 1.0);
	if (pool > 0.01) { nn = normalize(mix(nn, normalize(mat3(V) * vec3(rip.x, 1.0, rip.y)), pool)); c = mix(c, c * 0.34, pool); ro = mix(ro, 0.035, pool); spec = mix(spec, 0.35, pool); metal *= 1.0 - pool; }
	float ao = col.a; o.ao = clamp(ao * mix(1.0, 0.45 + m.a * 1.1, 0.6 * (1.0 - pool)), 0.0, 1.0); c *= mix(0.62, 1.0, smoothstep(0.0, 0.7, ao)); // creases and gaps
	if (abs(mat - 25.5) < 1.0) spec *= 1.0 - 0.75 * smoothstep(0.5, 0.9, wn.y) * (1.0 - pool); // turf and trodden earth scatter, they do not shine until water stands on them
	if (!ok(c)) c = vec3(0.2);
	o.alb = c; o.nrm = nn; o.rough = ro; o.metal = metal; o.spec = spec; o.emi = vec3(0.0); o.lay = vec3(B.y * (1.0 - fr) * (1.0 - s * 0.5), B.z * (1.0 - smoothstep(0.5, 0.9, wn.y)), spec); // the ground lets no light through
	if (mat == EMBER) { float f = 0.55 + 0.45 * sin(t * 4.0 + n * 40.0); o.emi = lin(vec3(1.0, 0.36, 0.08)) * 9.0 * f * m.a * (0.4 + n); }
	return o; }
#define SHOW(s) ALBEDO = s.alb; NORMAL = s.nrm; ROUGHNESS = s.rough; METALLIC = s.metal; SPECULAR = s.spec; EMISSION = s.emi; AO = s.ao; AO_LIGHT_AFFECT = 0.18; lay = s.lay;
// GGX with height-correlated masking, Burley diffuse, light under skin and through thin things.
// "bands" gathers the falloff into soft steps, the drawn look over the measured one. 0 is purely physical.
void light() {
	vec3 H = VIEW + LIGHT; H *= inversesqrt(max(dot(H, H), 1e-6)); float ndl = dot(NORMAL, LIGHT), nl = clamp(ndl, 0.0, 1.0), nv = max(abs(dot(NORMAL, VIEW)), 1e-4), nh = clamp(dot(NORMAL, H), 0.0, 1.0), lh = clamp(dot(LIGHT, H), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.002), a2 = a * a; vec3 en = LIGHT_COLOR * ATTENUATION;
	float q = nl * 4.0, st = (floor(q) + smoothstep(0.35, 0.65, fract(q))) / 4.0; float ln = mix(nl, st, bands);
	float f9 = 0.5 + 2.0 * lh * lh * ROUGHNESS, bur = (1.0 + (f9 - 1.0) * pow(1.0 - nl, 5.0)) * (1.0 + (f9 - 1.0) * pow(1.0 - nv, 5.0));
	vec3 dif = vec3(ln * bur);
	if (lay.x > 0.0) { vec3 wrap = vec3(0.42, 0.16, 0.10) * lay.x; dif = mix(dif, pow(clamp((vec3(ndl) + wrap) / (1.0 + wrap), 0.0, 1.0), vec3(1.0) + wrap) * vec3(1.0, 0.94, 0.92), lay.x); }
	if (lay.y > 0.0) { float b = clamp(-ndl, 0.0, 1.0) * 0.6 + pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 5.0) * 0.8; dif += vec3(b * lay.y); }
	DIFFUSE_LIGHT += en * dif / PI;
	if (nl > 0.0) { float d = (nh * a2 - nh) * nh + 1.0, D = a2 / (PI * d * d), V = 0.5 / mix(2.0 * nl * nv, nl + nv, a); vec3 f0 = mix(vec3(0.16 * lay.z * lay.z), ALBEDO, METALLIC); vec3 F = f0 + (clamp(50.0 * f0.g, METALLIC, 1.0) - f0) * pow(1.0 - lh, 5.0); SPECULAR_LIGHT += en * min(D * V * nl, 24.0) * F * SPECULAR_AMOUNT; }
}
