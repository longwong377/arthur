shader_type spatial;
// A river on the move (14.2, 6.7): peat-brown water in small flat steps, long streaks drawn out along the current, broken white where it meets a bank or a pier.
#include "pbr.gdshaderinc"
uniform float run = 1.0; uniform float half_ = 4.0; uniform vec4 bridge = vec4(9999.0, 0.0, 0.0, 0.0); uniform vec3 deep = vec3(0.085, 0.075, 0.058); uniform vec3 thin_ = vec3(0.24, 0.20, 0.14); uniform float froze = 0.0; uniform vec3 sky_ = vec3(0.0); uniform vec3 lamp_ = vec3(0.0); uniform vec3 lamp_dir = vec3(0.0, 1.0, 0.0);
void vertex() { vp = VERTEX; wn = NORMAL; wp = VERTEX; }
void fragment() {
	float foot = length(fwidth(vp.xz)), near_ = smoothstep(0.16, 0.03, foot), mid = smoothstep(1.4, 0.3, foot); vec2 e = floor(vp.xz / 0.05) * 0.05; float across = UV.y, bank = half_ - abs(across), still = clamp(bank / 1.4, 0.0, 1.0);
	float t = TIME * (1.0 - froze), go = floor(t * run * 12.0) / 12.0; vec2 f = vec2(e.x - go * 0.9, across - mod(across, 0.05));
	float a = n21(vec2(f.x * 0.55, f.y * 2.1) + 3.0), b = n21(vec2((e.x - go * 1.25) * 1.5, f.y * 5.0) + 17.0), slow = n21(vec2(e.x - go * 0.35, across) * 0.33 + 40.0); float rip = mix(0.5, a * 0.6 + b * 0.4, mid);
	vec3 c = mix(thin_, deep, smoothstep(0.1, 1.5, bank + (slow - 0.5) * 1.2)); c *= 0.80 + 0.35 * step(0.52, rip) + 0.25 * step(0.66, rip) * near_;
	float foam = step(0.77 - 0.13 * (1.0 - still) - 0.03 * abs(run), rip + (slow - 0.5) * 0.10) * mid;
	{ vec2 q = vec2(vp.x - bridge.x, 0.0); float up = -sign(run); for (int i = 0; i < 2; i++) { float dz = abs(vp.z - (bridge.y + (i == 0 ? -1.0 : 1.0) * bridge.z)), dx = (vp.x - bridge.x) * -up; float wake = step(-2.5, dx) * smoothstep(5.0, 0.0, max(0.0, dx - 1.8)) * smoothstep(0.55, 0.40, abs(dz - 0.45 - max(0.0, dx) * 0.06)); foam = max(foam, step(0.62, wake * (0.45 + 0.75 * rip)) * mid); } }
	foam *= mix(1.0, step(0.40 - 0.16 * foam, n21(vec2((e.x - go * 1.1) * 6.0, across * 9.0) + 71.0)), near_); // torn into scraps, never a sheet
	c = mix(c, vec3(0.50, 0.51, 0.47) * (0.72 + 0.45 * b), foam * (1.0 - froze) * 0.8); c = mix(c, vec3(0.60, 0.66, 0.70) * (0.8 + 0.3 * slow), froze);
	Surf s = surface(vec4(c, 1.0), vec2(25.9, 0.0), 0.05, NORMAL, VERTEX, VIEW_MATRIX, TIME); s.alb = lin(c); float amt = 0.16 * mid * (1.0 - froze) * (1.0 - foam);
	vec3 tilt = vec3(n21(vec2(f.x * 0.55 + 0.2, f.y * 2.1) + 3.0) - a, 0.0, n21(vec2(f.x * 0.55, f.y * 2.1 + 0.4) + 3.0) - a) * amt * 3.0; s.nrm = normalize(s.nrm + mat3(VIEW_MATRIX) * tilt); s.rough = mix(0.10, 0.8, foam); s.lay *= 1.0 - foam;
	// what the low sky and the moon lay on the water: flat steps that lengthen with distance, broken where it runs. Dark water is seen by what it mirrors.
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), n = normalize(vec3(tilt.x, 1.0, tilt.z)); float fr = 0.03 + 0.97 * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 5.0); vec3 r = reflect(-v, n);
	float path = smoothstep(0.90, 0.995, dot(normalize(vec3(r.x, r.y * 0.45, r.z)), normalize(vec3(lamp_dir.x, lamp_dir.y * 0.45, lamp_dir.z)))) * step(0.44, rip);
	s.emi += (sky_ * (0.42 + 1.3 * fr) * (0.55 + 0.6 * step(0.50, rip) + 0.5 * step(0.64, rip)) + lamp_ * path * (0.10 + fr)) * (1.0 - froze) * (1.0 - foam); SHOW(s)
}
