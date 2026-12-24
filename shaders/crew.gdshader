shader_type spatial;
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded;
varying vec3 lit;
void vertex() { vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL); lit = hemi(n) + flood_lit(n, flood_at(p.xz)) + sun_col * max(dot(n, sun_dir), 0.0) + vec3(0.05); }
#endif
// Mechaniker: Stoff, Handschuhe, Schuhe, Helm. Alpha der Farbe = Teamfarbe
uniform sampler2D col : source_color, filter_linear_mipmap_anisotropic;
#ifndef BAKED
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic;
#endif
uniform sampler2D orm : filter_linear_mipmap;
uniform vec3 team = vec3(0.8, 0.045, 0.012); // linear
uniform float civil = 0.0; // 1 = Arbeitskleidung ohne Schriftzug und Streifen
void fragment() {
	vec4 t = texture(col, UV); vec3 o = texture(orm, UV).rgb; float cloth = smoothstep(0.6, 0.8, o.g);
	if (civil > 0.5) { float mark = smoothstep(0.16, 0.30, dot(t.rgb, vec3(0.333))); t = mix(t, vec4(vec3(0.02), 1.0), mark); }
	ALBEDO = mix(t.rgb, team * mix(0.95, 0.55, cloth), t.a); 
#ifdef BAKED
	ALBEDO = to_out(mix(to_lin(t.rgb), team * mix(0.95, 0.55, cloth), t.a) * lit * mix(0.4, 1.0, o.r));
#else
	NORMAL_MAP = texture(nor, UV).rgb; NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = o.g; SPECULAR = mix(0.5, 0.25, cloth); AO = o.r; AO_LIGHT_AFFECT = 0.35; RIM = cloth * 0.12; RIM_TINT = 0.6;
#endif
}
