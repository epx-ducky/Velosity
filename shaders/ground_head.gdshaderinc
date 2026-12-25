#include "light.gdshaderinc"
#ifdef BAKED
#define RINGS 1
#else
#define RINGS 2
#endif
#ifdef BAKED
render_mode unshaded;
#endif
#ifdef BAKED
#define SOFT filter_linear_mipmap // weiche Flecken brauchen auf der Quest keine teure Filterung
#else
#define SOFT filter_linear_mipmap_anisotropic
#endif
uniform sampler2D light_map : repeat_disable, SOFT; // R Sonne, G Himmel, B Rauschen
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 light_rect;
uniform vec3 horizon_col = vec3(0.9, 0.7, 0.5);
uniform vec4 pit = vec4(0.0); // Boxengasse: Anfang, Länge; Garagen: Anfang, Länge
uniform float track_len = 1.0;
uniform sampler2D detail : repeat_enable, SOFT; // R Risse, G Flicken, B Flecken, A Kratzer
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float night = 0.0; // 1 = feine Oberflächen (Bildschirm)
uniform float sunlit = 0.0; // 1 = echte Sonne statt Flutlicht
uniform float hw = 7.0; // halbe Fahrbahnbreite
uniform int soil = 0; // 0 Wüste, 1 Wald, 2 Stadt, 3 Alpen
uniform vec3 dust_col = vec3(0.20, 0.155, 0.105);
uniform vec2 roof = vec2(0.0); // Tunnel: Anfang und Länge in Streckenmetern, dort bleibt es trocken
varying vec3 wp;
varying vec3 wn;
varying float sun_vis;
varying float gloss;
#ifdef BAKED
uniform vec4 lamp_row = vec4(0.0); // Abstand je Seite in m, Lampenhöhe, Querlage der Masten, Stärke
#endif

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
#ifdef DECAL
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(v.xyz * 0.9985, 1.0); // gegen Flimmern leicht zur Kamera ziehen
#endif
}

vec3 tex_lin(vec2 uv) { return to_lin(texture(tex, uv).rgb); }

float line(float d, float c, float w) { float a = fwidth(d); return smoothstep(w + a, w - a, abs(d - c)) * clamp(2.0 * w / max(a, 1e-4), 0.0, 1.0); }

// Wasser auf dem Boden. PAVED (Asphalt, Randstein, Farbe): dunkler, glatter Film und Pfützen. Sonst nur dunkler Boden.
// Rückgabe x = Film, y = Pfütze, zw = Neigung der Tropfenringe
vec4 soak(vec3 lm, vec2 uv, float line_x, float far, inout vec3 c, inout float r, inout float gl, inout float m) {
	if (wet_level < 0.01) return vec4(0.0);
#ifdef PAVED
	float s = 1.0 - uv.y; float w = wet_level; if (roof.y > 0.0) { float q = mod(s - roof.x, track_len); w *= 1.0 - smoothstep(0.0, 9.0, q) * smoothstep(roof.y, roof.y - 9.0, q); }
	float n1 = texture(detail, wp.xz / 47.0).b; float n2 = texture(detail, wp.zx / 13.0 + 0.37).b; float low = n1 * 0.62 + n2 * 0.38; float k = uv.x - line_x;
	low += 0.10 * smoothstep(hw * 0.45, hw, abs(uv.x)) - 0.16 * exp(-k * k * 0.22) * (1.25 - w); // Rand sammelt Wasser, die Ideallinie fahren die Reifen frei
	float film = smoothstep(0.0, 0.40, w) * (0.72 + 0.28 * smoothstep(0.30, 0.60, low)); float pool = smoothstep(0.74 - 0.24 * w, 0.84 - 0.22 * w, low) * smoothstep(0.05, 0.30, w);
	c *= mix(1.0, 0.50, film); c = mix(c, c * 0.62, pool); r = mix(r, mix(0.24, 0.16, w), film); r = mix(r, 0.07, pool); gl = mix(gl, 1.7, film); m *= (1.0 - 0.60 * film) * (1.0 - 0.94 * pool);
	vec2 tilt = vec2(0.0); float near = rain_level * step(0.01, w) * smoothstep(16.0, 4.0, far);
	if (near > 0.01) for (int i = 0; i < RINGS; i++) { // Ringe der Einschläge
		vec2 q = wp.xz * (6.5 + 2.7 * float(i)) + float(i) * 5.3; vec2 id = floor(q); float h = wet_hash(id + float(i) * 11.0); float t = fract(wet_time * (1.5 + h) + h * 7.0); vec2 d = fract(q) - 0.5 - (vec2(h, fract(h * 13.0)) - 0.5) * 0.4; float l = length(d); float wave = l - t * 0.42;
		tilt += d / max(l, 0.02) * sin(clamp(wave * 34.0, -PI, PI)) * (1.0 - t) * step(h, 0.25 + 0.7 * rain_level) * smoothstep(0.5, 0.35, l);
	}
	return vec4(film, pool, tilt * near * (0.07 + 0.14 * pool));
#else
	c = mix(c, mix(vec3(dot(c, vec3(0.333))), c, 0.75) * 0.36, smoothstep(0.0, 0.5, wet_level)); r = mix(r, 0.62, wet_level * 0.7); gl = mix(gl, 0.7, wet_level * 0.6); return vec4(0.0);
#endif
}
