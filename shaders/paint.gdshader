shader_type spatial;
#define NSCALE 0.4
#define DECAL
#include "ground_head.gdshaderinc"

void surface(vec3 lm, vec2 uv, vec2 uv2, vec4 col, out vec3 c, out float r, out float gl, out float m) {
	c = col.rgb * (0.65 + 0.3 * lm.b); r = 0.55; gl = 0.8; m = 0.3;
}

#include "ground_body.gdshaderinc"
