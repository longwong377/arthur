shader_type canvas_item;
// Heavy eyes (4.3): two lids closing over what you were supposed to be watching. Soft, because it is the eye and not the world.
uniform float shut : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float x = UV.x * 2.0 - 1.0; float open = (1.0 - shut) * (0.62 - 0.26 * x * x * shut); float mid = 0.5 + 0.10 * shut; // the lower lid comes up a little; the upper does the work
	float soft = 0.10 + 0.10 * shut; float up = smoothstep(mid - open - soft, mid - open + soft, UV.y); float low = 1.0 - smoothstep(mid + open * 0.86 - soft, mid + open * 0.86 + soft, UV.y);
	COLOR = vec4(vec3(0.014, 0.010, 0.012), (1.0 - up * low) * smoothstep(0.0, 0.25, shut));
}
