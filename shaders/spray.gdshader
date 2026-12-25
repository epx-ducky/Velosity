shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Gischt der Reifen. Jede Wolke fliegt allein nach ihren Startwerten, die scripts/weather.gd in die Lage der Instanz schreibt:
// Spalte 0 Tempo, Spalte 1 (Beginn, Dauer, Größe), Spalte 2 (Stärke, Takt des Rücklichts, 1 = feine Tropfen am Vorderrad), Ort = Start
#include "light.gdshaderinc"
uniform sampler2D tex : repeat_disable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 tone = vec3(0.5);
uniform vec3 wind = vec3(0.0);
uniform float soft = 1.0; // 1 = weicher Übergang zu festen Flächen, braucht die Tiefe des Bildes
#ifdef BAKED
#define NEAR 2.4
#else
#define NEAR 1.6
#endif
varying vec4 look; // Deckung, rotes Licht, Alter 0 bis 1, Helligkeit
varying vec2 uv;
void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz; vec3 t = MODEL_MATRIX[1].xyz; vec3 k = MODEL_MATRIX[2].xyz; float age = wet_time - t.x; float f = age / max(t.y, 0.01);
	if (age < 0.0 || f >= 1.0) { VERTEX = vec3(0.0, 0.0, 9.0); } // hinter der Kamera
	else {
		float dr = (1.0 - exp(-1.9 * age)) / 1.9; vec3 p = MODEL_MATRIX[3].xyz + v * dr + wind * age - vec3(0.0, mix(0.7, 4.0, k.z) * age * age, 0.0); float d = length(CAMERA_POSITION_WORLD - p);
		float size = t.z * (1.0 + mix(3.6, 1.6, k.z) * sqrt(f)); float h = fract(t.x * 37.7 + k.y * 5.1); float an = (h - 0.5) * 2.2 + age * (h - 0.5); vec2 q = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * VERTEX.xy * vec2(1.0, 0.86);
		look = vec4(k.x * smoothstep(0.0, 0.07, f) * pow(1.0 - f, 1.4) * smoothstep(mix(NEAR, 0.3, k.z), mix(NEAR + 4.4, 0.9, k.z), d), step(fract(wet_time * 4.0 + k.y), 0.5) * exp(-age * 5.0) * (1.0 - k.z), f, 0.85 + 0.3 * h);
#ifdef BAKED
		size = min(size, d * 0.5); // nah vor den Augen kosten große Schichten die Bildrate
#endif
		vec4 e = VIEW_MATRIX * vec4(p, 1.0); e.xy += q * size; VERTEX = look.x < 0.012 ? vec3(0.0, 0.0, 9.0) : e.xyz; // was man nicht sieht, wird nicht gezeichnet
		float c = floor(h * 4.0); uv = (UV + vec2(mod(c, 2.0), floor(c * 0.5))) * 0.5;
	}
}
void fragment() {
	vec4 t = texture(tex, uv); float a = mix(t.g, t.a, soft > 0.5 ? 0.45 : 0.0) * look.x; float lit = mix(t.b, t.r, soft > 0.5 ? 0.45 : 0.0); // G und B ohne einzelne Tropfen: auf der Quest glitzerten sie wie Funken
#ifndef BAKED
	if (soft > 0.5) { vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0); a *= clamp((VERTEX.z - p.z / p.w) / 0.9, 0.0, 1.0); }
#endif
	ALBEDO = to_out(tone * look.w * (0.75 + 0.55 * lit) + vec3(0.9, 0.03, 0.015) * look.y); ALPHA = a;
}
