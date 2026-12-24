shader_type spatial;
#define NSCALE 0.45
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m) {
	float a = tex_lin(wp.xz * 0.45).g; float b = tex_lin(wp.zx * 0.061).g; float f = tex_lin(wp.xz * 0.0043).g;
	float l = a * b * 22.0; // Mittelwert ungefähr 1
	float dry = clamp(lm.b * 1.1 + f * 2.2 - 0.85, 0.0, 1.0);
	c = mix(vec3(0.050, 0.098, 0.016), vec3(0.125, 0.130, 0.036), dry);
	if (col.r < 0.5) { // gemähter Streifen an der Strecke
		float st = smoothstep(0.45, 0.55, abs(fract(uv.y / 18.0) - 0.5) * 2.0);
		c = mix(vec3(0.045, 0.105, 0.016), vec3(0.075, 0.140, 0.026), st) * (0.8 + 0.4 * lm.b);
	}
	c *= clamp(0.35 + 0.65 * l, 0.25, 2.2);
	float slope = smoothstep(0.86, 0.70, normalize(wn).y);
	c = mix(c, vec3(0.16, 0.135, 0.11) * (0.5 + l * 0.5), slope * 0.85);
	r = 0.95; gl = 0.12; m = 0.9;
}

#include "ground_body.gdshaderinc"
