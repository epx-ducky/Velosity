shader_type spatial;
// Mechaniker: Stoff, Handschuhe, Schuhe, Helm. Alpha der Farbe = Teamfarbe
uniform sampler2D col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap;
uniform vec3 team = vec3(0.8, 0.045, 0.012); // linear
void fragment() {
	vec4 t = texture(col, UV); vec3 o = texture(orm, UV).rgb; float cloth = smoothstep(0.6, 0.8, o.g);
	ALBEDO = mix(t.rgb, team * mix(0.95, 0.55, cloth), t.a); NORMAL_MAP = texture(nor, UV).rgb; NORMAL_MAP_DEPTH = 1.15;
	ROUGHNESS = o.g; SPECULAR = mix(0.5, 0.25, cloth); AO = o.r; AO_LIGHT_AFFECT = 0.35; RIM = cloth * 0.12; RIM_TINT = 0.6;
}
