shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Lichthof einer Lampe: Scheibe zur Kamera, hell nur von vorn. INSTANCE_CUSTOM.xyz = Leuchtrichtung
uniform float power = 1.0;
varying float k;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; vec3 v = CAMERA_POSITION_WORLD - c; float d = length(v); k = pow(max(dot(v / d, INSTANCE_CUSTOM.xyz) * 0.75 + 0.25, 0.0), 2.0) * smoothstep(8.0, 30.0, d); float size = 5.0 + d * 0.030;
	vec4 p = VIEW_MATRIX * vec4(c + v / d * 1.5, 1.0); p.xy += VERTEX.xy * size; POSITION = PROJECTION_MATRIX * p;
}
void fragment() { vec2 q = UV * 2.0 - 1.0; float r = length(q); float g = exp(-r * r * 9.0) * 0.16 + 0.05 * pow(max(1.0 - r, 0.0), 2.0) + 0.16 * exp(-abs(q.y) * 60.0) * pow(max(1.0 - abs(q.x), 0.0), 3.0); ALBEDO = vec3(1.0, 0.92, 0.80) * g * k * power; }
