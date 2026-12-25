shader_type canvas_item;
// The watch slate: soot-black stone, split in small steps, with the ghost of old chalk that a sleeve never quite rubbed off.
uniform vec2 size = vec2(1600.0, 900.0);
uniform float deep : hint_range(0.0, 1.0) = 0.94;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 9371.7); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = floor(UV * size / 3.0) * 3.0; // small steps, like everything else here
	float bed = n(p * vec2(0.004, 0.022) + n(p * 0.006) * 3.0); float split = floor(bed * 7.0) / 7.0; float edge = smoothstep(0.90, 1.0, fract(bed * 7.0));
	float grit = h(p) * 0.35 + n(p * 0.11) * 0.65; float chalk = smoothstep(0.58, 0.90, n(p * vec2(0.0035, 0.011) + 7.0)) * (0.4 + 0.6 * h(p + 3.0));
	vec3 c = mix(vec3(0.046, 0.043, 0.050), vec3(0.082, 0.080, 0.090), split * 0.7 + grit * 0.3); c += edge * vec3(0.020, 0.019, 0.021); c += chalk * vec3(0.030, 0.029, 0.027);
	vec2 q = UV - vec2(0.13, 0.05); c += vec3(0.105, 0.060, 0.022) * exp(-dot(q * vec2(1.7, 2.6), q * vec2(1.7, 2.6)) * 4.0); // the lamp stands at the top left
	c *= 1.0 - 0.45 * smoothstep(0.35, 0.95, length((UV - 0.5) * vec2(1.05, 1.15)));
	COLOR = vec4(c, deep);
}
