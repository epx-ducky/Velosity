shader_type spatial;
#define NSCALE 0.5
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
#ifdef BAKED
	if (night > 0.5) { float a2 = tex_lin(wp.xz * 0.5).g; vec4 dt = texture(detail, wp.xz / 19.0); float ph = uv.x * 9.0; float vi = clamp(1.0 - fwidth(ph) * 0.6, 0.0, 1.0); na = vec3(0.25 * cos(ph) * vi, 0.0, 0.0); c = dust_col * (soil == 0 ? 1.0 : 1.5) * (0.12 + a2 * 1.9) * (0.45 + 0.9 * dt.b); r = 0.97; gl = 0.05; m = 0.0; return; }
#endif
	float a = tex_lin(wp.xz * 0.5).g; float b = tex_lin(wp.zx * 0.07).g;
	float rake = 0.92 + 0.08 * sin(uv.x * 9.0) * clamp(1.0 - fwidth(uv.x) * 3.0, 0.0, 1.0);
	c = vec3(0.62, 0.50, 0.36) * (0.25 + a * 1.1) * (0.6 + b * 0.8) * (0.8 + 0.4 * lm.b) * rake;
	if (night > 0.5) { vec4 dt = texture(detail, wp.xz / 19.0); c = dust_col * vec3(1.0, 0.98, 0.99) * (soil == 0 ? 1.0 : 1.5) * (0.18 + a * 1.35) * (0.5 + b * 1.0) * (0.55 + 0.8 * dt.b); float ph = uv.x * 9.0; na = vec3(0.12 * cos(ph) * clamp(1.0 - fwidth(ph) * 0.6, 0.0, 1.0), 0.0, 0.0); c = mix(c, c * 0.35, smoothstep(0.62, 0.9, texture(detail, vec2(uv.x * 0.19, uv.y * 0.005)).b) * 0.45); }
	r = 0.97; gl = 0.1; m = 1.0;
}

#include "ground_body.gdshaderinc"
