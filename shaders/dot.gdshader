shader_type spatial;
// Schaltleuchten am Lenkrad: COLOR ist die Leuchtfarbe, alpha 0 = aus (mattweiße Kappe).
#include "light.gdshaderinc"
render_mode unshaded;

void fragment() { float f = max(dot(NORMAL, VIEW), 0.0); ALBEDO = to_out(COLOR.a > 0.5 ? COLOR.rgb * (0.55 + 0.35 * f) : vec3(0.10 + 0.10 * f)); }
