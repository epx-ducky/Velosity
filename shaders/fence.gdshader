shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "light.gdshaderinc"
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.55, 0.55, 0.57);

#ifdef BAKED
varying float near;
void vertex() { near = clamp(0.12 + flood_at((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz).w * 0.22 + sun_col.r * 0.2, 0.0, 1.0); }
void fragment() { ALBEDO = tint * sqrt(near); ALPHA = texture(tex, UV).a * 0.8; }
#else
void fragment() { ALBEDO = tint; ALPHA = texture(tex, UV).a * 0.8; }
#endif
