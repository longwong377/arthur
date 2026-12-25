shader_type sky;
// The HDRI lights the world and is what you see: one source for both.
uniform sampler2D pano : filter_linear, repeat_enable;
global uniform float clock; // not TIME: that would make the engine filter the whole sky again every frame
uniform float gain = 1.0; uniform vec2 flow = vec2(0.3, 0.1); uniform float disc = 1.0;
vec3 look(vec3 d) { d = normalize(d); vec2 uv = vec2(atan(d.x, -d.z) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI); if (uv.x < 0.0) uv.x += 1.0; return textureLod(pano, uv, 0.0).rgb; }
void sky() {
	vec3 d = EYEDIR, c;
	if (d.y > 0.02 && !AT_CUBEMAP_PASS) { // clouds drift: two copies slide along the wind and trade places
		float t = clock * 0.022, a = fract(t), b = fract(t + 0.5); vec3 w = vec3(flow.x, 0.0, flow.y) * 0.10 * smoothstep(0.02, 0.3, d.y);
		c = mix(look(d - w * (a - 0.5)), look(d - w * (b - 0.5)), abs(a * 2.0 - 1.0));
	} else c = look(d);
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS && disc > 0.0) { float s = dot(d, LIGHT0_DIRECTION); vec3 l = LIGHT0_COLOR * LIGHT0_ENERGY; c += l / max(max(l.r, max(l.g, l.b)), 1e-3) * disc * smoothstep(0.99994, 0.99997, s) * 60.0 * smoothstep(-0.02, 0.01, d.y); } // capped: a true sun would swamp the reflection probe
	COLOR = min(c * gain, vec3(200.0));
}
