// Bauten: Vertexfarbe rgb, alpha = Umgebungsverdeckung, UV2.x = Sonne sichtbar
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded, CULL;
#else
render_mode CULL;
#endif
#ifdef TEX
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
#endif
#ifdef BAKED
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
#else
uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic;
#endif
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D concrete_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float night = 0.0;
uniform float sunlit = 0.0;
varying vec3 lit;
varying vec3 wp;
varying vec3 wn;

void vertex() {
#ifdef WAVE
	VERTEX.y += (UV.y) * 0.10 * max(0.0, sin(TIME * 5.0 + UV.x * 37.0 + VERTEX.x)) * step(0.4, fract(UV.x * 3.7));
#endif
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL;
#ifdef BAKED
	lit = hemi(NORMAL) * COLOR.a + sun_col * max(dot(NORMAL, sun_dir), WRAP) * UV2.x;
	if (night > 0.5) { // Flutlicht je Eckpunkt
#ifdef WAVE
		lit = (hemi(NORMAL) * 1.2 + flood_at(wp.xz).w * LAMP_COL * 0.10 + vec3(0.02) + sun_col * 0.25 * UV2.x) * 0.6;
#else
		lit = (hemi(NORMAL) + flood_lit(NORMAL, flood_at(wp.xz)) + vec3(0.018, 0.020, 0.026)) * mix(0.3, 1.0, COLOR.a) + sun_col * max(dot(NORMAL, sun_dir), 0.0) * UV2.x;
#endif
	}
#else
	lit = vec3(0.0);
#endif
}

void fragment() {
	vec3 c = COLOR.rgb;
#ifdef TEX
#ifdef WAVE
	vec4 t = texture(tex, UV, night * 0.4);
#else
	vec4 t = texture(tex, UV);
#endif
	c *= to_lin(t.rgb);
#endif
#ifdef CUT
#ifdef BAKED
	c *= smoothstep(0.35, 0.95, t.a); ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.45; // die durchsichtigen Bildpunkte sind weiß: ohne Abdunkeln blitzt der Rand jeder Figur
#else
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.45;
#endif
#endif
#ifdef BAKED
	if (night > 0.5) { // Betonkorn, Schmutzfahnen, Rost
		vec3 a = abs(normalize(wn)); vec2 uv = a.y > 0.7 ? wp.xz : (a.x > a.z ? wp.zy : wp.xy); 
#ifdef WAVE
		c = mix(vec3(dot(c, vec3(0.33))), c, 0.65);
#else
		float drip = texture(detail, vec2((uv.x + uv.y * 0.02) / 3.1, uv.y / 60.0)).b; float grain = texture(detail, uv / 5.0).b;
	#ifdef TEX
		c *= 0.62 + 0.4 * grain; c = mix(c, vec3(0.03, 0.027, 0.024), smoothstep(0.45, 0.85, drip) * 0.55);
	#else
		c *= 0.72 * (0.55 + 0.7 * grain); c = mix(c, vec3(0.045, 0.038, 0.030), smoothstep(0.40, 0.85, drip) * (1.0 - a.y) * 0.55);
	#endif
#endif
	}
	ALBEDO = to_out(c * lit);
#else
	float r = 0.75; float me = 0.0; vec3 n = normalize(wn); vec3 a = abs(n);
	vec2 uv = a.y > 0.7 ? wp.xz : (a.x > a.z ? wp.zy : wp.xy); vec4 d = texture(detail, uv / 9.0); vec4 drip = texture(detail, vec2((uv.x + uv.y * 0.02) / 3.1, uv.y / 60.0));
#ifdef WAVE
	c = mix(vec3(dot(c, vec3(0.33))), c, mix(0.6, 0.8, sunlit)) * mix(0.10, 0.42, sunlit); r = 1.0; n = normalize(n + vec3(0.0, 0.8, 0.0)); // Menge im Halbdunkel statt bunter Figuren
#elif defined(TEX)
	c *= 0.62 + 0.3 * d.b; c = mix(c, vec3(0.03, 0.027, 0.024), smoothstep(0.45, 0.85, drip.b) * 0.55); r = 0.42 + 0.3 * d.b;
#else
	float steel = step(distance(COLOR.rgb, vec3(0.55, 0.57, 0.60)), 0.03); vec3 k = to_lin(texture(concrete, uv * 0.35).rgb); float kl = dot(k, vec3(0.333)) * 3.4;
	c *= 0.72 * mix(clamp(0.35 + 0.65 * kl, 0.0, 1.4), 0.55 + 0.45 * d.b, steel); c = mix(c, vec3(0.045, 0.038, 0.030), smoothstep(0.40, 0.85, drip.b) * (1.0 - a.y) * mix(0.6, 0.3, steel)); c = mix(c, vec3(0.16, 0.085, 0.04) * 0.5, steel * smoothstep(0.55, 0.95, d.b) * 0.35);
	me = steel * 0.8; r = mix(0.80 - 0.15 * d.b, 0.38 + 0.25 * d.b, steel);
	vec3 t2 = texture(concrete_n, uv * 0.35).xyz * 2.0 - 1.0; float fade = clamp(1.0 - fwidth(uv.x) * 6.0, 0.0, 1.0); n = normalize(n + (a.y > 0.7 ? vec3(t2.x, 0.0, -t2.y) : a.x > a.z ? vec3(0.0, t2.y, t2.x) : vec3(t2.x, t2.y, 0.0)) * 0.6 * fade);
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? n : -n, 0.0)).xyz); ALBEDO = c; ROUGHNESS = r; METALLIC = me; SPECULAR = 0.4; AO = COLOR.a; AO_LIGHT_AFFECT = 0.25;
#endif
}
