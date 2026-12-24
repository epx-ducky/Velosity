shader_type spatial;
render_mode specular_schlick_ggx;
// Hafenbecken: ruhige Wellen, spiegelt Himmel und Lichter
uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep = vec3(0.004, 0.012, 0.020);
varying vec3 wp;
float wave(vec2 p, float t) { return sin(p.x * 0.9 + t) * 0.5 + sin(dot(p, vec2(0.5, 1.1)) * 1.7 - t * 1.3) * 0.3 + sin(dot(p, vec2(-0.8, 0.7)) * 3.1 + t * 1.9) * 0.2; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz; float e = 0.12; float t = TIME * 0.9; float far = clamp(1.0 - length(fwidth(p)) * 0.5, 0.06, 1.0); vec2 q = p + vec2(sin(p.y * 0.13), cos(p.x * 0.11)) * 2.0; float h = wave(q, t);
	vec2 g = vec2(wave(q + vec2(e, 0.0), t) - h, wave(q + vec2(0.0, e), t) - h) / e * 0.055; vec2 s = texture(detail, p / 7.0 + TIME * 0.012).bg + texture(detail, p.yx / 11.0 - TIME * 0.009).bg - 1.0; g += s * 0.10;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x * far, 1.0, -g.y * far)), 0.0)).xyz); ALBEDO = deep; ROUGHNESS = mix(0.22, 0.07, far); SPECULAR = 0.6; METALLIC = 0.0;
}
