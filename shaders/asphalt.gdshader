shader_type spatial;
#define NSCALE 0.4
#include "ground_head.gdshaderinc"

float hash(float x) { return fract(sin(x * 91.7) * 4375.5); }

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
	float d = uv.x; float s = 1.0 - uv.y; /* glTF dreht V um */ float ad = abs(d);
	vec3 t = vec3(tex_lin(wp.xz * 0.4).g); float big = tex_lin(wp.zx * 0.037).g;
	c = (0.35 * vec3(0.045, 0.045, 0.048) + 0.65 * t) * 1.5 * (0.72 + big * 7.0) * (0.82 + 0.36 * lm.b);
	r = 0.62; gl = 1.0; m = 0.55;
	float road = smoothstep(hw + 0.02, hw - 0.02, ad);
	c *= mix(1.45, 0.92 + 0.16 * hash(floor(s / 190.0)), road);
	c *= 1.0 - 0.35 * road * max(line(d, 0.15, 0.02), line(d, -3.6, 0.02)); // Fugen der Asphaltbahnen
	float k = d - uv2.x;
	float rub = road * (0.55 * exp(-k * k * 0.42) + 0.30 * (exp(-pow(k - 0.8, 2.0) * 9.0) + exp(-pow(k + 0.8, 2.0) * 9.0)));
	c = mix(c, vec3(0.012, 0.0115, 0.012), clamp(rub * (0.65 + 0.5 * lm.b), 0.0, 0.85)); r -= rub * 0.2;
	bool in_pit = d > 0.0 && mod(s - pit.x, track_len) < pit.y;
	if (ad > hw && !in_pit) { // bemalte Auslaufzone
		float q = (d * sign(d) + s * 0.6) / 7.0; float a = fwidth(q); float st = smoothstep(0.5 - a, 0.5 + a, abs(fract(q) - 0.5) * 2.0);
		vec3 p = mix(vec3(0.02, 0.10, 0.30), vec3(0.02, 0.24, 0.30), st);
		c = mix(c, p * (0.6 + t.g * 6.0), smoothstep(hw + 2.2, hw + 2.3, ad) * (0.72 + 0.25 * lm.b));
	}
	if (night > 0.5) {
		vec4 dt = texture(detail, wp.xz / 16.0); vec4 st = texture(detail, vec2(d * 0.23, s * 0.0031)); vec4 s2 = texture(detail, vec2(d * 0.71 + 0.3, s * 0.0083)); float fine = dot(texture(tex, wp.xz * 0.9).rgb, vec3(0.333)); float fine2 = dot(texture(tex, wp.zx * 0.31).rgb, vec3(0.333));
		fine = fine * 8.0; fine2 = fine2 * 8.0; c = vec3(0.118, 0.120, 0.127) * (0.25 + fine * 0.75) * (0.6 + 0.4 * fine2) * (0.78 + 0.44 * dt.b) * (0.86 + 0.28 * dt.g) * (0.80 + 0.4 * lm.b);
		c = min(c, vec3(0.30)); c *= mix(1.25, 0.92 + 0.16 * hash(floor(s / 190.0)), road); r = 0.66 - 0.12 * dt.b;
		float lane = exp(-k * k * 0.30) * 0.55 + 0.45 * (exp(-pow(k - 0.8, 2.0) * 7.0) + exp(-pow(k + 0.8, 2.0) * 7.0)); // Gummi auf der Ideallinie, in Fahrtrichtung verschmiert
		float smear = smoothstep(0.28, 0.72, st.b * 0.6 + s2.b * 0.4); float rb = road * clamp(lane * (0.45 + 0.9 * smear), 0.0, 1.0); rb = max(rb, road * smoothstep(0.58, 0.80, s2.b) * 0.40 * exp(-k * k * 0.06));
		c = mix(c, vec3(0.030, 0.0296, 0.030) * (0.6 + fine * 0.5), rb * 0.78); r = mix(r, 0.40, rb * 0.8);
		float edge = smoothstep(hw - 1.8, hw, ad) * road; float dust = clamp((edge * 0.5 + (1.0 - road) * 0.75) * smoothstep(0.35, 0.75, dt.b * 0.5 + st.b * 0.5), 0.0, 1.0);
		c = mix(c, dust_col * (0.5 + fine * 0.6), dust * 0.5); r = mix(r, 0.92, dust); // Sandstaub am Rand
		float cr = dt.r * (0.4 + 0.6 * lm.b); c *= 1.0 - 0.55 * cr; r = mix(r, 0.45, cr * step(0.8, dt.r)); c *= 1.0 - 0.4 * road * max(line(d, 0.15, 0.018), line(d, -3.6, 0.018));
		c *= 1.0 + 0.14 * dt.a * (1.0 - rb); m = 0.75 * (1.0 - rb * 0.5);
		if (ad > hw && !in_pit) {
			float q = (d * sign(d) + s * 0.6) / 7.0; float aa = fwidth(q); float sr = smoothstep(0.5 - aa, 0.5 + aa, abs(fract(q) - 0.5) * 2.0);
			vec3 p = d < 0.0 ? mix(vec3(0.012, 0.060, 0.26), vec3(0.015, 0.24, 0.30), sr) : mix(vec3(0.42, 0.022, 0.016), vec3(0.30, 0.016, 0.014), sr);
			float wear = smoothstep(0.30, 0.62, dt.b * 0.55 + fine * 0.35) * (1.0 - 0.8 * cr); float in_ = smoothstep(hw + 2.2, hw + 2.24, ad);
			c = mix(c, p * (0.6 + fine * 0.4), in_ * (0.45 + 0.5 * wear)); r = mix(r, 0.55, in_ * wear); c = mix(c, vec3(0.018), in_ * smoothstep(0.66, 0.85, s2.b) * 0.6);
		}
	}
	float w = line(ad, hw - 0.14, 0.075);
	if (in_pit && mod(s - pit.z, track_len) < pit.w) w = max(w, max(line(d, hw + 5.6, 0.06), line(d, hw + 10.6, 0.06)));
	if (in_pit) w = max(w, line(ad, hw + 2.4, 0.06));
	c = mix(c, vec3(0.62, 0.62, 0.60), w * (night > 0.5 ? 0.92 - 0.6 * smoothstep(0.45, 0.8, texture(detail, wp.xz / 5.0).b) : 0.75 + 0.25 * lm.b));
}

#include "ground_body.gdshaderinc"
