shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Bewegungsunschärfe aus der Kamerafahrt, Vignette, Korn. Eigenes Auto und Autos voraus bleiben scharf.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform mat4 to_prev; // aktueller Sichtraum -> Clipraum des letzten Bildes
uniform float amount = 0.5;
uniform float rush = 0.0; // Tempogefühl 0 bis 1: dunklerer Rand
uniform vec4 car0; uniform vec4 car1; uniform vec4 car2; // Sichtraum, w = Radius
uniform float visor = 0.0; // Regentropfen auf dem Visier, 0 = keine
uniform float pace = 0.0; // Tempo 0 bis 1 treibt sie nach außen
uniform float clock = 0.0;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
// Versatz des Bildes durch eine Lage Tropfen, z = Deckung
vec3 drops(vec2 uv, float n, float seed) {
	vec2 q = uv * n; vec2 id = floor(q); float h = h2(id + seed); float t = clock * (0.25 + 0.55 * pace) + h * 13.0; float a = fract(t); float h1 = h2(id + seed + floor(t) * 3.7); if (h1 > visor * 0.42) return vec3(0.0);
	vec2 to = normalize(uv + 1e-4); vec2 d = fract(q) - 0.5 - (vec2(fract(h1 * 91.0), fract(h1 * 47.0)) - 0.5) * 0.5 - to * (a - 0.5) * 0.35 * pace; float al = dot(d, to); float ac = dot(d, vec2(-to.y, to.x)); d = to * al / (1.0 + 1.3 * pace) + vec2(-to.y, to.x) * ac * (1.0 + 0.5 * pace);
	float r = 0.07 + 0.15 * fract(h1 * 29.0); float l = length(d) / r; float on = smoothstep(1.0, 0.75, l) * smoothstep(0.0, 0.05, a) * smoothstep(1.0, 0.7, a); return vec3(-d / r * on, on);
}
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 suv = SCREEN_UV; float wetv = 0.0;
	if (visor > 0.01) { vec2 asp = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0); vec2 p2 = (SCREEN_UV - 0.5) * asp; vec3 k = drops(p2, 11.0, 0.0) + drops(p2, 23.0, 5.0) * 0.6; suv = clamp(SCREEN_UV + k.xy * 0.045, 0.002, 0.998); wetv = k.z; }
	vec3 ndc = vec3(suv * 2.0 - 1.0, texture(depth, suv).r); vec4 p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0); p.xyz /= p.w;
	vec4 q = to_prev * vec4(p.xyz, 1.0); vec2 vel = (suv - (q.xy / q.w * 0.5 + 0.5)) * amount; vel *= min(1.0, 0.045 / max(length(vel), 1e-5));
	vel *= smoothstep(3.5, 7.0, length(p.xyz)); vel *= smoothstep(0.75, 1.1, length(p.xyz - car0.xyz) / car0.w) * smoothstep(0.75, 1.1, length(p.xyz - car1.xyz) / car1.w) * smoothstep(0.75, 1.1, length(p.xyz - car2.xyz) / car2.w);
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))); vec3 c = vec3(0.0); float w = 0.0;
	for (int i = 0; i < 9; i++) { vec2 uv = suv - vel * ((float(i) + n) / 9.0 - 0.5); float z = texture(depth, uv).r; vec4 k = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, z, 1.0); float g = i == 4 || -k.z / k.w > 3.5 ? 1.0 : 0.0; c += textureLod(screen, uv, 0.0).rgb * g; w += g; }
	vec2 e = SCREEN_UV - 0.5; c = c / w * (1.0 + 0.10 * wetv) * (1.0 - dot(e, e) * (0.75 + 0.45 * rush));
	float g = fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5; ALBEDO = max(c * (1.0 + g * 0.05), vec3(0.0));
}
