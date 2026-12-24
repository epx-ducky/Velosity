shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;
// Wasserfall: Schleier ziehen nach unten, UV.y in Metern
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
void fragment() {
	float x = UV.x; float y = 1.0 - UV.y; float t = TIME; // glTF dreht V um
	float a = texture(detail, vec2(x * 0.9, y * 0.030 - t * 0.33)).b; float b = texture(detail, vec2(x * 2.3 + 0.4, y * 0.055 - t * 0.52)).b; float w = smoothstep(0.30, 0.72, a * 0.55 + b * 0.45);
	float fx = fract(x); float edge = smoothstep(0.0, 0.22, fx + (b - 0.5) * 0.15) * smoothstep(1.0, 0.78, fx + (a - 0.5) * 0.15);
	ALBEDO = mix(vec3(0.42, 0.52, 0.58), vec3(0.88, 0.92, 0.95), w); ALPHA = clamp(edge * (0.35 + 0.65 * w), 0.0, 0.95); ROUGHNESS = 1.0;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * 0.6; }
