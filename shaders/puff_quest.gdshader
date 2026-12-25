shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Rauch und Feuer auf der Quest. Viele große Schichten dicht vor den Augen haben die Bildrate halbiert: Eine Wolke wird deshalb nie breiter
// als ihr halber Abstand, und ganz nahe Wolken verschwinden schon im Vertexshader, statt unsichtbar gezeichnet zu werden.
uniform sampler2D tex : source_color, repeat_disable, filter_linear_mipmap;
// So groß wie bisher: Das Standardmaterial lässt die Größe der Teilchen ohne billboard_keep_scale weg.
uniform float tiles = 1.0; // Bilder je Kante im Teilchenbild
void vertex() {
	vec4 e = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0); float d = length(e.xyz); float size = min(1.0, d * 0.5); float near = smoothstep(2.0, 6.0, d); float a = INSTANCE_CUSTOM.x;
	COLOR.a *= near; if (COLOR.a < 0.01) VERTEX = vec3(0.0, 0.0, 9.0); else { e.xy += mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size; VERTEX = e.xyz; }
	float c = floor(fract(INSTANCE_CUSTOM.z) * tiles * tiles); UV = (UV + vec2(mod(c, tiles), floor(c / tiles))) / tiles;
}
void fragment() { vec4 t = texture(tex, UV); ALBEDO = t.rgb * COLOR.rgb; ALPHA = t.a * COLOR.a; }
