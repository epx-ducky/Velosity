shader_type spatial;
#include "light.gdshaderinc"
render_mode unshaded;
uniform float rev = 0.0; // Anteil der leuchtenden Dioden

void fragment() { ALBEDO = to_out(COLOR.rgb * (UV.x < rev ? 1.6 : 0.03)); }
