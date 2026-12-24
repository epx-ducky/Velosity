shader_type spatial;
render_mode cull_disabled;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; float k = max(VERTEX.y - 6.0, 0.0); VERTEX.x += sin(TIME * 1.1 + w.x + VERTEX.z) * 0.03 * k; }
void fragment() { ALBEDO = COLOR.rgb * 2.2; ROUGHNESS = 0.7; SPECULAR = 0.3; BACKLIGHT = COLOR.rgb * 1.5; }
