shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Bewegungsunschärfe aus der Kamerafahrt, Vignette, Korn. Eigenes Auto und Autos voraus bleiben scharf.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform mat4 to_prev; // aktueller Sichtraum -> Clipraum des letzten Bildes
uniform float amount = 0.5;
uniform float rush = 0.0; // Tempogefühl 0 bis 1: dunklerer Rand
uniform vec4 car0; uniform vec4 car1; uniform vec4 car2; // Sichtraum, w = Radius
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r); vec4 p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0); p.xyz /= p.w;
	vec4 q = to_prev * vec4(p.xyz, 1.0); vec2 vel = (SCREEN_UV - (q.xy / q.w * 0.5 + 0.5)) * amount; vel *= min(1.0, 0.045 / max(length(vel), 1e-5));
	vel *= smoothstep(3.5, 7.0, length(p.xyz)); vel *= smoothstep(0.75, 1.1, length(p.xyz - car0.xyz) / car0.w) * smoothstep(0.75, 1.1, length(p.xyz - car1.xyz) / car1.w) * smoothstep(0.75, 1.1, length(p.xyz - car2.xyz) / car2.w);
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))); vec3 c = vec3(0.0); float w = 0.0;
	for (int i = 0; i < 9; i++) { vec2 uv = SCREEN_UV - vel * ((float(i) + n) / 9.0 - 0.5); float z = texture(depth, uv).r; vec4 k = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, z, 1.0); float g = i == 4 || -k.z / k.w > 3.5 ? 1.0 : 0.0; c += textureLod(screen, uv, 0.0).rgb * g; w += g; }
	vec2 e = SCREEN_UV - 0.5; c = c / w * (1.0 - dot(e, e) * (0.75 + 0.45 * rush));
	float g = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5; ALBEDO = max(c * (1.0 + g * 0.05), vec3(0.0));
}
