shader_type sky;
// Himmel für Tag, Abend und blaue Stunde: Verlauf, Sonne, zwei Wolkenschichten. Farben aus data/licht.json
uniform vec3 top = vec3(0.1, 0.25, 0.6);
uniform vec3 horizon = vec3(0.6, 0.7, 0.8);
uniform vec3 glow = vec3(1.0, 0.7, 0.4); // Schein um die Sonne
uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_dark = vec3(0.4);
uniform vec3 ground = vec3(0.1);
uniform vec3 sun = vec3(0.0, 0.5, 0.8);
uniform float disc = 20.0;
uniform float cover = 0.5;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
#include "sky_out.gdshaderinc"
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)), dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233)))) * 43758.5453); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 6; i++) { s += a * n2(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.7; a *= 0.5; } return s; }
uniform float gain = 1.0; // nur Quest: Himmel gegen die höhere Belichtung abdunkeln
void sky() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!AT_CUBEMAP_PASS) { COLOR = grain(texture(RADIANCE, EYEDIR).rgb, FRAGCOORD.xy) + glow * min(disc, 1.0) * smoothstep(0.99985, 0.99993, dot(EYEDIR, normalize(sun))) * step(0.0, EYEDIR.y); } else { // Quest: Wolken nur einmal rechnen
#endif
	vec3 e = EYEDIR; float h = max(e.y, 0.0); float mu = dot(e, normalize(sun)); vec3 c = mix(horizon, top, 1.0 - exp(-h * 3.6)); vec2 f1 = normalize(e.xz + 1e-5); vec2 f2 = normalize(sun.xz + 1e-5); float side = dot(f1, f2) * 0.5 + 0.5;
	c += glow * (0.55 * pow(side, 3.0) * exp(-h * 7.0) + 0.5 * pow(max(mu, 0.0), 12.0) + 1.2 * pow(max(mu, 0.0), 220.0));
	if (e.y > 0.012) {
		vec2 p = e.xz / (e.y + 0.10); float d = fbm(p * 0.9 + 11.0); float cl = smoothstep(1.0 - cover, 1.32 - cover, d + 0.22); float d2 = fbm(p * 0.9 + 11.0 + f2 * 0.22); float lit = clamp(0.55 + (d - d2) * 3.2, 0.0, 1.0); // zur Sonne hin heller
		vec3 cc = mix(cloud_dark, cloud_lit, lit) + glow * 0.9 * pow(max(mu, 0.0), 6.0) * (1.0 - cl * 0.6); float ci = smoothstep(0.45, 0.8, fbm(vec2(p.x * 0.35 + p.y * 0.2, p.y * 1.1) + 40.0)) * 0.30; float fade = smoothstep(0.012, 0.13, e.y);
		c = mix(c, cloud_lit * 0.9 + glow * 0.2, ci * fade); c = mix(c, cc, cl * fade * 0.92);
	}
	c += glow * disc * smoothstep(0.99985, 0.99993, mu) * step(0.0, e.y); COLOR = mix(c, ground, smoothstep(0.0, -0.06, e.y));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR = mix(COLOR, vec3(dot(COLOR, vec3(0.3, 0.6, 0.1))), 0.25); COLOR = 1.055 * pow(max(COLOR * gain, vec3(0.0)), vec3(0.4166667)) - 0.055; } // Ausgabe in sRGB
#endif
}
