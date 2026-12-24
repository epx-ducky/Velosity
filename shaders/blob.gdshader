shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 q = abs(UV - 0.5) * vec2(3.2, 7.4) - vec2(0.55, 2.35); // weicher Kasten unter dem Auto
	ALBEDO = vec3(0.0); ALPHA = 0.8 * (1.0 - smoothstep(0.0, 0.85, length(max(q, 0.0))));
}
