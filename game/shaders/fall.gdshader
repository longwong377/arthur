shader_type spatial;
// Rain or snow around the camera: one mesh, moved entirely here.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 centre; uniform vec3 box = vec3(22.0, 14.0, 22.0); uniform float speed = 14.0; uniform vec2 size = vec2(0.012, 0.55); uniform vec3 blow; uniform vec4 tint : source_color; uniform float flutter = 0.0; uniform float gain = 1.0;
varying float fa;
float h(float x) { return fract(sin(x * 91.17) * 43758.5453); }
void vertex() {
	float i = float(INSTANCE_ID); vec3 r = vec3(h(i + 1.0), h(i * 1.7 + 3.0), h(i * 2.3 + 5.0));
	float sp = speed * (0.8 + 0.4 * h(i * 3.1)); vec3 fallv = vec3(blow.x, -sp, blow.z);
	vec3 p = r * box + fallv * TIME + vec3(sin(TIME * 1.3 + i), 0.0, cos(TIME * 1.1 + i * 1.3)) * flutter;
	vec3 o = centre - box * 0.5; p = o + mod(p - o, box);
	vec3 dir = normalize(fallv), view = normalize(p - CAMERA_POSITION_WORLD), side = normalize(cross(dir, view));
	float dist = distance(p, CAMERA_POSITION_WORLD);
	vec3 up = flutter > 0.0 ? normalize(cross(view, side)) : dir;
	VERTEX = p + side * VERTEX.x * size.x * (1.0 + dist * 0.05) + up * VERTEX.y * size.y;
	fa = smoothstep(0.6, 2.5, dist) * smoothstep(box.x * 0.5, box.x * 0.3, dist);
}
void fragment() { ALBEDO = tint.rgb * gain; ALPHA = tint.a * fa; }
