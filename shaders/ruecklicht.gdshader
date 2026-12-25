shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Lichthof um Rücklichter und Scheinwerfer: weithin zu sehen, bleibt auch in der Ferne einige Bildpunkte groß. UV = Ecke, COLOR = Farbe, NORMAL = Richtung, in die die Lampe leuchtet
#include "light.gdshaderinc"
uniform float brake = 0.0;
uniform float power = 1.0;
varying float face;

void vertex() {
	vec4 p = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); vec3 n = normalize(mat3(MODELVIEW_MATRIX) * NORMAL); float far_ = length(p.xyz); face = smoothstep(0.15, 0.8, dot(n, -p.xyz / far_)); float red = step(COLOR.b, 0.5);
	float size = max(0.34 + 0.20 * brake * red, far_ * 0.0085); p.xyz *= 1.0 - 0.45 / max(far_, 1.0); p.xy += (UV - 0.5) * 2.0 * size; POSITION = PROJECTION_MATRIX * p;
	face *= power * mix(1.0, mix(0.8, 1.9, brake), red) * smoothstep(1.0, 7.0, far_);
}

void fragment() { float r = length(UV - 0.5) * 2.0; float g = exp(-r * r * 26.0) * 1.6 + 0.20 * exp(-r * 4.2) * smoothstep(1.0, 0.6, r); ALBEDO = to_out(COLOR.rgb * g * face); }
