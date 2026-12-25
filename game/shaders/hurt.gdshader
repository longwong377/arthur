shader_type canvas_item;
uniform float hurt = 0.0;
uniform float winded = 0.0;
void fragment() {
	vec2 p = (floor(UV * vec2(160.0, 90.0)) + 0.5) / vec2(160.0, 90.0) * 2.0 - 1.0; float d = dot(p, p) * 0.5;
	float beat = 0.85 + 0.15 * sin(TIME * (4.0 + hurt * 5.0));
	float a = smoothstep(1.05 - hurt * 0.85, 1.25 - hurt * 0.2, d) * hurt * beat; float b = smoothstep(0.55, 1.1, d) * winded * 0.45;
	COLOR = vec4(mix(vec3(0.02), vec3(0.30, 0.02, 0.02), a / max(a + b, 0.001)), clamp(a * 0.85 + b, 0.0, 0.9));
}
