shader_type spatial;
// Fassaden: UV in Metern, UV2 = Zufallswert, Höhe
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
#endif
uniform bool town = false; // Altstadt: Putz, Fensterläden, Ladenzeile statt glatter Rasterfassade
varying vec3 base;
#ifdef BAKED
#define FARLUM 0.05
#else
#define FARLUM 0.13
#endif
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() { base = COLOR.rgb; }
#ifdef BAKED
float ns(vec2 p) { return clamp(texture(detail, p / 9.0).b * 1.5 - 0.25, 0.0, 1.0); }
#else
float ns(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y); }
#endif
float band(float x, float a, float b, float w) { return smoothstep(a - w, a + w, x) * smoothstep(b + w, b - w, x); }
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y); float hh = 1.0 - UV2.y; // glTF dreht V um
	if (town && hh > 1.5 && hh < 30.0) {
	float s = floor(UV2.x * 97.0); vec2 p = vec2(uv.x, uv.y - 40.0 * UV2.x - 2.0); vec2 cell = vec2(2.15 + mod(s, 4.0) * 0.18, 3.35); p.y -= 4.0; vec2 q = p / cell; vec2 id = floor(q); vec2 f = fract(q); vec2 a = fwidth(q) * 0.7 + 0.002; float far = smoothstep(0.35, 0.9, max(a.x, a.y));
	float door = step(0.0, -p.y); float wx = 0.24 + 0.05 * mod(s, 3.0) * 0.5; float win = band(f.x, wx, 1.0 - wx, a.x) * band(f.y, 0.24, 0.80, a.y) * (1.0 - door); float open = band(f.x, wx + 0.035, 0.965 - wx, a.x) * band(f.y, 0.265, 0.775, a.y) * (1.0 - door);
	float bars = max(band(f.x, 0.485, 0.515, a.x), band(f.y, 0.60, 0.62, a.y)) * (1.0 - far); float glass = open * (1.0 - bars); float r = h(id + s); float on = step(0.66, r);
	float shut = (band(f.x, wx - 0.17, wx - 0.015, a.x) + band(f.x, 1.015 - wx, 1.17 - wx, a.x)) * band(f.y, 0.24, 0.80, a.y) * (1.0 - door) * step(1.0, mod(s, 3.0)); float slat = 0.75 + 0.25 * sin(p.y * 90.0) * clamp(1.0 - a.y * 40.0, 0.0, 1.0);
	float sill = band(f.y, 0.205, 0.24, a.y) * band(f.x, wx - 0.04, 1.04 - wx, a.x) * (1.0 - door); float ledge = band(f.y, 0.0, 0.035, a.y) * step(0.0, p.y);
	float dirt = ns(uv * vec2(0.9, 0.25)) * 0.5 + ns(uv * 3.1) * 0.3 + ns(uv * 13.0) * 0.2; vec3 wall = base * (0.55 + 0.75 * dirt); wall = mix(wall, wall * 0.55, smoothstep(0.24, -0.25, f.y) * smoothstep(wx, wx + 0.1, f.x) * smoothstep(1.0 - wx, 0.9 - wx, f.x) * ns(uv * vec2(6.0, 0.6)) * 0.8);
	vec3 sc = mix(vec3(0.05, 0.11, 0.09), mix(vec3(0.16, 0.06, 0.04), vec3(0.07, 0.09, 0.14), step(0.66, UV2.x)), step(0.33, UV2.x)); vec3 c = mix(wall, sc * slat, shut); c = mix(c, base * 1.5 + 0.05, max(sill, ledge)); c = mix(c, vec3(0.35, 0.33, 0.30), win * (1.0 - open)); c = mix(c, vec3(0.35, 0.33, 0.30), open * bars);
	// Laden: Rahmen, Schaufenster, Markise
	float b = p.x / 4.3; float bx = fract(b); float bid = floor(b); float py = p.y + 4.0; float bw = fwidth(b) + 0.004; float yw = fwidth(py) + 0.01; float shop = door * band(bx, 0.10, 0.90, bw) * band(py, 0.55, 2.75, yw); float lit = step(0.45, h(vec2(bid, s))); float awn = door * band(bx, 0.05, 0.95, bw) * band(py, 2.75, 3.45, yw); vec3 ac = mix(sc * 3.0, vec3(0.5), step(0.5, fract(bx * 9.0)) * (1.0 - smoothstep(0.02, 0.08, bw)) * step(0.4, h(vec2(bid, s + 2.0)))); c = mix(c, c * 0.55, door); c = mix(c, ac, awn);
	// Licht hinter dem Glas: Vorhang, Lampe an der Decke, Möbel als dunkle Kante
	vec2 g = (f - vec2(wx, 0.265)) / vec2(1.0 - 2.0 * wx, 0.51); float cur = smoothstep(0.30, 0.18, abs(g.x - 0.5) * -1.0 + 0.5) * step(0.4, h(id * 2.3 + s)); float room = (0.35 + 0.65 * smoothstep(-0.1, 1.0, g.y)) * (0.7 + 0.6 * exp(-8.0 * length(g - vec2(0.3 + 0.4 * r, 0.95)))) * mix(1.0, 0.55 + 0.25 * sin(g.x * 60.0), cur) * mix(1.0, 0.35, step(g.y, 0.10 + 0.22 * h(id + floor(g.x * 3.0))));
	vec3 wc = mix(vec3(1.0, 0.58, 0.25), vec3(1.0, 0.80, 0.55), h(id * 3.1 + s)); wc = mix(wc, vec3(0.35, 0.55, 1.0), step(0.93, h(id * 5.7 + s))); float lum = mix(glass * on * room * (0.35 + 0.65 * h(id * 1.7 + s)), 0.075, far * (1.0 - door));
	vec3 e = wc * lum * 0.85 + vec3(1.0, 0.74, 0.45) * shop * lit * (0.35 + 0.5 * ns(vec2(p.x * 3.0, py * 2.0))) * 0.9; float gl = max(glass, shop); ALBEDO = mix(c * 0.55, vec3(0.02), gl); ROUGHNESS = mix(0.85, 0.12, gl); EMISSION = e + c * vec3(1.0, 0.72, 0.45) * 0.05 * exp(-max(py, 0.0) * 0.22);
	} else {
	float s = floor(UV2.x * 97.0); vec2 cell = vec2(2.6 + mod(s, 3.0) * 0.7, 3.4); vec2 q = uv / cell; vec2 id = floor(q); vec2 f = fract(q); vec2 a = fwidth(q);
	float win = smoothstep(0.12 - a.x, 0.12 + a.x, f.x) * smoothstep(0.88 + a.x, 0.88 - a.x, f.x) * smoothstep(0.28 - a.y, 0.28 + a.y, f.y) * smoothstep(0.85 + a.y, 0.85 - a.y, f.y);
	float r = h(id + s); float office = step(0.6, UV2.x); float row = h(vec2(id.y, s * 3.1)); float on = step(mix(0.74, 0.45, office * step(0.55, row)), r);
	
#ifdef BAKED
	float far = smoothstep(0.30, 0.75, max(a.x, a.y)); // Fenster unter zwei Bildpunkten verschwimmen, sonst funkelt die ganze Stadt
#else
	float far = smoothstep(0.5, 1.2, max(a.x, a.y));
#endif
	 float lum = mix(win * on * (0.4 + 0.9 * h(id * 1.7 + s)), FARLUM, far);
	vec3 col = mix(vec3(1.0, 0.62, 0.28), vec3(0.75, 0.88, 1.0), step(0.72, h(vec2(id.y * office + r * (1.0 - office), s))));
	#ifdef BAKED
	col = mix(col, vec3(1.0, 0.70, 0.42), far);
	#endif
	vec3 e = col * lum * 0.9; float facade = hh > 1.5 ? 1.0 : 0.0;
	if (hh > 60.0 && UV2.x > 0.35) { float y = uv.y - 40.0 * UV2.x; e += vec3(0.25, 0.55, 1.0) * 1.2 * smoothstep(1.4, 0.7, abs(y - hh + 2.0)); } // Lichtkante am Dach
	ALBEDO = mix(base * 0.3, vec3(0.02), win * facade); ROUGHNESS = mix(0.8, 0.15, win * facade); EMISSION = e * facade + base * 0.018 * smoothstep(40.0, 0.0, uv.y - 40.0 * UV2.x) * facade;
	}
#ifdef BAKED
	ALBEDO = to_out(ALBEDO * (sky_col * 1.1 + vec3(0.015)) + EMISSION);
#endif
}
