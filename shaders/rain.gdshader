shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Fallender Regen: Striche in einem Kasten, der mit dem Kopf mitwandert. Der Fahrtwind legt sie flach und zieht sie lang.
#include "light.gdshaderinc"
uniform vec3 centre = vec3(0.0);
uniform vec3 drift = vec3(0.0); // Weg der Tropfen seit Beginn, auf den Kasten umgebrochen
uniform vec3 rel = vec3(0.0, -9.0, 0.0); // Tempo der Tropfen gegen die Kamera
uniform vec3 box = vec3(16.0, 11.0, 16.0);
uniform vec3 tone = vec3(0.5);
uniform float strength = 1.0;
uniform float expose = 0.014; // Belichtungszeit
varying float a;
void vertex() {
	vec3 q = fract(MODEL_MATRIX[3].xyz + (drift - centre) / box) - 0.5; vec3 p = centre + q * box; vec3 to = CAMERA_POSITION_WORLD - p; float d = length(to);
	float l = clamp(length(rel) * expose, 0.10, 1.5); vec3 dir = normalize(rel); vec3 side = normalize(cross(dir, to / d) + 1e-5); float w = max(0.0024, d * 0.0010);
	vec3 e = abs(q) * 2.0; a = strength * smoothstep(0.7, 1.9, d) * (1.0 - smoothstep(0.75, 1.0, max(e.x, e.z))) * clamp(0.0030 / w, 0.25, 1.0) * mix(1.0, 0.55, clamp((l - 0.1) / 1.4, 0.0, 1.0));
	VERTEX = (VIEW_MATRIX * vec4(p + dir * l * VERTEX.y + side * w * VERTEX.x, 1.0)).xyz; // im Sichtraum, damit auch der Nebel stimmt
}
void fragment() { float f = 1.0 - abs(UV.y * 2.0 - 1.0); ALBEDO = to_out(tone); ALPHA = a * smoothstep(0.0, 0.5, f) * 0.80; }
