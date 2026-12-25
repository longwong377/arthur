shader_type spatial;
// Fire made of rising cubes that shrink, cool and go out.
render_mode unshaded, shadows_disabled, cull_back, depth_draw_always;
uniform float height = 0.9; uniform float width = 0.22; uniform float lean = 0.0; instance uniform float seed = 0.0; uniform float smoke = 0.0;
varying vec3 col; varying float al;
float h(float x) { return fract(sin(x * 57.31) * 43758.5453); }
void vertex() {
	float i = float(INSTANCE_ID) + seed * 131.0; float life = mix(0.45, 1.0, h(i)) * mix(1.0, 3.4, smoke); float t = fract(TIME / life + h(i + 9.0)); float cyc = floor(TIME / life + h(i + 9.0));
	float a = h(i + cyc * 3.7) * 6.2831, r = sqrt(h(i + cyc * 1.3 + 4.0)) * width; float y = pow(t, 0.8) * height * mix(0.5, 1.0, h(i + 2.0 + cyc));
	float pinch = mix(1.0 - 0.75 * t, 0.7 + 1.8 * t, smoke); vec3 o = vec3(cos(a) * r * pinch, y, sin(a) * r * pinch);
	o.x += sin(TIME * 5.0 + y * 6.0 + seed) * 0.05 * t + lean * y * y; o.z += cos(TIME * 4.1 + y * 5.0 + seed * 2.0) * 0.04 * t;
	float s = mix((1.0 - t * 0.85) * 0.085, (0.06 + t * 0.20) * sin(t * 3.14159), smoke); o = mix(floor(o / 0.03) * 0.03, o, smoke);
	VERTEX = VERTEX * s * (0.6 + 0.8 * h(i + 7.0)) + o;
	vec3 hot = vec3(1.0, 0.86, 0.42), mid = vec3(1.0, 0.45, 0.08), cool = vec3(0.62, 0.10, 0.03); float k = t + r / max(width, 0.01) * 0.25;
	col = pow(k < 0.4 ? mix(hot, mid, k / 0.4) : mix(mid, cool, clamp((k - 0.4) / 0.6, 0.0, 1.0)), vec3(2.2)) * mix(4.2, 1.3, clamp(k, 0.0, 1.0)) * 2.4;
	al = 1.0; if (smoke > 0.5) { col = vec3(0.045, 0.04, 0.042); al = 0.34 * (1.0 - t); }
}
void fragment() { ALBEDO = col; ALPHA = 1.0; }
