shader_type spatial;
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded, cull_disabled;
varying vec3 lit;
uniform vec2 span = vec2(0.0, 1e6); // sichtbar von, bis
#else
render_mode cull_disabled;
#endif
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; float k = max(VERTEX.y - 6.0, 0.0); VERTEX.x += sin(TIME * 1.1 + w.x + VERTEX.z) * 0.03 * k;
#ifdef BAKED
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL); vec4 f = flood_at(p.xz); lit = hemi(n) + LAMP_COL * f.w * (0.22 + 0.5 * abs(dot(n, f.xyz))) * smoothstep(24.0, 6.0, VERTEX.y) + sun_col * (0.25 + 0.4 * abs(dot(n, sun_dir)));
	float far = distance(w, MAIN_CAM_INV_VIEW_MATRIX[3].xyz); if (far < span.x || far >= span.y) VERTEX = vec3(0.0);
#endif
}
void fragment() { ALBEDO = COLOR.rgb * 2.2; ROUGHNESS = 0.7; SPECULAR = 0.3; BACKLIGHT = COLOR.rgb * 1.5; 
#ifdef BAKED
	ALBEDO = to_out(COLOR.rgb * 2.2 * lit);
#endif
}
