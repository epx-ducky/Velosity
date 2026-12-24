shader_type spatial;
#define NSCALE 0.45
#include "ground_head.gdshaderinc"
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
#ifdef BAKED
	if (night > 0.5) { // Quest: Boden je Gelände mit drei Texturen
		vec4 dt = texture(detail, wp.xz / 23.0); vec3 n0 = normalize(wn); r = 0.95; gl = 0.25; m = 0.0;
		if (soil == 1 || soil == 3) {
			float lum = clamp((tex_lin(wp.xz * 0.5).g * 0.8 + 0.02 * dt.a) * 9.0, 0.15, 2.4); c = soil == 1 ? mix(vec3(0.036, 0.056, 0.015), vec3(0.082, 0.082, 0.027), dt.b) * lum : mix(vec3(0.070, 0.092, 0.026), vec3(0.165, 0.140, 0.060), dt.b) * lum;
			float rk = smoothstep(0.90, 0.76, n0.y + (dt.b - 0.5) * 0.16); float lay = texture(detail, vec2(wp.x * 0.004 + wp.z * 0.003, wp.y / 9.0 + dt.b * 0.15)).b; c = mix(c, mix(vec3(0.130, 0.112, 0.094), vec3(0.235, 0.205, 0.170), lay) * (0.55 + 0.6 * dt.a), rk);
			if (soil == 3) c = mix(c, vec3(0.62, 0.66, 0.72), smoothstep(195.0, 250.0, wp.y + (dt.b - 0.5) * 100.0) * smoothstep(0.55, 0.80, n0.y));
		} else if (soil == 2) {
			vec3 cc = to_lin(texture(concrete, wp.xz * 0.21).rgb); vec2 q = wp.xz / vec2(1.2, 0.6); q.x += 0.5 * mod(floor(q.y), 2.0); vec2 f = abs(fract(q) - 0.5); vec2 a2 = fwidth(q) + 0.012; float fuge = max(smoothstep(0.5 - a2.x * 1.5, 0.5, f.x), smoothstep(0.5 - a2.y * 1.5, 0.5, f.y)) * clamp(1.2 - (a2.x + a2.y), 0.0, 1.0);
			c = cc * (0.36 + 0.16 * hash2(floor(q))) * (0.65 + 0.6 * dt.b) * (1.0 - 0.6 * fuge); r = 0.62 + 0.25 * dt.b; gl = 0.8; c = mix(c, vec3(0.10, 0.098, 0.092) * (0.5 + dt.b), smoothstep(0.93, 0.80, n0.y));
		} else {
			float lum = dot(to_lin(texture(sand, wp.xz * 0.33).rgb), vec3(0.33)) * 3.2; c = vec3(0.155, 0.118, 0.082) * (0.28 + 0.80 * lum) * (0.50 + 0.95 * dt.b); float ph = wp.x * 5.0 + wp.z * 2.4 + dt.b * 16.0; float rip = clamp(1.0 - fwidth(ph) * 0.7, 0.0, 1.0) * (1.0 - smoothstep(0.55, 0.75, dt.g)); na = vec3(1.0, 0.0, 0.45) * cos(ph) * 0.35 * rip; c *= 1.0 + 0.10 * sin(ph) * rip;
			if (col.r < 0.5) { float ad = abs(uv.x); float red = smoothstep(0.35, 0.4, col.g) * smoothstep(8.44, 8.5, ad) * smoothstep(11.0, 10.94, ad); float wh = red * smoothstep(10.74, 10.8, ad); vec3 pt = mix(vec3(0.24, 0.010, 0.008), vec3(0.42, 0.41, 0.39), wh) * (0.55 + 0.45 * lum) * (0.7 + 0.5 * dt.b); c = mix(c, pt, red); na *= 1.0 - red; }
		}
		if (col.r < 0.5) c = mix(c, dust_col * 0.4, smoothstep(0.55, 0.75, dt.g) * 0.3);
		return;
	}
