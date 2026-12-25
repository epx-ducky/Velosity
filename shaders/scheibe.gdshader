shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
// Windschutzscheibe: Schmutz, Regentropfen, Wischer. Rechnet ohne Bildschirmtextur, läuft daher auch auf der Quest.
#include "light.gdshaderinc"
uniform float rain = 0.0; // 0 trocken bis 1 starker Regen
uniform float speed = 0.0; // Fahrtwind in m/s: Tropfen laufen erst nach unten, dann nach oben
uniform float dirt = 0.25;
uniform float dark = 1.0;
uniform float sunlit = 0.0;
uniform float clock = 0.0; // Zeit in s, läuft aus dem Skript
uniform vec3 sky_top = vec3(0.05, 0.06, 0.09);
uniform vec3 sky_hor = vec3(0.35, 0.31, 0.27);
uniform float drift = 0.0; // so weit sind die Tropfen schon gelaufen, m
// Wischer: Drehpunkt und Ebene im Raum des Autos, Reichweite innen/außen, Winkel über alles, Dauer eines Hin und Hers, Zeit im Takt
uniform vec3 pivot = vec3(0.0);
uniform vec3 axis_u = vec3(1.0, 0.0, 0.0);
uniform vec3 axis_v = vec3(0.0, 1.0, 0.0);
uniform vec4 blade = vec4(0.12, 0.72, 1.6, 1.3);
uniform float beat = -1.0; // unter 0: Wischer aus
varying vec3 lp;
varying vec3 ln;

void vertex() { lp = VERTEX; ln = NORMAL; }

vec2 h22(vec2 p) { vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973)); a += dot(a, a.yzx + 33.33); return fract((a.xx + a.yz) * a.zy); }

// Eine Lage Tropfen: xy = Neigung der Oberfläche, z = Deckung
vec3 drops(vec2 p, float cell, float fill, float life) {
	vec2 q = p / cell; vec2 id = floor(q); vec2 h = h22(id); vec2 g = h22(id + 71.3); float ph = fract(g.x + clock / life); // jede Zelle bekommt alle paar Sekunden einen neuen Tropfen
	float r = (0.16 + 0.26 * h.y) * smoothstep(0.0, 0.08, ph) * step(g.y, fill); vec2 d = fract(q) - 0.5 - (h - 0.5) * 0.5; d.y *= 1.0 - 0.25 * h.x; float l = length(d);
	if (l > r || r < 0.01) return vec3(0.0);
	return vec3(d / r, smoothstep(r, r * 0.75, l));
}

void fragment() {
	vec3 d = lp - pivot; vec2 w = vec2(dot(d, axis_u), dot(d, axis_v)); float rad = length(w); float an = atan(w.y, w.x); float swept = smoothstep(blade.x - 0.02, blade.x + 0.02, rad) * smoothstep(blade.y + 0.01, blade.y - 0.01, rad) * smoothstep(-0.03, 0.02, an) * smoothstep(blade.z + 0.03, blade.z - 0.01, an);
	float age = 9.0;
	if (beat >= 0.0) { float ta = acos(clamp(1.0 - 2.0 * an / blade.z, -1.0, 1.0)) / TAU * blade.w; float a1 = mod(beat - ta, blade.w); float a2 = mod(beat + ta, blade.w); age = mix(9.0, min(a1, a2), swept); }
	float smear = 0.5 + 0.5 * sin(rad * 210.0 + sin(rad * 47.0) * 3.0); vec3 v = normalize(VIEW); float nv = abs(dot(normalize(NORMAL), v));
	float film = dirt * mix(0.085, 0.030 + 0.030 * smear, swept) * (1.0 + 0.8 * sunlit); vec3 up_ = (INV_VIEW_MATRIX * vec4(-v, 0.0)).xyz; vec3 far_ = mix(sky_hor, sky_top, clamp(up_.y * 2.0, 0.0, 1.0));
	vec3 c = mix(vec3(0.16, 0.15, 0.13), sky_hor, 0.6) * mix(0.55, 1.0, sunlit); float a = film + 0.05 * pow(1.0 - nv, 4.0);
	if (rain > 0.0) {
		float fresh = clamp(age / 1.1, 0.0, 1.0); vec2 p = abs(ln.x) > 0.6 ? vec2(lp.y * 1.2, -lp.z) : vec2(lp.x, -lp.z * 0.9 + lp.y); vec2 run = p + vec2(0.0, -drift);
		vec3 k = drops(p, 0.0075, rain * 0.75 * fresh, 2.6); vec3 m = drops(p + 3.7, 0.0135, rain * 0.40 * fresh * fresh, 3.4); vec3 b = drops(vec2(run.x + sin(run.y * 17.0) * 0.004, run.y * 0.45) + 9.1, 0.015, rain * 0.30 * fresh, 5.0); // laufende Tropfen sind lang gezogen
		vec3 o = b.z > 0.0 ? b : m.z > 0.0 ? m : k; float edge = dot(o.xy, o.xy); float t = clamp(0.5 - o.y * 0.75, 0.0, 1.0); // im Tropfen steht die Welt auf dem Kopf
		vec3 inside = mix(vec3(0.05) + sky_hor * 0.18, sky_top * 0.7 + sky_hor * 0.6, t) * mix(1.25, 0.35, edge * edge) + vec3(0.9, 0.86, 0.78) * smoothstep(0.16, 0.0, length(o.xy - vec2(-0.3, 0.42))) * 0.6;
		float veil = rain * 0.10 * smoothstep(0.0, 1.4, age); // feiner Wasserfilm, streut das Licht
		c = mix(c, sky_hor * 0.8 + 0.03, veil / max(a + veil, 0.001)); a += veil; c = mix(c, inside, o.z); a = mix(a, 0.62, o.z);
		a += 0.35 * smoothstep(0.022, 0.0, age) * swept * float(beat >= 0.0) * 0.4; // Wasserkante am Wischerblatt
	}
	ALBEDO = to_out(c); ALPHA = clamp(a, 0.0, 0.9);
}
