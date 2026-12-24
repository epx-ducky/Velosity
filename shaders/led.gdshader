shader_type spatial;
// Leuchten am Lenkrad: COLOR.r * 32 ist der Index (0-14 Schaltpunkte, 15-17 links, 18-20 rechts), alpha 0 = aus (mattweiße Kappe).
#include "light.gdshaderinc"
render_mode unshaded;
uniform vec4 lights[21];

void fragment() { vec4 l = lights[clamp(int(COLOR.r * 32.0 + 0.5), 0, 20)]; float f = max(dot(NORMAL, VIEW), 0.0); ALBEDO = to_out(l.a > 0.5 ? l.rgb * (0.55 + 0.35 * f) : vec3(0.10 + 0.10 * f)); }
