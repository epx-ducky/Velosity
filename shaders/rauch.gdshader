shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rauch und Dampf aus der Motorhaube. Im Innenraum des Autos wird nichts gezeichnet, nah am Auge wird er durchsichtig.
#include "light.gdshaderinc"
uniform sampler2D puffs : source_color, repeat_disable, filter_linear_mipmap; // zwei mal zwei Wolken
uniform mat4 to_car = mat4(1.0);
uniform vec3 light = vec3(0.5);
uniform vec3 eye = vec3(0.0, 1.0, 0.0); // Auge im Auto: geradeaus bleibt die Sicht freier, sonst verdeckt der Qualm die Strecke
varying vec4 col;
varying vec3 wpos;
varying vec2 cell;

void vertex() {
	mat4 bill = VIEW_MATRIX * mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x; float size = length(MODEL_MATRIX[0].xyz); vec3 v = vec3(VERTEX.x * cos(a) - VERTEX.y * sin(a), VERTEX.x * sin(a) + VERTEX.y * cos(a), 0.0) * size;
	wpos = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * v.x + INV_VIEW_MATRIX[1].xyz * v.y; POSITION = PROJECTION_MATRIX * bill * vec4(v, 1.0); col = COLOR; cell = vec2(float(INSTANCE_ID % 2), float((INSTANCE_ID / 2) % 2));
}

void fragment() {
	vec3 p = (to_car * vec4(wpos, 1.0)).xyz; float d = length(wpos - CAMERA_POSITION_WORLD); // Raum hinter der Scheibe
	if (abs(p.x) < 0.95 && p.y < 1.22 && p.y > 0.5 && p.z > -0.70 + max(p.y - 0.89, 0.0) * 2.4 && p.z < 1.6) discard;
	vec4 t = texture(puffs, (UV + cell) * 0.5); float a = col.a * t.a * smoothstep(0.4, 1.0, d); vec3 to = p - eye; float mid = smoothstep(0.03, 0.22, length(to.xy / max(-to.z, 0.3))); a *= mix(mix(0.25, 0.6, night_k), 1.0, mid); if (a < 0.004) discard;
	vec3 li = light * mix(0.06, 1.0, night_k);
	ALBEDO = to_out(to_lin(t.rgb) * 0.4 * li * col.rgb + li * col.rgb * 0.6); ALPHA = a;
}