#endif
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
	if (night > 0.5 && soil > 0) {
		vec4 dt = texture(detail, wp.xz / 23.0); vec4 d2 = texture(detail, wp.zx / 71.0); vec3 g = tex_lin(wp.xz * 0.5); vec3 g2 = tex_lin(wp.zx * 0.13); float lum = clamp((g.g * 0.7 + g2.g * 0.3) * 9.0, 0.15, 2.4); vec3 n0 = normalize(wn); vec3 sg = to_lin(texture(sand, wp.xz * 0.30).rgb); float sl = dot(sg, vec3(0.33)) * 3.4; vec3 cc = to_lin(texture(concrete, wp.xz * 0.21).rgb);
		float moss = smoothstep(0.35, 0.65, d2.b); r = 0.92; gl = 0.35; m = 1.0;
		if (soil == 1) { c = mix(vec3(0.036, 0.056, 0.015), vec3(0.082, 0.082, 0.027), dt.b) * lum; c = mix(c, vec3(0.085, 0.052, 0.028) * (0.35 + 0.8 * sl), smoothstep(0.42, 0.62, d2.b * 0.6 + dt.b * 0.4) * step(0.5, col.r) * 0.85); } // Waldboden mit Nadeln
		if (soil == 2) { vec2 q = wp.xz / vec2(1.2, 0.6); q.x += 0.5 * mod(floor(q.y), 2.0); vec2 f = abs(fract(q) - 0.5); vec2 a2 = fwidth(q) + 0.012; float fuge = max(smoothstep(0.5 - a2.x * 1.5, 0.5, f.x), smoothstep(0.5 - a2.y * 1.5, 0.5, f.y)) * clamp(1.2 - (a2.x + a2.y), 0.0, 1.0); float id = fract(sin(dot(floor(q), vec2(12.99, 78.23))) * 43758.5); // Platten
			c = cc * (0.36 + 0.16 * id) * (0.65 + 0.6 * dt.b); c *= 1.0 - 0.6 * fuge; r = 0.62 + 0.25 * dt.b; gl = 0.8; m = 0.35; float rk = smoothstep(0.93, 0.80, n0.y); c = mix(c, vec3(0.10, 0.098, 0.092) * (0.3 + 0.9 * sl), rk); r = mix(r, 0.75, rk); }
		if (soil == 3) { c = mix(vec3(0.046, 0.082, 0.020), vec3(0.118, 0.116, 0.042), dt.b * 0.7 + moss * 0.3) * lum; vec4 d3 = texture(detail, wp.xz / 410.0); float rk = smoothstep(0.90, 0.76, n0.y + (dt.b - 0.5) * 0.16 - (d3.b - 0.5) * 0.35 * smoothstep(150.0, 260.0, wp.y)); // Fels mit Schichten, darüber Schnee
			float lay = texture(detail, vec2(wp.x * 0.004 + wp.z * 0.003, wp.y / 9.0 + dt.b * 0.15)).b; float crk = texture(detail, vec2((wp.x + wp.z) / 11.0, wp.y / 14.0)).r; vec3 rock = mix(vec3(0.120, 0.112, 0.104), vec3(0.250, 0.234, 0.212), lay) * (0.20 + 0.55 * sl) * (0.55 + 0.75 * dt.b) * (1.0 - 0.65 * crk); rock *= mix(vec3(0.80, 0.90, 1.05), vec3(1.06, 0.98, 0.88), d2.b); c = mix(c, rock, rk); r = mix(r, 0.85, rk); na += vec3(lay - 0.5, 0.0, crk - 0.3) * rk * 1.3;
			float snow = smoothstep(235.0, 330.0, wp.y + (dt.b - 0.5) * 70.0 + (d2.b - 0.5) * 90.0 + (d3.b - 0.5) * 160.0) * smoothstep(0.62, 0.84, n0.y + (d2.b - 0.5) * 0.22 + (d3.b - 0.5) * 0.3); c = mix(c, vec3(0.62, 0.66, 0.72) * (0.9 + 0.1 * dt.b), snow); r = mix(r, 0.55, snow); }
		if (col.r < 0.5) { float tr = smoothstep(0.55, 0.75, texture(detail, vec2(uv.x * 0.21, uv.y * 0.004)).b); c = mix(c, dust_col * 0.4, tr * 0.45); if (soil != 2) { float st = smoothstep(0.45, 0.55, abs(fract(uv.y / 18.0) - 0.5) * 2.0); c *= 0.88 + 0.24 * st; } }
	} else if (night > 0.5) { // Wüstensand mit Windrippeln, Spuren und Steinen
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
