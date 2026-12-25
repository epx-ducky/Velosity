shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Tropfen auf dem Helmvisier. scripts/visor.gd schreibt nur neue Tropfen in die Lage der Instanz, den Weg rechnet der Shader aus zwei Summen:
// flow = Fahrtwind seit Beginn (treibt nach außen), sag = Zeit ohne Wind (läuft nach unten). Spalte 0 (Ort x, y, Größe), Spalte 1 (flow, Uhr, Zufall), Spalte 2 (sag)
#include "light.gdshaderinc"
#ifndef BAKED
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif
uniform float flow = 0.0;
uniform float sag = 0.0;
uniform float now = 0.0;
uniform float wind = 0.0; // Fahrtwind in diesem Moment: zieht die Tropfen lang
uniform float clear = 1.0; // 0 unter dem Tunneldach zählt nicht, nur zum Ausblenden
uniform vec3 tone = vec3(0.4);
uniform float red = 0.0; // Rücklicht des Autos voraus
varying vec2 l; // Ort im Tropfen, in Radien, x in Laufrichtung
varying vec3 k; // Länge der Spur, Zufall, Deckung
varying vec2 up; // oben, im Tropfen gemessen
const float D = 0.9; // Meter vor dem Kopf: in der Brille angenehm für die Augen
const vec2 MID = vec2(0.0, -0.10); // hier trifft der Wind auf
void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz; vec3 b = MODEL_MATRIX[1].xyz; float w = max(flow - b.x, 0.0); float age = now - b.y; float big = clamp(a.z / 0.03, 0.0, 1.0); float hold = mix(0.75, 1.6, big);
	vec2 from = a.xy - MID; float r0 = length(from); vec2 dir = from / max(r0, 1e-4); float r = (0.22 + r0) * exp(hold * w) - 0.22; float down = (sag - MODEL_MATRIX[2].x) * (0.004 + 0.045 * big * big); vec2 p = MID + dir * r; p.y -= down;
	float on = smoothstep(0.0, 0.05, age) * smoothstep(1.9, 1.35, r) * (1.0 - smoothstep(11.0, 17.0, age + 5.0 * b.z)) * clear;
	if (on <= 0.0 || a.z <= 0.0 || age < 0.0) { VERTEX = vec3(0.0, 0.0, 9.0); }
	else {
		float push = hold * wind * (0.22 + r); vec2 way = normalize(dir * (push + 0.0005) - vec2(0.0, 0.012 * big * big) * (1.0 - min(wind, 1.0))); float size = a.z * exp(-0.30 * w) * mix(0.5, 1.0, smoothstep(0.0, 0.10, age)); float len = min(((r - r0) * 0.7 + down * 0.8) / size, 1.0 + 7.0 * min(push, 1.0) + 2.5 * big);
		l = vec2(mix(-1.0 - len, 1.15, VERTEX.x + 0.5), VERTEX.y * 2.3); vec2 side = vec2(-way.y, way.x); p += (way * l.x * (1.0 + 0.5 * min(push, 1.0)) + side * l.y) * size;
		k = vec3(max(len, 0.01), b.z, on); up = vec2(way.y, side.y); VERTEX = vec3(p * D, -D);
	}
}
void fragment() {
	float th = atan(l.y, l.x); float d = length(l) * (1.0 + 0.09 * sin(th * 2.0 + k.y * 40.0) + 0.05 * sin(th * 3.0 + k.y * 90.0)); float head = smoothstep(1.0, 0.60, d);
	float t = clamp(-l.x / k.x, 0.0, 1.0); float wide = 0.42 * (1.0 - t); float tail = l.x < 0.0 ? smoothstep(wide, wide * 0.35, abs(l.y + 0.12 * sin(l.x * 2.3 + k.y * 30.0))) * (1.0 - t) * 0.55 : 0.0;
	float on = max(head, tail) * k.z; vec2 n = head > 0.02 ? l * min(1.0, 1.0 / max(d, 0.6)) : vec2(0.0, l.y / 0.42); float ny = dot(n, up); float nx = dot(n, vec2(up.y, -up.x));
	float rim = smoothstep(0.50, 1.0, d); float shine = smoothstep(0.34, 0.0, length(vec2(nx, ny) - vec2(-0.30, 0.42))) * head; vec3 lens = mix(tone * 1.35, tone * 0.10, smoothstep(-0.65, 0.65, ny)); // ein Tropfen zeigt die Welt kopfüber: Himmel unten, Straße oben
	vec3 glow = tone * shine * 2.2 + vec3(0.9, 0.03, 0.015) * red * smoothstep(0.9, 0.1, abs(ny - 0.1)) * (0.35 + 0.65 * rim);
#ifdef BAKED
	ALBEDO = to_out(lens * (1.0 - 0.45 * rim) + glow); ALPHA = on * (0.42 + 0.30 * rim + 0.4 * shine);
#else
	vec3 c = textureLod(screen, clamp(SCREEN_UV - vec2(nx, -ny) * (0.05 + 0.10 * head), 0.004, 0.996), 2.0).rgb; ALBEDO = mix(c, lens, 0.28) * (1.0 - 0.45 * rim) + glow * 0.8; ALPHA = min(on * 1.05, 0.96);
#endif
}
