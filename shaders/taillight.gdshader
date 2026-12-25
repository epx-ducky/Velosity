shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Schein der Rücklichter durch Gischt und Nebel (CUSTOM.y = 0), ihre Spiegelung auf nasser Straße (1) und die der Karosserie (2, CUSTOM.w = Farbe). CUSTOM.x = Helligkeit, CUSTOM.z = Größe
#include "light.gdshaderinc"
uniform float veil = 0.0; // 0 klare Sicht, 1 dichte Gischt: der Schein wird breiter
uniform vec3 tone = vec3(0.4);
varying vec2 k; // Helligkeit, Art
varying vec3 body;
varying vec2 spot;
varying float low; // läuft zum Boden hin aus, sonst schneidet ihn die Straße hart ab
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; vec3 back = normalize(MODEL_MATRIX[2].xyz); vec3 to = CAMERA_POSITION_WORLD - c; float d = length(to); float seen = smoothstep(0.05, 0.45, dot(to / d, back)); float reach = exp(-d * mix(0.0022, 0.0075, veil));
	if (INSTANCE_CUSTOM.y < 0.5) {
		vec4 p = VIEW_MATRIX * vec4(c + to / d * 0.35, 1.0); p.xy += VERTEX.xy * INSTANCE_CUSTOM.z * (0.40 + 0.9 * veil * smoothstep(3.0, 25.0, d) + d * 0.010); low = (c.y + VERTEX.y * INSTANCE_CUSTOM.z * (0.40 + 0.9 * veil * smoothstep(3.0, 25.0, d) + d * 0.010) - (c.y - INSTANCE_CUSTOM.w)) / INSTANCE_CUSTOM.w; POSITION = PROJECTION_MATRIX * p; k = vec2(INSTANCE_CUSTOM.x * seen * reach, 0.0);
	} else { // Streifen vom Auto zur Kamera hin, wie ihn eine nasse Fläche zieht
		vec3 dir = normalize(vec3(to.x, 0.0, to.z) + 1e-4); vec3 side = vec3(dir.z, 0.0, -dir.x); float h = INSTANCE_CUSTOM.z; float mid = h * length(to.xz) / max(to.y + h, 0.2); vec3 p = c - vec3(0.0, h - 0.035, 0.0) + dir * (mid + VERTEX.y * (1.0 + mid * 0.9)) + side * VERTEX.x * (INSTANCE_CUSTOM.y > 1.5 ? 0.95 : 0.22 + mid * 0.05); p.y += MODEL_MATRIX[2].y / max(length(MODEL_MATRIX[2].xz), 0.1) * dot(p - c, normalize(vec3(back.x, 0.0, back.z)));
		spot = p.xz; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0); k = vec2(INSTANCE_CUSTOM.x * seen * reach * smoothstep(0.02, 0.25, wet_level), INSTANCE_CUSTOM.y); float q = INSTANCE_CUSTOM.w + 0.5; body = pow(vec3(mod(floor(q), 8.0), mod(floor(q / 8.0), 8.0), floor(q / 64.0)) / 7.0, vec3(2.0)) * tone + tone * 0.06;
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q); vec3 o;
	if (k.y < 0.5) o = vec3(1.0, 0.045, 0.02) * (exp(-r * r * 60.0) * 3.2 + exp(-r * r * 9.0) * (0.30 + 0.55 * veil) + 0.10 * pow(max(1.0 - r, 0.0), 2.0)) * smoothstep(1.0, 0.8, r) * smoothstep(0.05, 0.8, low);
	else if (k.y > 1.5) o = body * (1.0 - smoothstep(0.55, 1.0, abs(q.x))) * pow(max(1.0 - abs(q.y), 0.0), 1.2) * 0.06 * smoothstep(1.0, 0.6, q.y);
	else o = vec3(1.0, 0.05, 0.025) * exp(-q.x * q.x * 5.0) * pow(max(1.0 - abs(q.y), 0.0), 1.8) * (1.0 - smoothstep(0.7, 1.0, abs(q.x))) * (0.62 + 0.38 * sin(spot.x * 3.1 + sin(spot.y * 2.3) * 1.7) * sin(spot.y * 2.7 + sin(spot.x * 1.9) * 1.5)); // unruhig wie auf Wasser
#ifndef BAKED
	if (k.y > 0.5) o *= 3.0; // am Bildschirm drückt die Belichtung die Spiegelung sonst weg
#endif
	ALBEDO = to_out(o * k.x);
}
