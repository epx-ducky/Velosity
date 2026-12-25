shader_type spatial;
#define PAVED
#define NSCALE 0.4
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
	float q = uv.y / 3.0; float a = fwidth(q) * 1.5; float st = smoothstep(0.5 - a, 0.5 + a, abs(fract(q) - 0.5) * 2.0);
	st = mix(st, 0.5, clamp(a * 2.0 - 0.6, 0.0, 1.0));
	c = mix(vec3(0.60, 0.022, 0.016), vec3(0.72, 0.71, 0.68), st);
#ifdef BAKED
	if (night > 0.5) {
		vec4 dt = texture(detail, wp.xz / 7.0); vec4 sm = texture(detail, vec2(uv.x * 0.45, uv.y * 0.012)); float ph = uv.y / 0.36; float f = fract(ph); float vis = clamp(1.3 - fwidth(ph) * 2.5, 0.0, 1.0); float rib = smoothstep(0.0, 0.25, f) * smoothstep(1.0, 0.72, f);
		c = mix(vec3(0.27, 0.010, 0.008), vec3(0.36, 0.355, 0.34), st) * (0.75 + 0.5 * dt.b); c *= mix(1.0, 0.45 + 0.6 * rib, vis); c = mix(c, vec3(0.13, 0.125, 0.115), smoothstep(0.55, 0.75, dt.b) * 0.7);
		c = mix(c, vec3(0.016), smoothstep(0.34, 0.72, sm.b) * 0.62); r = 0.55; gl = 0.7; m = 0.0; return;
	}
#endif
	float t = tex_lin(wp.xz * 0.4).g * 14.0;
	c *= clamp(0.45 + 0.4 * t, 0.4, 1.05) * (0.8 + 0.3 * lm.b);
	r = 0.5; gl = 0.7; m = 0.25;
	if (night > 0.5) { // Rippenprofil, Gummi, Sand in den Rillen, abgeplatzte Farbe
		vec4 dt = texture(detail, wp.xz / 7.0); vec4 sm = texture(detail, vec2(uv.x * 0.45, uv.y * 0.012)); float fine = dot(texture(tex, wp.xz * 1.1).rgb, vec3(0.333)) * 5.0;
		float ph = uv.y / 0.36; float w = fwidth(ph); float f = fract(ph); float vis = clamp(1.3 - w * 2.5, 0.0, 1.0); float rib = smoothstep(0.0, 0.25, f) * smoothstep(1.0, 0.72, f);
		vec3 tan_ = normalize(dFdx(wp) * dFdy(uv.x) - dFdy(wp) * dFdx(uv.x)); tan_ *= sign(dot(tan_, dFdx(wp) * dFdx(uv.y) + dFdy(wp) * dFdy(uv.y)) + 1e-6);
		na = tan_ * vis * 0.85 * (smoothstep(0.72, 0.8, f) * smoothstep(1.0, 0.92, f) - smoothstep(0.0, 0.06, f) * smoothstep(0.25, 0.16, f));
		c = mix(vec3(0.27, 0.010, 0.008), vec3(0.36, 0.355, 0.34), st) * (0.72 + 0.35 * fine); c *= mix(1.0, 0.45 + 0.6 * rib, vis);
		float chip = smoothstep(0.60, 0.72, dt.b * 0.6 + fine * 0.35); c = mix(c, vec3(0.13, 0.125, 0.115) * (0.5 + fine), chip * 0.8);
		c = mix(c, vec3(0.016), smoothstep(0.34, 0.72, sm.b) * 0.62); c = mix(c, dust_col, smoothstep(0.5, 0.8, texture(detail, wp.zx / 11.0).b) * 0.4 * (1.2 - rib * 0.6));
		r = 0.48 + 0.3 * chip; m = 0.5; gl = 1.0;
	}
}

#include "ground_body.gdshaderinc"
