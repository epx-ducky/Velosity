shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Wasserfilm auf dem Visier, zwei Lagen im Wechsel strömen mit dem Wind nach außen. Am Bildschirm verzerrt und verwischt er das Bild dahinter,
// auf der Quest ist er nur ein Schleier mit Lichtkanten, weil dort eine Bildkopie zu teuer wäre
#include "light.gdshaderinc"
#ifndef BAKED
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform float film = 0.0;
uniform float flow = 0.0;
uniform float sag = 0.0;
uniform vec3 tone = vec3(0.4);
uniform float red = 0.0;
varying vec2 p;
void vertex() { p = VERTEX.xy * 3.6; VERTEX = vec3(p * 0.9, -0.9); }
void fragment() {
	vec2 q = p - vec2(0.0, -0.10); float a = fract(flow * 0.6); float b = fract(flow * 0.6 + 0.5); vec2 s = vec2(0.0, sag * 0.03);
	vec3 n = mix(texture(tex, (q + s) * mix(1.15, 0.75, a) * 0.8).rgb, texture(tex, (q + s) * mix(1.15, 0.75, b) * 0.8 + 0.37).rgb, abs(a * 2.0 - 1.0));
	float mid = smoothstep(0.10, 0.80, length(q)); float shine = smoothstep(0.14, 0.42, dot(n.rb - 0.5, vec2(-0.55, 0.83))); // Lichtkanten der Wellen; die Mitte bleibt klarer, damit du noch fahren kannst
#ifdef BAKED
	ALBEDO = to_out(tone * (0.75 + 1.1 * shine) + vec3(0.5, 0.02, 0.01) * red * (1.0 - mid)); ALPHA = film * mix(0.45, 1.0, mid) * (0.15 + 0.45 * shine);
#else
	float thick = smoothstep(0.25, 0.80, n.g + film * 0.25); vec3 c = textureLod(screen, clamp(SCREEN_UV + (n.rb - 0.5) * 0.085 * mix(0.40, 1.0, mid) * (0.3 + thick) * film, 0.002, 0.998), 4.0 * film * thick * mix(0.5, 1.0, mid)).rgb;
	ALBEDO = c * (1.0 - 0.10 * thick * film) + tone * (0.04 * thick + 0.10 * shine) * film; ALPHA = smoothstep(0.02, 0.10, film);
#endif
}
