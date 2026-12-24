shader_type spatial;
#define NSCALE 0.5
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m) {
	float a = tex_lin(wp.xz * 0.5).g; float b = tex_lin(wp.zx * 0.07).g;
	float rake = 0.92 + 0.08 * sin(uv.x * 9.0) * clamp(1.0 - fwidth(uv.x) * 3.0, 0.0, 1.0);
	c = vec3(0.62, 0.50, 0.36) * (0.25 + a * 1.1) * (0.6 + b * 0.8) * (0.8 + 0.4 * lm.b) * rake;
	r = 0.97; gl = 0.1; m = 1.0;
}

#include "ground_body.gdshaderinc"
