shader_type spatial;
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded, cull_disabled;
#else
render_mode ambient_light_disabled, cull_disabled;
#endif
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
uniform float sway = 0.0;
varying vec3 lit;
varying vec3 sun;

void vertex() {
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.21 + w.z * 0.17) * sway * VERTEX.y;
	float d = dot(n, sun_dir); vec3 v = normalize(w - CAMERA_POSITION_WORLD);
	float back = pow(max(dot(v, sun_dir), 0.0), 4.0) * 0.5; // durchscheinendes Laub gegen die Sonne
	sun = sun_col * (clamp(d * 0.65 + 0.35, 0.0, 1.0) * 0.75 + vec3(1.2, 1.0, 0.4) * back);
	lit = hemi(n) * 0.85;
}

void fragment() {
	vec4 t = texture(tex, UV); vec3 c = to_lin(t.rgb) * COLOR.rgb;
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.38;
#ifdef BAKED
	ALBEDO = to_out(c * (lit + sun));
#else
	NORMAL = VIEW; ALBEDO = c; EMISSION = c * lit; ROUGHNESS = 1.0; SPECULAR = 0.0;
#endif
}

#ifndef BAKED
void light() { DIFFUSE_LIGHT += sun * mix(0.18, 1.0, ATTENUATION); }
#endif
