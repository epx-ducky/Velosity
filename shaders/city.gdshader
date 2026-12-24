shader_type spatial;
// Fassaden: UV in Metern, UV2 = Zufallswert, Höhe
varying vec3 base;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() { base = COLOR.rgb; }
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y); float hh = 1.0 - UV2.y; // glTF dreht V um
	float s = floor(UV2.x * 97.0); vec2 cell = vec2(2.6 + mod(s, 3.0) * 0.7, 3.4); vec2 q = uv / cell; vec2 id = floor(q); vec2 f = fract(q); vec2 a = fwidth(q);
	float win = smoothstep(0.12 - a.x, 0.12 + a.x, f.x) * smoothstep(0.88 + a.x, 0.88 - a.x, f.x) * smoothstep(0.28 - a.y, 0.28 + a.y, f.y) * smoothstep(0.85 + a.y, 0.85 - a.y, f.y);
	float r = h(id + s); float office = step(0.6, UV2.x); float row = h(vec2(id.y, s * 3.1)); float on = step(mix(0.74, 0.45, office * step(0.55, row)), r);
	float far = smoothstep(0.5, 1.2, max(a.x, a.y)); float lum = mix(win * on * (0.4 + 0.9 * h(id * 1.7 + s)), 0.13, far);
	vec3 col = mix(vec3(1.0, 0.62, 0.28), vec3(0.75, 0.88, 1.0), step(0.72, h(vec2(id.y * office + r * (1.0 - office), s))));
	vec3 e = col * lum * 0.9; float facade = hh > 1.5 ? 1.0 : 0.0;
	if (hh > 60.0 && UV2.x > 0.35) { float y = uv.y - 40.0 * UV2.x; e += vec3(0.25, 0.55, 1.0) * 1.2 * smoothstep(1.4, 0.7, abs(y - hh + 2.0)); } // Lichtkante am Dach
	ALBEDO = mix(base * 0.3, vec3(0.02), win * facade); ROUGHNESS = mix(0.8, 0.15, win * facade); EMISSION = e * facade + base * 0.018 * smoothstep(40.0, 0.0, uv.y - 40.0 * UV2.x) * facade;
}
