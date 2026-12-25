shader_type sky;
uniform sampler2D pano : source_color, repeat_enable, filter_linear;
uniform float energy = 0.05;
uniform float cover = 0.0; // geschlossene Wolkendecke
uniform float gain = 1.0; // nur Quest: Himmel gegen die höhere Belichtung abdunkeln
#include "sky_out.gdshaderinc"
void sky() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (!AT_CUBEMAP_PASS) { COLOR = grain(texture(RADIANCE, EYEDIR).rgb, FRAGCOORD.xy); } else { // Quest: einmal rechnen, dann nur noch nachschlagen
#endif
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5, acos(clamp(max(EYEDIR.y, 0.003), 0.0, 1.0)) / PI); float l = dot(texture(pano, uv).rgb, vec3(0.3, 0.5, 0.2));
	float h = max(EYEDIR.y, 0.0); float cl = mix(smoothstep(0.1, 1.2, l), 0.75 + 0.25 * smoothstep(0.1, 1.2, l), cover);
	COLOR = mix(vec3(0.008, 0.014, 0.030), vec3(0.055, 0.060, 0.078), cl) * energy * 20.0 * (0.35 + 0.65 * exp(-h * 3.0)) + vec3(0.095, 0.066, 0.050) * exp(-h * 9.0) * (0.35 + 0.9 * cl) * energy * 12.0; // Lichtglocke der Stadt
	if (EYEDIR.y < 0.0) COLOR = mix(COLOR, vec3(0.045, 0.040, 0.034), smoothstep(0.0, -0.12, EYEDIR.y));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR += vec3(0.010, 0.010, 0.012) * exp(-abs(EYEDIR.y) * 4.0); COLOR = 1.055 * pow(COLOR * gain, vec3(0.4166667)) - 0.055; } // Dunst im Flutlicht, Ausgabe in sRGB
#endif
}
