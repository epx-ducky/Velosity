#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded;
#endif
uniform sampler2D light_map : repeat_disable, filter_linear_mipmap_anisotropic; // R Sonne, G Himmel, B Rauschen
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 light_rect;
uniform vec3 horizon_col = vec3(0.9, 0.7, 0.5);
uniform vec4 pit = vec4(0.0); // Boxengasse: Anfang, Länge; Garagen: Anfang, Länge
uniform float track_len = 1.0;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic; // R Risse, G Flicken, B Flecken, A Kratzer
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float night = 0.0; // 1 = feine Oberflächen (Bildschirm)
uniform float sunlit = 0.0; // 1 = echte Sonne statt Flutlicht
uniform float hw = 7.0; // halbe Fahrbahnbreite
uniform int soil = 0; // 0 Wüste, 1 Wald, 2 Stadt, 3 Alpen
uniform vec3 dust_col = vec3(0.20, 0.155, 0.105);
varying vec3 wp;
varying vec3 wn;
varying float sun_vis;
varying float gloss;
uniform float wet = 0.0; // 1 = nasse Straße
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
