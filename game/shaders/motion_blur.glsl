#[versions]
tile = "#define TILE";
near = "#define NEAR";
blur = "#define BLUR";
back = "#define BACK";

#[compute]
#version 450
#VERSION_DEFINES
// Velocity motion blur (after McGuire 2012): the widest motion near each pixel decides where to look,
// depth and each sample's own speed decide what may smear over what.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(push_constant, std430) uniform P { mat4 re; vec2 size; float shutter; float limit; float zn; float zf; float frame; float pad; } p;
#define T 20
#ifdef TILE
layout(set = 0, binding = 0) uniform sampler2D vel; layout(set = 0, binding = 1) uniform sampler2D dep; layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D dst;
#endif
#ifdef NEAR
layout(rg16f, set = 0, binding = 0) uniform restrict readonly image2D src; layout(rg16f, set = 0, binding = 1) uniform restrict writeonly image2D dst;
#endif
#ifdef BLUR
layout(set = 0, binding = 0) uniform sampler2D vel; layout(set = 0, binding = 1) uniform sampler2D dep; layout(set = 0, binding = 2) uniform sampler2D col; layout(set = 0, binding = 3) uniform sampler2D nb; layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D dst;
#endif
#ifdef BACK
layout(set = 0, binding = 0) uniform sampler2D src; layout(rgba16f, set = 0, binding = 1) uniform restrict writeonly image2D dst;
#endif
#if defined(TILE) || defined(BLUR)
vec2 motion(ivec2 c) { // in pixels, already shortened to the time the shutter is open
	vec2 v = texelFetch(vel, c, 0).xy; if (v.x < -0.9 && v.y < -0.9) { vec2 uv = (vec2(c) + 0.5) / p.size; vec4 q = p.re * vec4(uv * 2.0 - 1.0, texelFetch(dep, c, 0).x, 1.0); v = q.w > 0.0 ? (q.xy / q.w * 0.5 + 0.5) - uv : vec2(0.0); }
	v *= p.size * p.shutter; float l = length(v); return l > p.limit ? v * (p.limit / l) : v; }
#endif
float lz(float d) { return p.zn * p.zf / (p.zn + d * (p.zf - p.zn)); }
void main() {
	ivec2 c = ivec2(gl_GlobalInvocationID.xy);
#ifdef TILE
	if (any(greaterThanEqual(c, imageSize(dst)))) return; vec2 b = vec2(0.0); float m = 0.0; ivec2 mx = ivec2(p.size) - 1;
	for (int y = 0; y < T; y += 2) for (int x = 0; x < T; x += 2) { vec2 v = motion(min(c * T + ivec2(x, y), mx)); float l = dot(v, v); if (l > m) { m = l; b = v; } } imageStore(dst, c, vec4(b, 0, 0));
#endif
#ifdef NEAR
	ivec2 s = imageSize(dst); if (any(greaterThanEqual(c, s))) return; vec2 b = vec2(0.0); float m = 0.0;
	for (int y = -1; y < 2; ++y) for (int x = -1; x < 2; ++x) { vec2 v = imageLoad(src, clamp(c + ivec2(x, y), ivec2(0), s - 1)).xy; float l = dot(v, v); if (l > m) { m = l; b = v; } } imageStore(dst, c, vec4(b, 0, 0));
#endif
#ifdef BLUR
	if (any(greaterThanEqual(c, ivec2(p.size)))) return; vec4 mid = texelFetch(col, c, 0); float j = fract(52.9829189 * fract(dot(vec2(c) + p.frame * 5.588238, vec2(0.06711056, 0.00583715)))) - 0.5;
	vec2 b = texelFetch(nb, clamp((c + ivec2(j * 8.0, -j * 8.0)) / T, ivec2(0), textureSize(nb, 0) - 1), 0).xy; float bl = length(b); if (bl < 0.6) { imageStore(dst, c, mid); return; }
	vec2 v0 = motion(c); float l0 = max(length(v0), 0.5), z0 = lz(texelFetch(dep, c, 0).x), w = 1.0 / l0; vec3 s = mid.rgb * w; const int N = 10;
	for (int i = 0; i < N; ++i) { float t = mix(-1.0, 1.0, (float(i) + j + 1.0) / float(N + 1)); vec2 at = vec2(c) + 0.5 + b * t; if (any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, p.size))) continue; ivec2 q = ivec2(at); float d = abs(t) * bl, z = lz(texelFetch(dep, q, 0).x), l = max(length(motion(q)), 0.5); float soft = 0.03 * z0 + 0.02;
		float f = clamp(1.0 - (z - z0) / soft, 0.0, 1.0), bk = clamp(1.0 - (z0 - z) / soft, 0.0, 1.0); float k = f * clamp(1.0 - d / l, 0.0, 1.0) + bk * clamp(1.0 - d / l0, 0.0, 1.0) + (1.0 - smoothstep(0.95 * l, 1.05 * l, d)) * (1.0 - smoothstep(0.95 * l0, 1.05 * l0, d)) * 2.0; s += min(texelFetch(col, q, 0).rgb, vec3(24.0)) * k; w += k; }
	imageStore(dst, c, vec4(s / w, mid.a));
#endif
#ifdef BACK
	if (any(greaterThanEqual(c, ivec2(p.size)))) return; imageStore(dst, c, texelFetch(src, c, 0));
#endif
}
