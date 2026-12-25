shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 26.0;
#include "light.gdshaderinc"
void fragment() { vec2 q = abs(UV - 0.5) * 2.0; ALBEDO = vec3(1.0, 0.94, 0.84) * mix(0.01, 1.0, night_k) * mix(power, power * 0.35, smoothstep(0.7, 1.0, max(q.x, q.y))); 
#ifdef BAKED
	ALBEDO = to_out(ALBEDO);
#endif
}
