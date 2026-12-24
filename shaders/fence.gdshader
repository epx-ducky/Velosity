shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.55, 0.55, 0.57);

void fragment() { ALBEDO = tint; ALPHA = texture(tex, UV).a * 0.8; }
