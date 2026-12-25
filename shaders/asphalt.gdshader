shader_type spatial;
#define PAVED
#define NSCALE 0.4
#define LAMPS
#include "ground_head.gdshaderinc"

#ifdef BAKED
// Lichtstraßen der Masten: je Seite der Mast, in dessen Richtung der Blick gespiegelt wird
float lamps(vec2 uv, vec3 v, float r, float fw) {
	if (lamp_row.w <= 0.0) return 0.0;
	r = max(r, 0.19 * step(0.01, wet_level)); // sonst werden aus den Lampen in Pfützen harte weiße Flecken
	vec2 a = dFdx(wp.xz); vec2 b = dFdy(wp.xz); float da = dFdx(uv.x); float db = dFdy(uv.x); vec2 g = vec2(da * b.y - db * a.y, a.x * db - b.x * da) * sign(a.x * b.y - a.y * b.x);
	g = normalize(g + vec2(1e-9, 0.0)); vec2 f = vec2(g.y, -g.x); /* rechts und vorn */ float s = 1.0 - uv.y; float vx = dot(v.xz, g); float vs = dot(v.xz, f); float hit = s - vs / max(v.y, 0.03) * lamp_row.y; float o = 0.0; float al = r * r; float a2 = al * al;
	for (int k = 0; k < 2; k++) {
		float sg = k == 0 ? -1.0 : 1.0; float q = float(k) * lamp_row.x * 0.5; float cell = (hit - q) / lamp_row.x + 0.5; float sl = (floor(cell) * lamp_row.x) + q; float soft = smoothstep(0.5, 0.22, abs(fract(cell) - 0.5)); vec3 l = vec3(sg * lamp_row.z - uv.x, lamp_row.y, sl - s); float d = length(l); l /= d;
		vec3 h = normalize(l + vec3(vx, v.y, vs)); float x = h.y * h.y * (a2 - 1.0) + 1.0; float fr = 0.04 + 0.96 * pow(1.0 - max(dot(h, l), 0.0), 5.0);
		o += min(a2 / (PI * x * x) * fr * 0.25 / max(max(v.y, 0.12), l.y), 6.0) * l.y * smoothstep(mix(150.0, 420.0, wet_level), mix(60.0, 160.0, wet_level), d) * soft;
	}
	o *= lamp_row.w * (1.0 + 0.4 * wet_level); return mix(min(o, 2.5), 0.75 * o / (o + 0.75), smoothstep(0.0, 0.3, wet_level)) * clamp(fw * 1.2, 0.0, 1.0);
}
#endif

float hash(float x) { return fract(sin(x * 91.7) * 4375.5); }

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m, inout vec3 na) {
	float d = uv.x; float s = 1.0 - uv.y; /* glTF dreht V um */ float ad = abs(d);
#ifdef BAKED
	if (night > 0.5) { // Quest: gleicher Asphalt mit drei Texturen
		float k = d - uv2.x; float road = smoothstep(hw + 0.02, hw - 0.02, ad); bool in_pit = d > 0.0 && mod(s - pit.x, track_len) < pit.y;
		float fine = dot(to_lin(texture(tex, wp.xz * 0.9).rgb), vec3(0.333)) * 8.0; vec4 dt = texture(detail, wp.xz / 16.0); vec4 s2 = texture(detail, vec2(d * 0.71 + 0.3, s * 0.0083));
		c = vec3(0.092, 0.094, 0.101) * (0.16 + fine * 0.86) * (0.78 + 0.44 * dt.b) * (0.86 + 0.28 * dt.g) * (0.74 + 0.4 * lm.b);
		c = min(c, vec3(0.30)) * mix(1.25, 0.92 + 0.16 * hash(floor(s / 190.0)), road); r = 0.64 - 0.14 * dt.b; m = 0.0; gl = 0.45 + fine * 0.55;
		float lane = exp(-k * k * 0.30) * 0.55 + 0.45 * (exp(-pow(k - 0.8, 2.0) * 7.0) + exp(-pow(k + 0.8, 2.0) * 7.0)); float rb = road * clamp(lane * (0.45 + 0.9 * smoothstep(0.30, 0.70, s2.b)), 0.0, 1.0); rb = max(rb, road * smoothstep(0.58, 0.80, s2.b) * 0.40 * exp(-k * k * 0.06));
		c = mix(c, vec3(0.030, 0.0296, 0.030) * (0.6 + fine * 0.5), rb * 0.78); r = mix(r, 0.42, rb * 0.8);
		float edge = smoothstep(hw - 1.8, hw, ad) * road; float dust = clamp((edge * 0.5 + (1.0 - road) * 0.75) * smoothstep(0.35, 0.75, dt.b * 0.6 + s2.b * 0.4), 0.0, 1.0); c = mix(c, dust_col * (0.5 + fine * 0.6), dust * 0.5); r = mix(r, 0.9, dust);
		float cr = dt.r * (0.4 + 0.6 * lm.b); c *= 1.0 - 0.55 * cr; c *= 1.0 - 0.4 * road * max(line(d, 0.15, 0.018), line(d, -3.6, 0.018));
		if (ad > hw && !in_pit) {
			float q = (ad + s * 0.6) / 7.0; float aa = fwidth(q); float sr = smoothstep(0.5 - aa, 0.5 + aa, abs(fract(q) - 0.5) * 2.0); vec3 p = d < 0.0 ? mix(vec3(0.012, 0.060, 0.26), vec3(0.015, 0.24, 0.30), sr) : mix(vec3(0.42, 0.022, 0.016), vec3(0.30, 0.016, 0.014), sr);
			float wear = smoothstep(0.30, 0.62, dt.b * 0.55 + fine * 0.35) * (1.0 - 0.8 * cr); float in_ = smoothstep(hw + 2.2, hw + 2.24, ad); c = mix(c, p * (0.6 + fine * 0.4), in_ * (0.45 + 0.5 * wear)); r = mix(r, 0.55, in_ * wear);
		}
		float w = line(ad, hw - 0.14, 0.075); if (in_pit) { w = max(w, line(ad, hw + 2.4, 0.06)); if (mod(s - pit.z, track_len) < pit.w) w = max(w, max(line(d, hw + 5.6, 0.06), line(d, hw + 10.6, 0.06))); }
		c = mix(c, vec3(0.62, 0.62, 0.60), w * (0.92 - 0.6 * smoothstep(0.45, 0.8, dt.b))); return;
	}
#endif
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
