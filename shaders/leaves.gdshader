shader_type spatial;
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded, cull_disabled;
varying vec3 lit;
#else
render_mode cull_disabled, specular_disabled;
#endif
// Bäume und Gras im Sonnenlicht: durchscheinendes Laub, Wind, Stufen nach Entfernung je Baum. Fernbild dreht sich zur Kamera
#ifdef BAKED
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap; // Bäume stehen aufrecht, die Quest spart sich die schrägen Proben
#else
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
#endif
uniform vec2 span = vec2(0.0, 1e6); // sichtbar von, bis
uniform float sway = 0.0;
uniform float size = 1.0; // Breite des Fernbilds
uniform int kind = 0; // 0 Netz, 1 Fernbild, 2 Gras
uniform vec3 through = vec3(0.9, 1.0, 0.25); // Farbe des durchscheinenden Lichts
varying vec3 tint;
varying vec2 cam_far;
varying vec3 sph;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; float d = distance(o, eye); float r = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5) * 0.12 + 0.94; tint = COLOR.rgb; cam_far = vec2(d, 0.0); sph = vec3(0.0, 1.0, 0.0);
	if (kind == 1) {
		vec3 f = normalize(vec3(eye.x - o.x, 0.0, eye.z - o.z) + 1e-5); vec3 s = vec3(f.z, 0.0, -f.x); float k = length(MODEL_MATRIX[1].xyz); vec3 p = o + s * VERTEX.x * size * length(MODEL_MATRIX[0].xyz) + vec3(0.0, (VERTEX.y * size - 0.3) * k, 0.0); float x = VERTEX.x * 2.0;
		sph = normalize(f * sqrt(max(1.0 - x * x * 0.8, 0.1)) + s * x * 0.9 + vec3(0.0, 0.45, 0.0)); VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	} else {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float a = TIME * 1.4 + w.x * 0.19 + w.z * 0.15; float h = kind == 2 ? VERTEX.y * VERTEX.y * 3.0 : max(VERTEX.y - 1.0, 0.0); VERTEX.x += (sin(a) + 0.4 * sin(a * 2.7 + VERTEX.y)) * sway * h; sph = normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
	if (d < span.x * r || d >= span.y * r) VERTEX = vec3(0.0);
#ifdef BAKED
	lit = hemi(sph) + (sun_col * (clamp((dot(sph, sun_dir) + 0.35) / 1.35, 0.0, 1.0) + 0.12)) * 0.8 + LAMP_COL * flood_at(o.xz).w * 0.3;
#endif
}
void fragment() {
	vec4 t = vec4(vec3(0.085, 0.120, 0.030), 1.0);
	if (kind != 2) { t = texture(tex, UV); vec2 q = UV * vec2(textureSize(tex, 0)); float lod = max(0.0, 0.5 * log2(max(dot(dFdx(q), dFdx(q)), dot(dFdy(q), dFdy(q))))); float a = t.a * (1.0 + lod * 0.22); ALPHA = clamp((a - 0.42) / max(fwidth(a), 0.02) + 0.5, 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.5; }
#ifdef BAKED
	ALBEDO = to_out(kind == 2 ? t.rgb * tint * lit : to_lin(t.rgb) * tint * lit * clamp(dot(tint, vec3(0.4)), 0.25, 1.0));
#else
	ALBEDO = t.rgb * tint; ROUGHNESS = 1.0; NORMAL = normalize((VIEW_MATRIX * vec4(sph, 0.0)).xyz); AO = clamp(dot(tint, vec3(0.4)), 0.25, 1.0);
#endif
}
#ifndef BAKED
void light() {
	float w = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0); float back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 3.0) * 0.9 + 0.12; DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * (vec3(w) + through * back);
}
#endif
