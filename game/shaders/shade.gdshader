shader_type canvas_item;
void fragment() { float x = floor(UV.x * 200.0) / 200.0; COLOR = vec4(0.045, 0.036, 0.042, 0.80 * (1.0 - smoothstep(0.10, 0.62, x))); }
