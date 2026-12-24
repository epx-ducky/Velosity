shader_type spatial;
#define NSCALE 0.4
#include "ground_head.gdshaderinc"

float hash(float x) { return fract(sin(x * 91.7) * 4375.5); }

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m) {
	float d = uv.x; float s = 1.0 - uv.y; /* glTF dreht V um */ float ad = abs(d);
	vec3 t = vec3(tex_lin(wp.xz * 0.4).g); float big = tex_lin(wp.zx * 0.037).g;
	c = (0.35 * vec3(0.045, 0.045, 0.048) + 0.65 * t) * 1.5 * (0.72 + big * 7.0) * (0.82 + 0.36 * lm.b);
	r = 0.62; gl = 1.0; m = 0.55;
	float road = smoothstep(7.02, 6.98, ad);
	c *= mix(1.45, 0.92 + 0.16 * hash(floor(s / 190.0)), road);
	c *= 1.0 - 0.35 * road * max(line(d, 0.15, 0.02), line(d, -3.6, 0.02)); // Fugen der Asphaltbahnen
	float k = d - uv2.x;
	float rub = road * (0.55 * exp(-k * k * 0.42) + 0.30 * (exp(-pow(k - 0.8, 2.0) * 9.0) + exp(-pow(k + 0.8, 2.0) * 9.0)));
	c = mix(c, vec3(0.012, 0.0115, 0.012), clamp(rub * (0.65 + 0.5 * lm.b), 0.0, 0.85)); r -= rub * 0.2;
	bool in_pit = d > 0.0 && mod(s - pit.x, track_len) < pit.y;
	if (ad > 7.0 && !in_pit) { // bemalte Auslaufzone
		float q = (d * sign(d) + s * 0.6) / 7.0; float a = fwidth(q); float st = smoothstep(0.5 - a, 0.5 + a, abs(fract(q) - 0.5) * 2.0);
		vec3 p = mix(vec3(0.02, 0.10, 0.30), vec3(0.02, 0.24, 0.30), st);
		c = mix(c, p * (0.6 + t.g * 6.0), smoothstep(9.2, 9.3, ad) * (0.72 + 0.25 * lm.b));
	}
	float w = line(ad, 6.86, 0.075);
	if (in_pit && mod(s - pit.z, track_len) < pit.w) w = max(w, max(line(d, 12.6, 0.06), line(d, 17.6, 0.06)));
	if (in_pit) w = max(w, line(ad, 9.4, 0.06));
	c = mix(c, vec3(0.62, 0.62, 0.60), w * (0.75 + 0.25 * lm.b));
}

#include "ground_body.gdshaderinc"
