// Shared look: flat colour, broad light bands, inked by the outline pass. See Docs/STYLE.md.
const float EMBER = 23.0;
global uniform float wet;
global uniform float frost;
varying vec3 vp;      // voxel-space position, so patterns stick to the thing
varying vec3 wn;      // world normal
float h31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
uniform float take_frost = 1.0;
void surface(vec4 col, vec2 uv, float cell, vec3 wpos, out vec3 alb, out float rough, out float spec, out vec3 emi) {
	float mat = floor(uv.x + 0.02), gloss = clamp((uv.x - mat) / 0.9, 0.0, 1.0), st = uv.y;
	vec3 c = lin(col.rgb);
	float n = h31(floor(vp / (cell * 2.0) + 0.001) + 7.0);
	c *= 0.93 + 0.14 * n;
	float ao = col.a;
	c *= mix(0.42, 1.0, smoothstep(0.0, 0.85, ao));
	vec3 blood = lin(vec3(0.40, 0.035, 0.03)) * (0.75 + 0.5 * n);
	float s = smoothstep(0.12, 0.5, st);
	c = mix(c, blood, s * 0.93);
	gloss = mix(gloss, 0.62, s);
	float up = clamp(wn.y, 0.0, 1.0);
	float w = wet * (0.55 + 0.45 * up);
	c *= 1.0 - 0.34 * w * (1.0 - gloss * 0.6);
	gloss = clamp(gloss + w * 0.34, 0.0, 1.0);
	float fr = frost * take_frost * smoothstep(0.35, 0.9, up + (n - 0.5) * 0.5) * (1.0 - s);
	c = mix(c, vec3(0.66, 0.72, 0.80), fr * 0.86);
	gloss = mix(gloss, 0.1, fr);
	alb = c; spec = gloss; rough = 1.0 - 0.75 * gloss; emi = vec3(0.0);
	if (mat == EMBER) { float f = 0.65 + 0.35 * sin(TIME * 5.0 + n * 40.0); emi = lin(vec3(1.0, 0.42, 0.10)) * 3.2 * f; }
}
varying float vgloss;
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float q = floor(nl * 3.0 + 0.62) / 3.0;
	float lit = mix(nl, min(q, 1.0), 0.72);
	float at = ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) { float a = sqrt(at); at = mix(at, pow(floor(a * 9.0 + 0.5) / 9.0, 2.0), 0.6); }
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * at / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float g = 1.0 - ROUGHNESS; g = clamp(g / 0.75, 0.0, 1.0);
	float sp = pow(max(dot(NORMAL, hv), 0.0), mix(10.0, 160.0, g * g));
	sp = smoothstep(0.22, 0.5, sp) * 0.6 + smoothstep(0.62, 0.8, sp) * 0.4;
	SPECULAR_LIGHT += LIGHT_COLOR * sp * g * g * at * 0.34 * step(0.001, nl);
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0) * clamp(dot(-VIEW, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * step(0.42, rim) * at * 0.10;
}
