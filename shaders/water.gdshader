shader_type spatial;
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded;
#else
render_mode specular_schlick_ggx;
#endif
// Hafenbecken: ruhige Wellen, spiegelt Himmel und Lichter
uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep = vec3(0.004, 0.012, 0.020);
uniform float sunlit = 0.0;
varying vec3 wp;
float wave(vec2 p, float t) { return sin(p.x * 0.9 + t) * 0.5 + sin(dot(p, vec2(0.5, 1.1)) * 1.7 - t * 1.3) * 0.3 + sin(dot(p, vec2(-0.8, 0.7)) * 3.1 + t * 1.9) * 0.2; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz; float e = 0.12; float t = TIME * 0.9; float far = clamp(1.0 - length(fwidth(p)) * 0.5, 0.06, 1.0); vec2 q = p + vec2(sin(p.y * 0.13), cos(p.x * 0.11)) * 2.0; float h = wave(q, t);
	vec2 g = vec2(wave(q + vec2(e, 0.0), t) - h, wave(q + vec2(0.0, e), t) - h) / e * 0.055; vec2 s = texture(detail, p / 7.0 + TIME * 0.012).bg + texture(detail, p.yx / 11.0 - TIME * 0.009).bg - 1.0; g += s * 0.10;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x * far, 1.0, -g.y * far)), 0.0)).xyz); ALBEDO = deep; ROUGHNESS = mix(0.22, 0.07, far); SPECULAR = 0.6; METALLIC = 0.0;
#ifdef BAKED
	vec3 n = normalize(vec3(-g.x * far, 1.0, -g.y * far)); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); vec3 r = reflect(-v, n); float f = 0.03 + 0.97 * pow(1.0 - max(dot(n, v), 0.0), 5.0); r.y = abs(r.y);
	vec3 sky = mix(sky_col * 1.4 + vec3(0.05, 0.03, 0.015), sky_col * 0.5, sqrt(r.y)); vec2 c = floor(r.xz * 26.0 + wp.xz * 0.01); float li = step(0.86, fract(sin(dot(c, vec2(12.99, 78.23))) * 43758.5)) * smoothstep(0.22, 0.02, r.y); // Lichter der Stadt
	ALBEDO = to_out(deep + (sky + vec3(1.0, 0.65, 0.3) * li * 0.9 + sun_col * sunlit * pow(max(dot(r, sun_dir), 0.0), 200.0) * 4.0) * f);
#endif
}
