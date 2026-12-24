shader_type spatial;
#define NSCALE 0.45
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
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
	if (night > 0.5) { // Wüstensand mit Windrippeln, Spuren und Steinen
		vec3 g = to_lin(texture(sand, wp.xz * 0.33).rgb); vec3 g2 = to_lin(texture(sand, wp.zx * 0.047 + 0.37).rgb); vec4 dt = texture(detail, wp.xz / 23.0);
		float lum = dot(g, vec3(0.33)) * 3.2; float lum2 = dot(g2, vec3(0.33)) * 3.2; c = vec3(0.155, 0.118, 0.082) * (0.30 + 0.75 * lum) * (0.55 + 0.5 * lum2) * (0.62 + 0.76 * dt.b);
		float ph = wp.x * 5.0 + wp.z * 2.4 + dt.b * 16.0; float rip = clamp(1.0 - fwidth(ph) * 0.7, 0.0, 1.0) * (1.0 - smoothstep(0.55, 0.75, dt.g)); na = vec3(1.0, 0.0, 0.45) * cos(ph) * 0.16 * rip; c *= 1.0 + 0.10 * sin(ph) * rip;
		if (col.r < 0.5) { float tr = smoothstep(0.55, 0.75, texture(detail, vec2(uv.x * 0.21, uv.y * 0.004)).b); c = mix(c, vec3(0.05, 0.045, 0.04), tr * 0.35);
			float ad = abs(uv.x); float red = smoothstep(0.35, 0.4, col.g) * smoothstep(8.44, 8.5, ad) * smoothstep(11.0, 10.94, ad); float wh = red * smoothstep(10.74, 10.8, ad); // bemalte Fläche hinter dem Kerb
			vec3 pt = mix(vec3(0.24, 0.010, 0.008), vec3(0.42, 0.41, 0.39), wh) * (0.55 + 0.45 * lum) * (0.7 + 0.5 * dt.b); float wr = smoothstep(0.60, 0.80, dt.b * 0.6 + lum * 0.25); pt = mix(pt, vec3(0.10, 0.095, 0.085), wr * 0.6); pt = mix(pt, c, smoothstep(0.55, 0.8, texture(detail, wp.zx / 13.0).b) * 0.10);
			c = mix(c, pt, red); na *= 1.0 - red; m = 0.6; }
		r = 0.95; gl = 0.4; m = 1.0;
	}
}

#include "ground_body.gdshaderinc"
