// Gemeinsame Lichtwerte. Quest (Compatibility): alles unbeleuchtet mit gebackenem Licht.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#ifndef BAKED
#define BAKED
#endif
#endif
// Wetter, für alle Materialien gleich, setzt scripts/weather.gd: Wasser auf der Strecke, fallender Regen, Uhr in Sekunden
global uniform float wet_level;
global uniform float rain_level;
global uniform float wet_time;
global uniform vec3 wet_sky; // Himmelsfarbe, die der Wasserfilm zurückwirft
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
uniform vec3 sky_col = vec3(0.4);
uniform vec3 bounce_col = vec3(0.1);

// Compatibility liefert Texturfarben in sRGB und erwartet ALBEDO in sRGB, Mobile arbeitet durchgehend linear.
#ifdef BAKED
vec3 to_lin(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 to_out(vec3 c) { return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.4166667)) - 0.055, vec3(0.0)); }
#else
vec3 to_lin(vec3 c) { return c; }
vec3 to_out(vec3 c) { return c; }
#endif

vec3 hemi(vec3 n) { return mix(bounce_col, sky_col, n.y * 0.5 + 0.5); }

#ifdef BAKED
// Quest bei Nacht: gebackenes Flutlicht aus tools/build_quest_light.py. RGB = mittlere Lichtrichtung, A = Wurzel der Menge
uniform sampler2D flood : repeat_disable, filter_linear;
uniform vec4 flood_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float flood_on = 0.0;
const vec3 LAMP_COL = vec3(1.0, 0.955, 0.88);

vec4 flood_at(vec2 p) {
	if (flood_on < 0.5) return vec4(0.0, 1.0, 0.0, 0.0);
	vec4 t = textureLod(flood, (p - flood_rect.xy) / flood_rect.zw, 0.0); return vec4(t.rgb * 2.0 - 1.0, t.a * t.a * 9.0);
}
vec3 flood_lit(vec3 n, vec4 f) { return LAMP_COL * f.w * (max(dot(n, f.xyz), 0.0) + 0.07); }
#endif

float wet_hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }

// Tropfen auf glatten Flächen: xy = Neigung am Rand der Perle, z = Deckung. q in Tropfenbreiten
vec3 beads(vec2 q) {
	vec2 id = floor(q); float h = wet_hash(id); float t = wet_time * 0.35 + h * 9.0; float h2 = wet_hash(id + floor(t) * 7.3); float r = (0.14 + 0.26 * h2) * smoothstep(0.0, 0.12, fract(t)) * step(h2, 0.35 + 0.5 * rain_level);
	vec2 d = fract(q) - 0.5 - (vec2(h2, fract(h2 * 17.0)) - 0.5) * 0.35; float l = length(d); float on = smoothstep(r, r * 0.72, l); return vec3(d / max(r, 0.01) * on, on) * step(0.01, r);
}
