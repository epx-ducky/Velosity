// Gemeinsame Lichtwerte. Quest (Compatibility): alles unbeleuchtet mit gebackenem Licht.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#ifndef BAKED
#define BAKED
#endif
#endif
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

// Masten aus und Scheinwerfer an (Nachtfahrt der Story). Sonst 1 und keine Lichtkegel
global uniform float night_k;
global uniform vec4 beam_a; // xy Ort, zw Richtung eines Autos auf der Karte
global uniform vec4 beam_b;

vec3 hemi(vec3 n) { return mix(bounce_col, sky_col, n.y * 0.5 + 0.5) * mix(0.30, 1.0, night_k); }

#ifdef BAKED
// Quest bei Nacht: gebackenes Flutlicht aus tools/build_quest_light.py. RGB = mittlere Lichtrichtung, A = Wurzel der Menge
uniform sampler2D flood : repeat_disable, filter_linear;
uniform vec4 flood_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float flood_on = 0.0;
const vec3 LAMP_COL = vec3(1.0, 0.955, 0.88);

// Lichtkegel eines Autos: weit und hell voraus, zu den Seiten weich
vec4 beam(vec2 p, vec4 b) {
	vec2 v = p - b.xy; float far = dot(v, b.zw); float side = dot(v, vec2(-b.w, b.z)) / (1.6 + max(far, 0.0) * 0.30); if (far < 0.0 || far > 130.0) return vec4(0.0);
	float a = exp(-side * side * 1.4) * smoothstep(1.0, 7.0, far) * (1.0 - far / 130.0) * (0.35 + 26.0 / (12.0 + far)); vec2 back = -normalize(v); return vec4(normalize(vec3(back.x, 0.55, back.y)) * a, a) * 3.2;
}

vec4 flood_at(vec2 p) {
	if (flood_on < 0.5) return vec4(0.0, 1.0, 0.0, 0.0);
	vec4 t = textureLod(flood, (p - flood_rect.xy) / flood_rect.zw, 0.0); vec4 f = vec4(t.rgb * 2.0 - 1.0, t.a * t.a * 9.0);
	if (night_k < 0.99) { f.w *= night_k; vec4 g = beam(p, beam_a) + beam(p, beam_b); f.xyz = normalize(f.xyz * f.w + g.xyz + vec3(0.0, 1e-3, 0.0)); f.w += g.w; }
	return f;
}
vec3 flood_lit(vec3 n, vec4 f) { return LAMP_COL * f.w * (max(dot(n, f.xyz), 0.0) + 0.07); }
#endif
