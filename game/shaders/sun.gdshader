shader_type spatial;
// The disc of the sun, far off and always facing you. Walls and hills hide it. Not seen by reflections.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec3 tint = vec3(1.0); uniform float power = 1.0;
void vertex() { VERTEX = (inverse(MODELVIEW_MATRIX) * vec4((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + vec3(VERTEX.xy, 0.0) * 60.0, 1.0)).xyz; }
void fragment() { float r = length(UV * 2.0 - 1.0); ALBEDO = tint * power * ((1.0 - smoothstep(0.10, 0.125, r)) * 40.0 + pow(max(1.0 - r, 0.0), 5.0) * 1.6); }
