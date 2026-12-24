// Bauten: Vertexfarbe rgb, alpha = Umgebungsverdeckung, UV2.x = Sonne sichtbar
#include "light.gdshaderinc"
#ifdef BAKED
render_mode unshaded, CULL;
#else
render_mode ambient_light_disabled, CULL;
#endif
#ifdef TEX
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
#endif
varying vec3 lit;

void vertex() {
#ifdef WAVE
	VERTEX.y += (UV.y) * 0.10 * max(0.0, sin(TIME * 5.0 + UV.x * 37.0 + VERTEX.x)) * step(0.4, fract(UV.x * 3.7));
#endif
#ifdef BAKED
	lit = hemi(NORMAL) * COLOR.a + sun_col * max(dot(NORMAL, sun_dir), WRAP) * UV2.x;
#else
	lit = hemi(NORMAL) * COLOR.a;
#endif
}

void fragment() {
	vec3 c = COLOR.rgb;
#ifdef TEX
	vec4 t = texture(tex, UV); c *= to_lin(t.rgb);
#endif
#ifdef CUT
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.45;
#endif
#ifdef BAKED
	ALBEDO = to_out(c * lit);
#else
	ALBEDO = c; EMISSION = c * lit; ROUGHNESS = 0.8; SPECULAR = 0.0;
#endif
}
