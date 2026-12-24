shader_type spatial;
#define NSCALE 0.4
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m) {
	float q = uv.y / 3.0; float a = fwidth(q) * 1.5; float st = smoothstep(0.5 - a, 0.5 + a, abs(fract(q) - 0.5) * 2.0);
	st = mix(st, 0.5, clamp(a * 2.0 - 0.6, 0.0, 1.0));
	c = mix(vec3(0.60, 0.022, 0.016), vec3(0.72, 0.71, 0.68), st);
	float t = tex_lin(wp.xz * 0.4).g * 14.0;
	c *= clamp(0.45 + 0.4 * t, 0.4, 1.05) * (0.8 + 0.3 * lm.b);
	r = 0.5; gl = 0.7; m = 0.25;
}

#include "ground_body.gdshaderinc"
