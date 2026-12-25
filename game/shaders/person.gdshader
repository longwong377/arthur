shader_type spatial;
render_mode cull_back;
#include "pbr.gdshaderinc"
uniform vec4 bones[48];
uniform vec4 was[48];   // the bones one frame ago, so a swinging arm has true velocity
uniform vec3 here;      // where this frame's root stands
uniform int mask[8];
vec4 row(int i, bool old) { return old ? was[i] : bones[i]; }
vec3 app(int b, vec4 v, bool old) { return vec3(dot(row(b * 3, old), v), dot(row(b * 3 + 1, old), v), dot(row(b * 3 + 2, old), v)); }
void vertex() {
	ivec4 c = ivec4(round(CUSTOM0 * 255.0)); vp = VERTEX; float w = float(c.z) / 255.0; vec4 v = vec4(VERTEX, 1.0), n = vec4(NORMAL, 0.0);
	bool old = distance(MODEL_MATRIX[3].xyz, here) > 0.0002; // the engine runs this twice when it wants motion vectors
	VERTEX = mix(app(c.x, v, old), app(c.y, v, old), w); NORMAL = normalize(mix(app(c.x, n, old), app(c.y, n, old), w));
	if (c.w < 255 && (mask[c.w >> 5] >> (c.w & 31) & 1) == 1) VERTEX = vec3(0.0);
	wn = NORMAL; wp = VERTEX + MODEL_MATRIX[3].xyz;
}
void fragment() { Surf s = surface(COLOR, UV, 0.006, NORMAL, VERTEX, VIEW_MATRIX, TIME); SHOW(s) }
