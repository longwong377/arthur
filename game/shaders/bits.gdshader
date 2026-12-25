shader_type spatial;
render_mode cull_back;
void fragment() { vec3 c = pow(COLOR.rgb, vec3(2.2)); float hot = step(0.5, COLOR.a), red = smoothstep(0.15, 0.35, COLOR.r - max(COLOR.g, COLOR.b)) * (1.0 - hot); float pale = smoothstep(0.62, 0.74, min(COLOR.r, COLOR.b)) * (1.0 - hot); ALBEDO = c; EMISSION = c * hot * 14.0 + c * pale * 0.10; ROUGHNESS = mix(0.8, 0.14, red); SPECULAR = 0.5; }
