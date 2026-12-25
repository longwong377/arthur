shader_type spatial;
render_mode cull_back, shadows_disabled;
void vertex() {}
void fragment() { ALBEDO = pow(COLOR.rgb, vec3(2.2)); EMISSION = pow(COLOR.rgb, vec3(2.2)) * step(0.5, COLOR.a) * 4.0; ROUGHNESS = 0.4; }
